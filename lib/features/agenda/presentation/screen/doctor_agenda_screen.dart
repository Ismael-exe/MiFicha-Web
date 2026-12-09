import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import 'dart:math' as math;

class ScheduleSlot {
  final String id;
  final int weekday; // 1 = Lunes ... 7 = Domingo
  final TimeOfDay startTime;
  final TimeOfDay endTime;
  final int maxSlots;
  final bool isEnabled;

  const ScheduleSlot({
    required this.id,
    required this.weekday,
    required this.startTime,
    required this.endTime,
    required this.maxSlots,
    this.isEnabled = true,
  });

  int get startMinutes => startTime.hour * 60 + startTime.minute;
  int get endMinutes => endTime.hour * 60 + endTime.minute;

  ScheduleSlot copyWith({
    String? id,
    int? weekday,
    TimeOfDay? startTime,
    TimeOfDay? endTime,
    int? maxSlots,
    bool? isEnabled,
  }) {
    return ScheduleSlot(
      id: id ?? this.id,
      weekday: weekday ?? this.weekday,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      maxSlots: maxSlots ?? this.maxSlots,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }
}

class _AgendaResponsiveSpec {
  final double screenWidth;
  final double outerPadding;
  final double sectionGap;
  final double cardPadding;
  final double titleFontSize;
  final double bodyFontSize;

  const _AgendaResponsiveSpec._({
    required this.screenWidth,
    required this.outerPadding,
    required this.sectionGap,
    required this.cardPadding,
    required this.titleFontSize,
    required this.bodyFontSize,
  });

  factory _AgendaResponsiveSpec.fromWidth(double width) {
    if (width < 600) {
      return _AgendaResponsiveSpec._(
        screenWidth: width,
        outerPadding: 14,
        sectionGap: 14,
        cardPadding: 16,
        titleFontSize: 18,
        bodyFontSize: 12.5,
      );
    }
    if (width < 900) {
      return _AgendaResponsiveSpec._(
        screenWidth: width,
        outerPadding: 20,
        sectionGap: 16,
        cardPadding: 20,
        titleFontSize: 20,
        bodyFontSize: 13,
      );
    }
    return _AgendaResponsiveSpec._(
      screenWidth: width,
      outerPadding: 26,
      sectionGap: 18,
      cardPadding: 22,
      titleFontSize: 22,
      bodyFontSize: 13.5,
    );
  }

  bool get isCompact => screenWidth < 600;
  bool get useCardsForSlots => screenWidth < 760;
  bool get stackTimePickers => screenWidth < 440;
}

class DoctorAgendaScreen extends StatefulWidget {
  const DoctorAgendaScreen({super.key});

  @override
  State<DoctorAgendaScreen> createState() => _DoctorAgendaScreenState();
}

class _DoctorAgendaScreenState extends State<DoctorAgendaScreen> {
  static const Map<int, String> _weekdayNames = {
    1: 'Lunes',
    2: 'Martes',
    3: 'Miércoles',
    4: 'Jueves',
    5: 'Viernes',
    6: 'Sábado',
    7: 'Domingo',
  };

  // Paleta viva y con contraste sobre AppColors
  static const Color _canvasTint = Color(0xFFEAF2F5);
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _tealBright = Color(0xFF14B8A6);
  static const Color _indigoAccent = Color(0xFF1D4ED8);
  static const Color _amberAccent = Color(0xFFD97706);

  int? _selectedDayFilter; // null = Todos los días

