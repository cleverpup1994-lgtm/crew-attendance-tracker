import 'dart:async';

import 'package:flutter/material.dart';

import '../logic/crew_store.dart';
import '../logic/models.dart';
import '../logic/timesheet.dart';
import '../widgets/common.dart';

/// The everyday screen: tap a name to clock them in or out.
class OnSiteScreen extends StatefulWidget {
  const OnSiteScreen({super.key, required this.store, required this.onAddCrew});

  final CrewStore store;
  final VoidCallback onAddCrew;

  @override
  State<OnSiteScreen> createState() => _OnSiteScreenState();
}

class _OnSiteScreenState extends State<OnSiteScreen> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // Refresh the running timers once a minute.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _toggle(Worker w) async {
    final store = widget.store;
    if (store.isOnSite(w.id)) {
      final unpaid = await askBreak(context, w.name);
      if (unpaid == null) return; // cancelled
      await store.clockOut(w.id, unpaidBreak: unpaid);
      if (mounted) showSnack(context, '${w.name} clocked out');
    } else {
      await store.clockIn(w.id);
      if (mounted) showSnack(context, '${w.name} clocked in');
    }
  }

  Future<void> _clockInAll() async {
    final n = await widget.store.clockInAll();
    if (mounted) {
      showSnack(context, n == 0 ? 'Everyone is already on site' : 'Clocked in $n');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final store = widget.store;
        final workers = store.workers;
        final onSite = workers.where((w) => store.isOnSite(w.id)).length;

        return Scaffold(
          appBar: AppBar(
            title: const Text('On site'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(child: CountBadge(count: onSite, total: workers.length)),
              ),
            ],
          ),
          floatingActionButton: workers.isEmpty || onSite == workers.length
              ? null
              : FloatingActionButton.extended(
                  onPressed: _clockInAll,
                  icon: const Icon(Icons.login),
                  label: const Text('Clock in everyone'),
                ),
          body: workers.isEmpty
              ? EmptyState(
                  icon: Icons.groups,
                  message: 'Add your crew to start tracking time.',
                  actionLabel: 'Add crew',
                  onAction: widget.onAddCrew,
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                  itemCount: workers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _WorkerCard(
                    worker: workers[i],
                    shift: store.openShiftFor(workers[i].id),
                    now: store.now(),
                    onTap: () => _toggle(workers[i]),
                  ),
                ),
        );
      },
    );
  }
}

class _WorkerCard extends StatelessWidget {
  const _WorkerCard({
    required this.worker,
    required this.shift,
    required this.now,
    required this.onTap,
  });

  final Worker worker;
  final Shift? shift;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final on = shift != null;

    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Initials(name: worker.name, highlighted: on),
        title: Text(worker.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          on
              ? 'In since ${formatTime(shift!.start)} · ${Timesheet.pretty(shift!.worked(now: now))}'
              : (worker.role.isEmpty ? 'Off site' : '${worker.role} · off site'),
        ),
        trailing: FilledButton.tonal(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            minimumSize: const Size(104, 44),
            backgroundColor: on ? scheme.errorContainer : scheme.primaryContainer,
            foregroundColor: on ? scheme.onErrorContainer : scheme.onPrimaryContainer,
          ),
          child: Text(on ? 'Clock out' : 'Clock in'),
        ),
        onTap: onTap,
      ),
    );
  }
}
