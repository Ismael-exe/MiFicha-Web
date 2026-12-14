import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import 'service_form_dialog.dart';

enum ServiceStatusFilter {
  all('Todos'),
  active('Activos'),
  inactive('Inactivos');

  const ServiceStatusFilter(this.label);
  final String label;
}

enum ServiceLoadStatus { loading, error, ready }

const double kServiceStatusColWidth = 104;
const double kServiceActionsColWidth = 132;

class ServiceSurface extends StatelessWidget {
  const ServiceSurface({super.key, required this.child, this.padding});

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

class ServiceStatusChip extends StatelessWidget {
  const ServiceStatusChip({super.key, required this.isActive});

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

class ServiceActions extends StatelessWidget {
  const ServiceActions({
    super.key,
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
        ServiceBounceButton(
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

class ServiceTableHeader extends StatelessWidget {
  const ServiceTableHeader({super.key});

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
          SizedBox(
            width: kServiceStatusColWidth,
            child: Text('Estado', style: style),
          ),
          SizedBox(width: 16),
          SizedBox(
            width: kServiceActionsColWidth,
            child: Text('Acciones', style: style),
          ),
        ],
      ),
    );
  }
}

class ServiceTableRow extends StatelessWidget {
  const ServiceTableRow({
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
            width: kServiceStatusColWidth,
            child: Align(
              alignment: Alignment.centerLeft,
              child: ServiceStatusChip(isActive: item.isActive),
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: kServiceActionsColWidth,
            child: ServiceActions(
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

class ServiceMobileCard extends StatelessWidget {
  const ServiceMobileCard({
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
    return ServiceSurface(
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
                ServiceStatusChip(isActive: item.isActive),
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
              child: ServiceActions(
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

class ServiceStateMessage extends StatelessWidget {
  const ServiceStateMessage({
    super.key,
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

class ServiceFilterPill extends StatefulWidget {
  const ServiceFilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<ServiceFilterPill> createState() => _ServiceFilterPillState();
}

class _ServiceFilterPillState extends State<ServiceFilterPill> {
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