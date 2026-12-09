import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

enum StaffRole { admin, doctor }

class StaffUserItem {
  final String id;
  final String fullName;
  final String email;
  final StaffRole role;
  final String? specialty;
  final bool isActive;
  final DateTime createdAt;

  const StaffUserItem({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.specialty,
    required this.isActive,
    required this.createdAt,
  });

  StaffUserItem copyWith({
    String? id,
    String? fullName,
    String? email,
    StaffRole? role,
    String? specialty,
    bool clearSpecialty = false,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return StaffUserItem(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      role: role ?? this.role,
      specialty: clearSpecialty ? null : (specialty ?? this.specialty),
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class ManageUsersScreen extends StatefulWidget {
  const ManageUsersScreen({super.key});

  @override
  State<ManageUsersScreen> createState() => _ManageUsersScreenState();
}

class _ManageUsersScreenState extends State<ManageUsersScreen> {
  // Paleta viva y con contraste sobre AppColors (misma de DoctorAgendaScreen)
  static const Color _canvasTint = Color(0xFFEAF2F5);
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _tealBright = Color(0xFF14B8A6);
  static const Color _indigoAccent = Color(0xFF1D4ED8);
  static const Color _amberAccent = Color(0xFFD97706);

  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _roleFilter = 'Todos'; // 'Todos', 'Doctores', 'Admins'

  // TODO [BACKEND]: Obtener especialidades activas desde GET /api/v1/services?active=true
  static const List<String> _availableSpecialties = [
    'Pediatría',
    'Odontología',
    'Medicina General',
    'Cardiología',
  ];

  // TODO [BACKEND]: Cargar cuentas de usuarios desde GET /api/v1/users/staff
  final List<StaffUserItem> _users = [
    StaffUserItem(
      id: 'usr-1',
      fullName: 'Dra. Valeria Morales',
      email: 'v.morales@mificha.bo',
      role: StaffRole.doctor,
      specialty: 'Pediatría',
      isActive: true,
      createdAt: DateTime(2026, 10, 12),
    ),
    StaffUserItem(
      id: 'usr-2',
      fullName: 'Dr. Andrés Céspedes',
      email: 'a.cespedes@mificha.bo',
      role: StaffRole.doctor,
      specialty: 'Odontología',
      isActive: true,
      createdAt: DateTime(2026, 10, 18),
    ),
    StaffUserItem(
      id: 'usr-3',
      fullName: 'Carlos Mendoza',
      email: 'admin@mificha.bo',
      role: StaffRole.admin,
      isActive: true,
      createdAt: DateTime(2026, 9, 1),
    ),
    StaffUserItem(
      id: 'usr-4',
      fullName: 'Dr. Luis Torrico',
      email: 'l.torrico@mificha.bo',
      role: StaffRole.doctor,
      specialty: 'Medicina General',
      isActive: false,
      createdAt: DateTime(2026, 11, 5),
    ),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<StaffUserItem> get _filteredUsers {
    return _users.where((u) {
      final matchesRole = switch (_roleFilter) {
        'Doctores' => u.role == StaffRole.doctor,
        'Admins' => u.role == StaffRole.admin,
        _ => true,
      };
      if (!matchesRole) return false;

      final q = _searchQuery.trim().toLowerCase();
      if (q.isEmpty) return true;
      return u.fullName.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q) ||
          (u.specialty?.toLowerCase().contains(q) ?? false);
    }).toList();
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

  OutlineInputBorder _outline(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  Future<void> _openUserForm({StaffUserItem? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.fullName ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    StaffRole selectedRole = existing?.role ?? StaffRole.doctor;
    String? selectedSpecialty =
        existing?.specialty ?? _availableSpecialties.first;
    final formKey = GlobalKey<FormState>();
    final isCompact = MediaQuery.sizeOf(context).width < 600;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final isDoctor = selectedRole == StaffRole.doctor;

            return AlertDialog(
              backgroundColor: _cardTint,
              insetPadding: EdgeInsets.symmetric(
                horizontal: isCompact ? 16 : 28,
                vertical: 24,
              ),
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
                      Icons.person_add_alt_1_rounded,
                      color: _tealVibrant,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      existing == null
                          ? 'Registrar Nuevo Usuario'
                          : 'Editar Cuenta de Usuario',
                      style: TextStyle(
                        fontSize: isCompact ? 16 : 18,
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
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextFormField(
                          controller: nameCtrl,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: AppColors.surfaceWhite,
                            labelText: 'Nombre completo',
                            hintText: 'Ej. Dra. Marcela Flores',
                            border: _outline(
                              AppColors.navyPrimary.withValues(alpha: 0.14),
                            ),
                            enabledBorder: _outline(
                              AppColors.navyPrimary.withValues(alpha: 0.14),
                            ),
                            focusedBorder: _outline(_tealBright, width: 1.7),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Ingresa el nombre completo'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: AppColors.surfaceWhite,
                            labelText: 'Correo electrónico',
                            hintText: 'usuario@mificha.bo',
                            border: _outline(
                              AppColors.navyPrimary.withValues(alpha: 0.14),
                            ),
                            enabledBorder: _outline(
                              AppColors.navyPrimary.withValues(alpha: 0.14),
                            ),
                            focusedBorder: _outline(_tealBright, width: 1.7),
                          ),
                          validator: (v) {
                            final val = v?.trim() ?? '';
                            if (val.isEmpty || !val.contains('@')) {
                              return 'Ingresa un correo electrónico válido';
                            }
                            final duplicated = _users.any(
                              (u) =>
                                  u.id != existing?.id &&
                                  u.email.toLowerCase() == val.toLowerCase(),
                            );
                            if (duplicated) {
                              return 'Ese correo ya está registrado';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<StaffRole>(
                          initialValue: selectedRole,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: AppColors.surfaceWhite,
                            labelText: 'Rol',
                            border: _outline(
                              AppColors.navyPrimary.withValues(alpha: 0.14),
                            ),
                            enabledBorder: _outline(
                              AppColors.navyPrimary.withValues(alpha: 0.14),
                            ),
                            focusedBorder: _outline(_tealBright, width: 1.7),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: StaffRole.doctor,
                              child: Text('Doctor'),
                            ),
                            DropdownMenuItem(
                              value: StaffRole.admin,
                              child: Text('Administrador'),
                            ),
                          ],
                          onChanged: (val) {
                            if (val == null) return;
                            setDialogState(() {
                              selectedRole = val;
                              if (selectedRole == StaffRole.doctor &&
                                  selectedSpecialty == null) {
                                selectedSpecialty =
                                    _availableSpecialties.first;
                              }
                            });
                          },
                        ),
                        if (isDoctor) ...[
                          const SizedBox(height: 14),
                          DropdownButtonFormField<String>(
                            initialValue: selectedSpecialty,
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: AppColors.surfaceWhite,
                              labelText: 'Especialidad asignada',
                              border: _outline(
                                AppColors.navyPrimary.withValues(alpha: 0.14),
                              ),
                              enabledBorder: _outline(
                                AppColors.navyPrimary.withValues(alpha: 0.14),
                              ),
                              focusedBorder: _outline(_tealBright, width: 1.7),
                            ),
                            items: _availableSpecialties
                                .map(
                                  (sp) => DropdownMenuItem(
                                    value: sp,
                                    child: Text(sp),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              setDialogState(() => selectedSpecialty = val);
                            },
                            validator: (v) =>
                                isDoctor && (v == null || v.isEmpty)
                                    ? 'Selecciona una especialidad para el doctor'
                                    : null,
                          ),
                        ],
                        if (existing == null) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceWhite,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _tealVibrant.withValues(alpha: 0.22),
                              ),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.mark_email_read_outlined,
                                  size: 18,
                                  color: _tealVibrant,
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Se generará una contraseña temporal cifrada y se enviará al correo indicado.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.slateText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text(
                    'Cancelar',
                    style: TextStyle(
                      color: AppColors.slateText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _AnimatedBounceButton(
                  onTap: () {
                    if (!formKey.currentState!.validate()) return;
                    Navigator.pop(dialogContext, true);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [_tealVibrant, _tealBright],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      existing == null ? 'Crear Cuenta' : 'Guardar',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed != true) return;

    final fullName = nameCtrl.text.trim();
    final email = emailCtrl.text.trim();
    final isDoctor = selectedRole == StaffRole.doctor;

    setState(() {
      if (existing == null) {
        // TODO [BACKEND]: POST /api/v1/users/staff
        _users.insert(
          0,
          StaffUserItem(
            id: 'usr-${DateTime.now().millisecondsSinceEpoch}',
            fullName: fullName,
            email: email,
            role: selectedRole,
            specialty: isDoctor ? selectedSpecialty : null,
            isActive: true,
            createdAt: DateTime.now(),
          ),
        );
      } else {
        // TODO [BACKEND]: PUT /api/v1/users/staff/${existing.id}
        final idx = _users.indexWhere((u) => u.id == existing.id);
        if (idx != -1) {
          _users[idx] = existing.copyWith(
            fullName: fullName,
            email: email,
            role: selectedRole,
            specialty: isDoctor ? selectedSpecialty : null,
            clearSpecialty: !isDoctor,
          );
        }
      }
    });

    _showSnack(
      existing == null
          ? 'Cuenta creada para $fullName. Credenciales temporales enviadas a $email.'
          : 'Cuenta de $fullName actualizada.',
    );
  }

  void _toggleUserActive(StaffUserItem user, bool active) {
    // TODO [BACKEND]: PATCH /api/v1/users/staff/${user.id}/status
    setState(() {
      final idx = _users.indexWhere((u) => u.id == user.id);
      if (idx != -1) {
        _users[idx] = user.copyWith(isActive: active);
      }
    });

    _showSnack(
      active
          ? 'Cuenta de ${user.fullName} activada.'
          : 'Cuenta de ${user.fullName} desactivada.',
    );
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
    final ctaButton = _AnimatedBounceButton(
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
        hintText: 'Buscar por nombre, correo o especialidad...',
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

    const roles = ['Todos', 'Doctores', 'Admins'];
    final filterPills = Wrap(
      spacing: 7,
      runSpacing: 7,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final role in roles)
          _FilterPillButton(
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

  Widget _buildUserMobileCard(StaffUserItem user) {
    final isDoctor = user.role == StaffRole.doctor;
    final roleColor = isDoctor ? _tealVibrant : _indigoAccent;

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
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.slateText,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (user.specialty != null)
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
                    user.specialty!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _indigoAccent,
                    ),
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
              Row(
                children: [
                  _AnimatedBounceButton(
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
              ),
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
                DataColumn(label: Text('Alta')),
                DataColumn(label: Text('Estado')),
                DataColumn(label: Text('Acciones')),
              ],
              rows: rows.map((user) {
                final isDoctor = user.role == StaffRole.doctor;
                final roleBadgeColor = isDoctor ? _tealVibrant : _indigoAccent;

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
                    DataCell(Text(user.specialty ?? '—')),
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
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _AnimatedBounceButton(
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
                      ),
                    ),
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
                    child: rows.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(28),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.people_outline_rounded,
                                    size: 38,
                                    color: _tealVibrant.withValues(alpha: 0.75),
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    for (int i = 0; i < rows.length; i++) ...[
                                      _buildUserMobileCard(rows[i]),
                                      if (i < rows.length - 1)
                                        const SizedBox(height: 10),
                                    ],
                                  ],
                                ),
                              )
                            : _buildUsersTable(rows, width - outerPadding * 2),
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