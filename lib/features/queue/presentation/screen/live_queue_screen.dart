import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// Ajusta estas rutas según tu estructura:
import '../../../../core/api_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../services/auth_service.dart';

enum QueueTicketStatus {
  waiting,
  called,
  attended,
  noShow,
  cancelled,
}

class QueueTicket {
  final String id; // token_id (UUID) del backend
  final String code;
  final int tokenNumber;
  final String patientName;
  final String? identityCard;
  final String? phone;
  final String slotLabel;
  final QueueTicketStatus status;
  final DateTime createdAt;
  final DateTime? calledAt;
  final DateTime? toleranceExpiresAt;
  final DateTime? completedAt;

  const QueueTicket({
    required this.id,
    required this.code,
    required this.tokenNumber,
    required this.patientName,
    this.identityCard,
    this.phone,
    required this.slotLabel,
    required this.status,
    required this.createdAt,
    this.calledAt,
    this.toleranceExpiresAt,
    this.completedAt,
  });

  QueueTicket copyWith({
    String? id,
    String? code,
    int? tokenNumber,
    String? patientName,
    String? identityCard,
    String? phone,
    String? slotLabel,
    QueueTicketStatus? status,
    DateTime? createdAt,
    DateTime? calledAt,
    DateTime? toleranceExpiresAt,
    DateTime? completedAt,
  }) {
    return QueueTicket(
      id: id ?? this.id,
      code: code ?? this.code,
      tokenNumber: tokenNumber ?? this.tokenNumber,
      patientName: patientName ?? this.patientName,
      identityCard: identityCard ?? this.identityCard,
      phone: phone ?? this.phone,
      slotLabel: slotLabel ?? this.slotLabel,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      calledAt: calledAt ?? this.calledAt,
      toleranceExpiresAt: toleranceExpiresAt ?? this.toleranceExpiresAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  static QueueTicketStatus _statusFromApi(String? raw) {
    return switch (raw?.trim().toUpperCase()) {
      'EN_ESPERA' => QueueTicketStatus.waiting,
      'ATENDIENDO' => QueueTicketStatus.called,
      'ATENDIDO' => QueueTicketStatus.attended,
      'NO_ATENDIDO' => QueueTicketStatus.noShow,
      'CANCELADA_POR_USUARIO' => QueueTicketStatus.cancelled,
      _ => QueueTicketStatus.waiting,
    };
  }

  static String _formatHm(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  factory QueueTicket.fromApiJson(Map<String, dynamic> json) {
    DateTime? parseDt(dynamic v) {
      if (v == null) return null;
      final s = v.toString().trim();
      if (s.isEmpty || s.toLowerCase() == 'null') return null;
      return DateTime.tryParse(s);
    }

    String? cleanStr(dynamic v) {
      if (v == null) return null;
      final s = v.toString().trim();
      if (s.isEmpty || s.toLowerCase() == 'null') return null;
      return s;
    }

    final tokenNumber = (json['token_number'] as num?)?.toInt() ?? 0;
    final codeStr = tokenNumber > 0
        ? 'A-${tokenNumber.toString().padLeft(2, '0')}'
        : 'FICHA';
    final nowLocal = DateTime.now();
    final created = parseDt(json['created_at']) ?? nowLocal;
    final status = _statusFromApi(json['status']?.toString());

    // Usa la hora actual de la computadora para la ficha en espera
    final slotText = status == QueueTicketStatus.waiting
        ? _formatHm(nowLocal)
        : _formatHm(parseDt(json['estimated_time']) ?? nowLocal);

    return QueueTicket(
      id: json['token_id']?.toString().trim() ?? '',
      code: codeStr,
      tokenNumber: tokenNumber,
      patientName: cleanStr(json['patient_name']) ?? 'Paciente',
      identityCard: cleanStr(json['identity_card']),
      phone: cleanStr(json['phone']),
      slotLabel: slotText,
      status: status,
      createdAt: created,
      calledAt: parseDt(json['called_at']),
      toleranceExpiresAt: parseDt(json['tolerance_expires_at']),
      completedAt: parseDt(json['completed_at']),
    );
  }
}

class LiveQueueScreen extends StatefulWidget {
  const LiveQueueScreen({super.key});

  @override
  State<LiveQueueScreen> createState() => _LiveQueueScreenState();
}

class _LiveQueueScreenState extends State<LiveQueueScreen> {
  static const Color _canvasTint = Color(0xFFEAF2F5);
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _indigoAccent = Color(0xFF1D4ED8);
  static const Color _amberAccent = Color(0xFFD97706);

  static const Duration _toleranceWindow = Duration(minutes: 10);
  static const int _sanctionDays = 2;

  final List<QueueTicket> _tickets = [];
  final Set<String> _sanctionedIds = {};

  bool _isLoading = false;
  bool _isCallingNext = false;
  String? _busyTicketId;

  String? _doctorName;
  String? _serviceId;
  String? _serviceName;

  int _currentServingNumber = 0;
  int _totalTokensIssued = 0;
  int _tokensInLine = 0;
  int _estimatedWaitMinutes = 0;

  Timer? _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _initScreen();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _formatApiDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _formatClock(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    final s = local.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String _formatDuration(Duration d) {
    final totalSec = d.inSeconds.clamp(0, 99 * 3600);
    final mins = (totalSec ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSec % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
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

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          content: Text(
            msg,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          backgroundColor: isError ? AppColors.errorRed : _tealVibrant,
        ),
      );
  }

  Map<String, String> _bearerHeaders() {
    final headers = <String, String>{};
    final token = AuthService.accessToken;
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<void> _initScreen() async {
    setState(() => _isLoading = true);
    try {
      final meUri = Uri.parse('${ApiConfig.baseUrl}/auth/me');
      final meRes = await http
          .get(meUri, headers: AuthService.authHeaders())
          .timeout(const Duration(seconds: 10));

      if (!mounted) return;

      if (meRes.statusCode >= 200 &&
          meRes.statusCode < 300 &&
          meRes.body.isNotEmpty) {
        final me = jsonDecode(utf8.decode(meRes.bodyBytes));
        if (me is Map<String, dynamic>) {
          final fullName = me['full_name']?.toString().trim();
          final sId = me['service_id']?.toString().trim();
          setState(() {
            _doctorName =
                (fullName != null && fullName.isNotEmpty) ? fullName : null;
            _serviceId = (sId != null && sId.isNotEmpty && sId != 'null')
                ? sId
                : null;
          });
        }
      }

      if (_serviceId != null) {
        await _resolveServiceName(_serviceId!);
      }

      await _loadTokensAndStatus(showLoader: false);
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showSnack('No se pudo cargar la información de la cola.', isError: true);
      }
    }
  }

  Future<void> _resolveServiceName(String serviceId) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/services');
      final res = await http
          .get(uri, headers: AuthService.authHeaders())
          .timeout(const Duration(seconds: 10));

      if (!mounted ||
          res.statusCode < 200 ||
          res.statusCode >= 300 ||
          res.body.isEmpty) {
        return;
      }

      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      final list = decoded is List
          ? decoded
          : (decoded is Map<String, dynamic> && decoded['items'] is List
              ? decoded['items'] as List
              : const <dynamic>[]);

      for (final item in list) {
        if (item is Map<String, dynamic> &&
            item['id']?.toString() == serviceId) {
          final name = item['nombre']?.toString().trim();
          if (name != null && name.isNotEmpty && mounted) {
            setState(() => _serviceName = name);
          }
          break;
        }
      }
    } catch (_) {}
  }

  Future<void> _loadTokensAndStatus({bool showLoader = true}) async {
    if (showLoader) setState(() => _isLoading = true);
    try {
      await Future.wait([
        _loadDoctorTokens(),
        _loadQueueStatus(),
      ]);
    } finally {
      if (mounted && showLoader) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadDoctorTokens() async {
    final nowLocal = DateTime.now();
    final todayStr = _formatApiDate(nowLocal);
    final uri = Uri.parse('${ApiConfig.baseUrl}/appointments/doctor/tokens')
        .replace(queryParameters: {'target_date': todayStr});

    final res = await http
        .get(uri, headers: AuthService.authHeaders())
        .timeout(const Duration(seconds: 12));

    if (!mounted) return;

    if (res.statusCode < 200 || res.statusCode >= 300) {
      _showSnack(
        _extractApiError(res, 'No se pudieron cargar las fichas del médico'),
        isError: true,
      );
      return;
    }

    if (res.body.isEmpty) {
      setState(() => _tickets.clear());
      return;
    }

    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is List) {
      final previousById = {for (final old in _tickets) old.id: old};
      final parsed = decoded
          .whereType<Map<String, dynamic>>()
          .map(QueueTicket.fromApiJson)
          .where((t) => t.id.isNotEmpty)
          .map((t) {
            final prev = previousById[t.id];
            if (t.status == QueueTicketStatus.called) {
              // Prioriza la hora local registrada al llamar en la PC para evitar desfases con el servidor
              final effectiveCalledAt = prev?.status == QueueTicketStatus.called &&
                      prev?.calledAt != null
                  ? prev!.calledAt!
                  : nowLocal;
              final effectiveExpires = prev?.status == QueueTicketStatus.called &&
                      prev?.toleranceExpiresAt != null
                  ? prev!.toleranceExpiresAt!
                  : effectiveCalledAt.add(_toleranceWindow);
              return t.copyWith(
                calledAt: effectiveCalledAt,
                toleranceExpiresAt: effectiveExpires,
              );
            }
            return t;
          })
          .toList()
        ..sort((a, b) => a.tokenNumber.compareTo(b.tokenNumber));

      setState(() {
        _now = nowLocal;
        _tickets
          ..clear()
          ..addAll(parsed);
      });
    }
  }

  Future<void> _loadQueueStatus() async {
    final sId = _serviceId;
    if (sId == null || sId.isEmpty) return;

    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/appointments/queue-status')
          .replace(
        queryParameters: {
          'service_id': sId,
          'target_date': _formatApiDate(DateTime.now()),
        },
      );

      final res = await http
          .get(uri, headers: AuthService.authHeaders())
          .timeout(const Duration(seconds: 12));

      if (!mounted ||
          res.statusCode < 200 ||
          res.statusCode >= 300 ||
          res.body.isEmpty) {
        return;
      }

      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (data is Map<String, dynamic>) {
        setState(() {
          _currentServingNumber =
              (data['current_serving_number'] as num?)?.toInt() ?? 0;
          _totalTokensIssued =
              (data['total_tokens_issued'] as num?)?.toInt() ?? 0;
          _tokensInLine = (data['tokens_in_line'] as num?)?.toInt() ?? 0;
          _estimatedWaitMinutes =
              (data['estimated_wait_minutes'] as num?)?.toInt() ?? 0;
        });
      }
    } catch (_) {}
  }

  QueueTicket? get _activeCalledTicket {
    for (final t in _tickets) {
      if (t.status == QueueTicketStatus.called) return t;
    }
    return null;
  }

  QueueTicket? get _nextWaitingTicket {
    for (final t in _tickets) {
      if (t.status == QueueTicketStatus.waiting) return t;
    }
    return null;
  }

  DateTime? _toleranceDeadline(QueueTicket ticket) {
    final expires = ticket.toleranceExpiresAt;
    if (expires != null) return expires.toLocal();
    final called = ticket.calledAt;
    if (called == null) return null;
    return called.toLocal().add(_toleranceWindow);
  }

  Duration? _remainingTolerance(QueueTicket ticket) {
    final deadline = _toleranceDeadline(ticket);
    if (deadline == null) return null;
    return deadline.difference(_now);
  }

  Future<void> _callTicket(QueueTicket target) async {
    if (_activeCalledTicket != null) {
      _showSnack(
        'Ya hay un paciente llamado (${_activeCalledTicket!.code}). Completa o marca ausente antes de llamar al siguiente.',
        isError: true,
      );
      return;
    }

    setState(() {
      _isCallingNext = true;
      _busyTicketId = target.id;
    });

    try {
      final uri = Uri.parse(
        '${ApiConfig.baseUrl}/appointments/tokens/${target.id}/call',
      );
      final res = await http
          .post(uri, headers: _bearerHeaders())
          .timeout(const Duration(seconds: 12));

      if (!mounted) return;

      if (res.statusCode < 200 || res.statusCode >= 300) {
        _showSnack(
          _extractApiError(res, 'No se pudo llamar al siguiente paciente'),
          isError: true,
        );
        return;
      }

      final callTime = DateTime.now();
      final deadline = callTime.add(_toleranceWindow);

      setState(() {
        _now = callTime;
        final idx = _tickets.indexWhere((t) => t.id == target.id);
        if (idx != -1) {
          _tickets[idx] = _tickets[idx].copyWith(
            status: QueueTicketStatus.called,
            calledAt: callTime,
            toleranceExpiresAt: deadline,
          );
        }
      });

      _showSnack(
        'Llamando a ${target.code} · ${target.patientName} (10 min de tolerancia).',
      );
      await _loadQueueStatus();
    } catch (_) {
      if (mounted) {
        _showSnack('Error de conexión al llamar al paciente.', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCallingNext = false;
          _busyTicketId = null;
        });
      }
    }
  }

  Future<void> _callNextPatient() async {
    final next = _nextWaitingTicket;
    if (next == null) {
      _showSnack('No hay pacientes en espera en la cola.', isError: true);
      return;
    }
    await _callTicket(next);
  }

  Future<void> _markAttended(QueueTicket ticket) async {
    setState(() => _busyTicketId = ticket.id);
    try {
      final uri = Uri.parse(
        '${ApiConfig.baseUrl}/appointments/tokens/${ticket.id}/complete',
      );
      final res = await http
          .post(uri, headers: _bearerHeaders())
          .timeout(const Duration(seconds: 12));

      if (!mounted) return;

      if (res.statusCode < 200 || res.statusCode >= 300) {
        _showSnack(
          _extractApiError(res, 'No se pudo completar la consulta'),
          isError: true,
        );
        return;
      }

      _showSnack('Consulta completada para ${ticket.code}.');
      await _loadTokensAndStatus(showLoader: false);
    } catch (_) {
      if (mounted) {
        _showSnack('Error de conexión al completar la consulta.', isError: true);
      }
    } finally {
      if (mounted) setState(() => _busyTicketId = null);
    }
  }

  Future<void> _markNoShowAndSanction(QueueTicket ticket) async {
    setState(() => _busyTicketId = ticket.id);
    try {
      final uri = Uri.parse(
        '${ApiConfig.baseUrl}/appointments/tokens/${ticket.id}/absent',
      );
      final res = await http
          .post(uri, headers: _bearerHeaders())
          .timeout(const Duration(seconds: 12));

      if (!mounted) return;

      if (res.statusCode < 200 || res.statusCode >= 300) {
        _showSnack(
          _extractApiError(res, 'No se pudo registrar la inasistencia'),
          isError: true,
        );
        return;
      }

      setState(() => _sanctionedIds.add(ticket.id));
      _showSnack(
        '${ticket.code} marcado como ausente · sanción de $_sanctionDays días registrada.',
        isError: true,
      );
      await _loadTokensAndStatus(showLoader: false);
    } catch (_) {
      if (mounted) {
        _showSnack('Error de conexión al marcar ausente.', isError: true);
      }
    } finally {
      if (mounted) setState(() => _busyTicketId = null);
    }
  }

  (String, Color) _statusBadge(QueueTicketStatus s) {
    return switch (s) {
      QueueTicketStatus.waiting => ('En espera', _amberAccent),
      QueueTicketStatus.called => ('Llamado / en atención', _indigoAccent),
      QueueTicketStatus.attended => ('Atendido', _tealVibrant),
      QueueTicketStatus.noShow => ('No atendido', AppColors.errorRed),
      QueueTicketStatus.cancelled => ('Cancelada', AppColors.slateText),
    };
  }

  Widget _buildToleranceCountdownBanner(QueueTicket active) {
    final remaining = _remainingTolerance(active);
    if (remaining == null) return const SizedBox.shrink();

    final expired = remaining.inSeconds <= 0;
    final totalSec = _toleranceWindow.inSeconds;
    final leftSec = remaining.inSeconds.clamp(0, totalSec);
    final progress = totalSec > 0 ? leftSec / totalSec : 0.0;
    final accent = expired ? AppColors.errorRed : _amberAccent;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    expired ? Icons.timer_off_rounded : Icons.timer_rounded,
                    size: 18,
                    color: accent,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    expired
                        ? 'Tiempo de tolerancia (10:00) cumplido para ${active.code}'
                        : 'Cuenta regresiva de tolerancia (10 min) · ${active.code}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: accent.withValues(alpha: 0.35)),
                ),
                child: Text(
                  expired ? '00:00' : _formatDuration(remaining),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: accent.withValues(alpha: 0.16),
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderBanner({
    required bool isCompact,
    required double cardPadding,
    required double titleFontSize,
    required double bodyFontSize,
  }) {
    final specialtyText = _serviceName ?? 'Especialidad médica';
    final doctorText = _doctorName != null ? ' · $_doctorName' : '';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(cardPadding),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.navyPrimary,
            Color(0xFF134E4A),
            _tealVibrant,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.navyPrimary.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 14,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Atención Clínica en Vivo · $specialtyText$doctorText',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: Color(0xFF99F6E4),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Cola de Atención en Tiempo Real',
                  style: TextStyle(
                    fontSize: titleFontSize,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Llama al siguiente paciente, controla la tolerancia de 10 minutos y registra atención o ausencias.',
                  style: TextStyle(
                    fontSize: bodyFontSize,
                    color: const Color(0xFFE2E8F0),
                  ),
                ),
              ],
            ),
          ),
          InkWell(
            onTap: () => _loadTokensAndStatus(),
            borderRadius: BorderRadius.circular(11),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: const Color(0xFF99F6E4).withValues(alpha: 0.45),
                ),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.refresh_rounded,
                    size: 18,
                    color: Color(0xFF99F6E4),
                  ),
                  SizedBox(width: 7),
                  Text(
                    'Actualizar cola',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveCallCard(double cardPadding) {
    final active = _activeCalledTicket;
    final next = _nextWaitingTicket;
    final remaining = active != null ? _remainingTolerance(active) : null;
    final expired = remaining != null && remaining.inSeconds <= 0;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(cardPadding),
      decoration: BoxDecoration(
        color: _cardTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: active != null
              ? _indigoAccent.withValues(alpha: 0.35)
              : _tealVibrant.withValues(alpha: 0.22),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.navyPrimary.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 14,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: (active != null ? _indigoAccent : _tealVibrant)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        active != null
                            ? 'EN CONSULTA · ${active.code}'
                            : 'LISTO PARA LLAMAR',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: active != null ? _indigoAccent : _tealVibrant,
                        ),
                      ),
                    ),
                    if (remaining != null) ...[
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (expired
                                  ? AppColors.errorRed
                                  : _amberAccent)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          expired
                              ? 'Tolerancia vencida'
                              : 'Tolerancia: ${_formatDuration(remaining)}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: expired
                                ? AppColors.errorRed
                                : _amberAccent,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  active != null
                      ? '${active.patientName} (${active.code})'
                      : next != null
                          ? 'Siguiente en espera: ${next.patientName} (${next.code})'
                          : 'No hay pacientes en espera en este momento',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navyPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  active != null && active.calledAt != null
                      ? 'Llamado a las ${_formatClock(active.calledAt!)} · Turno actual: #$_currentServingNumber · En fila: $_tokensInLine'
                      : 'Emitidas hoy: $_totalTokensIssued · En fila: $_tokensInLine · Espera estimada: $_estimatedWaitMinutes min',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.slateText,
                  ),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (active == null)
                ElevatedButton.icon(
                  onPressed: (_isCallingNext || next == null)
                      ? null
                      : _callNextPatient,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _tealVibrant,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  icon: const Icon(Icons.campaign_rounded, size: 19),
                  label: Text(
                    _isCallingNext ? 'Llamando...' : 'Llamar siguiente paciente',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                )
              else ...[
                ElevatedButton.icon(
                  onPressed: _busyTicketId == active.id
                      ? null
                      : () => _markAttended(active),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _tealVibrant,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  icon: const Icon(Icons.check_circle_rounded, size: 18),
                  label: const Text(
                    'Marcar atendido',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _busyTicketId == active.id
                      ? null
                      : () => _markNoShowAndSanction(active),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.errorRed,
                    side: const BorderSide(color: AppColors.errorRed),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  icon: const Icon(Icons.person_off_rounded, size: 18),
                  label: const Text(
                    'No asistió',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTicketRow(QueueTicket ticket) {
    final (statusText, statusColor) = _statusBadge(ticket.status);
    final isBusy = _busyTicketId == ticket.id;
    final hasSanction = _sanctionedIds.contains(ticket.id) ||
        ticket.status == QueueTicketStatus.noShow;

    final details = <String>[
      'Hora: ${ticket.slotLabel}',
      if (ticket.identityCard != null) 'CI: ${ticket.identityCard}',
      if (ticket.phone != null) 'Tel: ${ticket.phone}',
    ].join(' · ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor.withValues(alpha: 0.28)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    ticket.code,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: _tealVibrant,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: statusColor,
                      ),
                    ),
                  ),
                  if (hasSanction) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.errorRed.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Sanción 48h',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.errorRed,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 5),
              Text(
                ticket.patientName,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navyPrimary,
                ),
              ),
              if (details.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  details,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.slateText,
                  ),
                ),
              ],
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (ticket.status == QueueTicketStatus.waiting &&
                  _activeCalledTicket == null)
                ElevatedButton(
                  onPressed: isBusy ? null : () => _callTicket(ticket),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _indigoAccent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  child: const Text(
                    'Llamar',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              if (ticket.status == QueueTicketStatus.called) ...[
                ElevatedButton(
                  onPressed: isBusy ? null : () => _markAttended(ticket),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _tealVibrant,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  child: const Text(
                    'Atendido',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                OutlinedButton(
                  onPressed: isBusy ? null : () => _markNoShowAndSanction(ticket),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.errorRed,
                    side: const BorderSide(color: AppColors.errorRed),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  child: const Text(
                    'Ausente',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeTicket = _activeCalledTicket;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isCompact = width < 600;
        final outerPadding = isCompact ? 14.0 : (width < 900 ? 20.0 : 26.0);
        final sectionGap = isCompact ? 14.0 : (width < 900 ? 16.0 : 18.0);
        final cardPadding = isCompact ? 16.0 : (width < 900 ? 20.0 : 22.0);
        final titleFontSize = isCompact ? 18.0 : (width < 900 ? 20.0 : 22.0);
        final bodyFontSize = isCompact ? 12.5 : (width < 900 ? 13.0 : 13.5);

        return ColoredBox(
          color: _canvasTint,
          child: Align(
            alignment: Alignment.topLeft,
            child: SingleChildScrollView(
              padding: EdgeInsets.all(outerPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeaderBanner(
                    isCompact: isCompact,
                    cardPadding: cardPadding,
                    titleFontSize: titleFontSize,
                    bodyFontSize: bodyFontSize,
                  ),
                  if (_isLoading) ...[
                    const SizedBox(height: 10),
                    const LinearProgressIndicator(
                      color: _tealVibrant,
                      backgroundColor: Colors.transparent,
                    ),
                  ],
                  SizedBox(height: sectionGap),
                  _buildActiveCallCard(cardPadding),
                  if (activeTicket != null) ...[
                    const SizedBox(height: 10),
                    _buildToleranceCountdownBanner(activeTicket),
                  ],
                  SizedBox(height: sectionGap),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(cardPadding),
                    decoration: BoxDecoration(
                      color: _cardTint,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _tealVibrant.withValues(alpha: 0.22),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.navyPrimary.withValues(alpha: 0.05),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Fichas del Día',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navyPrimary,
                              ),
                            ),
                            Text(
                              '${_tickets.length} ${_tickets.length == 1 ? 'ficha' : 'fichas'}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.slateText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (_tickets.isEmpty && !_isLoading)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Center(
                              child: Text(
                                'No hay fichas asignadas para hoy.',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.slateText,
                                ),
                              ),
                            ),
                          )
                        else
                          Column(
                            children: _tickets
                                .map(
                                  (t) => Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: _buildTicketRow(t),
                                  ),
                                )
                                .toList(),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}