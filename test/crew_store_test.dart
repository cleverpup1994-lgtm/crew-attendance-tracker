import 'package:crew_attendance/logic/crew_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late MemoryStorage storage;
  late CrewStore store;

  setUp(() {
    now = DateTime(2026, 11, 24, 7);
    storage = MemoryStorage();
    store = CrewStore(storage, clock: () => now);
  });

  test('clock in and out records a shift with the break', () async {
    final w = await store.addWorker('Ana Reyes', role: 'Rigger', hourlyRate: 30);

    await store.clockIn(w.id);
    expect(store.isOnSite(w.id), isTrue);

    now = DateTime(2026, 11, 24, 15, 30);
    await store.clockOut(w.id, unpaidBreak: const Duration(minutes: 30));

    expect(store.isOnSite(w.id), isFalse);
    expect(store.shifts.single.worked(), const Duration(hours: 8));
  });

  test('clocking in twice does not create a second open shift', () async {
    final w = await store.addWorker('Ana');
    await store.clockIn(w.id);
    await store.clockIn(w.id);
    expect(store.shifts.length, 1);
  });

  test('clock in everyone skips people already on site', () async {
    final a = await store.addWorker('Ana');
    await store.addWorker('Ben');
    await store.addWorker('Cal');
    await store.clockIn(a.id);

    expect(await store.clockInAll(), 2);
    expect(store.shifts.where((s) => s.isOpen).length, 3);
  });

  test('data survives a restart', () async {
    final w = await store.addWorker('Ana', hourlyRate: 28.5);
    await store.clockIn(w.id);

    final reopened = CrewStore(storage, clock: () => now);
    await reopened.load();

    expect(reopened.workers.single.name, 'Ana');
    expect(reopened.workers.single.hourlyRate, 28.5);
    expect(reopened.isOnSite(w.id), isTrue);
  });

  test('editing a shift rejects clock-out before clock-in', () async {
    final w = await store.addWorker('Ana');
    await store.clockIn(w.id);
    final s = store.shifts.single;

    final err = await store.editShift(s.copyWith(end: s.start.subtract(const Duration(hours: 1))));
    expect(err, isNotNull);
    expect(store.shifts.single.isOpen, isTrue);
  });

  test('removing a worker removes their shifts', () async {
    final w = await store.addWorker('Ana');
    await store.clockIn(w.id);
    await store.removeWorker(w.id);
    expect(store.workers, isEmpty);
    expect(store.shifts, isEmpty);
  });

  test('corrupt saved data starts fresh instead of crashing', () async {
    storage.data = '{not json';
    await store.load();
    expect(store.workers, isEmpty);
  });
}
