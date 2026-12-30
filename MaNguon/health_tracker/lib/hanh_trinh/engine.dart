import 'dart:math' as math;

import 'catalog.dart';
import 'mix.dart';

typedef Data = Map<String, dynamic>;
DateTime date(DateTime t) => DateTime(t.year, t.month, t.day);
DateTime addDays(DateTime t, int n) => DateTime(t.year, t.month, t.day + n);
int diff(DateTime a, DateTime b) => DateTime.utc(
  a.year,
  a.month,
  a.day,
).difference(DateTime.utc(b.year, b.month, b.day)).inDays;
DateTime monthMark(DateTime start, int count) => DateTime(
  start.year,
  start.month + count,
  math.min(start.day, DateTime(start.year, start.month + count + 1, 0).day),
);
String key(DateTime d) => d.toIso8601String().substring(0, 10);
String two(int i) => i.toString().padLeft(2, '0');
String dm(DateTime d) => '${two(d.day)}/${two(d.month)}';
String dmy(DateTime d) => '${dm(d)}/${d.year}';
String hhmm(int m) => '${two(m ~/ 60)}:${two(m % 60)}';
String clock(int s) => '${two(s ~/ 3600)}:${two(s ~/ 60 % 60)}:${two(s % 60)}';
double bmi(num cm, num kg) => kg * 10000 / (cm * cm);
int level(double value) => value < 18.5
    ? 0
    : value < 23
    ? 1
    : value < 25
    ? 2
    : value < 30
    ? 3
    : 4;
String showBmi(double v) {
  final a = v.toStringAsFixed(1);
  if (level(double.parse(a)) == level(v)) return a.replaceAll('.', ',');
  return '< ${a.replaceAll('.', ',')}';
}

// Quy ước xếp lịch. Không dùng để dự đoán cân nặng hay mức tăng cơ.
int suggestedMonths(Goal goal, int availableDays, int minutes) {
  final index = lengths.indexOf(goal.months);
  final shortWeek = availableDays <= 2 || minutes <= 15;
  return lengths[math.min(lengths.length - 1, index + (shortWeek ? 1 : 0))];
}

const recommended = [
  ['base', 'home', 'steady', 'strength'],
  ['start', 'home', 'abs', 'muscle'],
  ['lean', 'walk', 'tone', 'breath'],
  ['walk', 'steady', 'rhythm', 'desk'],
  ['steady', 'desk', 'walk', 'rhythm'],
];
List<Goal> suggest(int band, bool gentle) {
  final ids = gentle ? ['steady', 'desk', 'rhythm', 'walk'] : recommended[band];
  final available = {for (final g in goals) g.id: g};
  for (final r in revisions.values) {
    if (r['an'] == true) {
      available.remove(r['id']);
    } else {
      available[r['id']] = Goal.fromEdition(r);
    }
  }
  final order = <String>{
    if (!gentle)
      for (final g in available.values)
        if (g.edition?['band'] == band) g.id,
    for (final id in ids)
      if (gentle || (available[id]?.edition?['band'] ?? -1) == -1) id,
    ...available.keys,
  };
  return [
    for (final id in order)
      if (available.containsKey(id)) available[id]!,
  ];
}

Data reading(DateTime t, num cm, num kg) {
  if (!cm.isFinite ||
      !kg.isFinite ||
      cm < 80 ||
      cm > 260 ||
      kg < 20 ||
      kg > 500) {
    throw ArgumentError('Kiểm tra lại chiều cao (cm) và cân nặng (kg).');
  }
  return {'date': key(t), 'cm': cm, 'kg': kg, 'bmi': bmi(cm, kg)};
}

class Block {
  final String code;
  final int sets, seconds, rest, reps;
  final Move? embedded;
  const Block(
    this.code,
    this.sets,
    this.seconds,
    this.rest,
    this.reps, [
    this.embedded,
  ]);
  Move get move => embedded ?? moves[code]!;
  int get duration => sets * seconds + (sets - 1) * rest;
  String get dose =>
      reps > 0 ? '$sets hiệp × $reps lần' : '$sets hiệp × $seconds giây';
}

