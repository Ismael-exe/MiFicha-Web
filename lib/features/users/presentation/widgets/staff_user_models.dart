import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

enum StaffRole { admin, doctor }

class StaffSpecialtyOption {
  final String id;
  final String name;

  const StaffSpecialtyOption({
    required this.id,
    required this.name,
  });
}

class StaffUserItem {
  final String id;
  final String fullName;
  final String email;
  final StaffRole role;
  final String? specialtyId;
  final String? specialtyName;
  final String consultorio;
  final bool isActive;
  final String? emailStatus;
  final DateTime createdAt;

  const StaffUserItem({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.specialtyId,
    this.specialtyName,
    this.consultorio = 'Por definir',
    required this.isActive,
    this.emailStatus,
    required this.createdAt,
  });

  factory StaffUserItem.fromJson(
    Map<String, dynamic> json, {
    Map<String, String> specialtyNamesById = const {},
  }) {
    final roleRaw = (json['role'] ?? 'doctor').toString().trim().toLowerCase();
    final parsedRole = roleRaw == 'admin' ? StaffRole.admin : StaffRole.doctor;

    final id = (json['id'] ?? json['user_id'] ?? '').toString();
    final espIdRaw = json['especialidad_id']?.toString();
    final espId = (espIdRaw != null && espIdRaw.isNotEmpty) ? espIdRaw : null;

    final espObj = json['especialidad'];
    final espName = json['especialidad_nombre']?.toString() ??
        (espObj is Map<String, dynamic>
            ? (espObj['nombre'] ?? espObj['name'])?.toString()
            : null) ??
        (espId != null ? specialtyNamesById[espId] : null);

    final rawConsultorio = (json['consultorio'] ?? '').toString().trim();
    final consultorio =
        rawConsultorio.isEmpty ? 'Por definir' : rawConsultorio;

    final createdRaw = (json['created_at'] ?? json['createdAt'])?.toString();
    final parsedDate = createdRaw != null
        ? (DateTime.tryParse(createdRaw) ?? DateTime.now())
        : DateTime.now();

    return StaffUserItem(
      id: id,
      fullName: (json['full_name'] ?? json['nombre'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      role: parsedRole,
      specialtyId: espId,
      specialtyName: espName,
      consultorio: consultorio,
      isActive: json['is_active'] is bool ? json['is_active'] as bool : true,
      emailStatus: json['email_status']?.toString(),
      createdAt: parsedDate,
    );
  }

  StaffUserItem copyWith({
    String? id,
    String? fullName,
    String? email,
    StaffRole? role,
    String? specialtyId,
    String? specialtyName,
    bool clearSpecialty = false,
    String? consultorio,
    bool? isActive,
    String? emailStatus,
    DateTime? createdAt,
  }) {
    return StaffUserItem(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      role: role ?? this.role,
      specialtyId: clearSpecialty ? null : (specialtyId ?? this.specialtyId),
      specialtyName:
          clearSpecialty ? null : (specialtyName ?? this.specialtyName),
      consultorio: consultorio ?? this.consultorio,
      isActive: isActive ?? this.isActive,
      emailStatus: emailStatus ?? this.emailStatus,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

typedef StaffUserFormResult = ({
  String fullName,
  String email,
  StaffRole role,
  String? specialtyId,
  String consultorio,
});

OutlineInputBorder staffInputOutline(Color color, {double width = 1}) {
  return OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: color, width: width),
  );
}

class StaffFilterPill extends StatefulWidget {
  const StaffFilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<StaffFilterPill> createState() => _StaffFilterPillState();
}

class _StaffFilterPillState extends State<StaffFilterPill> {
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

class StaffBounceButton extends StatefulWidget {
  const StaffBounceButton({
    super.key,
    required this.onTap,
    required this.child,
  });

  final VoidCallback? onTap;
  final Widget child;

  @override
  State<StaffBounceButton> createState() => _StaffBounceButtonState();
}

class _StaffBounceButtonState extends State<StaffBounceButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final scale = !enabled ? 1.0 : (_pressed ? 0.96 : (_hovered ? 1.025 : 1.0));

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) {
        if (enabled) setState(() => _hovered = true);
      },
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTapDown: (_) {
          if (enabled) setState(() => _pressed = true);
        },
        onTapUp: (_) {
          if (enabled) setState(() => _pressed = false);
        },
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: Opacity(
          opacity: enabled ? 1.0 : 0.55,
          child: AnimatedScale(
            scale: scale,
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOutCubic,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}