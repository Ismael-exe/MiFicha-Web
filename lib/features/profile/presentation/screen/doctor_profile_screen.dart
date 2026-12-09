import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class DoctorProfileScreen extends StatefulWidget {
  final String initialEmail;

  const DoctorProfileScreen({
    super.key,
    required this.initialEmail,
  });

  @override
  State<DoctorProfileScreen> createState() => _DoctorProfileScreenState();
}

class _DoctorProfileScreenState extends State<DoctorProfileScreen> {
  static const Color _canvasTint = Color(0xFFEAF2F5);
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _tealBright = Color(0xFF14B8A6);
  static const Color _indigoAccent = Color(0xFF1D4ED8);

  final _profileFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();

  // TODO [BACKEND]: Cargar datos reales del médico autenticado desde GET /api/v1/auth/me
  late final TextEditingController _fullNameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _ciCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _specialtyCtrl;

  final _currentPasswordCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  bool _isSavingProfile = false;
  bool _isUpdatingPassword = false;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    _fullNameCtrl = TextEditingController(text: 'Dra. Valeria Morales');
    _emailCtrl = TextEditingController(text: widget.initialEmail);
    _ciCtrl = TextEditingController(text: '7845120 SC');
    _phoneCtrl = TextEditingController(text: '+591 70012345');
    _specialtyCtrl = TextEditingController(text: 'Pediatría');
    _fullNameCtrl.addListener(_onHeaderFieldsChanged);
    _emailCtrl.addListener(_onHeaderFieldsChanged);
  }

  void _onHeaderFieldsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _fullNameCtrl.removeListener(_onHeaderFieldsChanged);
    _emailCtrl.removeListener(_onHeaderFieldsChanged);
    _fullNameCtrl.dispose();
    _emailCtrl.dispose();
    _ciCtrl.dispose();
    _phoneCtrl.dispose();
    _specialtyCtrl.dispose();
    _currentPasswordCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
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

  Future<void> _savePersonalData() async {
    if (!_profileFormKey.currentState!.validate()) return;

    setState(() => _isSavingProfile = true);
    try {
      // TODO [BACKEND]: Enviar PUT /api/v1/users/me con nombre, teléfono, CI y correo.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      _showSnack('Datos personales actualizados correctamente.');
    } finally {
      if (mounted) setState(() => _isSavingProfile = false);
    }
  }

  Future<void> _updatePassword() async {
    if (!_passwordFormKey.currentState!.validate()) return;

    setState(() => _isUpdatingPassword = true);
    try {
      // TODO [BACKEND]: Enviar POST /api/v1/auth/change-password con
      // currentPassword y newPassword.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;

      _currentPasswordCtrl.clear();
      _newPasswordCtrl.clear();
      _confirmPasswordCtrl.clear();
      _showSnack('Contraseña actualizada con éxito.');
    } finally {
      if (mounted) setState(() => _isUpdatingPassword = false);
    }
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    bool readOnly = false,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(
        color: AppColors.slateText,
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
      ),
      floatingLabelStyle: TextStyle(
        color: readOnly ? AppColors.slateText : _tealVibrant,
        fontWeight: FontWeight.w700,
      ),
      prefixIcon: Icon(
        icon,
        size: 20,
        color: readOnly ? AppColors.slateText : _tealVibrant,
      ),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: readOnly
          ? AppColors.navyPrimary.withValues(alpha: 0.05)
          : AppColors.surfaceWhite,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide:
            BorderSide(color: AppColors.navyPrimary.withValues(alpha: 0.14)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide:
            BorderSide(color: AppColors.navyPrimary.withValues(alpha: 0.14)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: _tealBright, width: 1.7),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: AppColors.errorRed, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: AppColors.errorRed, width: 1.6),
      ),
    );
  }

  Widget _buildHeaderBanner({
    required bool isCompact,
    required double cardPadding,
    required double titleFontSize,
    required double bodyFontSize,
    required String fullName,
    required String email,
  }) {
    final iconBox = Container(
      width: isCompact ? 40 : 46,
      height: isCompact ? 40 : 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _tealBright.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF99F6E4).withValues(alpha: 0.45),
        ),
      ),
      child: Icon(
        Icons.badge_rounded,
        color: const Color(0xFF99F6E4),
        size: isCompact ? 20 : 24,
      ),
    );

    final textBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'PERFIL MÉDICO · CUENTA Y SEGURIDAD',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
            color: Color(0xFF99F6E4),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          fullName.trim().isEmpty
              ? 'Datos Personales y Contraseña'
              : fullName.trim(),
          style: TextStyle(
            fontSize: titleFontSize,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          email.trim().isEmpty
              ? 'Administra tu información de contacto y actualiza tu contraseña de acceso.'
              : '${email.trim()} · Administra tu información de contacto y seguridad.',
          style: TextStyle(
            fontSize: bodyFontSize,
            color: const Color(0xFFE2E8F0),
          ),
        ),
      ],
    );

    return Container(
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
      child: isCompact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                iconBox,
                const SizedBox(height: 12),
                textBlock,
              ],
            )
          : Row(
              children: [
                iconBox,
                const SizedBox(width: 14),
                Expanded(child: textBlock),
              ],
            ),
    );
  }

  Widget _sectionHeader({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color accentColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: accentColor.withValues(alpha: 0.28)),
          ),
          child: Icon(icon, size: 19, color: accentColor),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navyPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.slateText,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _wrapActionButton({
    required Widget button,
    required bool fullWidth,
  }) {
    if (fullWidth) {
      return SizedBox(width: double.infinity, child: button);
    }
    return Align(alignment: Alignment.centerRight, child: button);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isCompact = width < 600;
    final stackCiPhone = width < 580;
    final stackButtons = width < 420;
    final isWide = width >= 900;
    final outerPadding = isCompact ? 14.0 : (width < 900 ? 20.0 : 26.0);
    final sectionGap = isCompact ? 14.0 : (width < 900 ? 16.0 : 18.0);
    final cardPadding = isCompact ? 16.0 : (width < 900 ? 20.0 : 22.0);
    final titleFontSize = isCompact ? 18.0 : (width < 900 ? 20.0 : 22.0);
    final bodyFontSize = isCompact ? 12.5 : (width < 900 ? 13.0 : 13.5);

    final ciField = TextFormField(
      controller: _ciCtrl,
      decoration: _inputDecoration(
        label: 'Cédula de Identidad',
        icon: Icons.badge_outlined,
      ),
      validator: (v) =>
          (v == null || v.trim().isEmpty) ? 'Requerido' : null,
    );

    final phoneField = TextFormField(
      controller: _phoneCtrl,
      keyboardType: TextInputType.phone,
      decoration: _inputDecoration(
        label: 'Teléfono',
        icon: Icons.phone_outlined,
      ),
      validator: (v) =>
          (v == null || v.trim().isEmpty) ? 'Requerido' : null,
    );

    final savePersonalButton = ElevatedButton.icon(
      onPressed: _isSavingProfile ? null : _savePersonalData,
      icon: const Icon(Icons.save_outlined, size: 18),
      label: Text(
        _isSavingProfile ? 'Guardando...' : 'Guardar datos',
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: _tealVibrant,
        foregroundColor: Colors.white,
        disabledBackgroundColor: _tealVibrant.withValues(alpha: 0.45),
        elevation: 0,
        padding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );

    final personalCard = Container(
      decoration: BoxDecoration(
        color: _cardTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _tealVibrant.withValues(alpha: 0.24)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navyPrimary.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(cardPadding),
        child: Form(
          key: _profileFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sectionHeader(
                icon: Icons.badge_rounded,
                title: 'Datos personales',
                subtitle:
                    'Información principal de identificación y contacto.',
                accentColor: _tealVibrant,
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _fullNameCtrl,
                decoration: _inputDecoration(
                  label: 'Nombre completo',
                  icon: Icons.person_outline_rounded,
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Ingresa tu nombre completo'
                    : null,
              ),
              const SizedBox(height: 14),
              if (stackCiPhone) ...[
                ciField,
                const SizedBox(height: 14),
                phoneField,
              ] else
                Row(
                  children: [
                    Expanded(child: ciField),
                    const SizedBox(width: 12),
                    Expanded(child: phoneField),
                  ],
                ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: _inputDecoration(
                  label: 'Correo electrónico',
                  icon: Icons.mail_outline_rounded,
                ),
                validator: (v) {
                  final val = v?.trim() ?? '';
                  if (val.isEmpty || !val.contains('@')) {
                    return 'Ingresa un correo válido';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _specialtyCtrl,
                readOnly: true,
                decoration: _inputDecoration(
                  label: 'Especialidad asignada',
                  icon: Icons.medical_information_outlined,
                  readOnly: true,
                ),
              ),
              const SizedBox(height: 22),
              _wrapActionButton(
                button: savePersonalButton,
                fullWidth: stackButtons,
              ),
            ],
          ),
        ),
      ),
    );

    final updatePasswordButton = ElevatedButton.icon(
      onPressed: _isUpdatingPassword ? null : _updatePassword,
      icon: const Icon(
        Icons.lock_reset_rounded,
        size: 18,
      ),
      label: Text(
        _isUpdatingPassword ? 'Actualizando...' : 'Actualizar contraseña',
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: _indigoAccent,
        foregroundColor: Colors.white,
        disabledBackgroundColor: _indigoAccent.withValues(alpha: 0.45),
        elevation: 0,
        padding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );

    final passwordCard = Container(
      decoration: BoxDecoration(
        color: _cardTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _tealVibrant.withValues(alpha: 0.24)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navyPrimary.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(cardPadding),
        child: Form(
          key: _passwordFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sectionHeader(
                icon: Icons.shield_outlined,
                title: 'Actualizar contraseña',
                subtitle:
                    'Usa al menos 8 caracteres para mantener protegida tu cuenta médica.',
                accentColor: _indigoAccent,
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _currentPasswordCtrl,
                obscureText: _obscureCurrent,
                decoration: _inputDecoration(
                  label: 'Contraseña actual',
                  icon: Icons.lock_outline_rounded,
                  suffixIcon: IconButton(
                    onPressed: () => setState(
                      () => _obscureCurrent = !_obscureCurrent,
                    ),
                    icon: Icon(
                      _obscureCurrent
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                      color: AppColors.slateText,
                    ),
                  ),
                ),
                validator: (v) => (v == null || v.isEmpty)
                    ? 'Ingresa tu contraseña actual'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _newPasswordCtrl,
                obscureText: _obscureNew,
                decoration: _inputDecoration(
                  label: 'Nueva contraseña',
                  icon: Icons.key_outlined,
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscureNew = !_obscureNew),
                    icon: Icon(
                      _obscureNew
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                      color: AppColors.slateText,
                    ),
                  ),
                ),
                validator: (v) {
                  if (v == null || v.length < 8) {
                    return 'Mínimo 8 caracteres';
                  }
                  if (v == _currentPasswordCtrl.text) {
                    return 'Elige una contraseña distinta a la actual';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _confirmPasswordCtrl,
                obscureText: _obscureConfirm,
                decoration: _inputDecoration(
                  label: 'Confirmar nueva contraseña',
                  icon: Icons.verified_user_outlined,
                  suffixIcon: IconButton(
                    onPressed: () => setState(
                      () => _obscureConfirm = !_obscureConfirm,
                    ),
                    icon: Icon(
                      _obscureConfirm
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                      color: AppColors.slateText,
                    ),
                  ),
                ),
                validator: (v) {
                  if (v != _newPasswordCtrl.text) {
                    return 'Las contraseñas no coinciden';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 22),
              _wrapActionButton(
                button: updatePasswordButton,
                fullWidth: stackButtons,
              ),
            ],
          ),
        ),
      ),
    );

    final formsLayout = isWide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: personalCard),
              SizedBox(width: sectionGap),
              Expanded(flex: 5, child: passwordCard),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              personalCard,
              SizedBox(height: sectionGap),
              passwordCard,
            ],
          );

    return Container(
      color: _canvasTint,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: EdgeInsets.all(outerPadding),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - outerPadding * 2)
                    .clamp(0.0, double.infinity),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeaderBanner(
                    isCompact: isCompact,
                    cardPadding: cardPadding,
                    titleFontSize: titleFontSize,
                    bodyFontSize: bodyFontSize,
                    fullName: _fullNameCtrl.text,
                    email: _emailCtrl.text,
                  ),
                  SizedBox(height: sectionGap),
                  formsLayout,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}