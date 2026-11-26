import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// Where data is saved. The app uses the phone's local storage; tests use
/// [MemoryStorage], so the store can be tested without a device.
abstract class CrewStorage {
  Future<String?> read();
  Future<void> write(String json);
}

class PrefsStorage implements CrewStorage {
  static const _key = 'crew_attendance.v1';

  @override
  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(_key);

  @override
  Future<void> write(String json) async =>
      (await SharedPreferences.getInstance()).setString(_key, json);
}

class MemoryStorage implements CrewStorage {
  String? data;

  @override
  Future<String?> read() async => data;

  @override
  Future<void> write(String json) async => data = json;
}

/// App state: the crew and their shifts. Screens listen to this and rebuild
/// when it changes. Every change is saved right away, so nothing is lost if
/// the app is closed mid-shift.
class CrewStore extends ChangeNotifier {
  CrewStore(this._storage, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  final CrewStorage _storage;
  final DateTime Function() _now;

  final List<Worker> _workers = [];
  final List<Shift> _shifts = [];
  int _idCounter = 0;

  List<Worker> get workers => List.unmodifiable(_workers);
  List<Shift> get shifts => List.unmodifiable(_shifts);
  DateTime now() => _now();

  Future<void> load() async {
    final raw = await _storage.read();
    if (raw == null || raw.isEmpty) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      _workers
        ..clear()
        ..addAll((j['workers'] as List).map((e) => Worker.fromJson(e as Map<String, dynamic>)));
      _shifts
        ..clear()
        ..addAll((j['shifts'] as List).map((e) => Shift.fromJson(e as Map<String, dynamic>)));
    } on Object {
      // Corrupt data shouldn't brick the app; start fresh instead.
      _workers.clear();
      _shifts.clear();
    }
    notifyListeners();
  }

  Future<void> _save() => _storage.write(jsonEncode({
        'workers': _workers.map((w) => w.toJson()).toList(),
        'shifts': _shifts.map((s) => s.toJson()).toList(),
      }));

  Future<void> _commit() async {
    notifyListeners();
    await _save();
  }

  String _newId(String prefix) =>
      '$prefix-${_now().microsecondsSinceEpoch}-${_idCounter++}';

  // ---- crew ----

  Future<Worker> addWorker(String name, {String role = '', double hourlyRate = 0}) async {
    final w = Worker(
      id: _newId('w'),
      name: name.trim(),
      role: role.trim(),
      hourlyRate: hourlyRate,
    );
    _workers.add(w);
    _workers.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    await _commit();
    return w;
  }

  Future<void> updateWorker(Worker updated) async {
    final i = _workers.indexWhere((w) => w.id == updated.id);
    if (i < 0) return;
    _workers[i] = updated;
    await _commit();
  }

  /// Removes the worker and their shift history.
  Future<void> removeWorker(String id) async {
    _workers.removeWhere((w) => w.id == id);
    _shifts.removeWhere((s) => s.workerId == id);
    await _commit();
  }

  // ---- shifts ----

  Shift? openShiftFor(String workerId) {
    for (final s in _shifts) {
      if (s.workerId == workerId && s.isOpen) return s;
    }
    return null;
  }

  bool isOnSite(String workerId) => openShiftFor(workerId) != null;

  /// Clocks in, or does nothing if the worker is already on site.
  Future<void> clockIn(String workerId) async {
    if (isOnSite(workerId)) return;
    _shifts.add(Shift(id: _newId('s'), workerId: workerId, start: _now()));
    await _commit();
  }

  Future<void> clockOut(String workerId, {Duration unpaidBreak = Duration.zero}) async {
    final open = openShiftFor(workerId);
    if (open == null) return;
    _replace(open.copyWith(end: _now(), unpaidBreak: unpaidBreak));
    await _commit();
  }

  /// Clocks in everyone who isn't on site yet: the morning "crew's here" tap.
  Future<int> clockInAll() async {
    var count = 0;
    for (final w in _workers) {
      if (!isOnSite(w.id)) {
        _shifts.add(Shift(id: _newId('s'), workerId: w.id, start: _now()));
        count++;
      }
    }
    if (count > 0) await _commit();
    return count;
  }

  /// Fix a shift by hand, e.g. someone forgot to clock out. Returns an error
  /// message instead of saving a shift that ends before it starts.
  Future<String?> editShift(Shift edited) async {
    if (edited.end != null && !edited.end!.isAfter(edited.start)) {
      return 'Clock-out has to be after clock-in.';
    }
    _replace(edited);
    await _commit();
    return null;
  }

  Future<void> deleteShift(String shiftId) async {
    _shifts.removeWhere((s) => s.id == shiftId);
    await _commit();
  }

  void _replace(Shift s) {
    final i = _shifts.indexWhere((x) => x.id == s.id);
    if (i >= 0) _shifts[i] = s;
  }

  Worker? workerById(String id) {
    for (final w in _workers) {
      if (w.id == id) return w;
    }
    return null;
  }
}
