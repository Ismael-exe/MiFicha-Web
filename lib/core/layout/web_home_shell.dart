import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../user_role.dart';
import '../../features/services/presentation/screen/manage_services_screen.dart';
import '../../features/appeals/presentation/screen/resolve_appeals_screen.dart';
import '../../features/users/presentation/screen/manage_users_screen.dart';
import '../../features/reports/presentation/screen/hospital_reports_screen.dart';
import '../../features/profile/presentation/screen/doctor_profile_screen.dart';
import '../../features/agenda/presentation/screen/doctor_agenda_screen.dart';
import '../../features/queue/presentation/screen/live_queue_screen.dart';

export '../user_role.dart';

class NavSectionItem {
  final String id;
  final String label;
  final IconData icon;
  final List<UserRole> allowedRoles;
  final WidgetBuilder builder;
  final String? group;

  const NavSectionItem({
    required this.id,
    required this.label,
    required this.icon,
    required this.allowedRoles,
    required this.builder,
    this.group,
  });
}

const double _kExpandedBreakpoint = 1100;
const double _kRailBreakpoint = 720;
const double _kSidebarWidth = 268;
const double _kRailWidth = 78;

// Área principal clara con contraste clínico
const Color _kCanvasTint = Color(0xFFEAF2F5);
const Color _kCardTint = Color(0xFFF4F9FB);

// Superficie oscura de alto nivel para el sidebar
const Color _kSidebarTop = Color(0xFF091526);
const Color _kSidebarBase = Color(0xFF0E2238);
const Color _kSidebarSurface = Color(0xFF132C46);
const Color _kSidebarBorder = Color(0xFF1E3A58);
const Color _kSidebarMutedText = Color(0xFF8FA6BE);
const Color _kSidebarSubtleText = Color(0xFF647E99);

// Acentos vibrantes
const Color _kTealVibrant = Color(0xFF0F766E);
const Color _kTealBright = Color(0xFF14B8A6);
const Color _kMintGlow = Color(0xFF5EEAD4);
const Color _kIndigoAccent = Color(0xFF38BDF8);
const Color _kDangerSoft = Color(0xFFF87171);

class WebHomeShell extends StatefulWidget {
  final UserRole role;
  final String userEmail;
  final VoidCallback onLogout;

  const WebHomeShell({
    super.key,
    required this.role,
    required this.userEmail,
    required this.onLogout,
  });

  @override
  State<WebHomeShell> createState() => _WebHomeShellState();
}

class _WebHomeShellState extends State<WebHomeShell> {
  late List<NavSectionItem> _visibleSections;
  int _selectedIndex = 0;
  bool _userCollapsed = false;

  bool get _isAdmin => widget.role == UserRole.admin;
  String get _roleLabel => _isAdmin ? 'Administrador' : 'Doctor';
  Color get _roleBadgeColor => _isAdmin ? _kIndigoAccent : _kMintGlow;
  Color get _roleBadgeBg => _isAdmin
      ? _kIndigoAccent.withValues(alpha: 0.16)
      : _kTealBright.withValues(alpha: 0.18);

  @override
  void initState() {
    super.initState();
    _rebuildVisibleSections(resetIndex: true);
  }