  // TODO [BACKEND]: Cargar franjas horarias del médico desde GET /api/v1/doctors/me/agenda
  final List<ScheduleSlot> _slots = [
    const ScheduleSlot(
      id: 'slot-1',
      weekday: 1,
      startTime: TimeOfDay(hour: 8, minute: 0),
      endTime: TimeOfDay(hour: 12, minute: 0),
      maxSlots: 20,
      isEnabled: true,
    ),
    const ScheduleSlot(
      id: 'slot-2',
      weekday: 3,
      startTime: TimeOfDay(hour: 8, minute: 0),
      endTime: TimeOfDay(hour: 12, minute: 0),
      maxSlots: 20,
      isEnabled: true,
    ),
    const ScheduleSlot(
      id: 'slot-3',
      weekday: 5,
      startTime: TimeOfDay(hour: 14, minute: 0),
      endTime: TimeOfDay(hour: 18, minute: 0),
      maxSlots: 15,
      isEnabled: true,
    ),
  ];

  String _formatTime(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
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

  bool _hasOverlap({
    required int weekday,
    required int startMin,
    required int endMin,
    String? ignoreId,
  }) {
    for (final s in _slots) {
      if (s.id == ignoreId) continue;
      if (s.weekday != weekday) continue;
      if (startMin < s.endMinutes && endMin > s.startMinutes) {
        return true;
      }
    }
    return false;
  }

  Future<void> _openScheduleDialog({ScheduleSlot? editing}) async {
    final Set<int> chosenDays = editing != null ? {editing.weekday} : {1, 3};
    TimeOfDay start = editing?.startTime ?? const TimeOfDay(hour: 8, minute: 0);
    TimeOfDay end = editing?.endTime ?? const TimeOfDay(hour: 12, minute: 0);
    final slotsCtrl = TextEditingController(
      text: (editing?.maxSlots ?? 20).toString(),
    );
    final formKey = GlobalKey<FormState>();
    String? errorBanner;
    final spec = _AgendaResponsiveSpec.fromWidth(
      MediaQuery.sizeOf(context).width,
    );

    Future<void> pickTime(
      BuildContext ctx,
      StateSetter setModalState,
      bool isStart,
    ) async {
      final picked = await showTimePicker(
        context: ctx,
        initialTime: isStart ? start : end,
      );
      if (picked != null) {
        setModalState(() {
          if (isStart) {
            start = picked;
          } else {
            end = picked;
          }
          errorBanner = null;
        });
      }
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final startPicker = _AnimatedBounceButton(
              onTap: () => pickTime(context, setModalState, true),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _indigoAccent.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.access_time_rounded,
                      size: 18,
                      color: _indigoAccent,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Inicio: ${_formatTime(start)}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.navyPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );

            final endPicker = _AnimatedBounceButton(
              onTap: () => pickTime(context, setModalState, false),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _indigoAccent.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 18,
                      color: _indigoAccent,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Fin: ${_formatTime(end)}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.navyPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );

            return AlertDialog(
              backgroundColor: _cardTint,
              insetPadding: EdgeInsets.symmetric(
                horizontal: spec.isCompact ? 16 : 28,
                vertical: 24,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: _tealBright.withValues(alpha: 0.35)),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _tealVibrant.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.calendar_month_rounded,
                      color: _tealVibrant,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      editing == null
                          ? 'Configurar Horario de Atención'
                          : 'Editar Bloque Horario',
                      style: TextStyle(
                        fontSize: spec.isCompact ? 16 : 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navyPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Días de atención',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navyPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _weekdayNames.entries.map((entry) {
                            final selected = chosenDays.contains(entry.key);
                            return ChoiceChip(
                              label: Text(entry.value),
                              selected: selected,
                              selectedColor: _tealVibrant,
                              backgroundColor: AppColors.surfaceWhite,
                              labelStyle: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? Colors.white
                                    : AppColors.navyPrimary,
                              ),
                              side: BorderSide(
                                color: selected
                                    ? _tealVibrant
                                    : AppColors.borderSubtle,
                              ),
                              onSelected: (val) {
                                setModalState(() {
                                  errorBanner = null;
                                  if (editing != null) {
                                    chosenDays
                                      ..clear()
                                      ..add(entry.key);
                                  } else {
                                    if (val) {
                                      chosenDays.add(entry.key);
                                    } else if (chosenDays.length > 1) {
                                      chosenDays.remove(entry.key);
                                    }
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                        if (spec.stackTimePickers) ...[
                          startPicker,
                          const SizedBox(height: 10),
                          endPicker,
                        ] else
                          Row(
                            children: [
                              Expanded(child: startPicker),
                              const SizedBox(width: 12),
                              Expanded(child: endPicker),
                            ],
                          ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: slotsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: AppColors.surfaceWhite,
                            labelText: 'Cupos máximos (número de fichas)',
                            hintText: 'Ej. 20',
                            prefixIcon: const Icon(
                              Icons.confirmation_number_outlined,
                              color: _tealVibrant,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: _tealVibrant,
                                width: 1.8,
                              ),
                            ),
                          ),
                          validator: (v) {
                            final n = int.tryParse(v?.trim() ?? '');
                            if (n == null || n <= 0 || n > 200) {
                              return 'Ingresa un número de cupos válido (1 a 200)';
                            }
                            return null;
                          },
                        ),
                        if (errorBanner != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: AppColors.errorRed.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color:
                                    AppColors.errorRed.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Text(
                              errorBanner!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.errorRed,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text(
                    'Cancelar',
                    style: TextStyle(
                      color: AppColors.slateText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _AnimatedBounceButton(
                  onTap: () {
                    if (!formKey.currentState!.validate()) return;
                    if (chosenDays.isEmpty) {
                      setModalState(
                        () => errorBanner = 'Selecciona al menos un día.',
                      );
                      return;
                    }
                    final startMin = start.hour * 60 + start.minute;
                    final endMin = end.hour * 60 + end.minute;
                    if (endMin <= startMin) {
                      setModalState(
                        () => errorBanner =
                            'La hora de fin debe ser posterior a la hora de inicio.',
                      );
                      return;
                    }
                    for (final day in chosenDays) {
                      if (_hasOverlap(
                        weekday: day,
                        startMin: startMin,
                        endMin: endMin,
                        ignoreId: editing?.id,
                      )) {
                        setModalState(
                          () => errorBanner =
                              'El rango ${_formatTime(start)} - ${_formatTime(end)} se traslapa con otro horario en ${_weekdayNames[day]}.',
                        );
                        return;
                      }
                    }
                    Navigator.pop(dialogContext, true);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [_tealVibrant, _tealBright],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      editing == null ? 'Guardar Agenda' : 'Actualizar',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved != true) return;

    final maxCupos = int.parse(slotsCtrl.text.trim());

    setState(() {
      if (editing != null) {
        // TODO [BACKEND]: PUT /api/v1/doctors/me/agenda/${editing.id}
        final idx = _slots.indexWhere((s) => s.id == editing.id);
        if (idx != -1) {
          _slots[idx] = editing.copyWith(
            weekday: chosenDays.first,
            startTime: start,
            endTime: end,
            maxSlots: maxCupos,
          );
        }
      } else {
        // TODO [BACKEND]: POST /api/v1/doctors/me/agenda en PostgreSQL
        int offset = 0;
        for (final day in chosenDays) {
          _slots.add(
            ScheduleSlot(
              id: 'slot-${DateTime.now().millisecondsSinceEpoch}-$offset',
              weekday: day,
              startTime: start,
              endTime: end,
              maxSlots: maxCupos,
              isEnabled: true,
            ),
          );
          offset++;
        }
        _slots.sort((a, b) {
          final byDay = a.weekday.compareTo(b.weekday);
          return byDay != 0 ? byDay : a.startMinutes.compareTo(b.startMinutes);
        });
      }
    });

    _showSnack(
      editing == null
          ? 'Agenda configurada y habilitada exitosamente.'
          : 'Horario actualizado correctamente.',
    );
  }

  void _toggleSlot(ScheduleSlot slot, bool enabled) {
    // TODO [BACKEND]: PATCH /api/v1/doctors/me/agenda/${slot.id}
    setState(() {
      final idx = _slots.indexWhere((s) => s.id == slot.id);
      if (idx != -1) {
        _slots[idx] = slot.copyWith(isEnabled: enabled);
      }
    });
  }

  void _deleteSlot(ScheduleSlot slot) {
    // TODO [BACKEND]: DELETE /api/v1/doctors/me/agenda/${slot.id}
    setState(() {
      _slots.removeWhere((s) => s.id == slot.id);
    });
    _showSnack('Bloque horario eliminado.', isError: true);
  }

  Widget _buildHeaderBanner(_AgendaResponsiveSpec spec) {
    final ctaButton = _AnimatedBounceButton(
      onTap: () => _openScheduleDialog(),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: spec.isCompact ? 14 : 18,
          vertical: spec.isCompact ? 12 : 14,
        ),
        decoration: BoxDecoration(
          color: _tealBright,
          borderRadius: BorderRadius.circular(11),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: spec.isCompact ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.add_alarm_rounded,
              size: 19,
              color: AppColors.navyPrimary,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Configurar Horario de Atención',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: spec.isCompact ? 13 : 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navyPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Container(
      padding: EdgeInsets.all(spec.cardPadding),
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
                    fontSize: spec.titleFontSize,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Define tu disponibilidad semanal y límite de fichas evitando traslapes horarios.',
                  style: TextStyle(
                    fontSize: spec.bodyFontSize,
                    color: const Color(0xFFE2E8F0),
                  ),
                ),
              ],
            ),
          ),
          ctaButton,
        ],
      ),
    );
  }

  Widget _buildDayFilterBar(_AgendaResponsiveSpec spec) {
    final filterItems = <Widget>[
      const Padding(
        padding: EdgeInsets.only(right: 6),
        child: Text(
          'Filtrar día:',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AppColors.navyPrimary,
          ),
        ),
      ),
      _FilterPillButton(
        label: 'Todos los días',
        selected: _selectedDayFilter == null,
        onTap: () => setState(() => _selectedDayFilter = null),
      ),
      ..._weekdayNames.entries.map(
        (e) => _FilterPillButton(
          label: e.value,
          selected: _selectedDayFilter == e.key,
          onTap: () => setState(() => _selectedDayFilter = e.key),
        ),
      ),
    ];

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spec.isCompact ? 12 : 14,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: _cardTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _tealVibrant.withValues(alpha: 0.22)),
      ),
      child: spec.isCompact
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: filterItems
                    .map(
                      (w) => Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: w,
                      ),
                    )
                    .toList(),
              ),
            )
          : Wrap(
              spacing: 7,
              runSpacing: 7,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: filterItems,
            ),
    );
  }

  Widget _buildSlotMobileCard(ScheduleSlot slot) {
    final dayName = _weekdayNames[slot.weekday] ?? '';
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
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _indigoAccent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${_formatTime(slot.startTime)} – ${_formatTime(slot.endTime)}',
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
                  _AnimatedBounceButton(
                    onTap: () => _openScheduleDialog(editing: slot),
                    child: Container(
                      padding: const EdgeInsets.all(8),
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
                  const SizedBox(width: 8),
                  _AnimatedBounceButton(
                    onTap: () => _deleteSlot(slot),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.errorRed.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: AppColors.errorRed,
                      ),
                    ),
                  ),
                ],
              ),
              Switch(
                value: slot.isEnabled,
                activeThumbColor: Colors.white,
                activeTrackColor: _tealVibrant,
                onChanged: (v) => _toggleSlot(slot, v),
              ),
            ],
          ),
        ],
      ),
    );
  }

 Widget _buildSlotsDataTable(List<ScheduleSlot> visibleSlots) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth =
            (constraints.maxWidth - 32).clamp(0.0, double.infinity);
        final tableMinWidth = math.max(availableWidth, 720.0);
        final isWideTable = tableMinWidth >= 900;
        final colSpacing = isWideTable ? 36.0 : 22.0;
        final horizMargin = isWideTable ? 24.0 : 16.0;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: tableMinWidth),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _tealVibrant.withValues(alpha: 0.16),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: DataTable(
                  columnSpacing: colSpacing,
                  horizontalMargin: horizMargin,
                  headingRowHeight: 48,
                  dataRowMinHeight: 56,
                  dataRowMaxHeight: 62,
                  dividerThickness: 0.8,
                  headingRowColor: WidgetStateProperty.all(
                    _tealVibrant.withValues(alpha: 0.09),
                  ),
                  headingTextStyle: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    letterSpacing: 0.2,
                    color: AppColors.navyPrimary,
                  ),
                  dataRowColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.hovered)
                        ? _tealBright.withValues(alpha: 0.08)
                        : AppColors.surfaceWhite.withValues(alpha: 0.85),
                  ),
                  columns: const [
                    DataColumn(label: Text('Día')),
                    DataColumn(label: Text('Rango Horario')),
                    DataColumn(label: Text('Cupos (Fichas)')),
                    DataColumn(label: Text('Estado')),
                    DataColumn(label: Text('Acciones')),
                  ],
                  rows: visibleSlots.map((slot) {
                    final dayName = _weekdayNames[slot.weekday] ?? '';
                    return DataRow(
                      cells: [
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: slot.isEnabled
                                      ? _tealBright
                                      : _amberAccent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                dayName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.navyPrimary,
                                ),
                              ),
                            ],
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
                              '${_formatTime(slot.startTime)} – ${_formatTime(slot.endTime)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _indigoAccent,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            '${slot.maxSlots} fichas',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.navyPrimary,
                            ),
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
                                color: slot.isEnabled
                                    ? _tealVibrant
                                    : _amberAccent,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _AnimatedBounceButton(
                                onTap: () => _openScheduleDialog(editing: slot),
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
                              _AnimatedBounceButton(
                                onTap: () => _deleteSlot(slot),
                                child: Container(
                                  padding: const EdgeInsets.all(7),
                                  decoration: BoxDecoration(
                                    color:
                                        AppColors.errorRed.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: AppColors.errorRed,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Switch(
                                value: slot.isEnabled,
                                activeThumbColor: Colors.white,
                                activeTrackColor: _tealVibrant,
                                onChanged: (v) => _toggleSlot(slot, v),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
  @override
  Widget build(BuildContext context) {
    final visibleSlots = _selectedDayFilter == null
        ? _slots
        : _slots.where((s) => s.weekday == _selectedDayFilter).toList();
    final spec = _AgendaResponsiveSpec.fromWidth(
      MediaQuery.sizeOf(context).width,
    );

    return Container(
      color: _canvasTint,
      padding: EdgeInsets.all(spec.outerPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeaderBanner(spec),
          SizedBox(height: spec.sectionGap),
          _buildDayFilterBar(spec),
          SizedBox(height: spec.sectionGap),
          Expanded(
            child: Container(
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
              child: visibleSlots.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 38,
                              color: _tealVibrant.withValues(alpha: 0.7),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'No hay horarios configurados para el filtro seleccionado.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.slateText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : spec.useCardsForSlots
                      ? ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: visibleSlots.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, index) =>
                              _buildSlotMobileCard(visibleSlots[index]),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: _buildSlotsDataTable(visibleSlots),
                        ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPillButton extends StatefulWidget {
  const _FilterPillButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_FilterPillButton> createState() => _FilterPillButtonState();
}

class _FilterPillButtonState extends State<_FilterPillButton> {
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

class _AnimatedBounceButton extends StatefulWidget {
  const _AnimatedBounceButton({
    required this.onTap,
    required this.child,
  });

  final VoidCallback onTap;
  final Widget child;

  @override
  State<_AnimatedBounceButton> createState() => _AnimatedBounceButtonState();
}

class _AnimatedBounceButtonState extends State<_AnimatedBounceButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scale = _pressed ? 0.96 : (_hovered ? 1.025 : 1.0);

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
          scale: scale,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}