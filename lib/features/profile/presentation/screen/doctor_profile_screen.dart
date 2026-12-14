import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// Ajusta estas rutas relativas si tu api_config.dart / auth_service.dart están en otra subcarpeta:
import '../../../../core/api_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../services/auth_service.dart';

class DoctorProfileScreen extends StatefulWidget {
  final String initialEmail;
  final bool isAdmin;

  const DoctorProfileScreen({
    super.key,
    required this.initialEmail,
    this.isAdmin = false,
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

  static final RegExp _boliviaPhoneRegex = RegExp(r'^[67][0-9]{7}$');
  static const int _maxConsultorioLength = 64;

  final _profileFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();

  late final TextEditingController _fullNameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _ciCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _specialtyCtrl;
  late final TextEditingController _consultorioCtrl;

  final _emailPasswordCtrl = TextEditingController();
  final _currentPasswordCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  String _originalFullName = '';
  String _originalCi = '';
  String _originalPhone = '';
  String _originalEmail = '';
  String _originalConsultorio = '';
  String? _serviceId;
  bool _isLoadingProfile = false;
  bool _isSavingProfile = false;
  bool _isUpdatingPassword = false;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    _originalEmail = widget.initialEmail.trim();
    _fullNameCtrl = TextEditingController();
    _emailCtrl = TextEditingController(text: widget.initialEmail);
    _ciCtrl = TextEditingController();
    _phoneCtrl = TextEditingController();
    _specialtyCtrl = TextEditingController(text: 'Sin asignar');
    _consultorioCtrl = TextEditingController();

    _fullNameCtrl.addListener(_onHeaderFieldsChanged);
    _emailCtrl.addListener(_onHeaderFieldsChanged);
    _loadProfileData();
  }

  void _onHeaderFieldsChanged() {
    if (!_emailChanged) _emailPasswordCtrl.clear();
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
    _consultorioCtrl.dispose();
    _emailPasswordCtrl.dispose();
    _currentPasswordCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  String? _cleanNullable(dynamic raw) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null') return null;
    return s;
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

  Future<String?> _resolveSpecialtyName(String serviceId) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/services');
      final response = await http
          .get(uri, headers: AuthService.authHeaders())
          .timeout(const Duration(seconds: 10));

      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          response.body.isEmpty) {
        return null;
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      final items = decoded is List
          ? decoded
          : (decoded is Map<String, dynamic> && decoded['items'] is List
              ? decoded['items'] as List
              : const <dynamic>[]);

      for (final raw in items) {
        if (raw is Map<String, dynamic> &&
            raw['id']?.toString() == serviceId) {
          final nombre = _cleanNullable(raw['nombre']);
          if (nombre != null) return nombre;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> _applyProfileJson(Map<String, dynamic> data) async {
    final fullName = _cleanNullable(data['full_name']) ?? '';
    final email = _cleanNullable(data['email']) ?? '';
    final ci = _cleanNullable(data['identity_card']) ?? '';
    final phone = _cleanNullable(data['phone']) ?? '';
    final rawServiceId = _cleanNullable(data['service_id']);
    final consultorio = _cleanNullable(data['consultorio']) ?? '';

    String? specialtyName;
    if (rawServiceId != null) {
      specialtyName = await _resolveSpecialtyName(rawServiceId);
    }

    if (!mounted) return;
    setState(() {
      _fullNameCtrl.text = fullName;
      _originalFullName = fullName;

      if (email.isNotEmpty) {
        _originalEmail = email;
        _emailCtrl.text = email;
      }

      _ciCtrl.text = ci;
      _originalCi = ci;

      _phoneCtrl.text = phone;
      _originalPhone = phone;

      _consultorioCtrl.text = consultorio;
      _originalConsultorio = consultorio;

      _serviceId = rawServiceId;
      _specialtyCtrl.text = specialtyName ??
          (_serviceId != null ? _serviceId! : 'Sin asignar');
    });
  }

  Future<void> _loadProfileData() async {
    setState(() => _isLoadingProfile = true);
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/auth/me');
      final response = await http
          .get(uri, headers: AuthService.authHeaders())
          .timeout(const Duration(seconds: 12));

      if (!mounted) return;

      if (response.statusCode < 200 || response.statusCode >= 300) {
        _showSnack(
          _extractApiError(response, 'No se pudo cargar el perfil'),
          isError: true,
        );
        return;
      }

      if (response.body.isNotEmpty) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map<String, dynamic>) {
          await _applyProfileJson(decoded);
        }
      }
    } catch (_) {
      if (!mounted) return;
      _showSnack('Error de conexión al consultar el perfil.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoadingProfile = false);
    }
  }

  bool get _emailChanged =>
      _emailCtrl.text.trim().toLowerCase() != _originalEmail.toLowerCase();

  Future<void> _savePersonalData() async {
    if (!_profileFormKey.currentState!.validate()) return;

    final nextFullName = _fullNameCtrl.text.trim();
    final nextCi = _ciCtrl.text.trim();
    final nextPhone = _phoneCtrl.text.trim();
    final nextEmail = _emailCtrl.text.trim();
    final nextConsultorio = _consultorioCtrl.text.trim();

    final body = <String, dynamic>{};
    if (nextFullName != _originalFullName) {
      body['full_name'] = nextFullName;
    }
    if (nextCi != _originalCi) {
      body['identity_card'] = nextCi;
    }
    if (nextPhone != _originalPhone) {
      body['phone'] = nextPhone;
    }
    if (nextConsultorio != _originalConsultorio) {
      body['consultorio'] = nextConsultorio.isEmpty ? null : nextConsultorio;
    }
    if (_emailChanged) {
      body['email'] = nextEmail;
      body['current_password'] = _emailPasswordCtrl.text;
    }

    if (body.isEmpty) {
      _showSnack('No hay cambios en tus datos personales para guardar.');
      return;
    }

    setState(() => _isSavingProfile = true);
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/users/me');
      final response = await http
          .put(
            uri,
            headers: AuthService.authHeaders(),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 12));

      if (!mounted) return;

      if (response.statusCode < 200 || response.statusCode >= 300) {
        _showSnack(
          _extractApiError(response, 'No se pudieron actualizar los datos'),
          isError: true,
        );
        return;
      }

      if (response.body.isNotEmpty) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map<String, dynamic>) {
          await _applyProfileJson(decoded);
        }
      }
      _emailPasswordCtrl.clear();
      _showSnack('Datos personales actualizados correctamente.');
    } catch (_) {
      if (!mounted) return;
      _showSnack('Error de conexión al guardar datos.', isError: true);
    } finally {
      if (mounted) setState(() => _isSavingProfile = false);
    }
  }

  void _clearPasswordFields() {
    _currentPasswordCtrl.clear();
    _newPasswordCtrl.clear();
    _confirmPasswordCtrl.clear();
    setState(() {
      _obscureCurrent = true;
      _obscureNew = true;
      _obscureConfirm = true;
    });
  }

  Future<void> _updatePassword() async {
    if (_isUpdatingPassword ||
        !(_passwordFormKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isUpdatingPassword = true);
    try {
      final result = await AuthService.changePassword(
        currentPassword: _currentPasswordCtrl.text,
        newPassword: _newPasswordCtrl.text,
        confirmPassword: _confirmPasswordCtrl.text,
      );
      if (!mounted) return;

      if (result.success) _clearPasswordFields();
      _showSnack(result.message, isError: !result.success);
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
      validator: (v) {
        final val = v?.trim() ?? '';
        if (val.isEmpty) return 'Requerido';
        if (!_boliviaPhoneRegex.hasMatch(val)) {
          return 'Usa 8 dígitos iniciando con 6 o 7';
        }
        return null;
      },
    );

    final specialtyField = TextFormField(
      controller: _specialtyCtrl,
      readOnly: true,
      decoration: _inputDecoration(
        label: 'Especialidad asignada',
        icon: Icons.medical_information_outlined,
        readOnly: true,
      ),
    );

    final consultorioField = TextFormField(
      controller: _consultorioCtrl,
      maxLength: _maxConsultorioLength,
      decoration: _inputDecoration(
        label: 'Consultorio',
        icon: Icons.meeting_room_outlined,
      ),
      validator: (v) {
        final trimmed = v?.trim() ?? '';
        if (trimmed.length > _maxConsultorioLength) {
          return 'Máximo $_maxConsultorioLength caracteres';
        }
        return null;
      },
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
                    'Información principal de identificación, contacto y consultorio.',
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
              if (_emailChanged) ...[
                const SizedBox(height: 14),
                TextFormField(
                  controller: _emailPasswordCtrl,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: _inputDecoration(
                    label: 'Contraseña actual para cambiar el correo',
                    icon: Icons.lock_outline_rounded,
                  ),
                  validator: (value) => value == null || value.isEmpty
                      ? 'Ingresa tu contraseña actual'
                      : null,
                ),
              ],
              const SizedBox(height: 14),
              if (stackCiPhone) ...[
                specialtyField,
                const SizedBox(height: 14),
                consultorioField,
              ] else
                Row(
                  children: [
                    Expanded(child: specialtyField),
                    const SizedBox(width: 12),
                    Expanded(child: consultorioField),
                  ],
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
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          enabled: !_isUpdatingPassword,
          leading: const Icon(Icons.shield_outlined, color: _indigoAccent),
          title: const Text(
            'Cambiar contraseña',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          onExpansionChanged: (expanded) {
            if (!expanded) _clearPasswordFields();
          },
          children: [
            Form(
              key: _passwordFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _currentPasswordCtrl,
                    enabled: !_isUpdatingPassword,
                    autocorrect: false,
                    enableSuggestions: false,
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
                    validator: (v) => v == null || v.isEmpty
                        ? 'Ingresa tu contraseña actual'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _newPasswordCtrl,
                    enabled: !_isUpdatingPassword,
                    autocorrect: false,
                    enableSuggestions: false,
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
                      final val = v ?? '';
                      if (val.length < 8) {
                        return 'Mínimo 8 caracteres';
                      }
                      if (utf8.encode(val).length > 72) {
                        return 'Máximo 72 bytes';
                      }
                      if (val == _currentPasswordCtrl.text) {
                        return 'Elige una contraseña distinta a la actual';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _confirmPasswordCtrl,
                    enabled: !_isUpdatingPassword,
                    autocorrect: false,
                    enableSuggestions: false,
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
          ],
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
                  // if (widget.isAdmin)
                  //   FilledButton(
                  //     onPressed: () {
                  //       ScaffoldMessenger.of(context).showSnackBar(
                  //         const SnackBar(content: Text('Botón de prueba pulsado')),
                  //       );
                  //     },
                  //     child: const Text('Prueba'),
                  //   ),
                  if (_isLoadingProfile) ...[
                    const SizedBox(height: 10),
                    const LinearProgressIndicator(
                      color: _tealVibrant,
                      backgroundColor: Colors.transparent,
                    ),
                  ],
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