  @override
  void didUpdateWidget(covariant WebHomeShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.role != widget.role ||
        oldWidget.userEmail != widget.userEmail) {
      _rebuildVisibleSections(resetIndex: oldWidget.role != widget.role);
    }
  }

  void _rebuildVisibleSections({required bool resetIndex}) {
    final allSections = <NavSectionItem>[
      // --- Administrador ---
      NavSectionItem(
        id: 'services',
        label: 'Gestión de Servicios',
        icon: Icons.medical_services_outlined,
        group: 'Administración',
        allowedRoles: const [UserRole.admin],
        builder: (_) => const ManageServicesScreen(),
      ),
      NavSectionItem(
        id: 'appeals',
        label: 'Impugnaciones Pendientes',
        icon: Icons.gavel_outlined,
        group: 'Administración',
        allowedRoles: const [UserRole.admin],
        builder: (_) => const ResolveAppealsScreen(),
      ),
      NavSectionItem(
        id: 'users',
        label: 'Gestión de Usuarios',
        icon: Icons.manage_accounts_outlined,
        group: 'Administración',
        allowedRoles: const [UserRole.admin],
        builder: (_) => const ManageUsersScreen(),
      ),
      NavSectionItem(
        id: 'reports',
        label: 'Reportes',
        icon: Icons.bar_chart_rounded,
        group: 'Administración',
        allowedRoles: const [UserRole.admin],
        builder: (_) => const HospitalReportsScreen(),
      ),

      // --- Doctor ---
      NavSectionItem(
        id: 'agenda',
        label: 'Mi Agenda',
        icon: Icons.calendar_month_outlined,
        group: 'Consulta',
        allowedRoles: const [UserRole.doctor],
        builder: (_) => const DoctorAgendaScreen(),
      ),
      NavSectionItem(
        id: 'live_queue',
        label: 'Atención en Vivo',
        icon: Icons.monitor_heart_outlined,
        group: 'Consulta',
        allowedRoles: const [UserRole.doctor],
        builder: (_) => const LiveQueueScreen(),
      ),

      // --- Ambos roles ---
      NavSectionItem(
        id: 'profile',
        label: 'Mi Perfil',
        icon: Icons.person_outline_rounded,
        group: 'Cuenta',
        allowedRoles: const [UserRole.doctor, UserRole.admin],
        builder: (_) => DoctorProfileScreen(
          initialEmail: widget.userEmail,
          isAdmin: _isAdmin,
        ),
      ),
    ];

    _visibleSections = allSections
        .where((item) => item.allowedRoles.contains(widget.role))
        .toList();

    if (_visibleSections.isEmpty) {
      _selectedIndex = 0;
    } else if (resetIndex || _selectedIndex >= _visibleSections.length) {
      if (widget.role == UserRole.doctor) {
        final liveQueueIdx =
            _visibleSections.indexWhere((s) => s.id == 'live_queue');
        _selectedIndex = liveQueueIdx != -1 ? liveQueueIdx : 0;
      } else {
        _selectedIndex = 0;
      }
    }
  }

  void _select(int index) {
    if (index < 0 ||
        index >= _visibleSections.length ||
        index == _selectedIndex) {
      return;
    }
    setState(() => _selectedIndex = index);
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => const _LogoutConfirmDialog(),
    );

    if (confirmed == true && mounted) {
      widget.onLogout();
    }
  }

  Widget _buildContent() {
    if (_visibleSections.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'No hay módulos disponibles para este rol.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: AppColors.slateText),
          ),
        ),
      );
    }

    final activeSection = _visibleSections[_selectedIndex];

    return Stack(
      children: [
        Positioned(
          top: -120,
          right: -80,
          child: IgnorePointer(
            child: Container(
              width: 360,
              height: 360,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _kTealBright.withValues(alpha: 0.14),
                    _kIndigoAccent.withValues(alpha: 0.05),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 160),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: KeyedSubtree(
            key: ValueKey(activeSection.id),
            child: activeSection.builder(context),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final activeTitle = _visibleSections.isNotEmpty
            ? _visibleSections[_selectedIndex].label
            : 'MiFicha';

        if (width < _kRailBreakpoint) {
          final drawerWidth = math.min(288.0, math.max(220.0, width * 0.82));
          return Scaffold(
            backgroundColor: _kCanvasTint,
            appBar: AppBar(
              backgroundColor: _kSidebarTop,
              foregroundColor: Colors.white,
              iconTheme: const IconThemeData(color: _kMintGlow),
              elevation: 0,
              scrolledUnderElevation: 0,
              shape: const Border(
                bottom: BorderSide(color: _kSidebarBorder),
              ),
              title: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _roleBadgeColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      activeTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            drawer: Drawer(
              width: drawerWidth,
              backgroundColor: _kSidebarBase,
              child: SafeArea(
                child: _Sidebar(
                  sections: _visibleSections,
                  selectedIndex: _selectedIndex,
                  expanded: true,
                  roleLabel: _roleLabel,
                  roleBadgeColor: _roleBadgeColor,
                  roleBadgeBg: _roleBadgeBg,
                  userEmail: widget.userEmail,
                  onSelect: (index) {
                    Navigator.of(context).pop();
                    _select(index);
                  },
                  onLogout: () {
                    Navigator.of(context).pop();
                    _confirmLogout();
                  },
                ),
              ),
            ),
            body: _buildContent(),
          );
        }

        final canExpand = width >= _kExpandedBreakpoint;
        final expanded = canExpand && !_userCollapsed;

        return Scaffold(
          backgroundColor: _kCanvasTint,
          body: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                width: expanded ? _kSidebarWidth : _kRailWidth,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      _kSidebarTop,
                      _kSidebarBase,
                    ],
                  ),
                  border: const Border(
                    right: BorderSide(color: _kSidebarBorder),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF050D18).withValues(alpha: 0.22),
                      blurRadius: 18,
                      offset: const Offset(4, 0),
                    ),
                  ],
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 150),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  layoutBuilder: (currentChild, previousChildren) {
                    return Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        ...previousChildren,
                        if (currentChild != null) currentChild,
                      ],
                    );
                  },
                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: child,
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey(expanded),
                    child: _Sidebar(
                      sections: _visibleSections,
                      selectedIndex: _selectedIndex,
                      expanded: expanded,
                      roleLabel: _roleLabel,
                      roleBadgeColor: _roleBadgeColor,
                      roleBadgeBg: _roleBadgeBg,
                      userEmail: widget.userEmail,
                      onSelect: _select,
                      onLogout: _confirmLogout,
                      onToggleCollapse: canExpand
                          ? () => setState(() => _userCollapsed = !_userCollapsed)
                          : null,
                    ),
                  ),
                ),
              ),
              Expanded(child: _buildContent()),
            ],
          ),
        );
      },
    );
  }
}

