import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// Ajusta estas rutas según tu estructura:
import '../../../../core/api_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../services/auth_service.dart';
import '../widgets/agenda_day_filter_bar.dart';
import '../widgets/agenda_header_banner.dart';
import '../widgets/agenda_slot_card.dart';
import '../widgets/agenda_slots_table.dart';
import '../widgets/schedule_form_dialog.dart';

class ScheduleSlot {
  static const int minutesPerToken = 15;

  static const Map<int, String> _weekdayToApi = {
    1: 'MONDAY',
    2: 'TUESDAY',
    3: 'WEDNESDAY',
    4: 'THURSDAY',
    5: 'FRIDAY',
    6: 'SATURDAY',
    7: 'SUNDAY',
  };

  final String? id;
  final bool isPersisted;
  final int weekday;
  final TimeOfDay startTime;
  final TimeOfDay endTime;
  final int maxSlots;
  final bool isEnabled;
  final String turno;
  final String? effectiveFrom;
  final String? effectiveUntil;

  const ScheduleSlot({
    this.id,
    this.isPersisted = false,
    required this.weekday,
    required this.startTime,
    required this.endTime,
    required this.maxSlots,
    this.isEnabled = true,
    required this.turno,
    this.effectiveFrom,
    this.effectiveUntil,
  });

  static String resolveTurno(TimeOfDay startTime, String? rawTurno) {
    final normalized = (rawTurno ?? '').trim().toUpperCase();
    if (normalized == 'MAÑANA' || normalized == 'MANANA') return 'MAÑANA';
    if (normalized == 'TARDE') return 'TARDE';
    return startTime.hour < 12 ? 'MAÑANA' : 'TARDE';
  }

  int get startMinutes => startTime.hour * 60 + startTime.minute;
  int get endMinutes => endTime.hour * 60 + endTime.minute;

  static int capacityForRange(TimeOfDay start, TimeOfDay end) {
    final duration = (end.hour - start.hour) * 60 + end.minute - start.minute;
    return duration > 0 ? duration ~/ minutesPerToken : 0;
  }

  static int limitTokens(int requested, TimeOfDay start, TimeOfDay end) {
    final capacity = capacityForRange(start, end);
    return requested > capacity ? capacity : requested;
  }

  static String _formatTimeForApi(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m:00';
  }

  Map<String, Object> toApiJson() {
    final scheduleId = id?.trim();
    final startDate = effectiveFrom?.trim();
    return {
      if (isPersisted && scheduleId != null && scheduleId.isNotEmpty)
        'id': scheduleId,
      'day_of_week': _weekdayToApi[weekday] ?? 'MONDAY',
      'start_time': _formatTimeForApi(startTime),
      'end_time': _formatTimeForApi(endTime),
      'turno': turno,
      'max_tokens': maxSlots,
      if (startDate != null && startDate.isNotEmpty) 'effective_from': startDate,
    };
  }

  bool hasEndedAt(DateTime instant) {
    final endDate = effectiveUntil?.trim().split('T').first;
    if (endDate == null || endDate.isEmpty) return false;

    // The backend changes the schedule's validity at hospital midnight (UTC-4).
    final endsAt = DateTime.tryParse('${endDate}T00:00:00-04:00');
    return endsAt != null && !instant.isBefore(endsAt);
  }

  ScheduleSlot copyWith({
    String? id,
    bool? isPersisted,
    int? weekday,
    TimeOfDay? startTime,
    TimeOfDay? endTime,
    int? maxSlots,
    bool? isEnabled,
    String? turno,
    String? effectiveFrom,
    String? effectiveUntil,
    bool clearEffectiveFrom = false,
  }) {
    final nextStart = startTime ?? this.startTime;
    return ScheduleSlot(
      id: id ?? this.id,
      isPersisted: isPersisted ?? this.isPersisted,
      weekday: weekday ?? this.weekday,
      startTime: nextStart,
      endTime: endTime ?? this.endTime,
      maxSlots: maxSlots ?? this.maxSlots,
      isEnabled: isEnabled ?? this.isEnabled,
      turno: turno ?? resolveTurno(nextStart, null),
      effectiveFrom: clearEffectiveFrom
          ? null
          : (effectiveFrom ?? this.effectiveFrom),
      effectiveUntil: effectiveUntil ?? this.effectiveUntil,
    );
  }
}

