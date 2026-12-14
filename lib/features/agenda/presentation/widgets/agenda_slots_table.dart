import 'package:flutter/material.dart';
import 'package:mificha_web/core/theme/app_colors.dart';
import '../screen/doctor_agenda_screen.dart';

class AgendaSlotsTable extends StatelessWidget {
  const AgendaSlotsTable({
    super.key,
    required this.slots,
    required this.weekdayNames,
    required this.formatRange,
    required this.onEdit,
    required this.onReschedule,
    required this.onToggle,
  });

  final List<ScheduleSlot> slots;
  final Map<int, String> weekdayNames;
  final String Function(ScheduleSlot slot) formatRange;
  final ValueChanged<ScheduleSlot> onEdit;
  final ValueChanged<ScheduleSlot> onReschedule;
  final void Function(ScheduleSlot slot, bool enabled) onToggle;

  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _indigoAccent = Color(0xFF1D4ED8);
  static const Color _amberAccent = Color(0xFFD97706);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.navyPrimary.withValues(alpha: 0.1)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(
                    _tealVibrant.withValues(alpha: 0.08),
                  ),
                  columns: const [
                    DataColumn(
                      label: Text(
                        'Día',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    DataColumn(
                      label: Text(
                        'Turno',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    DataColumn(
                      label: Text(
                        'Rango Horario',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    DataColumn(
                      label: Text(
                        'Cupos (Fichas)',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    DataColumn(
                      label: Text(
                        'Estado',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    DataColumn(
                      label: Text(
                        'Acciones',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                  rows: slots.map((slot) {
                    final dayLabel =
                        weekdayNames[slot.weekday] ?? 'Día ${slot.weekday}';
                    final isMorning = slot.turno == 'MAÑANA';

                    return DataRow(
                      cells: [
                        DataCell(
                          Text(
                            dayLabel,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.navyPrimary,
                            ),
                          ),
                        ),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isMorning
                                  ? _tealVibrant.withValues(alpha: 0.12)
                                  : _indigoAccent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              slot.turno,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: isMorning ? _tealVibrant : _indigoAccent,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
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
                              formatRange(slot),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _indigoAccent,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            '${slot.maxSlots} fichas',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        DataCell(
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
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: slot.isEnabled ? _tealVibrant : _amberAccent,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                onPressed: () => onEdit(slot),
                                tooltip: 'Editar',
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 19,
                                  color: _indigoAccent,
                                ),
                              ),
                              IconButton(
                                onPressed: () => onReschedule(slot),
                                tooltip: 'Reagendar',
                                icon: const Icon(
                                  Icons.event_repeat_rounded,
                                  size: 19,
                                  color: _tealVibrant,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Switch(
                                value: slot.isEnabled,
                                activeThumbColor: Colors.white,
                                activeTrackColor: _tealVibrant,
                                onChanged: (value) => onToggle(slot, value),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
