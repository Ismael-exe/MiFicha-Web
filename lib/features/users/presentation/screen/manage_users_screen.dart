import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../../core/api_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../services/auth_service.dart';
import '../widgets/staff_user_form_dialog.dart';
import '../widgets/staff_user_models.dart';

class ManageUsersScreen extends StatefulWidget {
  const ManageUsersScreen({super.key});

  @override
  State<ManageUsersScreen> createState() => _ManageUsersScreenState();
}

class _ManageUsersScreenState extends State<ManageUsersScreen> {
  static const Color _canvasTint = Color(0xFFEAF2F5);
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _tealBright = Color(0xFF14B8A6);
  static const Color _indigoAccent = Color(0xFF1D4ED8);
  static const Color _amberAccent = Color(0xFFD97706);

  static String get _adminUsersEndpoint => '${ApiConfig.baseUrl}/admin/users';

  final TextEditingController _searchCtrl = TextEditingController();
  final List<StaffSpecialtyOption> _specialties = [];
  final List<StaffUserItem> _users = [];

  String _searchQuery = '';
  String _roleFilter = 'Todos';
  bool _isLoading = true;
  bool _hasLoadError = false;
  bool _isSubmitting = false;
  Timer? _snackTimer;

  @override
  void initState() {
    super.initState();
    _loadData();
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

  Future<List<StaffSpecialtyOption>> _fetchSpecialties() async {
    final uri = Uri.parse(ApiConfig.servicesEndpoint).replace(
      queryParameters: const {'active_only': 'true'},
    );
    final response = await http
        .get(uri, headers: AuthService.authHeaders())
        .timeout(const Duration(seconds: 12));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Error ${response.statusCode} al cargar especialidades');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! List) return [];

    return decoded
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => StaffSpecialtyOption(
            id: (item['id'] ?? '').toString(),
            name: (item['nombre'] ?? item['name'] ?? '').toString(),
          ),
        )
        .where((s) => s.id.isNotEmpty && s.name.isNotEmpty)
        .toList();
  }

  Future<List<StaffUserItem>> _fetchStaffUsers({
    Map<String, String> specialtyNamesById = const {},
  }) async {
    final response = await http
        .get(
          Uri.parse(_adminUsersEndpoint),
          headers: AuthService.authHeaders(),
        )
        .timeout(const Duration(seconds: 12));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Error ${response.statusCode} al cargar usuarios');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    final List<dynamic> rawList;
    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map<String, dynamic> && decoded['items'] is List) {
      rawList = decoded['items'] as List<dynamic>;
    } else {
      throw const FormatException('Formato inesperado de usuarios');
    }

