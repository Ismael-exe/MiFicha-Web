import 'package:flutter/material.dart';
import 'package:mificha_web/core/theme/app_colors.dart';

class AgendaHeaderBanner extends StatelessWidget {
  const AgendaHeaderBanner({
    super.key,
    required this.isCompact,
    required this.titleFontSize,
    required this.bodyFontSize,
    required this.cardPadding,
    required this.isBusy,
    required this.onCreateSchedule,
  });

  final bool isCompact;
  final double titleFontSize;
  final double bodyFontSize;
  final double cardPadding;
  final bool isBusy;
  final VoidCallback onCreateSchedule;

  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _tealBright = Color(0xFF14B8A6);

  @override
  Widget build(BuildContext context) {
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
                  'Mi Agenda · Programación Médica',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: Color(0xFF99F6E4),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Horarios, Días y Cupos Médicos',
                  style: TextStyle(
                    fontSize: titleFontSize,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Define tu disponibilidad semanal y límite de fichas evitando traslapes horarios.',
                  style: TextStyle(
                    fontSize: bodyFontSize,
                    color: const Color(0xFFE2E8F0),
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            onPressed: isBusy ? null : onCreateSchedule,
            icon: const Icon(Icons.add_alarm_rounded, size: 19),
            label: const Text('Configurar Horario de Atención'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _tealBright,
              foregroundColor: AppColors.navyPrimary,
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 14 : 18,
                vertical: isCompact ? 12 : 14,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
              textStyle: TextStyle(
                fontSize: isCompact ? 13 : 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
