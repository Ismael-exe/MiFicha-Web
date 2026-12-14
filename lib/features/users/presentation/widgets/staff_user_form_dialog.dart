import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import 'staff_user_models.dart';

class StaffUserFormDialog extends StatefulWidget {
  const StaffUserFormDialog({
    super.key,
    required this.specialties,
    required this.existingEmailsLower,
    this.existing,
  });

  final List<StaffSpecialtyOption> specialties;
  final Set<String> existingEmailsLower;
  final StaffUserItem? existing;

  @override
  State<StaffUserFormDialog> createState() => _StaffUserFormDialogState();
}

class _StaffUserFormDialogState extends State<StaffUserFormDialog> {
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _tealBright = Color(0xFF14B8A6);

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _consultorioCtrl;
  late StaffRole _selectedRole;
  String? _selectedSpecialtyId;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.fullName ?? '');
    _emailCtrl = TextEditingController(text: widget.existing?.email ?? '');
    final initialConsultorio = (widget.existing?.consultorio ?? '').trim();
    _consultorioCtrl = TextEditingController(
      text: initialConsultorio.isEmpty ? 'Por definir' : initialConsultorio,
    );
    _selectedRole = widget.existing?.role ?? StaffRole.doctor;
    _selectedSpecialtyId = widget.existing?.specialtyId ??
        (widget.specialties.isNotEmpty ? widget.specialties.first.id : null);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _consultorioCtrl.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String label, {String? hint}) {
    return InputDecoration(
      filled: true,
      fillColor: AppColors.surfaceWhite,
      labelText: label,
      hintText: hint,
      border: staffInputOutline(AppColors.navyPrimary.withValues(alpha: 0.14)),
      enabledBorder:
          staffInputOutline(AppColors.navyPrimary.withValues(alpha: 0.14)),
      focusedBorder: staffInputOutline(_tealBright, width: 1.7),
    );
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final isDoctor = _selectedRole == StaffRole.doctor;
    final consultorioValue = _consultorioCtrl.text.trim();
    Navigator.of(context).pop<StaffUserFormResult>((
      fullName: _nameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      role: _selectedRole,
      specialtyId: isDoctor ? _selectedSpecialtyId : null,
      consultorio: consultorioValue.isEmpty ? 'Por definir' : consultorioValue,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final isDoctor = _selectedRole == StaffRole.doctor;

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
              _isEditing ? 'Editar Cuenta de Usuario' : 'Registrar Nuevo Usuario',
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
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  decoration: _decoration(
                    'Nombre completo',
                    hint: 'Ej. Dra. Marcela Flores',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Ingresa el nombre completo'
                      : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: _decoration(
                    'Correo electrónico',
                    hint: 'usuario@mificha.bo',
                  ),
                  validator: (v) {
                    final val = v?.trim() ?? '';
                    if (val.isEmpty || !val.contains('@')) {
                      return 'Ingresa un correo electrónico válido';
                    }
                    if (widget.existingEmailsLower.contains(val.toLowerCase())) {
                      return 'Ese correo ya está registrado';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<StaffRole>(
                  initialValue: _selectedRole,
                  decoration: _decoration('Rol'),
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
                    setState(() {
                      _selectedRole = val;
                      if (_selectedRole == StaffRole.doctor &&
                          _selectedSpecialtyId == null &&
                          widget.specialties.isNotEmpty) {
                        _selectedSpecialtyId = widget.specialties.first.id;
                      }
                    });
                  },
                ),
                if (isDoctor) ...[
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedSpecialtyId,
                    decoration: _decoration('Especialidad asignada'),
                    items: widget.specialties
                        .map(
                          (sp) => DropdownMenuItem<String>(
                            value: sp.id,
                            child: Text(sp.name),
                          ),
                        )
                        .toList(),
                    onChanged: (val) =>
                        setState(() => _selectedSpecialtyId = val),
                    validator: (v) {
                      if (!isDoctor) return null;
                      if (widget.specialties.isEmpty) {
                        return 'No hay especialidades activas disponibles';
                      }
                      if (v == null || v.isEmpty) {
                        return 'Selecciona una especialidad para el doctor';
                      }
                      return null;
                    },
                  ),
                ],
                const SizedBox(height: 14),
                TextFormField(
                  controller: _consultorioCtrl,
                  decoration: _decoration(
                    'Consultorio',
                    hint: 'Por definir',
                  ),
                ),
                if (!_isEditing) ...[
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
                            'Se creará la cuenta y se enviarán las credenciales al correo indicado.',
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
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Cancelar',
            style: TextStyle(
              color: AppColors.slateText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        StaffBounceButton(
          onTap: _submit,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [_tealVibrant, _tealBright]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _isEditing ? 'Guardar' : 'Crear Cuenta',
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