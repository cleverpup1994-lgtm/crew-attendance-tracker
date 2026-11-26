import 'package:crew_attendance/logic/crew_store.dart';
import 'package:crew_attendance/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('tapping Clock in puts the worker on site', (tester) async {
    final store = CrewStore(MemoryStorage(), clock: () => DateTime(2026, 11, 24, 7));
    await store.addWorker('Ana Reyes', role: 'Rigger');

    await tester.pumpWidget(CrewAttendanceApp(store: store));
    expect(find.text('0 / 1 here'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Clock in'));
    await tester.pumpAndSettle();

    expect(store.isOnSite(store.workers.single.id), isTrue);
    expect(find.text('1 / 1 here'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Clock out'), findsOneWidget);
  });

  testWidgets('empty crew shows the add-crew prompt', (tester) async {
    final store = CrewStore(MemoryStorage());
    await tester.pumpWidget(CrewAttendanceApp(store: store));
    expect(find.text('Add your crew to start tracking time.'), findsOneWidget);
  });
}
