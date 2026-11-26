/// A crew member. [hourlyRate] is optional; 0 means "don't show pay".
class Worker {
  final String id;
  final String name;
  final String role;
  final double hourlyRate;

  const Worker({
    required this.id,
    required this.name,
    this.role = '',
    this.hourlyRate = 0,
  });

  Worker copyWith({String? name, String? role, double? hourlyRate}) => Worker(
        id: id,
        name: name ?? this.name,
        role: role ?? this.role,
        hourlyRate: hourlyRate ?? this.hourlyRate,
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'role': role, 'hourlyRate': hourlyRate};

  factory Worker.fromJson(Map<String, dynamic> j) => Worker(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        role: j['role'] as String? ?? '',
        hourlyRate: (j['hourlyRate'] as num?)?.toDouble() ?? 0,
      );
}

/// One clock-in/clock-out. [end] is null while the worker is still on site.
class Shift {
  final String id;
  final String workerId;
  final DateTime start;
  final DateTime? end;

  /// Unpaid break taken during the shift (e.g. lunch).
  final Duration unpaidBreak;

  const Shift({
    required this.id,
    required this.workerId,
    required this.start,
    this.end,
    this.unpaidBreak = Duration.zero,
  });

  bool get isOpen => end == null;

  /// Paid time. Open shifts count up to [now]; never negative.
  Duration worked({DateTime? now}) {
    final stop = end ?? now ?? DateTime.now();
    final d = stop.difference(start) - unpaidBreak;
    return d.isNegative ? Duration.zero : d;
  }

  Shift copyWith({DateTime? start, DateTime? end, Duration? unpaidBreak, bool clearEnd = false}) =>
      Shift(
        id: id,
        workerId: workerId,
        start: start ?? this.start,
        end: clearEnd ? null : (end ?? this.end),
        unpaidBreak: unpaidBreak ?? this.unpaidBreak,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'workerId': workerId,
        'start': start.toIso8601String(),
        'end': end?.toIso8601String(),
        'breakMin': unpaidBreak.inMinutes,
      };

  factory Shift.fromJson(Map<String, dynamic> j) => Shift(
        id: j['id'] as String,
        workerId: j['workerId'] as String,
        start: DateTime.parse(j['start'] as String),
        end: j['end'] == null ? null : DateTime.parse(j['end'] as String),
        unpaidBreak: Duration(minutes: (j['breakMin'] as num?)?.toInt() ?? 0),
      );
}
