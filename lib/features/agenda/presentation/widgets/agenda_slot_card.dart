import 'package:flutter/material.dart';
import 'package:mificha_web/core/theme/app_colors.dart';
import '../screen/doctor_agenda_screen.dart';

class AgendaSlotCard extends StatelessWidget {
  const AgendaSlotCard({
    super.key,
    required this.slot,
    required this.dayName,
    required this.rangeText,
    required this.onEdit,
    required this.onReschedule,
    required this.onToggle,
  });

  final ScheduleSlot slot;
  final String dayName;
  final String rangeText;
  final VoidCallback onEdit;
  final VoidCallback onReschedule;
  final ValueChanged<bool> onToggle;

  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _tealBright = Color(0xFF14B8A6);
  static const Color _indigoAccent = Color(0xFF1D4ED8);
  static const Color _amberAccent = Color(0xFFD97706);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.navyPrimary.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: slot.isEnabled ? _tealBright : _amberAccent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  dayName,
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
                  color: slot.isEnabled
                      ? _tealVibrant.withValues(alpha: 0.14)
                      : _amberAccent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  slot.isEnabled ? 'Habilitado' : 'Pausado',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: slot.isEnabled ? _tealVibrant : _amberAccent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _tealVibrant.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  slot.turno,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: _tealVibrant,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _indigoAccent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  rangeText,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: _indigoAccent,
                  ),
                ),
              ),
              Text(
                '${slot.maxSlots} fichas',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navyPrimary,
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
              Row(
                children: [
                  IconButton(
                    onPressed: onEdit,
                    tooltip: 'Editar',
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 19,
                      color: _indigoAccent,
                    ),
                  ),
                  IconButton(
                    onPressed: onReschedule,
                    tooltip: 'Reagendar',
                    icon: const Icon(
                      Icons.event_repeat_rounded,
                      size: 19,
                      color: _tealVibrant,
                    ),
                  ),
                ],
              ),
              Switch(
                value: slot.isEnabled,
                activeThumbColor: Colors.white,
                activeTrackColor: _tealVibrant,
                onChanged: onToggle,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
