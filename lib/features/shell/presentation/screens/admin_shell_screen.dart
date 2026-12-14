import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
//import '../../../auth/data/auth_service.dart';
import '../../../services/presentation/screen/manage_services_screen.dart';

class AdminShellScreen extends StatefulWidget {
  final VoidCallback onLogout;

  const AdminShellScreen({super.key, required this.onLogout});

  @override
  State<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends State<AdminShellScreen> {
  int _selectedIndex = 0;

  final List<Widget> _pages = const [
    ManageServicesScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) =>
                setState(() => _selectedIndex = index),
            backgroundColor: AppColors.surfaceWhite,
            selectedIconTheme: const IconThemeData(color: AppColors.emeraldMuted),
            selectedLabelTextStyle: const TextStyle(
              color: AppColors.navyPrimary,
              fontWeight: FontWeight.w600,
            ),
            unselectedLabelTextStyle: const TextStyle(
              color: AppColors.slateText,
            ),
            labelType: NavigationRailLabelType.all,
            leading: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: const [
                  Icon(
                    Icons.local_hospital_rounded,
                    color: AppColors.navyPrimary,
                    size: 28,
                  ),
                  SizedBox(height: 4),
                  Text(
                    'MiFicha',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.navyPrimary,
                    ),
                  ),
                ],
              ),
            ),
            trailing: Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: IconButton(
                    tooltip: 'Cerrar sesión',
                    onPressed: () {
                      //AuthService.logout();
                      widget.onLogout();
                    },
                    icon: const Icon(
                      Icons.logout_rounded,
                      color: AppColors.slateText,
                    ),
                  ),
                ),
              ),
            ),
            destinations: const [
              NavigationRailDestination(
                icon: Icon(Icons.medical_services_outlined),
                selectedIcon: Icon(Icons.medical_services_rounded),
                label: Text('Servicios'),
              ),
            ],
          ),
          const VerticalDivider(width: 1, color: AppColors.borderSubtle),
          Expanded(child: _pages[_selectedIndex]),
        ],
      ),
    );
  }
}