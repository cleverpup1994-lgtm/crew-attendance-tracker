// Renders README screenshots with a made-up demo crew.
// Run: flutter test tool/screenshots/screenshots_test.dart --update-goldens
import 'dart:convert';

import 'package:crew_attendance/logic/crew_store.dart';
import 'package:crew_attendance/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_helpers.dart';

// Friday 2:10 PM. The crew worked Monday to Thursday and is on site today.
final _now = DateTime(2026, 11, 20, 14, 10);

String _demoData() {
  const crew = [
    ['w1', 'Ana Reyes', 'Rigger', 32.0],
    ['w2', 'Marcus Lee', 'Foreman', 38.5],
    ['w3', 'Diego Salinas', 'Welder', 34.0],
    ['w4', 'Tasha Moore', 'Operator', 36.0],
    ['w5', 'Luis Ortega', 'Helper', 22.0],
    ['w6', 'Kevin Tran', 'Electrician', 35.0],
  ];
  final shifts = <Map<String, dynamic>>[];
  var n = 0;
  for (final w in crew) {
    final id = w[0] as String;
    for (var d = 0; d < 4; d++) {
      final day = DateTime(2026, 11, 16 + d);
      final long = id == 'w2' || id == 'w4' || (id == 'w1' && d.isEven);
      shifts.add({
        'id': 's${n++}',
        'workerId': id,
        'start': day.add(const Duration(hours: 6)).toIso8601String(),
        'end': day.add(Duration(hours: long ? 17 : 15, minutes: long ? 30 : 0)).toIso8601String(),
        'breakMin': 30,
      });
    }
    // Today: everyone but Kevin clocked in this morning.
    if (id != 'w6') {
      shifts.add({
        'id': 's${n++}',
        'workerId': id,
        'start': DateTime(2026, 11, 20, 6, id == 'w5' ? 45 : 0).toIso8601String(),
        'end': null,
        'breakMin': 0,
      });
    }
  }
  return jsonEncode({
    'workers': [
      for (final w in crew) {'id': w[0], 'name': w[1], 'role': w[2], 'hourlyRate': w[3]},
    ],
    'shifts': shifts,
  });
}

Future<CrewStore> _demoStore() async {
  final storage = MemoryStorage()..data = _demoData();
  final store = CrewStore(storage, clock: () => _now);
  await store.load();
  return store;
}

void main() {
  setUpAll(loadScreenshotFonts);

  for (final tab in ['On site', 'Crew', 'Timesheet']) {
    testWidgets('screenshot: $tab', (tester) async {
      usePhoneScreen(tester);
      final store = await _demoStore();
      await tester.pumpWidget(CrewAttendanceApp(store: store));
      if (tab != 'On site') {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
      }
      await capture(tester, 'attendance_${tab.toLowerCase().replaceAll(' ', '_')}');
    });
  }
}
