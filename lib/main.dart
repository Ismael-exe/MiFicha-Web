import 'package:flutter/material.dart';
import 'core/layout/web_home_shell.dart' deferred as dashboard;
import 'core/theme/app_colors.dart';
import 'core/user_role.dart';
import 'features/auth/presentation/screens/web_login_screen.dart';
import 'services/auth_service.dart';

void main() {
  runApp(const MiFichaWebApp());
}

class MiFichaWebApp extends StatefulWidget {
  const MiFichaWebApp({super.key});

  @override
  State<MiFichaWebApp> createState() => _MiFichaWebAppState();
}

enum _HomeStatus { signedOut, loading, ready, failed }

class _MiFichaWebAppState extends State<MiFichaWebApp> {
  _HomeStatus _homeStatus = _HomeStatus.signedOut;
  UserRole _currentRole = UserRole.admin;
  String _currentEmail = '';

  Future<void> _onLogin(UserRole role, String email) async {
    _currentRole = role;
    _currentEmail = email;
    await _loadHome();
  }

  Future<void> _loadHome() async {
    setState(() => _homeStatus = _HomeStatus.loading);

    var nextStatus = _HomeStatus.ready;
    try {
      await dashboard.loadLibrary();
    } catch (_) {
      nextStatus = _HomeStatus.failed;
    }

    if (!mounted) return;
    setState(() => _homeStatus = nextStatus);
  }

  void _logout() {
    AuthService.logout();
    setState(() {
      _homeStatus = _HomeStatus.signedOut;
      _currentRole = UserRole.admin;
      _currentEmail = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MiFicha Web',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.emeraldMuted,
          primary: AppColors.navyPrimary,
          secondary: AppColors.emeraldMuted,
          surface: AppColors.surfaceWhite,
        ),
        scaffoldBackgroundColor: AppColors.bgLight,
      ),
      home: switch (_homeStatus) {
        _HomeStatus.signedOut => WebLoginScreen(onLoginSuccess: _onLogin),
        _HomeStatus.loading => const Scaffold(
          body: Center(
            child: CircularProgressIndicator(semanticsLabel: 'Cargando panel'),
          ),
        ),
        _HomeStatus.ready => dashboard.WebHomeShell(
          role: _currentRole,
          userEmail: _currentEmail,
          onLogout: _logout,
        ),
        _HomeStatus.failed => Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'No se pudo cargar el panel.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _loadHome,
                    child: const Text('Reintentar'),
                  ),
                  TextButton(
                    onPressed: _logout,
                    child: const Text('Cerrar sesión'),
                  ),
                ],
              ),
            ),
          ),
        ),
      },
    );
  }
}
