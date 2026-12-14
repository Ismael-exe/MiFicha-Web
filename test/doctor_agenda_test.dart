import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mificha_web/features/agenda/presentation/screen/doctor_agenda_screen.dart';

http.Response _jsonResponse(int statusCode, Map<String, Object?> data) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(data)),
    statusCode,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  const start = TimeOfDay(hour: 8, minute: 0);
  const eleven = TimeOfDay(hour: 11, minute: 0);
  const noon = TimeOfDay(hour: 12, minute: 0);

  test('reduce los cupos al acortar y los conserva al ampliar', () {
    expect(ScheduleSlot.limitTokens(16, start, eleven), 12);
    expect(ScheduleSlot.limitTokens(8, start, noon), 8);
    expect(
      ScheduleSlot.capacityForRange(start, const TimeOfDay(hour: 8, minute: 14)),
      0,
    );
    expect(
      ScheduleSlot.capacityForRange(start, const TimeOfDay(hour: 8, minute: 29)),
      1,
    );
  });

  test('el bloque deja de ser editable a medianoche del hospital', () {
    final slot = ScheduleSlot(
      weekday: DateTime.tuesday,
      startTime: start,
      endTime: eleven,
      maxSlots: 10,
      turno: 'MAÑANA',
      effectiveUntil: '2026-12-14',
    );

    expect(slot.hasEndedAt(DateTime.utc(2026, 12, 14, 3, 59)), isFalse);
    expect(slot.hasEndedAt(DateTime.utc(2026, 12, 14, 4)), isTrue);
  });

  test('un bloque nuevo lleva vigencia y obtiene su ID del servidor', () {
    final slot = ScheduleSlot(
      weekday: DateTime.monday,
      startTime: start,
      endTime: noon,
      maxSlots: 8,
      turno: 'MAÑANA',
      effectiveFrom: '2026-12-14',
    );

    expect(slot.toApiJson(), {
      'day_of_week': 'MONDAY',
      'start_time': '08:00:00',
      'end_time': '12:00:00',
      'turno': 'MAÑANA',
      'max_tokens': 8,
      'effective_from': '2026-12-14',
    });
  });

  for (final viaCalendar in [false, true]) {
    final selector = viaCalendar ? 'el calendario' : 'el selector semanal';
    testWidgets('mueve el mismo bloque a miércoles con $selector', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final posts = <http.Request>[];
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: DoctorAgendaScreen(
                  doctorId: 'doctor-de-prueba',
                  serviceId: 'servicio-de-prueba',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byTooltip('Editar'), findsOneWidget);
          await tester.tap(find.byTooltip('Editar'));
          await tester.pumpAndSettle();
          if (viaCalendar) {
            await tester.tap(find.text('Cambiar fecha de inicio'));
            await tester.pumpAndSettle();
            final now = DateTime.now();
            final daysUntilWednesday = (DateTime.wednesday - now.weekday + 7) % 7;
            final wednesday = DateTime(now.year, now.month, now.day + daysUntilWednesday);
            final calendar = tester.widget<CalendarDatePicker>(
              find.byType(CalendarDatePicker),
            );
            calendar.onDateChanged(wednesday);
            await tester.pump();
            await tester.tap(find.widgetWithText(TextButton, 'OK'));
          } else {
            await tester.tap(find.widgetWithText(ChoiceChip, 'Miércoles'));
          }
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(ElevatedButton, 'Actualizar'));
          await tester.pumpAndSettle();
        },
        () => MockClient((request) async {
          if (request.method == 'GET' &&
              request.url.path == '/api/v1/doctors/me') {
            return _jsonResponse(200, {});
          }
          if (request.method == 'GET' &&
              request.url.path == '/api/v1/doctors/schedules/doctor-de-prueba') {
            return _jsonResponse(200, {
              'schedules': [
                {
                  'id': 'bloque-anterior',
                  'day_of_week': 'TUESDAY',
                  'start_time': '08:00:00',
                  'end_time': '11:00:00',
                  'turno': 'MAÑANA',
                  'max_tokens': 10,
                  'is_active': true,
                  'effective_from': '2023-12-26',
                  'effective_until': '2024-01-01',
                },
                {
                  'id': 'bloque-de-prueba',
                  'day_of_week': 'MONDAY',
                  'start_time': '08:00:00',
                  'end_time': '11:00:00',
                  'turno': 'MAÑANA',
                  'max_tokens': 16,
                  'effective_from': '2024-01-01',
                },
              ],
            });
          }
          if (request.method == 'POST') {
            posts.add(request);
            return _jsonResponse(409, {
              'detail': {'message': 'El horario se traslapa.'},
            });
          }
          return _jsonResponse(404, {});
        }),
      );

      final request = posts.single;
      expect(request.url.path, '/api/v1/doctors/schedules');
      expect(jsonDecode(request.body), {
        'doctor_id': 'doctor-de-prueba',
        'service_id': 'servicio-de-prueba',
        'schedules': [
          {
            'id': 'bloque-de-prueba',
            'day_of_week': 'WEDNESDAY',
            'start_time': '08:00:00',
            'end_time': '11:00:00',
            'turno': 'MAÑANA',
            'max_tokens': 12,
          },
        ],
      });
      expect(find.text('HTTP 409 · El horario se traslapa.'), findsOneWidget);
    });
  }
}
