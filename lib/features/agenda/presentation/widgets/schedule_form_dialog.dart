import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import '../screen/doctor_agenda_screen.dart';

class ScheduleFormResult {
  const ScheduleFormResult({
    required this.days,
    required this.startTime,
    required this.endTime,
    required this.maxSlots,
    required this.turno,
    required this.effectiveFrom,
  });

  final Set<int> days;
  final TimeOfDay startTime;
  final TimeOfDay endTime;
  final int maxSlots;
  final String turno;
  final String effectiveFrom;
}

class ScheduleFormDialog extends StatefulWidget {
  const ScheduleFormDialog({
    super.key,
    required this.editing,
    required this.weekdayNames,
    required this.stackTimePickers,
    required this.formatTime,
    required this.hasOverlap,
  });

  final ScheduleSlot? editing;
  final Map<int, String> weekdayNames;
  final bool stackTimePickers;
  final String Function(TimeOfDay) formatTime;
  final bool Function({
    required int weekday,
    required int startMin,
    required int endMin,
    required String effectiveFrom,
    String? ignoreId,
  }) hasOverlap;

  @override
  State<ScheduleFormDialog> createState() => _ScheduleFormDialogState();
}

class _ScheduleFormDialogState extends State<ScheduleFormDialog> {
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);
  static const Color _tealBright = Color(0xFF14B8A6);
  static const Color _indigoAccent = Color(0xFF1D4ED8);

  final _formKey = GlobalKey<FormState>();
  late final Set<int> _chosenDays;
  late TimeOfDay _start;
  late TimeOfDay _end;
  late String _turno;
  late DateTime _effectiveDate;
  late final TextEditingController _slotsCtrl;
  String? _errorBanner;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    if (widget.editing != null) {
      _chosenDays = {widget.editing!.weekday};
      _start = widget.editing!.startTime;
      _end = widget.editing!.endTime;
      _turno = ScheduleSlot.resolveTurno(_start, widget.editing!.turno);
      _effectiveDate =
          _parseDateYyyyMmDd(widget.editing!.effectiveFrom) ??
          _nextDateForWeekday(today, widget.editing!.weekday);
    } else {
      final defaultDay = today.weekday;
      _chosenDays = {defaultDay};
      _start = const TimeOfDay(hour: 14, minute: 0);
      _end = const TimeOfDay(hour: 18, minute: 0);
      _turno = 'TARDE';
      _effectiveDate = today;
    }

    _slotsCtrl = TextEditingController(
      text: (widget.editing?.maxSlots ?? 10).toString(),
    );
  }

  @override
  void dispose() {
    _slotsCtrl.dispose();
    super.dispose();
  }

  DateTime _nextDateForWeekday(DateTime fromDate, int weekday) {
    var d = DateTime(fromDate.year, fromDate.month, fromDate.day);
    while (d.weekday != weekday) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  DateTime? _parseDateYyyyMmDd(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final clean = raw.trim().split('T').first;
    final parts = clean.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  String _formatDateYyyyMmDd(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  Future<void> _pickTime(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _start : _end,
    );
    if (picked != null && mounted) {
      setState(() {
        if (isStart) {
          _start = picked;
          if (widget.editing == null) {
            _turno = _start.hour < 12 ? 'MAÑANA' : 'TARDE';
          }
        } else {
          _end = picked;
        }
        _errorBanner = null;
      });
    }
  }

  Future<void> _pickEffectiveDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initial = !_effectiveDate.isBefore(today) ? _effectiveDate : today;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: today.add(const Duration(days: 180)),
    );
    if (picked != null && mounted) {
      final clean = DateTime(picked.year, picked.month, picked.day);
      setState(() {
        _effectiveDate = clean;
        _chosenDays
          ..clear()
          ..add(clean.weekday);
        _errorBanner = null;
      });
    }
  }

  void _applyTurnoDefaults(String nextTurno) {
    setState(() {
      _turno = nextTurno;
      _errorBanner = null;
      if (nextTurno == 'MAÑANA' && _start.hour >= 12) {
        _start = const TimeOfDay(hour: 8, minute: 0);
        _end = const TimeOfDay(hour: 12, minute: 0);
      } else if (nextTurno == 'TARDE' && _start.hour < 12) {
        _start = const TimeOfDay(hour: 14, minute: 0);
        _end = const TimeOfDay(hour: 18, minute: 0);
      }
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    if (_chosenDays.isEmpty) {
      setState(() => _errorBanner = 'Selecciona al menos un día de atención.');
      return;
    }

    final startMin = _start.hour * 60 + _start.minute;
    final endMin = _end.hour * 60 + _end.minute;
    const noonMin = 12 * 60;

    if (endMin <= startMin) {
      setState(
        () => _errorBanner =
            'La hora de fin debe ser posterior a la hora de inicio.',
      );
      return;
    }

    if (_turno == 'MAÑANA' && (startMin >= noonMin || endMin > noonMin)) {
      setState(
        () => _errorBanner =
            'El turno MAÑANA debe iniciar antes de las 12:00 y terminar como máximo a las 12:00.',
      );
      return;
    }

    if (_turno == 'TARDE' && startMin < noonMin) {
      setState(
        () => _errorBanner =
            'El turno TARDE debe iniciar desde las 12:00 en adelante.',
      );
      return;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    for (final day in _chosenDays) {
      final dateForDay = _chosenDays.length == 1 && _effectiveDate.weekday == day
          ? _effectiveDate
          : _nextDateForWeekday(today, day);
      final formattedDate = _formatDateYyyyMmDd(dateForDay);

      if (widget.hasOverlap(
        weekday: day,
        startMin: startMin,
        endMin: endMin,
        effectiveFrom: formattedDate,
        ignoreId: widget.editing?.id,
      )) {
        setState(
          () => _errorBanner =
              'Ya existe un bloque con esa misma fecha de inicio ($formattedDate) y rango (${widget.formatTime(_start)} - ${widget.formatTime(_end)}).',
        );
        return;
      }
    }

    Navigator.pop(
      context,
      ScheduleFormResult(
        days: _chosenDays,
        startTime: _start,
        endTime: _end,
        maxSlots: int.parse(_slotsCtrl.text.trim()),
        turno: _turno,
        effectiveFrom: _formatDateYyyyMmDd(_effectiveDate),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final startBtn = OutlinedButton.icon(
      onPressed: () => _pickTime(true),
      icon: const Icon(Icons.access_time_rounded, color: _indigoAccent),
      label: Text('Inicio: ${widget.formatTime(_start)}'),
    );

    final endBtn = OutlinedButton.icon(
      onPressed: () => _pickTime(false),
      icon: const Icon(Icons.schedule_rounded, color: _indigoAccent),
      label: Text('Fin: ${widget.formatTime(_end)}'),
    );

    return AlertDialog(
      backgroundColor: _cardTint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: _tealBright.withValues(alpha: 0.35)),
      ),
      title: Text(
        widget.editing == null
            ? 'Configurar Horario de Atención'
            : 'Editar Bloque Horario',
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          color: AppColors.navyPrimary,
        ),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Días de atención (se repite cada semana)',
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
                  children: widget.weekdayNames.entries.map((entry) {
                    final selected = _chosenDays.contains(entry.key);
                    return ChoiceChip(
                      label: Text(entry.value),
                      selected: selected,
                      selectedColor: _tealVibrant,
                      backgroundColor: AppColors.surfaceWhite,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : AppColors.navyPrimary,
                      ),
                      onSelected: (val) {
                        if (!val) return;
                        final now = DateTime.now();
                        final today = DateTime(now.year, now.month, now.day);
                        setState(() {
                          _errorBanner = null;
                          _chosenDays
                            ..clear()
                            ..add(entry.key);
                          _effectiveDate = _nextDateForWeekday(today, entry.key);
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Turno',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navyPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: ['MAÑANA', 'TARDE'].map((t) {
                    final selected = _turno == t;
                    return ChoiceChip(
                      label: Text(t),
                      selected: selected,
                      selectedColor: _indigoAccent,
                      backgroundColor: AppColors.surfaceWhite,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : AppColors.navyPrimary,
                      ),
                      onSelected: (val) {
                        if (!val) return;
                        _applyTurnoDefaults(t);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                if (widget.stackTimePickers) ...[
                  startBtn,
                  const SizedBox(height: 10),
                  endBtn,
                ] else
                  Row(
                    children: [
                      Expanded(child: startBtn),
                      const SizedBox(width: 12),
                      Expanded(child: endBtn),
                    ],
                  ),
                const SizedBox(height: 16),
                const Text(
                  'Comienza a repetirse desde',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navyPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Aplica desde esta fecha y se repite todas las semanas en el día elegido.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.slateText,
                  ),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: _pickEffectiveDate,
                  icon: const Icon(
                    Icons.calendar_today_rounded,
                    color: _tealVibrant,
                  ),
                  label: Text(
                    'Desde: ${_formatDateYyyyMmDd(_effectiveDate)} (${widget.weekdayNames[_effectiveDate.weekday] ?? ''})',
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _slotsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: AppColors.surfaceWhite,
                    labelText: 'Cupos máximos (número de fichas)',
                    prefixIcon: const Icon(
                      Icons.confirmation_number_outlined,
                      color: _tealVibrant,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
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
                if (_errorBanner != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: AppColors.errorRed.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.errorRed.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      _errorBanner!,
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
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: _tealVibrant,
            foregroundColor: Colors.white,
          ),
          child: Text(widget.editing == null ? 'Guardar Agenda' : 'Actualizar'),
        ),
      ],
    );
  }
}