class DoctorAgendaScreen extends StatefulWidget {
  const DoctorAgendaScreen({
    super.key,
    this.doctorId,
    this.serviceId,
  });

  final String? doctorId;
  final String? serviceId;

  @override
  State<DoctorAgendaScreen> createState() => _DoctorAgendaScreenState();
}

class _DoctorAgendaScreenState extends State<DoctorAgendaScreen> {
  static const Color _canvasTint = Color(0xFFEAF2F5);
  static const Color _cardTint = Color(0xFFF4F9FB);
  static const Color _tealVibrant = Color(0xFF0F766E);

  static const Map<int, String> _weekdayNames = {
    1: 'Lunes',
    2: 'Martes',
    3: 'Miércoles',
    4: 'Jueves',
    5: 'Viernes',
    6: 'Sábado',
    7: 'Domingo',
  };

  int? _selectedDayFilter;
  bool _isLoading = false;
  bool _isSaving = false;
  String? _doctorId;
  String? _serviceId;
  final List<ScheduleSlot> _slots = [];

  @override
  void initState() {
    super.initState();
    _doctorId = widget.doctorId;
    _serviceId = widget.serviceId;
    _loadDoctorContextAndSchedules();
  }

  Uri _buildApiUri(String path, [Map<String, String>? query]) {
    final base = ApiConfig.baseUrl.trim();
    final cleanBase =
        base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final effectivePath =
        cleanBase.endsWith('/api/v1') && cleanPath.startsWith('/api/v1')
            ? cleanPath.substring('/api/v1'.length)
            : cleanPath;
    final uri = Uri.parse('$cleanBase$effectivePath');
    return query == null || query.isEmpty
        ? uri
        : uri.replace(queryParameters: query);
  }

