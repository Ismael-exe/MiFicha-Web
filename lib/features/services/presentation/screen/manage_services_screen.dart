import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// Ajusta estas rutas relativas si tu api_config.dart está en otra subcarpeta de core:
import '../../../../core/api_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../services/auth_service.dart';

// ---------------------------------------------------------------------------
// Modelo
// ---------------------------------------------------------------------------

class MedicalServiceItem {
  final String id;
  final String name;
  final String description;
  final String requirements;
  final bool isActive;

  const MedicalServiceItem({
    required this.id,
    required this.name,
    required this.description,
    required this.requirements,
    required this.isActive,
  });

  factory MedicalServiceItem.fromJson(Map<String, dynamic> json) {
    return MedicalServiceItem(
      id: (json['id'] ?? '').toString(),
      name: (json['nombre'] ?? json['name'] ?? '').toString(),
      description:
          (json['descripcion'] ?? json['description'] ?? '').toString(),
      requirements:
          (json['requisitos'] ?? json['requirements'] ?? '').toString(),
      isActive: json['is_active'] == true,
    );
  }

  MedicalServiceItem copyWith({
    String? id,
    String? name,
    String? description,
    String? requirements,
    bool? isActive,
  }) {
    return MedicalServiceItem(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      requirements: requirements ?? this.requirements,
      isActive: isActive ?? this.isActive,
    );
  }
}

/// Datos que devuelve el formulario (sin id ni estado: eso lo decide la pantalla).
typedef _ServiceDraft = ({
  String name,
  String description,
  String requirements,
});

// ---------------------------------------------------------------------------
// Tipos internos de la pantalla
// ---------------------------------------------------------------------------

enum _StatusFilter {
  all('Todos'),
  active('Activos'),
  inactive('Inactivos');

  const _StatusFilter(this.label);
  final String label;
}

enum _LoadStatus { loading, error, ready }

/// A partir de este ancho se muestra tabla; por debajo, tarjetas.
const double _kWideBreakpoint = 900;

// Anchos fijos de la tabla (el resto del espacio se reparte con flex).
const double _kStatusColWidth = 104;
const double _kActionsColWidth = 132;

// ---------------------------------------------------------------------------
// Pantalla
// ---------------------------------------------------------------------------

class ManageServicesScreen extends StatefulWidget {
  const ManageServicesScreen({super.key});

  @override
  State<ManageServicesScreen> createState() => _ManageServicesScreenState();
}

class _ManageServicesScreenState extends State<ManageServicesScreen> {
  // Paleta viva y con contraste sobre AppColors (misma de DoctorAgendaScreen)
  static const Color _canvasTint = Color(0xFFEAF2F5);
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _tealBright = Color(0xFF14B8A6);

  final TextEditingController _searchCtrl = TextEditingController();
  final List<MedicalServiceItem> _services = [];

  _LoadStatus _loadStatus = _LoadStatus.loading;
  _StatusFilter _statusFilter = _StatusFilter.all;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadServices();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // ----------------------------- Datos -------------------------------------

