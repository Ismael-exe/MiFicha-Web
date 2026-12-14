import 'dart:convert';
// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// Ajusta estas rutas relativas si tu api_config.dart está en otra subcarpeta de core:
import '../../../../core/api_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../services/auth_service.dart';

enum AppealStatus { pending, approved, rejected }

class SanctionAppealItem {
  final String id;
  final String? sanctionId;
  final String? patientId;
  final String patientName;
  final String patientEmail;
  final String specialtyName;
  final DateTime absenceDate;
  final DateTime? resolvedAt;
  final DateTime? sanctionExpiresAt;
  final String justification;
  final String evidenceLabel;
  final String? evidenceImageUrl;
  final AppealStatus status;
  final String? rejectionReason;

  const SanctionAppealItem({
    required this.id,
    this.sanctionId,
    this.patientId,
    required this.patientName,
    required this.patientEmail,
    required this.specialtyName,
    required this.absenceDate,
    this.resolvedAt,
    this.sanctionExpiresAt,
    required this.justification,
    required this.evidenceLabel,
    this.evidenceImageUrl,
    this.status = AppealStatus.pending,
    this.rejectionReason,
  });

  static String? _cleanOptionalString(dynamic raw) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null') return null;
    return s;
  }

  factory SanctionAppealItem.fromJson(Map<String, dynamic> json) {
    final id = (json['appeal_id'] ?? json['id'] ?? '').toString().trim();
    final patientId = _cleanOptionalString(json['paciente_id']);
    final sanctionId = _cleanOptionalString(json['sancion_id']);

    final patientName = _cleanOptionalString(json['paciente_nombre']) ??
        _cleanOptionalString(json['patient_name']) ??
        (patientId != null
            ? 'Paciente (${patientId.substring(0, patientId.length >= 8 ? 8 : patientId.length)})'
            : 'Paciente');

    final patientEmail = _cleanOptionalString(json['paciente_email']) ??
        _cleanOptionalString(json['patient_email']) ??
        '';

    final specialtyName = _cleanOptionalString(json['especialidad']) ??
        _cleanOptionalString(json['specialty_name']) ??
        (sanctionId != null
            ? 'Sanción #${sanctionId.substring(0, sanctionId.length >= 8 ? 8 : sanctionId.length)}'
            : 'Sanción médica');

    final createdRaw = _cleanOptionalString(json['created_at']) ??
        _cleanOptionalString(json['absence_date']);
    final parsedDate = createdRaw != null
        ? (DateTime.tryParse(createdRaw)?.toLocal() ?? DateTime.now())
        : DateTime.now();

    final resolvedRaw = _cleanOptionalString(json['resolved_at']);
    final parsedResolved =
        resolvedRaw != null ? DateTime.tryParse(resolvedRaw)?.toLocal() : null;

    final expiresRaw = _cleanOptionalString(json['sanction_expires_at']);
    final parsedExpires =
        expiresRaw != null ? DateTime.tryParse(expiresRaw)?.toLocal() : null;

    final rawStatus = (_cleanOptionalString(json['estado']) ??
            _cleanOptionalString(json['status']) ??
            'PENDIENTE_DE_REVISION')
        .toUpperCase();
    final status = switch (rawStatus) {
      'APPROVED' || 'APROBADA' || 'APROBADO' => AppealStatus.approved,
      'REJECTED' || 'RECHAZADA' || 'RECHAZADO' => AppealStatus.rejected,
      _ => AppealStatus.pending,
    };

    final cleanEvidenceUrl = _cleanOptionalString(json['evidencia_url']) ??
        _cleanOptionalString(json['evidence_url']);
    final evidenceLabel = cleanEvidenceUrl != null
        ? cleanEvidenceUrl.split('/').last.split('?').first
        : 'Sin evidencia adjunta';

    final rejectionReason = _cleanOptionalString(json['motivo_rechazo']) ??
        _cleanOptionalString(json['rejection_reason']);

    return SanctionAppealItem(
      id: id,
      sanctionId: sanctionId,
      patientId: patientId,
      patientName: patientName,
      patientEmail: patientEmail,
      specialtyName: specialtyName,
      absenceDate: parsedDate,
      resolvedAt: parsedResolved,
      sanctionExpiresAt: parsedExpires,
      justification: _cleanOptionalString(json['motivo']) ??
          _cleanOptionalString(json['justification']) ??
          '',
      evidenceLabel: evidenceLabel,
      evidenceImageUrl: cleanEvidenceUrl,
      status: status,
      rejectionReason: rejectionReason,
    );
  }
}

enum _AppealsTabFilter {
  pending('PENDIENTE_DE_REVISION', 'Pendientes'),
  approved('APROBADA', 'Aprobadas'),
  rejected('RECHAZADA', 'Rechazadas'),
  all('TODAS', 'Todas');

