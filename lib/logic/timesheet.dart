import 'models.dart';

/// Weekly totals for one worker.
class WeekSummary {
  final Worker worker;
  final Duration total;
  final Duration regular;
  final Duration overtime;
  final int shiftCount;

  const WeekSummary({
    required this.worker,
    required this.total,
    required this.regular,
    required this.overtime,
    required this.shiftCount,
  });

  double get regularHours => regular.inMinutes / 60;
  double get overtimeHours => overtime.inMinutes / 60;
  double get totalHours => total.inMinutes / 60;

  /// Regular pay plus overtime at [otMultiplier] (1.5 = time and a half).
  double grossPay({double otMultiplier = 1.5}) =>
      worker.hourlyRate * (regularHours + overtimeHours * otMultiplier);
}

/// Pure timesheet math: no Flutter, no storage, easy to unit test.
class Timesheet {
  /// Weekly overtime threshold (US federal FLSA default is 40 hours).
  static const overtimeAfter = Duration(hours: 40);

  /// Monday 00:00 of the week containing [day], in local time.
  static DateTime weekStart(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    return d.subtract(Duration(days: d.weekday - DateTime.monday));
  }

  /// A shift counts toward the week it started in. Simple and predictable;
  /// matches how most small crews log a late night that runs past midnight.
  static List<Shift> shiftsInWeek(Iterable<Shift> shifts, DateTime anyDayInWeek) {
    final from = weekStart(anyDayInWeek);
    final to = from.add(const Duration(days: 7));
    return shifts
        .where((s) => !s.start.isBefore(from) && s.start.isBefore(to))
        .toList()
      ..sort((a, b) => a.start.compareTo(b.start));
  }

  static WeekSummary summarize(
    Worker worker,
    Iterable<Shift> allShifts,
    DateTime anyDayInWeek, {
    DateTime? now,
  }) {
    final shifts = shiftsInWeek(
      allShifts.where((s) => s.workerId == worker.id),
      anyDayInWeek,
    );
    final total = shifts.fold<Duration>(
      Duration.zero,
      (sum, s) => sum + s.worked(now: now),
    );
    final overtime = total > overtimeAfter ? total - overtimeAfter : Duration.zero;
    return WeekSummary(
      worker: worker,
      total: total,
      regular: total - overtime,
      overtime: overtime,
      shiftCount: shifts.length,
    );
  }

  /// CSV of every shift in the week plus a per-worker summary block, ready to
  /// paste into a spreadsheet or send to payroll.
  static String toCsv(
    List<Worker> workers,
    Iterable<Shift> allShifts,
    DateTime anyDayInWeek, {
    DateTime? now,
  }) {
    final rows = <List<String>>[
      ['Worker', 'Role', 'Date', 'Clock in', 'Clock out', 'Break (min)', 'Hours'],
    ];
    final byId = {for (final w in workers) w.id: w};
    for (final s in shiftsInWeek(allShifts, anyDayInWeek)) {
      final w = byId[s.workerId];
      if (w == null) continue;
      rows.add([
        w.name,
        w.role,
        _date(s.start),
        _time(s.start),
        s.end == null ? 'still on site' : _time(s.end!),
        '${s.unpaidBreak.inMinutes}',
        hours(s.worked(now: now)),
      ]);
    }

    rows.add([]);
    rows.add(['Worker', 'Regular hrs', 'Overtime hrs', 'Total hrs', 'Rate', 'Gross pay']);
    for (final w in workers) {
      final sum = summarize(w, allShifts, anyDayInWeek, now: now);
      if (sum.shiftCount == 0) continue;
      rows.add([
        w.name,
        hours(sum.regular),
        hours(sum.overtime),
        hours(sum.total),
        w.hourlyRate > 0 ? w.hourlyRate.toStringAsFixed(2) : '',
        w.hourlyRate > 0 ? sum.grossPay().toStringAsFixed(2) : '',
      ]);
    }
    return rows.map((r) => r.map(_csvCell).join(',')).join('\n');
  }

  /// Decimal hours, the way payroll wants them: 7h 45m -> "7.75".
  static String hours(Duration d) => (d.inMinutes / 60).toStringAsFixed(2);

  /// "7h 45m" for on-screen display.
  static String pretty(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    return h == 0 ? '${m}m' : '${h}h ${m.toString().padLeft(2, '0')}m';
  }

  static String _csvCell(String v) =>
      RegExp(r'[",\n]').hasMatch(v) ? '"${v.replaceAll('"', '""')}"' : v;

  static String _two(int n) => n.toString().padLeft(2, '0');
  static String _date(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';
  static String _time(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';
}