class _LogoutConfirmDialog extends StatelessWidget {
  const _LogoutConfirmDialog();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _kCardTint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: _kTealBright.withValues(alpha: 0.35)),
      ),
      title: const Text(
        '¿Cerrar sesión?',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: AppColors.navyPrimary,
        ),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: const SingleChildScrollView(
          child: Text(
            'Tendrás que iniciar sesión nuevamente para continuar.',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.slateText,
              height: 1.4,
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text(
            'Cancelar',
            style: TextStyle(
              color: AppColors.slateText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        _AnimatedActionControl(
          onTap: () => Navigator.of(context).pop(true),
          baseColor: AppColors.errorRed,
          hoverColor: const Color(0xFFB91C1C),
          borderRadius: BorderRadius.circular(10),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Text(
              'Cerrar sesión',
              style: TextStyle(
                color: AppColors.surfaceWhite,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.sections,
    required this.selectedIndex,
    required this.expanded,
    required this.roleLabel,
    required this.roleBadgeColor,
    required this.roleBadgeBg,
    required this.userEmail,
    required this.onSelect,
    required this.onLogout,
    this.onToggleCollapse,
  });

  final List<NavSectionItem> sections;
  final int selectedIndex;
  final bool expanded;
  final String roleLabel;
  final Color roleBadgeColor;
  final Color roleBadgeBg;
  final String userEmail;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;
  final VoidCallback? onToggleCollapse;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildBrand(),
        const Divider(color: _kSidebarBorder, height: 1),
        Expanded(child: _buildNav()),
        const Divider(color: _kSidebarBorder, height: 1),
        _buildUserArea(),
      ],
    );
  }

  Widget _buildBrand() {
    const mark = _BrandMark();

    if (!expanded) {
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              _kSidebarTop,
              Color(0xFF103542),
              _kTealVibrant,
            ],
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            mark,
            if (onToggleCollapse != null) ...[
              const SizedBox(height: 8),
              _AnimatedActionControl(
                onTap: onToggleCollapse!,
                baseColor: _kTealBright.withValues(alpha: 0.22),
                hoverColor: _kTealBright.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(8),
                borderColor: _kMintGlow.withValues(alpha: 0.45),
                child: const SizedBox(
                  width: 34,
                  height: 30,
                  child: Icon(
                    Icons.keyboard_double_arrow_right_rounded,
                    size: 18,
                    color: _kMintGlow,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _kSidebarTop,
            Color(0xFF103542),
            _kTealVibrant,
          ],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 10, 16),
      child: Row(
        children: [
          mark,
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'MiFicha',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.3,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Gestión Clínica',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _kMintGlow,
                  ),
                ),
              ],
            ),
          ),
          if (onToggleCollapse != null) ...[
            const SizedBox(width: 6),
            _AnimatedActionControl(
              onTap: onToggleCollapse!,
              baseColor: _kTealBright.withValues(alpha: 0.22),
              hoverColor: _kTealBright.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(9),
              borderColor: _kMintGlow.withValues(alpha: 0.45),
              child: const SizedBox(
                width: 34,
                height: 34,
                child: Icon(
                  Icons.keyboard_double_arrow_left_rounded,
                  size: 19,
                  color: _kMintGlow,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNav() {
    final children = <Widget>[];
    String? lastGroup;

    for (var i = 0; i < sections.length; i++) {
      final item = sections[i];

      if (item.group != null && item.group != lastGroup) {
        if (expanded) {
          children.add(
            Padding(
              padding:
                  EdgeInsets.fromLTRB(12, lastGroup == null ? 2 : 18, 12, 6),
              child: Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: _kTealBright,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      item.group!.toUpperCase(),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                        color: _kSidebarSubtleText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        } else if (lastGroup != null) {
          children.add(
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8, horizontal: 10),
              child: Divider(
                color: _kSidebarBorder,
                height: 1,
              ),
            ),
          );
        }
        lastGroup = item.group;
      }

      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2.5),
          child: _NavTile(
            icon: item.icon,
            label: item.label,
            selected: i == selectedIndex,
            expanded: expanded,
            onTap: () => onSelect(i),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
      children: children,
    );
  }

  Widget _buildUserArea() {
    final initial =
        userEmail.trim().isEmpty ? '?' : userEmail.trim()[0].toUpperCase();
    final avatar = Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: roleBadgeBg,
        shape: BoxShape.circle,
        border: Border.all(color: roleBadgeColor.withValues(alpha: 0.45)),
      ),
      child: Text(
        initial,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: roleBadgeColor,
        ),
      ),
    );

    if (!expanded) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Tooltip(message: '$roleLabel · $userEmail', child: avatar),
            const SizedBox(height: 10),
            _AnimatedActionControl(
              onTap: onLogout,
              baseColor: _kDangerSoft.withValues(alpha: 0.12),
              hoverColor: _kDangerSoft.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(10),
              borderColor: _kDangerSoft.withValues(alpha: 0.25),
              child: const SizedBox(
                width: 40,
                height: 38,
                child: Icon(
                  Icons.logout_rounded,
                  size: 19,
                  color: _kDangerSoft,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: _kSidebarSurface.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _kSidebarBorder),
            ),
            child: Row(
              children: [
                avatar,
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: roleBadgeBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          roleLabel,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: roleBadgeColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        userEmail,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: _kSidebarMutedText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _NavTile(
            icon: Icons.logout_rounded,
            label: 'Cerrar sesión',
            selected: false,
            expanded: true,
            destructive: true,
            onTap: onLogout,
          ),
        ],
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: _kMintGlow.withValues(alpha: 0.65)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: const CustomPaint(
        painter: _BrandCrossPainter(
          navyColor: AppColors.navyPrimary,
          emeraldColor: _kTealVibrant,
          pulseColor: AppColors.surfaceWhite,
        ),
      ),
    );
  }
}

class _BrandCrossPainter extends CustomPainter {
  const _BrandCrossPainter({
    required this.navyColor,
    required this.emeraldColor,
    required this.pulseColor,
  });

  final Color navyColor;
  final Color emeraldColor;
  final Color pulseColor;

  @override
  void paint(Canvas canvas, Size size) {
    final armW = size.width * 0.34;
    final cx = size.width / 2;
    final cy = size.height / 2;

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, cx - 0.5, size.height));
    _drawCrossShape(canvas, size, armW, navyColor);
    canvas.restore();

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(cx + 0.5, 0, size.width, size.height));
    _drawCrossShape(canvas, size, armW, emeraldColor);
    canvas.restore();

    final scale = size.width / 54.0;
    final pulsePath = Path()
      ..moveTo(0, cy)
      ..lineTo(cx - 10 * scale, cy)
      ..lineTo(cx - 5 * scale, cy - 11 * scale)
      ..lineTo(cx, cy + 13 * scale)
      ..lineTo(cx + 5 * scale, cy - 9 * scale)
      ..lineTo(cx + 10 * scale, cy)
      ..lineTo(size.width, cy);

    final pulsePaint = Paint()
      ..color = pulseColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(pulsePath, pulsePaint);
  }

  void _drawCrossShape(Canvas canvas, Size size, double armW, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final rectV = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: armW,
        height: size.height,
      ),
      const Radius.circular(3),
    );
    final rectH = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: size.width,
        height: armW,
      ),
      const Radius.circular(3),
    );

    canvas.drawRRect(rectV, paint);
    canvas.drawRRect(rectH, paint);
  }

  @override
  bool shouldRepaint(covariant _BrandCrossPainter oldDelegate) {
    return oldDelegate.navyColor != navyColor ||
        oldDelegate.emeraldColor != emeraldColor ||
        oldDelegate.pulseColor != pulseColor;
  }
}