  final String apiValue;
  final String label;

  const _AppealsTabFilter(this.apiValue, this.label);
}

class ResolveAppealsScreen extends StatefulWidget {
  const ResolveAppealsScreen({super.key});

  @override
  State<ResolveAppealsScreen> createState() => _ResolveAppealsScreenState();
}

class _ResolveAppealsScreenState extends State<ResolveAppealsScreen> {
  static const Color _canvasTint = Color(0xFFEAF2F5);
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _tealBright = Color(0xFF14B8A6);
  static const Color _indigoAccent = Color(0xFF1D4ED8);
  static const Color _amberAccent = Color(0xFFD97706);

  static Uri _appealsUri(String estado) =>
      Uri.parse('${ApiConfig.baseUrl}/admin/appeals').replace(
        queryParameters: {'estado': estado},
      );

  static String _resolveAppealEndpoint(String appealId) =>
      '${ApiConfig.baseUrl}/admin/appeals/$appealId/resolve';

  static String? _buildEvidenceUrl(String? rawUrl) {
    final trimmed = rawUrl?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }

    var base = ApiConfig.baseUrl.trim();
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    if (base.endsWith('/api/v1')) {
      base = base.substring(0, base.length - '/api/v1'.length);
    }

    final cleanPath = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$base$cleanPath';
  }

  void _openEvidenceFile(SanctionAppealItem item) {
    final fullUrl = _buildEvidenceUrl(item.evidenceImageUrl);
    if (fullUrl == null) {
      _showSnack('Esta impugnación no tiene archivo de evidencia.', isError: true);
      return;
    }

    final anchor = html.AnchorElement(href: fullUrl)
      ..target = '_blank'
      ..rel = 'noopener noreferrer'
      ..download = item.evidenceLabel;
    html.document.body?.children.add(anchor);
    anchor.click();
    anchor.remove();
  }

  final List<SanctionAppealItem> _appeals = [];
  _AppealsTabFilter _activeTab = _AppealsTabFilter.pending;
  String? _selectedId;
  bool _isLoading = true;
  bool _hasLoadError = false;
  bool _isResolving = false;

  @override
  void initState() {
    super.initState();
    _loadAppeals();
  }

  String _extractApiError(http.Response response, String fallback) {
    try {
      if (response.body.isEmpty) return '$fallback (${response.statusCode})';
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'];
        if (detail is String && detail.isNotEmpty) return detail;
        if (detail is List && detail.isNotEmpty) {
          final first = detail.first;
          if (first is Map<String, dynamic> && first['msg'] != null) {
            return first['msg'].toString();
          }
        }
        if (decoded['message'] is String &&
            decoded['message'].toString().isNotEmpty) {
          return decoded['message'].toString();
        }
      }
    } catch (_) {}
    return '$fallback (${response.statusCode})';
  }

  Future<void> _loadAppeals({bool showSpinner = true}) async {
    final requestedTab = _activeTab;
    if (showSpinner) {
      setState(() {
        _isLoading = true;
        _hasLoadError = false;
      });
    }

    try {
      final response = await http
          .get(
            _appealsUri(requestedTab.apiValue),
            headers: AuthService.authHeaders(),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Error ${response.statusCode}');
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      final List<dynamic> rawList;
      if (decoded is List) {
        rawList = decoded;
      } else if (decoded is Map<String, dynamic> && decoded['items'] is List) {
        rawList = decoded['items'] as List<dynamic>;
      } else {
        throw const FormatException('Se esperaba una lista de impugnaciones');
      }

      final loaded = rawList
          .whereType<Map<String, dynamic>>()
          .map(SanctionAppealItem.fromJson)
          .where((a) => a.id.isNotEmpty)
          .toList();

      if (!mounted || _activeTab != requestedTab) return;
      setState(() {
        _appeals
          ..clear()
          ..addAll(loaded);
        _isLoading = false;
        _hasLoadError = false;
      });
    } catch (_) {
      if (!mounted || _activeTab != requestedTab) return;
      setState(() {
        _isLoading = false;
        _hasLoadError = true;
      });
    }
  }

  SanctionAppealItem? get _selectedAppeal {
    if (_appeals.isEmpty) return null;
    if (_selectedId != null) {
      for (final item in _appeals) {
        if (item.id == _selectedId) return item;
      }
    }
    return _appeals.first;
  }

  String _formatDateTime(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/$y $h:$min';
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          content: Text(
            msg,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          backgroundColor: isError ? AppColors.errorRed : _tealVibrant,
        ),
      );
  }

  Future<void> _submitResolution(
    SanctionAppealItem item, {
    required bool approve,
    String? rejectionReason,
  }) async {
    if (_isResolving || item.id.isEmpty) return;

    setState(() => _isResolving = true);
    try {
      final cleanReason = rejectionReason?.trim();
      final payload = approve
          ? {'decision': 'APPROVED'}
          : {
              'decision': 'REJECTED',
              'rejection_reason': cleanReason,
            };

      final response = await http
          .post(
            Uri.parse(_resolveAppealEndpoint(item.id)),
            headers: AuthService.authHeaders(),
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));

      if (!mounted) return;

      if (response.statusCode < 200 || response.statusCode >= 300) {
        _showSnack(
          _extractApiError(response, 'No se pudo resolver la impugnación'),
          isError: true,
        );
        return;
      }

      String apiMessage = approve
          ? 'Impugnación aprobada para ${item.patientName}.'
          : 'Impugnación rechazada para ${item.patientName}.';
      bool sanctionCleared = false;

      if (response.body.isNotEmpty) {
        try {
          final decoded = jsonDecode(utf8.decode(response.bodyBytes));
          if (decoded is Map<String, dynamic>) {
            final msg = decoded['message']?.toString();
            if (msg != null && msg.isNotEmpty) {
              apiMessage = msg;
            }
            sanctionCleared = decoded['sanction_cleared'] == true;
          }
        } catch (_) {}
      }

      _selectedId = null;
      await _loadAppeals(showSpinner: false);
      if (!mounted) return;

      final clearedNote = sanctionCleared ? ' (sanción levantada)' : '';
      _showSnack('$apiMessage$clearedNote', isError: !approve);
    } catch (_) {
      if (!mounted) return;
      _showSnack(
        'Error de conexión al resolver la impugnación.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isResolving = false);
    }
  }

  Future<void> _approveAppeal(SanctionAppealItem item) async {
    await _submitResolution(item, approve: true);
  }

  Future<void> _rejectAppeal(SanctionAppealItem item) async {
    if (_isResolving) return;

    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _cardTint,
        title: const Text('Rechazar Impugnación'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: reasonCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Motivo de rechazo'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Ingresa un motivo' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );

    final reason = reasonCtrl.text.trim();
    reasonCtrl.dispose();

    if (confirmed != true || !mounted) return;

    await _submitResolution(
      item,
      approve: false,
      rejectionReason: reason,
    );
  }

  Widget _statusBadge(AppealStatus status) {
    final (label, color) = switch (status) {
      AppealStatus.pending => ('Pendiente', _amberAccent),
      AppealStatus.approved => ('Aprobada', _tealVibrant),
      AppealStatus.rejected => ('Rechazada', AppColors.errorRed),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedAppeal;
    final resolvedEvidenceUrl = selected != null
        ? _buildEvidenceUrl(selected.evidenceImageUrl)
        : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isCompact = width < 600;
        final isWide = width >= 900;
        final pad = isCompact ? 14.0 : 24.0;
        final listWidth = (width * 0.32).clamp(270.0, 360.0);

        final header = Container(
          width: double.infinity,
          padding: EdgeInsets.all(isCompact ? 16 : 22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.navyPrimary, Color(0xFF134E4A), _tealVibrant],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Revisión de Sanciones · Gestión Administrativa',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: Color(0xFF99F6E4),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Resolver Impugnación de Sanción',
                      style: TextStyle(
                        fontSize: isCompact ? 18 : 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Revisa justificaciones y evidencias de pacientes sancionados.',
                      style: TextStyle(
                        fontSize: isCompact ? 12.5 : 13.5,
                        color: const Color(0xFFE2E8F0),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: _tealBright,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(
                  '${_appeals.length} ${_activeTab.label.toLowerCase()}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.navyPrimary,
                  ),
                ),
              ),
            ],
          ),
        );

        final filters = Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _cardTint,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _tealVibrant.withValues(alpha: 0.22)),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _AppealsTabFilter.values.map((tab) {
              final active = _activeTab == tab;
              return ChoiceChip(
                label: Text(tab.label),
                selected: active,
                selectedColor: _tealVibrant,
                backgroundColor: AppColors.surfaceWhite,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : AppColors.navyPrimary,
                ),
                onSelected: (_) {
                  if (_activeTab == tab) return;
                  setState(() {
                    _activeTab = tab;
                    _selectedId = null;
                  });
                  _loadAppeals();
                },
              );
            }).toList(),
          ),
        );

        final listPanel = Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _cardTint,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _tealVibrant.withValues(alpha: 0.24)),
          ),
          child: _isLoading
              ? const Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(
                    child: CircularProgressIndicator(color: _tealVibrant),
                  ),
                )
              : _hasLoadError
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'No pudimos cargar las impugnaciones.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton(
                              onPressed: () => _loadAppeals(),
                              child: const Text('Reintentar'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _appeals.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(20),
                          child: Center(
                            child: Text('No hay impugnaciones en este estado.'),
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: _appeals.map((item) {
                            final isSelected = selected?.id == item.id;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () =>
                                    setState(() => _selectedId = item.id),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? _tealBright.withValues(alpha: 0.14)
                                        : AppColors.surfaceWhite,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isSelected
                                          ? _tealVibrant
                                          : AppColors.navyPrimary
                                              .withValues(alpha: 0.1),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              item.patientName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.navyPrimary,
                                              ),
                                            ),
                                          ),
                                          _statusBadge(item.status),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${item.specialtyName} · ${_formatDateTime(item.absenceDate)}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.slateText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
        );

        final detailPanel = Container(
          width: double.infinity,
          padding: EdgeInsets.all(isCompact ? 16 : 22),
          decoration: BoxDecoration(
            color: _cardTint,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _tealVibrant.withValues(alpha: 0.24)),
          ),
          child: _isLoading
              ? const Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(
                    child: CircularProgressIndicator(color: _tealVibrant),
                  ),
                )
              : selected == null
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'Selecciona una impugnación para ver el detalle.',
                        ),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    selected.patientName,
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.navyPrimary,
                                    ),
                                  ),
                                  Text(
                                    selected.patientEmail.isNotEmpty
                                        ? '${selected.patientEmail} · ${selected.specialtyName}'
                                        : selected.specialtyName,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.slateText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _statusBadge(selected.status),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceWhite,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _indigoAccent.withValues(alpha: 0.2),
                            ),
                          ),
                          child: Wrap(
                            spacing: 16,
                            runSpacing: 6,
                            children: [
                              Text(
                                'Registro: ${_formatDateTime(selected.absenceDate)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: _indigoAccent,
                                ),
                              ),
                              if (selected.resolvedAt != null)
                                Text(
                                  'Resuelta: ${_formatDateTime(selected.resolvedAt!)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: _tealVibrant,
                                  ),
                                ),
                              if (selected.sanctionExpiresAt != null)
                                Text(
                                  'Vence sanción: ${_formatDateTime(selected.sanctionExpiresAt!)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.errorRed,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Justificación',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.navyPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceWhite,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(selected.justification),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceWhite,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _tealVibrant.withValues(alpha: 0.22),
                            ),
                          ),
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            runAlignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 10,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.description_outlined,
                                    color: _tealVibrant,
                                  ),
                                  const SizedBox(width: 10),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        selected.evidenceLabel,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.navyPrimary,
                                        ),
                                      ),
                                      if (resolvedEvidenceUrl != null)
                                        Text(
                                          resolvedEvidenceUrl,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.slateText,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                              if (resolvedEvidenceUrl != null)
                                OutlinedButton.icon(
                                  onPressed: () => _openEvidenceFile(selected),
                                  icon: const Icon(
                                    Icons.download_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Abrir / Descargar'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: _tealVibrant,
                                    side: const BorderSide(
                                      color: _tealVibrant,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (selected.rejectionReason != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Motivo de rechazo: ${selected.rejectionReason}',
                            style: const TextStyle(
                              color: AppColors.errorRed,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        if (selected.status == AppealStatus.pending) ...[
                          const SizedBox(height: 20),
                          Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _isResolving
                                    ? null
                                    : () => _rejectAppeal(selected),
                                icon: const Icon(Icons.close_rounded),
                                label: const Text('Rechazar'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.errorRed,
                                  side: const BorderSide(
                                    color: AppColors.errorRed,
                                  ),
                                ),
                              ),
                              ElevatedButton.icon(
                                onPressed: _isResolving
                                    ? null
                                    : () => _approveAppeal(selected),
                                icon: const Icon(Icons.check_rounded),
                                label: const Text('Aprobar y Levantar Sanción'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _tealVibrant,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
        );

        return ColoredBox(
          color: _canvasTint,
          child: Align(
            alignment: Alignment.topLeft,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(pad, pad, pad, pad),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  header,
                  // FilledButton(
                  //   onPressed: () {
                  //     ScaffoldMessenger.of(context).showSnackBar(
                  //       const SnackBar(content: Text('Botón de prueba pulsado')),
                  //     );
                  //   },
                  //   child: const Text('Prueba'),
                  // ),
                  const SizedBox(height: 16),
                  filters,
                  const SizedBox(height: 16),
                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: listWidth, child: listPanel),
                        const SizedBox(width: 18),
                        SizedBox(
                          width: (width - pad * 2 - listWidth - 18)
                              .clamp(260.0, double.infinity),
                          child: detailPanel,
                        ),
                      ],
                    )
                  else ...[
                    listPanel,
                    const SizedBox(height: 16),
                    detailPanel,
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