    return rawList
        .whereType<Map<String, dynamic>>()
        .map(
          (json) => StaffUserItem.fromJson(
            json,
            specialtyNamesById: specialtyNamesById,
          ),
        )
        .toList();
  }

  Future<void> _loadData({bool showSpinner = true}) async {
    if (showSpinner) {
      setState(() {
        _isLoading = true;
        _hasLoadError = false;
      });
    }

    try {
      final specs = await _fetchSpecialties();
      final specMap = {for (final s in specs) s.id: s.name};
      final users = await _fetchStaffUsers(specialtyNamesById: specMap);

      if (!mounted) return;
      setState(() {
        _specialties
          ..clear()
          ..addAll(specs);
        _users
          ..clear()
          ..addAll(users);
        _isLoading = false;
        _hasLoadError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasLoadError = true;
      });
    }
  }

  String? _displaySpecialty(StaffUserItem user) {
    if (user.role != StaffRole.doctor) return null;
    if (user.specialtyName != null && user.specialtyName!.isNotEmpty) {
      return user.specialtyName;
    }
    if (user.specialtyId != null) {
      for (final s in _specialties) {
        if (s.id == user.specialtyId) return s.name;
      }
      return user.specialtyId;
    }
    return null;
  }

  List<StaffUserItem> get _filteredUsers {
    final q = _searchQuery.trim().toLowerCase();
    return _users.where((u) {
      final matchesRole = switch (_roleFilter) {
        'Doctores' => u.role == StaffRole.doctor,
        'Admins' => u.role == StaffRole.admin,
        _ => true,
      };
      if (!matchesRole) return false;
      if (q.isEmpty) return true;
      final specText = _displaySpecialty(u)?.toLowerCase() ?? '';
      return u.fullName.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q) ||
          u.consultorio.toLowerCase().contains(q) ||
          specText.contains(q);
    }).toList();
  }

  void _showSnack(String msg, {bool isError = false}) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    _snackTimer?.cancel();
    final duration = Duration(seconds: isError ? 5 : 3);

    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          duration: duration,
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

    _snackTimer = Timer(duration, () {
      if (mounted) ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    });
  }

  Future<void> _openUserForm({StaffUserItem? existing}) async {
    if (_isSubmitting) return;

    if (existing == null && _specialties.isEmpty) {
      try {
        final specs = await _fetchSpecialties();
        if (mounted && specs.isNotEmpty) {
          setState(() {
            _specialties
              ..clear()
              ..addAll(specs);
          });
        }
      } catch (_) {}
    }

    if (!mounted) return;

    final emailsLower = _users
        .where((u) => u.id != existing?.id)
        .map((u) => u.email.toLowerCase())
        .toSet();

    final formResult = await showDialog<StaffUserFormResult>(
      context: context,
      builder: (_) => StaffUserFormDialog(
        existing: existing,
        specialties: _specialties,
        existingEmailsLower: emailsLower,
      ),
    );

    if (formResult == null || !mounted) return;

    final isDoctor = formResult.role == StaffRole.doctor;
    final roleApiValue = isDoctor ? 'doctor' : 'admin';

    setState(() => _isSubmitting = true);
    try {
      if (existing == null) {
        final response = await http
            .post(
              Uri.parse(_adminUsersEndpoint),
              headers: AuthService.authHeaders(),
              body: jsonEncode({
                'full_name': formResult.fullName,
                'email': formResult.email,
                'role': roleApiValue,
                'especialidad_id': isDoctor ? formResult.specialtyId : null,
                'consultorio': formResult.consultorio,
              }),
            )
            .timeout(const Duration(seconds: 15));

        if (!mounted) return;

        if (response.statusCode < 200 || response.statusCode >= 300) {
          _showSnack(
            _extractApiError(response, 'No se pudo registrar el usuario'),
            isError: true,
          );
          return;
        }

        String? emailStatus;
        if (response.body.isNotEmpty) {
          try {
            final decoded = jsonDecode(utf8.decode(response.bodyBytes));
            if (decoded is Map<String, dynamic>) {
              emailStatus = decoded['email_status']?.toString();
            }
          } catch (_) {}
        }

        await _loadData(showSpinner: false);
        if (!mounted) return;

        final statusSuffix = (emailStatus != null && emailStatus.isNotEmpty)
            ? ' (correo: $emailStatus)'
            : '';
        _showSnack('Cuenta creada para ${formResult.fullName}$statusSuffix.');
      } else {
        final selectedSpecName = isDoctor
            ? _specialties
                .where((s) => s.id == formResult.specialtyId)
                .map((s) => s.name)
                .firstOrNull
            : null;
        setState(() {
          final idx = _users.indexWhere((u) => u.id == existing.id);
          if (idx != -1) {
            _users[idx] = existing.copyWith(
              fullName: formResult.fullName,
              email: formResult.email,
              role: formResult.role,
              specialtyId: isDoctor ? formResult.specialtyId : null,
              specialtyName: selectedSpecName,
              clearSpecialty: !isDoctor,
              consultorio: formResult.consultorio,
            );
          }
        });
        _showSnack('Cuenta de ${formResult.fullName} actualizada.');
      }
    } catch (_) {
      if (!mounted) return;
      _showSnack(
        'Error de conexión con el servidor al guardar la cuenta.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _resendCredentialsEmail(StaffUserItem user) async {
    if (_isSubmitting || user.id.isEmpty) return;

    setState(() => _isSubmitting = true);
    try {
      final uri = Uri.parse('$_adminUsersEndpoint/${user.id}/resend-email');
      final response = await http
          .post(uri, headers: AuthService.authHeaders())
          .timeout(const Duration(seconds: 15));

      if (!mounted) return;

      if (response.statusCode < 200 || response.statusCode >= 300) {
        _showSnack(
          _extractApiError(response, 'No se pudo reenviar el correo'),
          isError: true,
        );
        return;
      }

      String message = 'Correo con credenciales reenviado a ${user.email}.';
      String? emailStatus;

      if (response.body.isNotEmpty) {
        try {
          final decoded = jsonDecode(utf8.decode(response.bodyBytes));
          if (decoded is Map<String, dynamic>) {
            final apiMsg = decoded['message']?.toString();
            if (apiMsg != null && apiMsg.isNotEmpty) {
              message = apiMsg;
            }
            emailStatus = decoded['email_status']?.toString();
          }
        } catch (_) {}
      }

      final suffix = (emailStatus != null && emailStatus.isNotEmpty)
          ? ' (estado: $emailStatus)'
          : '';
      _showSnack('$message$suffix');
    } catch (_) {
      if (!mounted) return;
      _showSnack(
        'Error de conexión al reenviar el correo de credenciales.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _toggleUserActive(StaffUserItem user, bool active) async {
    final previous = user;
    setState(() {
      final idx = _users.indexWhere((u) => u.id == user.id);
      if (idx != -1) {
        _users[idx] = user.copyWith(isActive: active);
      }
    });

    try {
      final uri = Uri.parse('$_adminUsersEndpoint/${user.id}/status');
      final response = await http
          .patch(
            uri,
            headers: AuthService.authHeaders(),
            body: jsonEncode({'is_active': active}),
          )
          .timeout(const Duration(seconds: 12));

      if (!mounted) return;

      if (response.statusCode < 200 || response.statusCode >= 300) {
        setState(() {
          final idx = _users.indexWhere((u) => u.id == previous.id);
          if (idx != -1) _users[idx] = previous;
        });
        _showSnack(
          _extractApiError(response, 'No se pudo cambiar el estado'),
          isError: true,
        );
        return;
      }

      await _loadData(showSpinner: false);
      if (!mounted) return;
      _showSnack(
        active
            ? 'Cuenta de ${user.fullName} activada.'
            : 'Cuenta de ${user.fullName} desactivada.',
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        final idx = _users.indexWhere((u) => u.id == previous.id);
        if (idx != -1) _users[idx] = previous;
      });
      _showSnack(
        'Error de conexión al actualizar el estado de la cuenta.',
        isError: true,
      );
    }
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    return '$d/$m/$y';
  }

  Widget _buildHeaderBanner({
    required bool isCompact,
    required double cardPadding,
    required double titleFontSize,
    required double bodyFontSize,
  }) {
    final ctaButton = StaffBounceButton(
      onTap: () => _openUserForm(),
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
              Icons.person_add_alt_1_rounded,
              size: 19,
              color: AppColors.navyPrimary,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Registrar Nuevo Usuario',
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
                  'Administración · Personal Médico y Staff',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: Color(0xFF99F6E4),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Gestión de Cuentas de Usuarios',
                  style: TextStyle(
                    fontSize: titleFontSize,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Crea, edita o desactiva cuentas para doctores y administradores del hospital.',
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

  Widget _buildFilterToolbar({
    required bool isWide,
    required bool isCompact,
  }) {
    final searchField = TextField(
      controller: _searchCtrl,
      onChanged: (v) => setState(() => _searchQuery = v),
      decoration: InputDecoration(
        hintText: 'Buscar por nombre, correo, consultorio o especialidad...',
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
        border: staffInputOutline(AppColors.navyPrimary.withValues(alpha: 0.14)),
        enabledBorder:
            staffInputOutline(AppColors.navyPrimary.withValues(alpha: 0.14)),
        focusedBorder: staffInputOutline(_tealBright, width: 1.7),
      ),
    );

    const roles = ['Todos', 'Doctores', 'Admins'];
    final filterPills = Wrap(
      spacing: 7,
      runSpacing: 7,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final role in roles)
          StaffFilterPill(
            label: role,
            selected: _roleFilter == role,
            onTap: () => setState(() => _roleFilter = role),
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
                Expanded(child: searchField),
                const SizedBox(width: 14),
                filterPills,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                searchField,
                const SizedBox(height: 12),
                filterPills,
              ],
            ),
    );
  }

  Widget _buildUserActions(StaffUserItem user) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Tooltip(
          message: 'Reenviar credenciales por correo',
          child: StaffBounceButton(
            onTap: _isSubmitting ? null : () => _resendCredentialsEmail(user),
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: _tealVibrant.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.mark_email_unread_outlined,
                size: 18,
                color: _tealVibrant,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        StaffBounceButton(
          onTap: () => _openUserForm(existing: user),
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
        const SizedBox(width: 8),
        Switch(
          value: user.isActive,
          activeThumbColor: Colors.white,
          activeTrackColor: _tealVibrant,
          onChanged: (val) => _toggleUserActive(user, val),
        ),
      ],
    );
  }

  Widget _buildUserMobileCard(StaffUserItem user) {
    final isDoctor = user.role == StaffRole.doctor;
    final roleColor = isDoctor ? _tealVibrant : _indigoAccent;
    final specialtyLabel = _displaySpecialty(user);

    return Container(
      width: double.infinity,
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
                  color: user.isActive ? _tealBright : _amberAccent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  user.fullName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navyPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: roleColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isDoctor ? 'Doctor' : 'Administrador',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: roleColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            user.email,
            style: const TextStyle(fontSize: 13, color: AppColors.slateText),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (specialtyLabel != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _indigoAccent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    specialtyLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _indigoAccent,
                    ),
                  ),
                ),
              Text(
                'Consultorio: ${user.consultorio}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navyPrimary,
                ),
              ),
              Text(
                'Alta: ${_formatDate(user.createdAt)}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.slateText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                user.isActive ? 'Activa' : 'Inactiva',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: user.isActive ? _tealVibrant : _amberAccent,
                ),
              ),
              _buildUserActions(user),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUsersTable(List<StaffUserItem> rows, double availableWidth) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: availableWidth.clamp(760.0, double.infinity),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _tealVibrant.withValues(alpha: 0.16)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: DataTable(
              columnSpacing: 24,
              horizontalMargin: 18,
              headingRowHeight: 48,
              dataRowMinHeight: 54,
              dataRowMaxHeight: 62,
              dividerThickness: 0.8,
              headingRowColor: WidgetStateProperty.all(
                _tealVibrant.withValues(alpha: 0.09),
              ),
              headingTextStyle: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
                letterSpacing: 0.2,
                color: AppColors.navyPrimary,
              ),
              dataRowColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.hovered)
                    ? _tealBright.withValues(alpha: 0.08)
                    : AppColors.surfaceWhite.withValues(alpha: 0.85),
              ),
              columns: const [
                DataColumn(label: Text('Nombre completo')),
                DataColumn(label: Text('Correo')),
                DataColumn(label: Text('Rol')),
                DataColumn(label: Text('Especialidad')),
                DataColumn(label: Text('Consultorio')),
                DataColumn(label: Text('Alta')),
                DataColumn(label: Text('Estado')),
                DataColumn(label: Text('Acciones')),
              ],
              rows: rows.map((user) {
                final isDoctor = user.role == StaffRole.doctor;
                final roleBadgeColor = isDoctor ? _tealVibrant : _indigoAccent;
                final specialtyLabel = _displaySpecialty(user) ?? '—';

                return DataRow(
                  cells: [
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: user.isActive ? _tealBright : _amberAccent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            user.fullName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.navyPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    DataCell(Text(user.email)),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: roleBadgeColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          isDoctor ? 'Doctor' : 'Administrador',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: roleBadgeColor,
                          ),
                        ),
                      ),
                    ),
                    DataCell(Text(specialtyLabel)),
                    DataCell(Text(user.consultorio)),
                    DataCell(Text(_formatDate(user.createdAt))),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: user.isActive
                              ? _tealVibrant.withValues(alpha: 0.14)
                              : _amberAccent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          user.isActive ? 'Activa' : 'Inactiva',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: user.isActive ? _tealVibrant : _amberAccent,
                          ),
                        ),
                      ),
                    ),
                    DataCell(_buildUserActions(user)),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = _filteredUsers;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isCompact = width < 600;
        final isWide = width >= 900;
        final useCards = width < 760;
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
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeaderBanner(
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
                  _buildFilterToolbar(isWide: isWide, isCompact: isCompact),
                  SizedBox(height: sectionGap),
                  Container(
                    width: double.infinity,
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
                    child: _isLoading
                        ? const Padding(
                            padding: EdgeInsets.all(40),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: _tealVibrant,
                              ),
                            ),
                          )
                        : _hasLoadError
                            ? Padding(
                                padding: const EdgeInsets.all(28),
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.cloud_off_rounded,
                                        size: 38,
                                        color: _tealVibrant,
                                      ),
                                      const SizedBox(height: 10),
                                      const Text(
                                        'No pudimos cargar el personal.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.navyPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      OutlinedButton(
                                        onPressed: () => _loadData(),
                                        child: const Text('Reintentar'),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : rows.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.all(28),
                                    child: Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.people_outline_rounded,
                                            size: 38,
                                            color: _tealVibrant
                                                .withValues(alpha: 0.75),
                                          ),
                                          const SizedBox(height: 10),
                                          const Text(
                                            'No se encontraron cuentas con ese criterio.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.slateText,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : useCards
                                    ? Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            for (int i = 0;
                                                i < rows.length;
                                                i++) ...[
                                              _buildUserMobileCard(rows[i]),
                                              if (i < rows.length - 1)
                                                const SizedBox(height: 10),
                                            ],
                                          ],
                                        ),
                                      )
                                    : _buildUsersTable(
                                        rows,
                                        width - outerPadding * 2,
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