  String? _extractJwtSub() {
    final token = AuthService.accessToken;
    if (token == null || token.isEmpty) return null;
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final normalized = base64Url.normalize(parts[1]);
      final payload = jsonDecode(utf8.decode(base64Url.decode(normalized)));
      if (payload is Map<String, dynamic>) {
        final v = payload['sub']?.toString().trim();
        if (v != null && v.isNotEmpty) return v;
      }
    } catch (_) {}
    return null;
  }

  int? _weekdayFromApi(String? raw) {
    switch (raw?.trim().toUpperCase()) {
      case 'MONDAY':
      case 'LUNES':
        return 1;
      case 'TUESDAY':
      case 'MARTES':
        return 2;
      case 'WEDNESDAY':
      case 'MIERCOLES':
      case 'MIÉRCOLES':
        return 3;
      case 'THURSDAY':
      case 'JUEVES':
        return 4;
      case 'FRIDAY':
      case 'VIERNES':
        return 5;
      case 'SATURDAY':
      case 'SABADO':
      case 'SÁBADO':
        return 6;
      case 'SUNDAY':
      case 'DOMINGO':
        return 7;
      default:
        return null;
    }
  }

  String _formatTime(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _formatDateYyyyMmDd(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  DateTime _nextMatchingWeekday(int weekday) {
    var d = DateTime.now();
    while (d.weekday != weekday) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  TimeOfDay? _parseTimeOfDay(dynamic raw) {
    if (raw == null) return null;
    final str = raw.toString().trim();
    if (str.isEmpty) return null;
    final timePart = str.contains('T') ? str.split('T').last : str;
    final clean = timePart.replaceAll('Z', '').split('.').first;
    final pieces = clean.split(':');
    if (pieces.length < 2) return null;
    final hour = int.tryParse(pieces[0]);
    final minute = int.tryParse(pieces[1]);
    if (hour == null || minute == null) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  String _extractApiError(
    http.Response response,
    String fallback, {
    bool includeStatus = false,
  }) {
    String withStatus(String message) => includeStatus
        ? 'HTTP ${response.statusCode} · $message'
        : message;

    try {
      final decoded = response.bodyBytes.isEmpty
          ? null
          : jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'];
        if (detail is Map<String, dynamic>) {
          final msg = _errorText(detail['message']);
          final date = _errorText(detail['target_date'] ?? detail['date']);
          final reason = _errorText(detail['reason']);
          final doctor = _errorText(detail['doctor_name'] ?? detail['doctor_id']);
          final block = _errorText(detail['schedule_id'] ?? detail['block_id']);
          final extras = <String>[
            if (date != null) 'Fecha: $date',
            if (reason == 'date_override') 'Ajuste puntual de fecha',
            if (includeStatus && reason != null && reason != 'date_override')
              'Motivo: $reason',
            if (includeStatus && doctor != null) 'Médico: $doctor',
            if (includeStatus && block != null) 'Bloque: $block',
          ];
          if (includeStatus && extras.isNotEmpty) {
            final message = msg ?? _errorText(decoded['message']) ?? fallback;
            return withStatus('$message (${extras.join(' · ')})');
          }
          if (msg != null) {
            return withStatus(extras.isEmpty ? msg : '$msg (${extras.join(' · ')})');
          }
        }
        if (detail is String && detail.isNotEmpty) return withStatus(detail);
        if (detail is List && detail.isNotEmpty) {
          final first = detail.first;
          if (first is Map<String, dynamic> && first['msg'] != null) {
            return withStatus(first['msg'].toString());
          }
        }
        final message = _errorText(decoded['message']);
        if (message != null) return withStatus(message);
      }
    } on FormatException {
      // Keep the HTTP status when the response is empty or is not JSON.
    }
    return includeStatus ? withStatus(fallback) : '$fallback (${response.statusCode})';
  }

  String? _errorText(Object? value) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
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

  Future<void> _loadDoctorContextAndSchedules() async {
    setState(() => _isLoading = true);
    try {
      final meUri = _buildApiUri('/api/v1/doctors/me');
      final meResponse = await http
          .get(meUri, headers: AuthService.authHeaders())
          .timeout(const Duration(seconds: 12));

      if (!mounted) return;

      if (meResponse.statusCode >= 200 &&
          meResponse.statusCode < 300 &&
          meResponse.body.isNotEmpty) {
        final decodedMe = jsonDecode(utf8.decode(meResponse.bodyBytes));
        if (decodedMe is Map<String, dynamic>) {
          final meDoctorId = decodedMe['doctor_id']?.toString().trim();
          final meServiceId = decodedMe['service_id']?.toString().trim();
          setState(() {
            if (_doctorId == null || _doctorId!.trim().isEmpty) {
              if (meDoctorId != null && meDoctorId.isNotEmpty) {
                _doctorId = meDoctorId;
              }
            }
            if (_serviceId == null || _serviceId!.trim().isEmpty) {
              if (meServiceId != null &&
                  meServiceId.isNotEmpty &&
                  meServiceId != 'null') {
                _serviceId = meServiceId;
              }
            }
          });
        }
      }

      if (_doctorId == null || _doctorId!.trim().isEmpty) {
        _doctorId = _extractJwtSub();
      }

      await _loadSchedules(showLoader: false);
    } catch (_) {
      if (!mounted) return;
      _doctorId ??= _extractJwtSub();
      await _loadSchedules(showLoader: false);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadSchedules({bool showLoader = true}) async {
    final docId = _doctorId?.trim() ?? '';
    if (docId.isEmpty) {
      _showSnack(
        'No se encontró doctor_id para consultar horarios.',
        isError: true,
      );
      return;
    }

    if (showLoader) setState(() => _isLoading = true);
    try {
      final uri = _buildApiUri('/api/v1/doctors/schedules/$docId');
      final response = await http
          .get(uri, headers: AuthService.authHeaders())
          .timeout(const Duration(seconds: 12));

      if (!mounted) return;

      if (response.statusCode < 200 || response.statusCode >= 300) {
        _showSnack(
          _extractApiError(response, 'No se pudieron cargar los horarios'),
          isError: true,
        );
        return;
      }

      final decoded = response.body.isNotEmpty
          ? jsonDecode(utf8.decode(response.bodyBytes))
          : null;
      if (decoded is! Map<String, dynamic>) return;

      final respServiceId = decoded['service_id']?.toString().trim();
      final rawList = decoded['schedules'];
      final parsed = <ScheduleSlot>[];

      if (rawList is List) {
        for (var i = 0; i < rawList.length; i++) {
          final item = rawList[i];
          if (item is! Map<String, dynamic>) continue;
          final weekday = _weekdayFromApi(item['day_of_week']?.toString());
          final start = _parseTimeOfDay(item['start_time']);
          final end = _parseTimeOfDay(item['end_time']);
          final maxSlots = (item['max_tokens'] as num?)?.toInt() ?? 0;

          if (weekday != null && start != null && end != null && maxSlots > 0) {
            final rawId = item['id']?.toString().trim();
            parsed.add(
              ScheduleSlot(
                id: (rawId != null && rawId.isNotEmpty) ? rawId : null,
                isPersisted: rawId != null && rawId.isNotEmpty,
                weekday: weekday,
                startTime: start,
                endTime: end,
                maxSlots: maxSlots,
                isEnabled: item['is_active'] is bool ? item['is_active'] : true,
                turno: ScheduleSlot.resolveTurno(
                  start,
                  item['turno']?.toString(),
                ),
                effectiveFrom: item['effective_from']?.toString(),
                effectiveUntil: item['effective_until']?.toString(),
              ),
            );
          }
        }
      }

      parsed.sort((a, b) {
        final byDay = a.weekday.compareTo(b.weekday);
        return byDay != 0 ? byDay : a.startMinutes.compareTo(b.startMinutes);
      });

      setState(() {
        if (respServiceId != null &&
            respServiceId.isNotEmpty &&
            respServiceId != 'null') {
          _serviceId = respServiceId;
        }
        _slots
          ..clear()
          ..addAll(parsed);
      });
    } catch (_) {
      if (!mounted) return;
      _showSnack('Error de conexión al cargar horarios.', isError: true);
    } finally {
      if (showLoader && mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _syncSchedules({
    required List<ScheduleSlot> slotsToSend,
    required String successMessage,
    bool isErrorToast = false,
  }) async {
    final docId = _doctorId?.trim() ?? '';
    final srvId = _serviceId?.trim() ?? '';

    if (docId.isEmpty) {
      _showSnack(
        'No se pudo obtener el doctor_id del médico autenticado.',
        isError: true,
      );
      return;
    }

    if (srvId.isEmpty || srvId == 'null') {
      _showSnack(
        'El médico aún no tiene una especialidad (service_id) asignada.',
        isError: true,
      );
      return;
    }

    if (slotsToSend.isEmpty) {
      _showSnack('No hay cambios de horario para enviar.', isError: true);
      return;
    }

    setState(() => _isSaving = true);
    try {
      final schedulesPayload = slotsToSend.map((slot) => slot.toApiJson()).toList();

      final uri = _buildApiUri('/api/v1/doctors/schedules');
      final response = await http
          .post(
            uri,
            headers: AuthService.authHeaders(),
            body: jsonEncode({
              'service_id': srvId,
              'doctor_id': docId,
              'schedules': schedulesPayload,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (!mounted) return;

      if (response.statusCode < 200 || response.statusCode >= 300) {
        _showSnack(
          _extractApiError(
            response,
            'No se pudo guardar la agenda',
            includeStatus: true,
          ),
          isError: true,
        );
        return;
      }

      await _loadSchedules(showLoader: false);
      _showSnack(successMessage, isError: isErrorToast);
    } catch (_) {
      if (!mounted) return;
      _showSnack('Error de conexión al guardar la agenda.', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _openRescheduleDialog(ScheduleSlot slot) async {
    final docId = _doctorId?.trim() ?? '';
    final srvId = _serviceId?.trim() ?? '';
    final scheduleId = slot.id?.trim() ?? '';

    if (scheduleId.isEmpty || !slot.isPersisted) {
      _showSnack(
        'Primero guarda el bloque horario para poder reagendar una fecha.',
        isError: true,
      );
      return;
    }

    if (docId.isEmpty || srvId.isEmpty || srvId == 'null') {
      _showSnack(
        'Falta doctor_id o service_id para consultar disponibilidad o reagendar.',
        isError: true,
      );
      return;
    }

    DateTime selectedDate = _nextMatchingWeekday(slot.weekday);
    bool loadingAvailability = false;
    bool submitting = false;
    String? availabilitySummary;
    String? errorMessage;
    Map<String, dynamic>? rescheduleResponse;

    Future<void> fetchAvailability(
      StateSetter setModalState,
      DateTime date,
    ) async {
      setModalState(() {
        loadingAvailability = true;
        availabilitySummary = null;
        errorMessage = null;
      });
      try {
        final uri = _buildApiUri(
          '/api/v1/doctors/schedules/$docId/availability',
          {
            'service_id': srvId,
            'target_date': _formatDateYyyyMmDd(date),
            'turno': slot.turno,
          },
        );
        final resp = await http
            .get(uri, headers: AuthService.authHeaders())
            .timeout(const Duration(seconds: 12));

        if (resp.statusCode >= 200 &&
            resp.statusCode < 300 &&
            resp.body.isNotEmpty) {
          final data = jsonDecode(utf8.decode(resp.bodyBytes));
          if (data is Map<String, dynamic>) {
            final blocks = (data['blocks'] as List<dynamic>? ?? const []);
            final match = blocks
                .whereType<Map<String, dynamic>>()
                .where((b) => b['schedule_id']?.toString() == scheduleId)
                .toList();
            if (match.isEmpty) {
              setModalState(() {
                availabilitySummary =
                    'No hay bloque habilitado o coincidente para esta fecha.';
              });
            } else {
              final b = match.first;
              final blocked = b['is_blocked'] == true;
              final active = b['active_tokens'] ?? 0;
              final max = b['max_tokens'] ?? slot.maxSlots;
              setModalState(() {
                availabilitySummary = blocked
                    ? 'Este bloque ya figura cerrado/bloqueado para la fecha elegida.'
                    : 'Fichas registradas en esta fecha: $active / $max';
              });
            }
          }
        } else {
          setModalState(() {
            errorMessage = _extractApiError(
              resp,
              'No se pudo consultar la disponibilidad de la fecha',
            );
          });
        }
      } catch (_) {
        setModalState(() {
          errorMessage = 'Error de conexión al consultar disponibilidad.';
        });
      } finally {
        setModalState(() => loadingAvailability = false);
      }
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: !submitting,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            if (!loadingAvailability &&
                availabilitySummary == null &&
                errorMessage == null &&
                rescheduleResponse == null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                fetchAvailability(setModalState, selectedDate);
              });
            }

            final tokensList =
                (rescheduleResponse?['tokens'] as List<dynamic>? ?? const [])
                    .whereType<Map<String, dynamic>>()
                    .toList();
            final rescheduledCount =
                (rescheduleResponse?['rescheduled_count'] as num?)?.toInt() ?? 0;

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(
                'Reagendar · ${_weekdayNames[slot.weekday] ?? ''} (${slot.turno})',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navyPrimary,
                ),
              ),
              content: SizedBox(
                width: 460,
                child: rescheduleResponse != null
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _tealVibrant.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _tealVibrant.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              'Bloque cerrado para ${rescheduleResponse?['target_date'] ?? ''}. '
                              'Fichas reagendadas: $rescheduledCount.',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _tealVibrant,
                              ),
                            ),
                          ),
                          if (tokensList.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 220),
                              child: ListView.separated(
                                shrinkWrap: true,
                                itemCount: tokensList.length,
                                separatorBuilder: (_, __) =>
                                    const Divider(height: 1),
                                itemBuilder: (_, i) {
                                  final t = tokensList[i];
                                  return ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                      'Ficha #${t['token_number'] ?? ''} · '
                                      '${t['target_date'] ?? ''} (${t['turno'] ?? ''})',
                                    ),
                                    subtitle: Text(
                                      'Estado: ${t['status'] ?? ''} · Reagendado: ${t['reagendado'] == true ? 'Sí' : 'No'}',
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Horario: ${_formatTime(slot.startTime)} – ${_formatTime(slot.endTime)} · '
                            'Cupos base: ${slot.maxSlots}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 14),
                          OutlinedButton.icon(
                            icon: const Icon(
                              Icons.calendar_today_rounded,
                              size: 18,
                            ),
                            label: Text(
                              'Fecha a cerrar/reagendar: ${_formatDateYyyyMmDd(selectedDate)}',
                            ),
                            onPressed: submitting
                                ? null
                                : () async {
                                    final now = DateTime.now();
                                    final initial = selectedDate.isBefore(now)
                                        ? now
                                        : selectedDate;
                                    final picked = await showDatePicker(
                                      context: ctx,
                                      initialDate: initial,
                                      firstDate: now,
                                      lastDate:
                                          now.add(const Duration(days: 90)),
                                    );
                                    if (picked != null) {
                                      setModalState(() => selectedDate = picked);
                                      await fetchAvailability(
                                        setModalState,
                                        picked,
                                      );
                                    }
                                  },
                          ),
                          const SizedBox(height: 10),
                          if (loadingAvailability)
                            const LinearProgressIndicator(color: _tealVibrant)
                          else if (availabilitySummary != null)
                            Text(
                              availabilitySummary!,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.slateText,
                              ),
                            ),
                          if (errorMessage != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.errorRed.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color:
                                      AppColors.errorRed.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                errorMessage!,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.errorRed,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
              actions: rescheduleResponse != null
                  ? [
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _tealVibrant,
                        ),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _loadSchedules(showLoader: false);
                          _showSnack(
                            'Reagendamiento completado ($rescheduledCount fichas).',
                          );
                        },
                        child: const Text('Aceptar'),
                      ),
                    ]
                  : [
                      TextButton(
                        onPressed: submitting ? null : () => Navigator.pop(ctx),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _tealVibrant,
                        ),
                        onPressed: submitting
                            ? null
                            : () async {
                                setModalState(() {
                                  submitting = true;
                                  errorMessage = null;
                                });
                                try {
                                  final uri = _buildApiUri(
                                    '/api/v1/doctors/schedules/$scheduleId/reschedule',
                                  );
                                  final resp = await http
                                      .post(
                                        uri,
                                        headers: AuthService.authHeaders(),
                                        body: jsonEncode({
                                          'target_date':
                                              _formatDateYyyyMmDd(selectedDate),
                                        }),
                                      )
                                      .timeout(const Duration(seconds: 20));

                                  if (resp.statusCode >= 200 &&
                                      resp.statusCode < 300) {
                                    final parsed = resp.body.isNotEmpty
                                        ? jsonDecode(utf8.decode(resp.bodyBytes))
                                        : <String, dynamic>{};
                                    setModalState(() {
                                      submitting = false;
                                      rescheduleResponse =
                                          parsed is Map<String, dynamic>
                                              ? parsed
                                              : <String, dynamic>{};
                                    });
                                  } else {
                                    setModalState(() {
                                      submitting = false;
                                      errorMessage = _extractApiError(
                                        resp,
                                        'No se pudo reagendar el bloque',
                                      );
                                    });
                                  }
                                } catch (_) {
                                  setModalState(() {
                                    submitting = false;
                                    errorMessage =
                                        'Error de conexión al reagendar el bloque.';
                                  });
                                }
                              },
                        child: submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Confirmar reagendamiento'),
                      ),
                    ],
            );
          },
        );
      },
    );
  }

  bool _hasOverlap({
    required int weekday,
    required int startMin,
    required int endMin,
    required String effectiveFrom,
    String? ignoreId,
  }) {
    for (final s in _slots) {
      if ((ignoreId != null && s.id == ignoreId) || s.weekday != weekday) {
        continue;
      }
      final currentDate = s.effectiveFrom?.trim().split('T').first ?? '';
      final sameDate = currentDate == effectiveFrom;
      if (sameDate && startMin < s.endMinutes && endMin > s.startMinutes) {
        return true;
      }
    }
    return false;
  }

  Future<void> _openScheduleDialog({ScheduleSlot? editing}) async {
    if (editing != null &&
        (!editing.isPersisted || (editing.id?.trim().isEmpty ?? true))) {
      _showSnack(
        'El horario no tiene un identificador. Actualiza la agenda antes de editarlo.',
        isError: true,
      );
      return;
    }

    final width = MediaQuery.sizeOf(context).width;
    final result = await showDialog<ScheduleFormResult>(
      context: context,
      builder: (_) => ScheduleFormDialog(
        editing: editing,
        weekdayNames: _weekdayNames,
        stackTimePickers: width < 440,
        formatTime: _formatTime,
        hasOverlap: _hasOverlap,
      ),
    );

    if (!mounted || result == null) return;
    if (editing?.hasEndedAt(DateTime.now()) == true) {
      await _loadSchedules();
      _showSnack(
        'La vigencia de este horario terminó. Edita su versión vigente.',
        isError: true,
      );
      return;
    }

    final changedSlots = <ScheduleSlot>[];
    if (editing != null) {
      final weekday = result.days.first;
      final effectiveFrom = weekday == editing.weekday ? result.effectiveFrom : null;
      changedSlots.add(
        editing.copyWith(
          weekday: weekday,
          startTime: result.startTime,
          endTime: result.endTime,
          maxSlots: result.maxSlots,
          turno: result.turno,
          effectiveFrom: effectiveFrom,
          clearEffectiveFrom: effectiveFrom == null,
        ),
      );
    } else {
      for (final day in result.days) {
        changedSlots.add(
          ScheduleSlot(
            id: null,
            isPersisted: false,
            weekday: day,
            startTime: result.startTime,
            endTime: result.endTime,
            maxSlots: result.maxSlots,
            isEnabled: true,
            turno: result.turno,
            effectiveFrom: result.effectiveFrom,
          ),
        );
      }
    }

    await _syncSchedules(
      slotsToSend: changedSlots,
      successMessage: editing == null
          ? 'Agenda configurada y guardada exitosamente.'
          : 'Horario actualizado correctamente.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isCompact = width < 600;
    final useCards = width < 760;
    final outerPadding = isCompact ? 14.0 : (width < 900 ? 20.0 : 26.0);
    final sectionGap = isCompact ? 14.0 : (width < 900 ? 16.0 : 18.0);
    final cardPadding = isCompact ? 16.0 : (width < 900 ? 20.0 : 22.0);
    final titleFontSize = isCompact ? 18.0 : (width < 900 ? 20.0 : 22.0);
    final bodyFontSize = isCompact ? 12.5 : (width < 900 ? 13.0 : 13.5);

    final now = DateTime.now();
    final selectedDay = _selectedDayFilter;
    final visibleSlots = _slots.where((slot) {
      return !slot.hasEndedAt(now) &&
          (selectedDay == null || slot.weekday == selectedDay);
    }).toList();

    return Container(
      color: _canvasTint,
      padding: EdgeInsets.all(outerPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AgendaHeaderBanner(
            isCompact: isCompact,
            titleFontSize: titleFontSize,
            bodyFontSize: bodyFontSize,
            cardPadding: cardPadding,
            isBusy: _isLoading || _isSaving,
            onCreateSchedule: () => _openScheduleDialog(),
          ),
          SizedBox(height: sectionGap),
          AgendaDayFilterBar(
            isCompact: isCompact,
            weekdayNames: _weekdayNames,
            selectedDay: _selectedDayFilter,
            onSelectDay: (day) => setState(() => _selectedDayFilter = day),
          ),
          SizedBox(height: sectionGap),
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
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: _tealVibrant),
                    )
                  : visibleSlots.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(
                              'No hay horarios configurados para el filtro seleccionado.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.slateText,
                              ),
                            ),
                          ),
                        )
                      : useCards
                          ? ListView.separated(
                              padding: const EdgeInsets.all(14),
                              itemCount: visibleSlots.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (_, index) {
                                final slot = visibleSlots[index];
                                return AgendaSlotCard(
                                  slot: slot,
                                  dayName: _weekdayNames[slot.weekday] ?? '',
                                  rangeText:
                                      '${_formatTime(slot.startTime)} – ${_formatTime(slot.endTime)}',
                                  onEdit: () =>
                                      _openScheduleDialog(editing: slot),
                                  onReschedule: () =>
                                      _openRescheduleDialog(slot),
                                  onToggle: (v) => _syncSchedules(
                                    slotsToSend: [slot.copyWith(isEnabled: v)],
                                    successMessage: v
                                        ? 'Bloque habilitado.'
                                        : 'Bloque pausado.',
                                  ),
                                );
                              },
                            )
                          : SingleChildScrollView(
                              padding: const EdgeInsets.all(16),
                              child: AgendaSlotsTable(
                                slots: visibleSlots,
                                weekdayNames: _weekdayNames,
                                formatRange: (slot) =>
                                    '${_formatTime(slot.startTime)} – ${_formatTime(slot.endTime)}',
                                onEdit: (slot) =>
                                    _openScheduleDialog(editing: slot),
                                onReschedule: (slot) =>
                                    _openRescheduleDialog(slot),
                                onToggle: (slot, v) => _syncSchedules(
                                  slotsToSend: [slot.copyWith(isEnabled: v)],
                                  successMessage: v
                                      ? 'Bloque habilitado.'
                                      : 'Bloque pausado.',
                                ),
                              ),
                            ),
            ),
          ),
        ],
      ),
    );
  }
}