class Session {
  final DateTime at;
  final String name;
  final List<Block> blocks;
  final int phase;
  final bool recovery;
  const Session(this.at, this.name, this.blocks, this.phase, this.recovery);
  String get id => key(at);
  int get seconds => blocks.fold(0, (n, b) => n + b.duration);
  int get minutes => (seconds / 60).ceil();
}

class Journal {
  final Data data;
  Journal(this.data);
  factory Journal.start({
    required Goal goal,
    required DateTime start,
    required int months,
    required int minute,
    required List<int> weekdays,
    required int minutes,
    required Data initial,
    int place = 0,
    bool beginner = true,
    bool gentle = false,
    bool alerts = true,
  }) {
    final days = weekdays.toSet().toList()..sort();
    if (!lengths.contains(months) ||
        minute < 0 ||
        minute >= 1440 ||
        days.length < 2 ||
        days.length > 5 ||
        days.first < 1 ||
        days.last > 7 ||
        !const [10, 15, 20, 30, 45, 60].contains(minutes) ||
        place < 0 ||
        place > 2) {
      throw ArgumentError('Lịch không hợp lệ');
    }
    return Journal({
      'v': 1,
      'goal': goal.id,
      if (goal.edition != null)
        'edition': {
          ...goal.edition!,
          'pool': Mix.current?.freeze(goal.edition!['links'] ?? []) ?? [],
        },
      'start': key(start),
      'months': months,
      'minute': minute,
      'days': days,
      'minutes': minutes,
      'place': place,
      'beginner': beginner,
      'gentle': gentle,
      'alerts': alerts,
      'readings': <String, dynamic>{'0': initial},
      'logs': <String, dynamic>{},
      'moves': <String, dynamic>{},
      'changes': <String, dynamic>{},
    });
  }
  int get interval => data['edition']?['cadence'] ?? 1;
  int get nextMark => math.min(months, last + interval);
  Goal get goal => data['edition'] != null
      ? Goal.fromEdition(data['edition'])
      : goals.firstWhere((g) => g.id == data['goal']);
  DateTime get start => DateTime.parse(data['start']);
  int get months => data['months'];
  DateTime get end => monthMark(start, months);
  int get count => diff(end, start);
  int get time => data['minute'];
  bool get gentle => data['gentle'];
  bool gentleAt(DateTime day) =>
      gentle ||
      (data['gentleFrom'] != null &&
          key(day).compareTo(data['gentleFrom']) >= 0);
  void preferLight(DateTime day) {
    if (!gentleAt(day)) data['gentleFrom'] = key(addDays(day, 1));
  }

  List<int> get days => List<int>.from(data['days']);
  Data get readings => data['readings'];
  Data get logs => data['logs'];
  Data get shifts => data['moves'];
  int get last => readings.keys.map(int.parse).reduce(math.max);
  Data get latest => readings['$last'];
  int elapsedMonths(DateTime now) {
    var n = ((now.year - start.year) * 12 + now.month - start.month).clamp(
      0,
      months,
    );
    if (n > 0 && diff(now, monthMark(start, n)) < 0) n--;
    return n;
  }

  DateTime? get nextMeasurement {
    if (last >= months) return null;
    final target = monthMark(start, nextMark);
    final floor = addDays(DateTime.parse(latest['date']), 28);
    return target.isBefore(floor) ? floor : target;
  }

  int? due(DateTime now) {
    final d = nextMeasurement;
    if (d == null || diff(now, d) < 0) return null;
    final n = elapsedMonths(now);
    return n > last ? n : null;
  }

  void measure(DateTime now, num cm, num kg) {
    final n = due(now);
    if (n == null) throw StateError('Chưa đến mốc đo tiếp theo.');
    readings['$n'] = reading(now, cm, kg);
  }

