import 'package:flutter/material.dart';

import '../logic/crew_store.dart';
import '../logic/models.dart';
import '../widgets/common.dart';

class CrewScreen extends StatelessWidget {
  const CrewScreen({super.key, required this.store});

  final CrewStore store;

  Future<void> _edit(BuildContext context, [Worker? worker]) async {
    final result = await showDialog<_WorkerForm>(
      context: context,
      builder: (_) => _WorkerDialog(worker: worker),
    );
    if (result == null) return;
    if (worker == null) {
      await store.addWorker(result.name, role: result.role, hourlyRate: result.rate);
    } else {
      await store.updateWorker(
        worker.copyWith(name: result.name, role: result.role, hourlyRate: result.rate),
      );
    }
  }

  Future<void> _remove(BuildContext context, Worker w) async {
    final ok = await confirm(
      context,
      'Remove ${w.name}?',
      'This also deletes their time history.',
      action: 'Remove',
    );
    if (ok) await store.removeWorker(w.id);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final workers = store.workers;
        return Scaffold(
          appBar: AppBar(title: const Text('Crew')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _edit(context),
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Add worker'),
          ),
          body: workers.isEmpty
              ? const EmptyState(
                  icon: Icons.person_add_alt_1,
                  message: 'No one on the crew yet.\nTap "Add worker" to start.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                  itemCount: workers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final w = workers[i];
                    final details = [
                      if (w.role.isNotEmpty) w.role,
                      if (w.hourlyRate > 0) '\$${w.hourlyRate.toStringAsFixed(2)}/hr',
                    ].join(' · ');
                    return Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        leading: Initials(name: w.name, highlighted: store.isOnSite(w.id)),
                        title: Text(w.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: details.isEmpty ? null : Text(details),
                        onTap: () => _edit(context, w),
                        trailing: IconButton(
                          tooltip: 'Remove ${w.name}',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _remove(context, w),
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

class _WorkerForm {
  final String name;
  final String role;
  final double rate;
  const _WorkerForm(this.name, this.role, this.rate);
}

class _WorkerDialog extends StatefulWidget {
  const _WorkerDialog({this.worker});

  final Worker? worker;

  @override
  State<_WorkerDialog> createState() => _WorkerDialogState();
}

class _WorkerDialogState extends State<_WorkerDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.worker?.name);
  late final _role = TextEditingController(text: widget.worker?.role);
  late final _rate = TextEditingController(
    text: (widget.worker?.hourlyRate ?? 0) > 0
        ? widget.worker!.hourlyRate.toStringAsFixed(2)
        : '',
  );

  @override
  void dispose() {
    _name.dispose();
    _role.dispose();
    _rate.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _WorkerForm(_name.text, _role.text, double.tryParse(_rate.text.trim()) ?? 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.worker == null ? 'Add worker' : 'Edit worker'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                autofocus: widget.worker == null,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Name is required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _role,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Role (optional)', hintText: 'Rigger, welder, operator…'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _rate,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Hourly rate (optional)', prefixText: '\$ '),
                validator: (v) {
                  final t = v?.trim() ?? '';
                  if (t.isEmpty) return null;
                  final n = double.tryParse(t);
                  return (n == null || n < 0) ? 'Enter a number like 28.50' : null;
                },
                onFieldSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}
