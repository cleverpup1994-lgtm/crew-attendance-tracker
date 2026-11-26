import 'package:crew_attendance/logic/models.dart';
import 'package:crew_attendance/logic/timesheet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const w = Worker(id: 'w1', name: 'Ana Reyes', role: 'Rigger', hourlyRate: 30);

  Shift shift(String id, DateTime start, Duration length, {int breakMin = 0}) => Shift(
        id: id,
        workerId: w.id,
        start: start,
        end: start.add(length),
        unpaidBreak: Duration(minutes: breakMin),
      );

  test('week starts on Monday', () {
    // Wed Nov 26 2026 -> Mon Nov 23
    expect(Timesheet.weekStart(DateTime(2026, 11, 26, 15)), DateTime(2026, 11, 23));
    // A Monday stays itself; Sunday belongs to the week before.
    expect(Timesheet.weekStart(DateTime(2026, 11, 23, 6)), DateTime(2026, 11, 23));
    expect(Timesheet.weekStart(DateTime(2026, 11, 29, 23)), DateTime(2026, 11, 23));
  });

  test('unpaid break is subtracted', () {
    final s = shift('a', DateTime(2026, 11, 23, 7), const Duration(hours: 10), breakMin: 30);
    expect(s.worked(), const Duration(hours: 9, minutes: 30));
  });

  test('over 40 hours becomes overtime and pays time and a half', () {
    final shifts = [
      for (var d = 0; d < 5; d++)
        shift('s$d', DateTime(2026, 11, 23 + d, 7), const Duration(hours: 10)),
    ];
    final sum = Timesheet.summarize(w, shifts, DateTime(2026, 11, 25));
    expect(sum.totalHours, 50);
    expect(sum.regularHours, 40);
    expect(sum.overtimeHours, 10);
    // 40 * 30 + 10 * 45
    expect(sum.grossPay(), 1650);
  });

  test('shifts outside the week are ignored', () {
    final shifts = [
      shift('last', DateTime(2026, 11, 22, 7), const Duration(hours: 8)), // Sunday before
      shift('this', DateTime(2026, 11, 24, 7), const Duration(hours: 8)),
      shift('next', DateTime(2026, 11, 30, 7), const Duration(hours: 8)), // next Monday
    ];
    expect(Timesheet.summarize(w, shifts, DateTime(2026, 11, 24)).shiftCount, 1);
  });

  test('open shift counts up to now', () {
    final open = Shift(id: 'o', workerId: w.id, start: DateTime(2026, 11, 24, 7));
    final sum = Timesheet.summarize(
      w,
      [open],
      DateTime(2026, 11, 24),
      now: DateTime(2026, 11, 24, 11, 15),
    );
    expect(sum.total, const Duration(hours: 4, minutes: 15));
  });

  test('CSV has shift rows, a summary and escapes commas', () {
    const comma = Worker(id: 'w2', name: 'Reyes, Ana', hourlyRate: 0);
    final csv = Timesheet.toCsv(
      [comma],
      [
        Shift(
          id: 'x',
          workerId: 'w2',
          start: DateTime(2026, 11, 24, 7),
          end: DateTime(2026, 11, 24, 15, 30),
          unpaidBreak: const Duration(minutes: 30),
        ),
      ],
      DateTime(2026, 11, 24),
    );
    expect(csv, contains('"Reyes, Ana",,2026-11-24,07:00,15:30,30,8.00'));
    expect(csv, contains('Regular hrs'));
  });

  test('pretty durations', () {
    expect(Timesheet.pretty(const Duration(minutes: 45)), '45m');
    expect(Timesheet.pretty(const Duration(hours: 7, minutes: 5)), '7h 05m');
    expect(Timesheet.hours(const Duration(hours: 7, minutes: 45)), '7.75');
  });
}