  bool inPlan(DateTime d) => diff(d, start) >= 0 && diff(d, end) < 0;
  int week(DateTime d) => diff(d, start).clamp(0, count - 1) ~/ 7;
  int phase(DateTime d) =>
      (diff(d, start).clamp(0, count - 1) * 5 ~/ count).clamp(0, 4);
  int adjustment(DateTime d) {
    final map = data['changes'] as Data;
    final keys = map.keys.where((k) => k.compareTo(key(d)) <= 0).toList()
      ..sort();
    return keys.isEmpty ? 0 : map[keys.last];
  }

  void adjust(DateTime d, int shift) {
    final from = addDays(d, 1);
    if (!inPlan(from)) return;
    data['reviewed'] = logs.isEmpty ? '' : (logs.keys.toList()..sort()).last;
    data['changes'][key(from)] = (adjustment(d) + shift).clamp(-2, 2);
  }

  bool scheduled(DateTime d) => inPlan(d) && days.contains(d.weekday);
  bool hasSession(DateTime d) =>
      inPlan(d) &&
      (shifts.containsValue(key(d)) ||
          (scheduled(d) && !shifts.containsKey(key(d))));
  bool canMove(DateTime old, DateTime to, DateTime now) =>
      hasSession(old) &&
      !logs.containsKey(key(old)) &&
      !shifts.containsValue(key(old)) &&
      diff(to, now) >= 0 &&
      diff(to, old) > 0 &&
      diff(to, old) <= 7 &&
      inPlan(to) &&
      !hasSession(to) &&
      !scheduled(to) &&
      !logs.containsKey(key(to)) &&
      (key(addDays(to, -1)) == key(old) ||
          !hasSession(addDays(to, -1)) ||
          !hasSession(addDays(to, 1)));
  void move(DateTime old, DateTime to, DateTime now) {
    if (!canMove(old, to, now)) throw StateError('Không thể đổi lịch.');
    shifts[key(old)] = key(to);
  }

  DateTime? available(DateTime old, DateTime now) {
    for (int i = 1; i <= 7; i++) {
      final to = addDays(old, i);
      if (canMove(old, to, now)) return to;
    }
    return null;
  }

