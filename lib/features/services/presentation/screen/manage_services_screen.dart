import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../../core/api_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../services/auth_service.dart';
import '../widgets/service_form_dialog.dart';
import '../widgets/service_list_widgets.dart';

const double _kWideBreakpoint = 900;

class ManageServicesScreen extends StatefulWidget {
  const ManageServicesScreen({super.key});

  @override
  State<ManageServicesScreen> createState() => _ManageServicesScreenState();
}

class _ManageServicesScreenState extends State<ManageServicesScreen> {
  static const Color _canvasTint = Color(0xFFEAF2F5);
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _tealBright = Color(0xFF14B8A6);

  final TextEditingController _searchCtrl = TextEditingController();
  final List<MedicalServiceItem> _services = [];

  ServiceLoadStatus _loadStatus = ServiceLoadStatus.loading;
  ServiceStatusFilter _statusFilter = ServiceStatusFilter.all;
  String _searchQuery = '';
  bool _isSaving = false;
  Timer? _snackTimer;

  @override
  void initState() {
    super.initState();
    _loadServices();
  }

  @override
  void dispose() {
    _snackTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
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

  Future<void> _loadServices({bool showLoading = true}) async {
    if (showLoading) {
      setState(() => _loadStatus = ServiceLoadStatus.loading);
    }
    try {
      final uri = Uri.parse(ApiConfig.servicesEndpoint).replace(
        queryParameters: const {'active_only': 'false'},
      );

      final response = await http
          .get(uri, headers: AuthService.authHeaders())
          .timeout(const Duration(seconds: 12));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Error ${response.statusCode}');
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! List) {
        throw const FormatException('Se esperaba una lista de servicios');
      }

      final loaded = decoded
          .whereType<Map<String, dynamic>>()
          .map(MedicalServiceItem.fromJson)
          .toList();

      if (!mounted) return;
      setState(() {
        _services
          ..clear()
          ..addAll(loaded);
        _loadStatus = ServiceLoadStatus.ready;
      });
    } catch (_) {
      if (!mounted) return;
      if (showLoading) {
        setState(() => _loadStatus = ServiceLoadStatus.error);
      }
    }
  }

  List<MedicalServiceItem> get _filteredServices {
    final q = _searchQuery.trim().toLowerCase();
    return _services.where((item) {
      final matchesStatus = switch (_statusFilter) {
        ServiceStatusFilter.active => item.isActive,
        ServiceStatusFilter.inactive => !item.isActive,
        ServiceStatusFilter.all => true,
      };
      if (!matchesStatus) return false;
      if (q.isEmpty) return true;
      return item.name.toLowerCase().contains(q) ||
          item.description.toLowerCase().contains(q) ||
          item.requirements.toLowerCase().contains(q);
    }).toList(growable: false);
  }

  bool get _hasActiveFilters =>
      _statusFilter != ServiceStatusFilter.all || _searchQuery.trim().isNotEmpty;

  bool _isDuplicateName(String name, {String? excludeId}) {
    final normalized = name.trim().toLowerCase();
    return _services.any(
      (s) => s.id != excludeId && s.name.trim().toLowerCase() == normalized,
    );
  }

  void _replaceService(MedicalServiceItem updated) {
    setState(() {
      final idx = _services.indexWhere((s) => s.id == updated.id);
      if (idx != -1) _services[idx] = updated;
    });
  }

  void _clearFilters() {
    _searchCtrl.clear();
    setState(() {
      _searchQuery = '';
      _statusFilter = ServiceStatusFilter.all;
    });
  }

  void _showMessage(
    String text, {
    bool isError = false,
    SnackBarAction? action,
    Duration? duration,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    _snackTimer?.cancel();
    final effectiveDuration = duration ?? Duration(seconds: isError ? 4 : 3);

    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            text,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          duration: effectiveDuration,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          backgroundColor: isError ? AppColors.errorRed : _tealVibrant,
          action: action,
        ),
      );