  Future<void> _loadServices() async {
    setState(() => _loadStatus = _LoadStatus.loading);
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
        _loadStatus = _LoadStatus.ready;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadStatus = _LoadStatus.error);
    }
  }

  List<MedicalServiceItem> get _filteredServices {
    final q = _searchQuery.trim().toLowerCase();
    return _services.where((item) {
      final matchesStatus = switch (_statusFilter) {
        _StatusFilter.active => item.isActive,
        _StatusFilter.inactive => !item.isActive,
        _StatusFilter.all => true,
      };
      if (!matchesStatus) return false;
      if (q.isEmpty) return true;
      return item.name.toLowerCase().contains(q) ||
          item.description.toLowerCase().contains(q) ||
          item.requirements.toLowerCase().contains(q);
    }).toList(growable: false);
  }

  bool get _hasActiveFilters =>
      _statusFilter != _StatusFilter.all || _searchQuery.trim().isNotEmpty;

  /// Regla E1: no se permiten nombres duplicados (ignorando el registro editado).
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
      _statusFilter = _StatusFilter.all;
    });
  }

  // ----------------------------- Acciones ----------------------------------

  void _showMessage(
    String text, {
    bool isError = false,
    SnackBarAction? action,
  }) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            text,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          backgroundColor: isError ? AppColors.errorRed : _tealVibrant,
          action: action,
        ),
      );
  }

  Future<void> _openServiceForm({MedicalServiceItem? existing}) async {
    final draft = await showDialog<_ServiceDraft>(
      context: context,
      builder: (_) => _ServiceFormDialog(
        existing: existing,
        isDuplicateName: (name) =>
            _isDuplicateName(name, excludeId: existing?.id),
      ),
    );

    if (draft == null || !mounted) return;

    if (existing == null) {
      // TODO [BACKEND]: POST /api/v1/services en PostgreSQL
      setState(() {
        _services.add(
          MedicalServiceItem(
            id: 'srv-${DateTime.now().millisecondsSinceEpoch}',
            name: draft.name,
            description: draft.description,
            requirements: draft.requirements,
            isActive: true,
          ),
        );
      });
    } else {
      // TODO [BACKEND]: PUT /api/v1/services/${existing.id} en PostgreSQL
      _replaceService(
        existing.copyWith(
          name: draft.name,
          description: draft.description,
          requirements: draft.requirements,
        ),
      );
    }

    _showMessage(
      existing == null
          ? 'Servicio "${draft.name}" agregado al catálogo.'
          : 'Servicio "${draft.name}" actualizado.',
    );
  }

  void _toggleServiceStatus(MedicalServiceItem item, bool nextActive) {
    // TODO [BACKEND]: PATCH /api/v1/services/${item.id}/status
    // RN-02: Inactivar el servicio no elimina el historial de fichas pasadas.
    _replaceService(item.copyWith(isActive: nextActive));

    _showMessage(
      nextActive
          ? '"${item.name}" ahora está Activo para reservas.'
          : '"${item.name}" marcado como Inactivo (se conserva el historial previo).',
      action: SnackBarAction(
        label: 'Deshacer',
        textColor: const Color(0xFF99F6E4),
        onPressed: () {
          // TODO [BACKEND]: revertir también en el servidor.
          _replaceService(item);
        },
      ),
    );
  }

  // ----------------------------- UI ----------------------------------------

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
            _loadStatus == _LoadStatus.ready && _services.isNotEmpty;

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
    final ctaButton = _AnimatedBounceButton(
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
        border: _outline(AppColors.navyPrimary.withValues(alpha: 0.14)),
        enabledBorder: _outline(AppColors.navyPrimary.withValues(alpha: 0.14)),
        focusedBorder: _outline(_tealBright, width: 1.7),
      ),
    );

    final filterPills = Wrap(
      spacing: 7,
      runSpacing: 7,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final f in _StatusFilter.values)
          _FilterPillButton(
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
      case _LoadStatus.loading:
        return const _Surface(
          padding: EdgeInsets.all(40),
          child: Center(
            child: CircularProgressIndicator(color: _tealVibrant),
          ),
        );

      case _LoadStatus.error:
        return _Surface(
          child: _StateMessage(
            icon: Icons.cloud_off_rounded,
            title: 'No pudimos cargar los servicios',
            message: 'Revisa tu conexión e inténtalo de nuevo.',
            actionLabel: 'Reintentar',
            onAction: _loadServices,
          ),
        );

      case _LoadStatus.ready:
        if (_services.isEmpty) {
          return _Surface(
            child: _StateMessage(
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
          return _Surface(
            child: _StateMessage(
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

    return _Surface(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: minTableWidth),
          child: IntrinsicWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _TableHeader(),
                const Divider(height: 1, color: AppColors.borderSubtle),
                for (int i = 0; i < rows.length; i++) ...[
                  _ServiceTableRow(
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
          _ServiceCard(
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

OutlineInputBorder _outline(Color color, {double width = 1}) {
  return OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: color, width: width),
  );
}

// ---------------------------------------------------------------------------
// Formulario (diálogo) — es su propio widget para poder liberar controllers
// ---------------------------------------------------------------------------

class _ServiceFormDialog extends StatefulWidget {
  const _ServiceFormDialog({
    required this.isDuplicateName,
    this.existing,
  });

  final MedicalServiceItem? existing;
  final bool Function(String name) isDuplicateName;

  @override
  State<_ServiceFormDialog> createState() => _ServiceFormDialogState();
}

class _ServiceFormDialogState extends State<_ServiceFormDialog> {
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _tealBright = Color(0xFF14B8A6);

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _reqCtrl;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _descCtrl = TextEditingController(text: widget.existing?.description ?? '');
    _reqCtrl = TextEditingController(text: widget.existing?.requirements ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _reqCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop<_ServiceDraft>((
      name: _nameCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      requirements: _reqCtrl.text.trim(),
    ));
  }

  InputDecoration _decoration(String label, String hint) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: AppColors.surfaceWhite,
      border: _outline(AppColors.navyPrimary.withValues(alpha: 0.14)),
      enabledBorder: _outline(AppColors.navyPrimary.withValues(alpha: 0.14)),
      focusedBorder: _outline(_tealBright, width: 1.7),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _cardTint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: _tealBright.withValues(alpha: 0.35)),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _tealVibrant.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.medical_services_rounded,
              color: _tealVibrant,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _isEditing ? 'Editar Servicio' : 'Agregar Nuevo Servicio',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.navyPrimary,
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  autofocus: !_isEditing,
                  maxLength: 60,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: _decoration(
                    'Nombre de la especialidad / servicio',
                    'Ej. Ginecología',
                  ).copyWith(counterText: ''),
                  validator: (v) {
                    final name = v?.trim() ?? '';
                    if (name.isEmpty) return 'Ingresa el nombre del servicio';
                    if (widget.isDuplicateName(name)) {
                      return 'Ya existe un servicio con este nombre. Usa otro nombre.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _descCtrl,
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: _decoration(
                    'Descripción',
                    'Describe brevemente el servicio médico',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Ingresa una descripción'
                      : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _reqCtrl,
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: _decoration(
                    'Requisitos básicos de la consulta',
                    'Ej. Cédula de identidad y orden previa',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Indica los requisitos básicos'
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Cancelar',
            style: TextStyle(
              color: AppColors.slateText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        _AnimatedBounceButton(
          onTap: _submit,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [_tealVibrant, _tealBright]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _isEditing ? 'Actualizar' : 'Guardar',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Componentes de presentación
// ---------------------------------------------------------------------------

class _Surface extends StatelessWidget {
  const _Surface({required this.child, this.padding});

  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _cardTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _tealVibrant.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navyPrimary.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: padding == null ? child : Padding(padding: padding!, child: child),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.isActive});

  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _amberAccent = Color(0xFFD97706);

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final color = isActive ? _tealVibrant : _amberAccent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isActive ? 'Activo' : 'Inactivo',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _ServiceActions extends StatelessWidget {
  const _ServiceActions({
    required this.item,
    required this.onEdit,
    required this.onToggle,
  });

  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _indigoAccent = Color(0xFF1D4ED8);

  final MedicalServiceItem item;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _AnimatedBounceButton(
          onTap: onEdit,
          child: Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: _indigoAccent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.edit_outlined,
              size: 18,
              color: _indigoAccent,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Tooltip(
          message: item.isActive ? 'Desactivar servicio' : 'Activar servicio',
          child: Semantics(
            label: 'Estado de ${item.name}',
            child: Switch(
              value: item.isActive,
              activeThumbColor: Colors.white,
              activeTrackColor: _tealVibrant,
              onChanged: onToggle,
            ),
          ),
        ),
      ],
    );
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader();

  static const Color _tealVibrant = Color(0xFF0F766E);

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.2,
      color: AppColors.navyPrimary,
    );

    return Container(
      color: _tealVibrant.withValues(alpha: 0.09),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
      child: const Row(
        children: [
          SizedBox(width: 180, child: Text('Nombre', style: style)),
          SizedBox(width: 16),
          SizedBox(width: 260, child: Text('Descripción', style: style)),
          SizedBox(width: 16),
          SizedBox(width: 210, child: Text('Requisitos', style: style)),
          SizedBox(width: 16),
          SizedBox(width: _kStatusColWidth, child: Text('Estado', style: style)),
          SizedBox(width: 16),
          SizedBox(
            width: _kActionsColWidth,
            child: Text('Acciones', style: style),
          ),
        ],
      ),
    );
  }
}

class _ServiceTableRow extends StatelessWidget {
  const _ServiceTableRow({
    super.key,
    required this.item,
    required this.onEdit,
    required this.onToggle,
  });

  static const Color _tealBright = Color(0xFF14B8A6);

  final MedicalServiceItem item;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    const bodyStyle = TextStyle(
      fontSize: 13.5,
      color: AppColors.slateText,
      height: 1.35,
    );

    return Container(
      color: AppColors.surfaceWhite.withValues(alpha: 0.75),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 180,
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: item.isActive ? _tealBright : AppColors.slateText,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navyPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: 260,
            child: Tooltip(
              message: item.description,
              child: Text(
                item.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: bodyStyle,
              ),
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: 210,
            child: Tooltip(
              message: item.requirements,
              child: Text(
                item.requirements,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: bodyStyle,
              ),
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: _kStatusColWidth,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _StatusChip(isActive: item.isActive),
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: _kActionsColWidth,
            child: _ServiceActions(
              item: item,
              onEdit: onEdit,
              onToggle: onToggle,
            ),
          ),
        ],
      ),
    );
  }
}

/// Versión móvil / ancho reducido de una fila de la tabla.
class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    super.key,
    required this.item,
    required this.onEdit,
    required this.onToggle,
  });

  static const Color _tealBright = Color(0xFF14B8A6);
  static const Color _indigoAccent = Color(0xFF1D4ED8);

  final MedicalServiceItem item;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    return _Surface(
      padding: const EdgeInsets.all(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.navyPrimary.withValues(alpha: 0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: item.isActive ? _tealBright : AppColors.slateText,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.name,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navyPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _StatusChip(isActive: item.isActive),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              item.description,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.navyPrimary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: _indigoAccent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Requisitos: ${item.requirements}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _indigoAccent,
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: _ServiceActions(
                item: item,
                onEdit: onEdit,
                onToggle: onToggle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Estado vacío / sin resultados / error, con acción opcional.
class _StateMessage extends StatelessWidget {
  const _StateMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  static const Color _tealVibrant = Color(0xFF0F766E);

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 38, color: _tealVibrant.withValues(alpha: 0.75)),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navyPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppColors.slateText,
                  height: 1.4,
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: onAction,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _tealVibrant,
                    side: const BorderSide(color: _tealVibrant),
                  ),
                  child: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterPillButton extends StatefulWidget {
  const _FilterPillButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_FilterPillButton> createState() => _FilterPillButtonState();
}

class _FilterPillButtonState extends State<_FilterPillButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    const activeColor = Color(0xFF0F766E);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: widget.selected
                ? activeColor
                : (_hovered
                    ? activeColor.withValues(alpha: 0.12)
                    : AppColors.surfaceWhite),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: widget.selected
                  ? activeColor
                  : activeColor.withValues(alpha: 0.25),
            ),
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: widget.selected ? Colors.white : AppColors.navyPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedBounceButton extends StatefulWidget {
  const _AnimatedBounceButton({
    required this.onTap,
    required this.child,
  });

  final VoidCallback onTap;
  final Widget child;

  @override
  State<_AnimatedBounceButton> createState() => _AnimatedBounceButtonState();
}

class _AnimatedBounceButtonState extends State<_AnimatedBounceButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scale = _pressed ? 0.96 : (_hovered ? 1.025 : 1.0);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}