  Session? session(DateTime day) {
    final d = date(day);
    if (!hasSession(d)) return null;
    final from = shifts.entries.where((e) => e.value == key(d)).firstOrNull;
    final src = from == null ? d : DateTime.parse(from.key);
    final wi = week(src), p = phase(src);
    final gentle = gentleAt(d);
    final custom = data['edition']?['phases']?[p];
    final cycle = custom == null || custom == ''
        ? goal.pattern.split(' ')
        : <String>[custom];
    final pos = days.indexOf(src.weekday);
    final lighter = hasSession(addDays(d, -1)) || wi % 4 == 3;
    final tag = lighter
        ? 'light'
        : cycle[(wi * days.length + pos + p + wi ~/ 4) % cycle.length];
    final (title, raw) = themes[tag]!;
    final beginner = data['beginner'] as bool;
    final adjusted = adjustment(d);
    final stage = math.min((p == 4 ? 2 : p), wi ~/ 2);
    final tier = (lighter ? 0 : stage + (beginner ? 0 : 1) + adjusted).clamp(
      0,
      gentle ? 1 : 3,
    );
    final cap = data['minutes'] as int;
    final limit = math.min(
      cap,
      (gentle
              ? 15
              : beginner
              ? 20
              : 30) +
          tier * 10,
    );
    final low = gentle || lighter;
    final place = data['place'] as int;
    final source = raw.split(' ');
    final index = (wi + p + pos) % source.length;
    final codes = [
      if (!lighter) goal.accent.split(' ')[(wi + pos + p) % 2],
      ...source.skip(index),
      ...source.take(index),
      'march',
      'heel',
      'side',
      'calf',
      'shoulder',
      'walk',
    ];
    final mapped = <String>{};
    for (var code in codes) {
      if (code == 'curl' && place == 0) code = 'wall';
      if (place != 0 &&
          !low &&
          tier >= 1 &&
          code == 'wall' &&
          !mapped.contains('curl')) {
        mapped.add('curl');
      }
      if (code == 'push' && (beginner || tier < 2)) code = 'wall';
      if (code == 'plank' && tier < 1) code = 'bird';
      if (code == 'squat' && tier == 0) code = 'seat';
      if (low) {
        code =
            const {
              'plank': 'wall',
              'push': 'wall',
              'crunch': 'knee',
              'squat': 'seat',
              'bird': 'side',
              'bridge': 'calf',
              'curl': 'shoulder',
            }[code] ??
            code;
      }
      mapped.add(code);
    }
    final blocks = <Block>[const Block('warm', 1, 360, 0, 0)];
    var budget = limit * 60 - 360 - (limit == 10 ? 90 : 180);
    final n = math.min(
      mapped.length,
      limit <= 10
          ? 3
          : limit <= 15
          ? 4
          : limit <= 30
          ? 6
          : 8,
    );
    final mix = Mix.current;
    final selected = <String>[];
    if (mix != null) {
      final pool = mix.select(
        tag,
        wi * 3 + p + pos,
        place,
        low,
        beginner,
        tier,
        preferred: lighter ? const [] : data['edition']?['pool'] ?? const [],
      );
      final focus = mapped.first;
      final lookup = sourceByCode[focus];
      if (!lighter &&
          (lookup == null || mix.canUse(lookup, place, low, beginner, tier))) {
        selected.add(lookup ?? focus);
      }
      for (final id in pool) {
        if (!selected.contains(id) && selected.length < n) selected.add(id);
      }
    }
    for (final k in mapped) {
      final lookup = sourceByCode[k];
      if (mix != null &&
          lookup != null &&
          !mix.canUse(lookup, place, low, beginner, tier)) {
        continue;
      }
      final id = mix == null ? k : lookup ?? k;
      if (!selected.contains(id) && selected.length < n) selected.add(id);
    }
    while (selected.length < n) {
      selected.add('walk');
    }
    for (int i = 0; i < n; i++) {
      final code = selected[i];
      final row = mix?.exercise(code);
      final embedded = row == null ? null : mix!.translate(code);
      final timed = (embedded ?? moves[code]!).timed;
      final slice = budget ~/ (n - i);
      final rest = low ? 60 : 45;
      final secs = row != null && timed
          ? math.min(
              slice,
              (row['giay'] as int) + (code == '546' ? tier * 5 : 0),
            )
          : code == 'plank'
          ? 10 + tier * 5
          : timed
          ? math.min(slice, low ? 45 : 60 + 20 * tier)
          : math.min(slice, 30 + 5 * tier);
      final sets = math.max(
        1,
        math.min(1 + tier, (slice + rest) ~/ (secs + rest)),
      );
      final reps = math.min(5 + tier * 2, math.max(2, secs ~/ 4));
      final block = Block(code, sets, secs, rest, timed ? 0 : reps, embedded);
      blocks.add(block);
      budget -= block.duration;
    }
    blocks.add(Block('cool', 1, limit == 10 ? 90 : 180, 0, 0));
    final name = gentle && !lighter ? 'Nhẹ nhàng • $title' : title;
    return Session(
      DateTime(d.year, d.month, d.day, time ~/ 60, time % 60),
      name,
      blocks,
      p,
      lighter,
    );
  }

  void finish(Session s, int seconds, int effort, int finished, DateTime now) {
    if (logs.containsKey(s.id) ||
        !hasSession(s.at) ||
        seconds <
            s.blocks
                .take(finished)
                .fold<int>(
                  0,
                  (sum, b) => sum + (b.reps == 0 ? b.seconds * b.sets : b.sets),
                ) ||
        effort < 0 ||
        effort > 3 ||
        finished < 1 ||
        finished > s.blocks.length ||
        diff(s.at, now) > 0) {
      throw StateError('Buổi đã ghi hoặc dữ liệu không hợp lệ.');
    }
    logs[s.id] = {
      's': seconds,
      'effort': effort,
      'blocks': finished,
      'total': s.blocks.length,
      'full': finished == s.blocks.length,
      'name': s.name,
      'at': key(now),
    };
  }