    _snackTimer = Timer(effectiveDuration, () {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    });
  }

  Future<void> _openServiceForm({MedicalServiceItem? existing}) async {
    if (_isSaving) return;

    final draft = await showDialog<ServiceDraft>(
      context: context,
      builder: (_) => ServiceFormDialog(
        existing: existing,
        isDuplicateName: (name) =>
            _isDuplicateName(name, excludeId: existing?.id),
      ),
    );

    if (draft == null || !mounted) return;

    setState(() => _isSaving = true);
    try {
      final baseUri = Uri.parse(ApiConfig.servicesEndpoint);

      if (existing == null) {
        final response = await http
            .post(
              baseUri,
              headers: AuthService.authHeaders(),
              body: jsonEncode({
                'nombre': draft.name.trim(),
                'descripcion': draft.description.trim(),
                'requisitos': draft.requirements.trim(),
                'is_active': true,
              }),
            )
            .timeout(const Duration(seconds: 12));

        if (!mounted) return;

        if (response.statusCode < 200 || response.statusCode >= 300) {
          _showMessage(
            _extractApiError(response, 'No se pudo agregar el servicio'),
            isError: true,
          );
          return;
        }

        await _loadServices(showLoading: false);
        if (!mounted) return;
        _showMessage('Servicio "${draft.name}" agregado al catálogo.');
      } else {
        final nextDescription = draft.description.trim();
        final nextRequirements = draft.requirements.trim();

        final patchBody = <String, dynamic>{};
        if (nextDescription != existing.description.trim()) {
          patchBody['descripcion'] = nextDescription;
        }
        if (nextRequirements != existing.requirements.trim()) {
          patchBody['requisitos'] = nextRequirements;
        }

        if (patchBody.isEmpty) {
          _showMessage('No hay cambios en descripción o requisitos.');
          return;
        }

        final itemUri =
            Uri.parse('${ApiConfig.servicesEndpoint}/${existing.id}');
        final response = await http
            .patch(
              itemUri,
              headers: AuthService.authHeaders(),
              body: jsonEncode(patchBody),
            )
            .timeout(const Duration(seconds: 12));

        if (!mounted) return;

        if (response.statusCode < 200 || response.statusCode >= 300) {
          _showMessage(
            _extractApiError(response, 'No se pudo actualizar el servicio'),
            isError: true,
          );
          return;
        }

        if (response.body.isNotEmpty) {
          try {
            final decoded = jsonDecode(utf8.decode(response.bodyBytes));
            if (decoded is Map<String, dynamic>) {
              _replaceService(MedicalServiceItem.fromJson(decoded));
            }
          } catch (_) {}
        }

        await _loadServices(showLoading: false);
        if (!mounted) return;
        _showMessage('Servicio "${existing.name}" actualizado.');
      }
    } catch (_) {
      if (!mounted) return;
      _showMessage(
        'Error de conexión con el servidor al guardar el servicio.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _setServiceActive(
    MedicalServiceItem item,
    bool nextActive, {
    bool showUndo = true,
  }) async {
    final previous = item;
    _replaceService(item.copyWith(isActive: nextActive));

    try {
      final statusUri =
          Uri.parse('${ApiConfig.servicesEndpoint}/${item.id}/status');
      final response = await http
          .patch(
            statusUri,
            headers: AuthService.authHeaders(),
            body: jsonEncode({'is_active': nextActive}),
          )
          .timeout(const Duration(seconds: 12));

      if (!mounted) return;

      if (response.statusCode < 200 || response.statusCode >= 300) {
        _replaceService(previous);
        _showMessage(
          _extractApiError(response, 'No se pudo cambiar el estado'),
          isError: true,
        );
        return;
      }

      await _loadServices(showLoading: false);
      if (!mounted) return;

      _showMessage(
        nextActive
            ? '"${item.name}" ahora está Activo para reservas.'
            : '"${item.name}" marcado como Inactivo (se conserva el historial previo).',
        duration: const Duration(seconds: 4),
        action: showUndo
            ? SnackBarAction(
                label: 'Deshacer',
                textColor: const Color(0xFF99F6E4),
                onPressed: () {
                  _snackTimer?.cancel();
                  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
                  _setServiceActive(
                    previous.copyWith(isActive: nextActive),
                    !nextActive,
                    showUndo: false,
                  );
                },
              )
            : null,
      );
    } catch (_) {
      if (!mounted) return;
      _replaceService(previous);
      _showMessage(
        'Error de conexión al actualizar el estado del servicio.',
        isError: true,
      );
    }
  }

  void _toggleServiceStatus(MedicalServiceItem item, bool nextActive) {
    _setServiceActive(item, nextActive);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isCompact = width < 600;
        final isWide = width >= _kWideBreakpoint;
        final outerPadding = isCompact ? 14.0 : (width < 900 ? 20.0 : 26.0);
        final sectionGap = isCompact ? 14.0 : (width < 900 ? 16.0 : 18.0);
        final cardPadding = isCompact ? 16.0 : (width < 900 ? 20.0 : 22.0);
        final titleFontSize = isCompact ? 18.0 : (width < 900 ? 20.0 : 22.0);
        final bodyFontSize = isCompact ? 12.5 : (width < 900 ? 13.0 : 13.5);

        final rows = _filteredServices;
        final showCount =
            _loadStatus == ServiceLoadStatus.ready && _services.isNotEmpty;

        return ColoredBox(
          color: _canvasTint,
          child: Align(
            alignment: Alignment.topLeft,
            child: SingleChildScrollView(
              padding: EdgeInsets.all(outerPadding),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(
                    isCompact: isCompact,
                    cardPadding: cardPadding,
                    titleFontSize: titleFontSize,
                    bodyFontSize: bodyFontSize,
                  ),
                  SizedBox(height: sectionGap),
                  // FilledButton(
                  //   onPressed: () {
                  //     ScaffoldMessenger.of(context).showSnackBar(
                  //       const SnackBar(content: Text('Botón de prueba pulsado')),
                  //     );
                  //   },
                  //   child: const Text('Prueba'),
                  // ),
                  _buildToolbar(isWide: isWide, isCompact: isCompact),
                  const SizedBox(height: 12),
                  if (showCount)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8, left: 2),
                      child: Text(
                        '${rows.length} de ${_services.length} '
                        '${_services.length == 1 ? 'servicio' : 'servicios'}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _tealVibrant,
                        ),
                      ),
                    ),
                  _buildContent(
                    rows: rows,
                    isWide: isWide,
                    availableWidth: width - outerPadding * 2,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader({
    required bool isCompact,
    required double cardPadding,
    required double titleFontSize,
    required double bodyFontSize,
  }) {
    final ctaButton = ServiceBounceButton(
      onTap: () => _openServiceForm(),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 14 : 18,
          vertical: isCompact ? 12 : 14,
        ),
        decoration: BoxDecoration(
          color: _tealBright,
          borderRadius: BorderRadius.circular(11),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: isCompact ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.add_rounded,
              size: 19,
              color: AppColors.navyPrimary,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Agregar Nuevo Servicio',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: isCompact ? 13 : 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navyPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );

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
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Catálogo Médico · Especialidades y Requisitos',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: Color(0xFF99F6E4),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Gestión de Servicios y Especialidades Médicas',
                  style: TextStyle(
                    fontSize: titleFontSize,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Crea, edita o cambia el estado de especialidades sin afectar fichas históricas.',
                  style: TextStyle(
                    fontSize: bodyFontSize,
                    color: const Color(0xFFE2E8F0),
                  ),
                ),
              ],
            ),
          ),
          ctaButton,
        ],
      ),
    );
  }

  Widget _buildToolbar({
    required bool isWide,
    required bool isCompact,
  }) {
    final search = TextField(
      controller: _searchCtrl,
      onChanged: (v) => setState(() => _searchQuery = v),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Buscar por especialidad, descripción o requisito...',
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: _tealVibrant,
          size: 20,
        ),
        suffixIcon: _searchQuery.isEmpty
            ? null
            : IconButton(
                tooltip: 'Limpiar búsqueda',
                icon: const Icon(Icons.close_rounded, size: 18),
                color: AppColors.slateText,
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() => _searchQuery = '');
                },
              ),
        filled: true,
        fillColor: AppColors.surfaceWhite,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border:
            serviceFieldOutline(AppColors.navyPrimary.withValues(alpha: 0.14)),
        enabledBorder:
            serviceFieldOutline(AppColors.navyPrimary.withValues(alpha: 0.14)),
        focusedBorder: serviceFieldOutline(_tealBright, width: 1.7),
      ),
    );

    final filterPills = Wrap(
      spacing: 7,
      runSpacing: 7,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final f in ServiceStatusFilter.values)
          ServiceFilterPill(
            label: f.label,
            selected: _statusFilter == f,
            onTap: () => setState(() => _statusFilter = f),
          ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 12 : 14,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: _cardTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _tealVibrant.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navyPrimary.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: isWide
          ? Row(
              children: [
                Expanded(child: search),
                const SizedBox(width: 14),
                filterPills,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                search,
                const SizedBox(height: 12),
                filterPills,
              ],
            ),
    );
  }

  Widget _buildContent({
    required List<MedicalServiceItem> rows,
    required bool isWide,
    required double availableWidth,
  }) {
    switch (_loadStatus) {
      case ServiceLoadStatus.loading:
        return const ServiceSurface(
          padding: EdgeInsets.all(40),
          child: Center(
            child: CircularProgressIndicator(color: _tealVibrant),
          ),
        );

      case ServiceLoadStatus.error:
        return ServiceSurface(
          child: ServiceStateMessage(
            icon: Icons.cloud_off_rounded,
            title: 'No pudimos cargar los servicios',
            message: 'Revisa tu conexión e inténtalo de nuevo.',
            actionLabel: 'Reintentar',
            onAction: _loadServices,
          ),
        );

      case ServiceLoadStatus.ready:
        if (_services.isEmpty) {
          return ServiceSurface(
            child: ServiceStateMessage(
              icon: Icons.medical_services_outlined,
              title: 'Aún no hay servicios',
              message:
                  'Agrega la primera especialidad para empezar a recibir reservas.',
              actionLabel: 'Agregar servicio',
              onAction: () => _openServiceForm(),
            ),
          );
        }

        if (rows.isEmpty) {
          return ServiceSurface(
            child: ServiceStateMessage(
              icon: Icons.search_off_rounded,
              title: 'Sin resultados',
              message: 'Ningún servicio coincide con tu búsqueda o filtro.',
              actionLabel: _hasActiveFilters ? 'Limpiar filtros' : null,
              onAction: _hasActiveFilters ? _clearFilters : null,
            ),
          );
        }

        return isWide
            ? _buildTable(rows: rows, availableWidth: availableWidth)
            : _buildCards(rows: rows);
    }
  }

  Widget _buildTable({
    required List<MedicalServiceItem> rows,
    required double availableWidth,
  }) {
    final minTableWidth = availableWidth.clamp(720.0, double.infinity);

    return ServiceSurface(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: minTableWidth),
          child: IntrinsicWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ServiceTableHeader(),
                const Divider(height: 1, color: AppColors.borderSubtle),
                for (int i = 0; i < rows.length; i++) ...[
                  ServiceTableRow(
                    key: ValueKey(rows[i].id),
                    item: rows[i],
                    onEdit: () => _openServiceForm(existing: rows[i]),
                    onToggle: (v) => _toggleServiceStatus(rows[i], v),
                  ),
                  if (i < rows.length - 1)
                    const Divider(height: 1, color: AppColors.borderSubtle),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCards({required List<MedicalServiceItem> rows}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < rows.length; i++) ...[
          ServiceMobileCard(
            key: ValueKey(rows[i].id),
            item: rows[i],
            onEdit: () => _openServiceForm(existing: rows[i]),
            onToggle: (v) => _toggleServiceStatus(rows[i], v),
          ),
          if (i < rows.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }
}
