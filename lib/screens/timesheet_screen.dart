import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../logic/crew_store.dart';
import '../logic/models.dart';
import '../logic/timesheet.dart';
import '../widgets/common.dart';

/// Weekly hours per worker, with overtime, pay and editable shifts.
class TimesheetScreen extends StatefulWidget {
  const TimesheetScreen({super.key, required this.store});

  final CrewStore store;

  @override
  State<TimesheetScreen> createState() => _TimesheetScreenState();
}

class _TimesheetScreenState extends State<TimesheetScreen> {
  late DateTime _week = Timesheet.weekStart(widget.store.now());

  void _shiftWeek(int weeks) =>
      setState(() => _week = _week.add(Duration(days: 7 * weeks)));

  Future<void> _copyCsv() async {
    final store = widget.store;
    final csv = Timesheet.toCsv(store.workers, store.shifts, _week, now: store.now());
    await Clipboard.setData(ClipboardData(text: csv));
    if (mounted) showSnack(context, 'Timesheet copied. Paste it into Sheets or Excel.');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final store = widget.store;
        final now = store.now();
        final summaries = store.workers
            .map((w) => Timesheet.summarize(w, store.shifts, _week, now: now))
            .toList();
        final active = summaries.where((s) => s.shiftCount > 0).toList();
        final weekEnd = _week.add(const Duration(days: 6));
        final isThisWeek = _week == Timesheet.weekStart(now);

        final totalHours = active.fold<Duration>(Duration.zero, (a, s) => a + s.total);
        final totalPay = active.fold<double>(0, (a, s) => a + s.grossPay());

        return Scaffold(
          appBar: AppBar(
            title: const Text('Timesheet'),
            actions: [
              IconButton(
                tooltip: 'Copy as CSV',
                icon: const Icon(Icons.copy_all_outlined),
                onPressed: active.isEmpty ? null : _copyCsv,
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous week',
                    onPressed: () => _shiftWeek(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      isThisWeek
                          ? 'This week · ${formatDay(_week)} – ${formatDay(weekEnd)}'
                          : '${formatDay(_week)} – ${formatDay(weekEnd)}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next week',
                    onPressed: isThisWeek ? null : () => _shiftWeek(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _TotalsBar(hours: totalHours, pay: totalPay, people: active.length),
              const SizedBox(height: 12),
              if (active.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 48),
                  child: EmptyState(
                    icon: Icons.event_busy,
                    message: 'No hours logged this week.',
                  ),
                )
              else
                for (final s in active)
                  _WorkerWeek(
                    summary: s,
                    shifts: Timesheet.shiftsInWeek(
                      store.shifts.where((x) => x.workerId == s.worker.id),
                      _week,
                    ),
                    store: store,
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _TotalsBar extends StatelessWidget {
  const _TotalsBar({required this.hours, required this.pay, required this.people});

  final Duration hours;
  final double pay;
  final int people;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget stat(String label, String value) => Expanded(
          child: Column(
            children: [
              Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              Text(label, style: TextStyle(color: scheme.onSurfaceVariant)),
            ],
          ),
        );
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            stat('Workers', '$people'),
            stat('Hours', Timesheet.hours(hours)),
            stat('Labor cost', pay > 0 ? '\$${pay.toStringAsFixed(0)}' : '—'),
          ],
        ),
      ),
    );
  }
}

class _WorkerWeek extends StatelessWidget {
  const _WorkerWeek({required this.summary, required this.shifts, required this.store});

  final WeekSummary summary;
  final List<Shift> shifts;
  final CrewStore store;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = summary;
    final ot = s.overtime > Duration.zero;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: Initials(name: s.worker.name),
        title: Text(s.worker.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text([
          '${Timesheet.hours(s.total)} hrs',
          if (ot) '${Timesheet.hours(s.overtime)} OT',
          if (s.worker.hourlyRate > 0) '\$${s.grossPay().toStringAsFixed(2)}',
        ].join(' · ')),
        trailing: ot
            ? Chip(
                label: const Text('Overtime'),
                backgroundColor: scheme.tertiaryContainer,
                side: BorderSide.none,
                visualDensity: VisualDensity.compact,
              )
            : null,
        children: [
          for (final shift in shifts)
            ListTile(
              dense: true,
              title: Text(formatDay(shift.start)),
              subtitle: Text(
                '${formatTime(shift.start)} – ${shift.end == null ? 'on site' : formatTime(shift.end!)}'
                '${shift.unpaidBreak > Duration.zero ? ' · ${shift.unpaidBreak.inMinutes} min break' : ''}',
              ),
              trailing: Text(Timesheet.pretty(shift.worked(now: store.now()))),
              onTap: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => ShiftEditor(store: store, shift: shift),
              ),
            ),
        ],
      ),
    );
  }
}

/// Fix a shift by hand: forgotten clock-outs, wrong times, break length.
class ShiftEditor extends StatefulWidget {
  const ShiftEditor({super.key, required this.store, required this.shift});

  final CrewStore store;
  final Shift shift;

  @override
  State<ShiftEditor> createState() => _ShiftEditorState();
}

class _ShiftEditorState extends State<ShiftEditor> {
  late DateTime _start = widget.shift.start;
  late DateTime? _end = widget.shift.end;
  late int _breakMin = widget.shift.unpaidBreak.inMinutes;
  String? _error;

  Future<DateTime?> _pick(DateTime initial) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (t == null) return null;
    return DateTime(initial.year, initial.month, initial.day, t.hour, t.minute);
  }

  Future<void> _save() async {
    final err = await widget.store.editShift(
      widget.shift.copyWith(
        start: _start,
        end: _end,
        unpaidBreak: Duration(minutes: _breakMin),
      ),
    );
    if (!mounted) return;
    if (err != null) {
      setState(() => _error = err);
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _delete() async {
    final ok = await confirm(context, 'Delete this shift?', "It won't count toward any hours.");
    if (!ok) return;
    await widget.store.deleteShift(widget.shift.id);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.store.workerById(widget.shift.workerId)?.name ?? 'Shift';
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('$name · ${formatDay(_start)}', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.login),
              title: const Text('Clock in'),
              trailing: Text(formatTime(_start)),
              onTap: () async {
                final t = await _pick(_start);
                if (t != null) setState(() => _start = t);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.logout),
              title: const Text('Clock out'),
              trailing: Text(_end == null ? 'Set time' : formatTime(_end!)),
              onTap: () async {
                // Base the clock-out on the clock-in day; a time earlier than
                // clock-in means the shift ran past midnight.
                final t = await _pick(_end ?? _start);
                if (t == null) return;
                var end = DateTime(_start.year, _start.month, _start.day, t.hour, t.minute);
                if (!end.isAfter(_start)) end = end.add(const Duration(days: 1));
                setState(() => _end = end);
              },
            ),
            const SizedBox(height: 8),
            Text('Unpaid break', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final m in [0, 15, 30, 45, 60])
                  ChoiceChip(
                    label: Text(m == 0 ? 'None' : '$m min'),
                    selected: _breakMin == m,
                    onSelected: (_) => setState(() => _breakMin = m),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                TextButton.icon(
                  onPressed: _delete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                ),
                const Spacer(),
                FilledButton(onPressed: _save, child: const Text('Save')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