  bool done(String id) => logs[id]?['full'] == true;
  int get complete => logs.values.where((v) => v['full'] == true).length;
  int get seconds => logs.values.fold<int>(0, (a, e) => a + (e['s'] as int));
  int get total => Iterable.generate(
    count,
    (i) => addDays(start, i),
  ).where(hasSession).length;
  int get activeWeeks =>
      logs.keys.map((e) => week(DateTime.parse(e))).toSet().length;
  int get advice {
    final k = logs.keys.toList()..sort();
    if (k.isEmpty ||
        k.last == data['reviewed'] ||
        data['changes'].containsKey(key(addDays(DateTime.parse(k.last), 1)))) {
      return 0;
    }
    final e = logs[k.last];
    if (e['effort'] == 3 || !done(k.last)) return -1;
    if (k.length < 2) return 0;
    final prev = logs[k[k.length - 2]];
    if (e['effort'] == 0 &&
        prev['effort'] == 0 &&
        prev['full'] &&
        !gentleAt(DateTime.parse(k.last))) {
      return 1;
    }
    return (e['effort'] >= 2 && prev['effort'] >= 2) ? -1 : 0;
  }

  ({int total, int full, int seconds}) summary(int w) {
    int all = 0, full = 0, s = 0;
    for (int i = 0; i < 7; i++) {
      final d = addDays(start, w * 7 + i);
      if (!hasSession(d)) continue;
      all++;
      if (done(key(d))) full++;
      s += logs[key(d)]?['s'] as int? ?? 0;
    }
    return (total: all, full: full, seconds: s);
  }

  Session? next(DateTime d) {
    for (var i = math.max(0, diff(d, start)); i < count; i++) {
      final day = addDays(start, i);
      if (hasSession(day) && !logs.containsKey(key(day))) return session(day);
    }
    return null;
  }
}

class Notice {
  final DateTime at;
  final String type, title, message, ref;
  const Notice(this.at, this.type, this.title, this.message, this.ref);
  String get payload => 'ht3|$type|$ref';
}

List<Notice> notices(Journal j, DateTime now, {int ahead = 35}) {
  final result = <Notice>[];
  if (j.data['alerts'] != true) return result;
  void add(Notice n) {
    if (n.at.isAfter(now)) result.add(n);
  }

  final tomorrow = addDays(now, 1);
  for (int i = 0; i <= ahead; i++) {
    final day = addDays(tomorrow, i - 1);
    final s = j.session(day);
    if (s != null && !j.logs.containsKey(s.id)) {
      add(
        Notice(
          s.at.subtract(const Duration(minutes: 15)),
          'tap',
          'Sắp đến giờ tập',
          'Còn 15 phút. Mở ứng dụng để xem buổi tập hôm nay.',
          s.id,
        ),
      );
    }
    final delta = diff(day, j.start);
    if (delta > 0 && delta <= j.count && (delta % 7 == 0 || delta == j.count)) {
      final w = (delta - 1) ~/ 7;
      add(
        Notice(
          day.add(const Duration(hours: 19)),
          'tuan',
          delta == j.count ? 'Tổng kết hành trình' : 'Nhìn lại tuần ${w + 1}',
          'Xem các buổi đã tập, thời gian và huy hiệu của bạn.',
          '$w',
        ),
      );
    }
  }
  final first = j.nextMeasurement;
  if (first != null) {
    var earliest = first;
    for (
      int n = j.nextMark;
      n <= j.months;
      n = n == j.months ? n + 1 : math.min(j.months, n + j.interval)
    ) {
      final mark = monthMark(j.start, n);
      final d = mark.isBefore(earliest) ? earliest : mark;
      earliest = addDays(d, 28);
      add(
        Notice(
          d.add(const Duration(hours: 9)),
          'do',
          'Bạn đã đến mốc tháng $n',
          'Cùng nhìn lại hành trình và cập nhật chỉ số khi bạn sẵn sàng.',
          '$n',
        ),
      );
    }
  }
  result.sort((a, b) => a.at.compareTo(b.at));
  return result;
}