class _AnimatedActionControl extends StatefulWidget {
  const _AnimatedActionControl({
    required this.onTap,
    required this.baseColor,
    required this.hoverColor,
    required this.borderRadius,
    required this.child,
    this.borderColor,
  });

  final VoidCallback onTap;
  final Color baseColor;
  final Color hoverColor;
  final BorderRadius borderRadius;
  final Widget child;
  final Color? borderColor;

  @override
  State<_AnimatedActionControl> createState() => _AnimatedActionControlState();
}

class _AnimatedActionControlState extends State<_AnimatedActionControl> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final targetColor = _hovered ? widget.hoverColor : widget.baseColor;
    final targetScale = _pressed ? 0.96 : (_hovered ? 1.015 : 1.0);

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
          scale: targetScale,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: targetColor,
              borderRadius: widget.borderRadius,
              border: widget.borderColor != null
                  ? Border.all(
                      color: _hovered
                          ? _kTealBright.withValues(alpha: 0.7)
                          : widget.borderColor!,
                    )
                  : null,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _NavTile extends StatefulWidget {
  const _NavTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.expanded,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool expanded;
  final bool destructive;
  final VoidCallback onTap;

  @override
  State<_NavTile> createState() => _NavTileState();
}

class _NavTileState extends State<_NavTile> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final activeBg = widget.destructive
        ? _kDangerSoft.withValues(alpha: 0.16)
        : _kTealBright.withValues(alpha: 0.18);
    final hoverBg = widget.destructive
        ? _kDangerSoft.withValues(alpha: 0.10)
        : Colors.white.withValues(alpha: 0.06);

    final bgColor = widget.selected
        ? activeBg
        : (_hovered ? hoverBg : Colors.transparent);

    final textColor = widget.destructive
        ? _kDangerSoft
        : (widget.selected
            ? Colors.white
            : (_hovered ? Colors.white : _kSidebarMutedText));
    final iconColor = widget.destructive
        ? _kDangerSoft
        : (widget.selected
            ? _kMintGlow
            : (_hovered ? _kMintGlow : _kSidebarMutedText));

    final tile = MouseRegion(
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
          scale: _pressed ? 0.98 : 1.0,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            height: 44,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: widget.selected
                    ? (widget.destructive
                        ? _kDangerSoft.withValues(alpha: 0.35)
                        : _kTealBright.withValues(alpha: 0.42))
                    : (_hovered
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.transparent),
              ),
            ),
            child: widget.expanded
                ? Row(
                    children: [
                      const SizedBox(width: 8),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        curve: Curves.easeOutCubic,
                        width: 3.5,
                        height: widget.selected ? 20 : (_hovered ? 12 : 0),
                        decoration: BoxDecoration(
                          color: widget.destructive ? _kDangerSoft : _kMintGlow,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedScale(
                        scale: _hovered || widget.selected ? 1.06 : 1.0,
                        duration: const Duration(milliseconds: 140),
                        child: Icon(widget.icon, size: 20, color: iconColor),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.label,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.8,
                            fontWeight: widget.selected || _hovered
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: textColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  )
                : Center(
                    child: AnimatedScale(
                      scale: _hovered || widget.selected ? 1.08 : 1.0,
                      duration: const Duration(milliseconds: 140),
                      child: Icon(widget.icon, size: 22, color: iconColor),
                    ),
                  ),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: ExcludeSemantics(
        child: widget.expanded
            ? tile
            : Tooltip(message: widget.label, child: tile),
      ),
    );
  }
}
