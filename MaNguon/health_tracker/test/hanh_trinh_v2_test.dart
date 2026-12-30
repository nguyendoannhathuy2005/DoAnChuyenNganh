import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:health_tracker/hanh_trinh/catalog.dart';
import 'package:health_tracker/hanh_trinh/engine.dart';
import 'package:health_tracker/hanh_trinh/mix.dart';
import 'package:health_tracker/hanh_trinh/firestore_store.dart';
import 'package:health_tracker/hanh_trinh/ports.dart';

void main() {
  final d = DateTime(2027, 1, 31);
  late Mix mix;
  setUp(() {
    final plans = (jsonDecode(
      File('assets/ht_premium/lo_trinh.json').readAsStringSync(),
    ) as List).cast<Row>();
    final ex = (jsonDecode(
      File('assets/ht_premium/bai_tap.json').readAsStringSync(),
    ) as Row).cast<String, Row>();
    mix = Mix(plans, ex);
    Mix.current = mix;
  });
  tearDown(() {
    Mix.current = null;
  });
  Journal sample(Goal g, int place, bool low, bool beginner) => Journal.start(
    goal: g,
    start: d,
    months: g.months,
    minute: 1080,
    weekdays: [1, 3, 5],
    minutes: 30,
    initial: reading(d, 170, 70),
    place: place,
    gentle: low,
    beginner: beginner,
  );
  test('V2 • đủ 60 mẫu và 127 động tác, 22 hành trình không trùng', () {
    expect(mix.plans.length, 60);
    expect(mix.exercises.length, 127);
    expect(sources.values.expand((v) => v).toSet().length, 60);
    final used = <String>{}, unique = <String>{};
    int sessions = 0;
    for (final g in goals) {
      for (int i = 0; i < 4; i++) {
        final j = sample(g, i % 3, i == 3, i != 2);
        final rows = <String>[];
        for (int k = 0; k < j.count; k++) {
          final s = j.session(addDays(d, k));
          if (s == null) continue;
          sessions++;
          if (s.minutes > 30 ||
              s.blocks.length < 4 ||
              s.blocks.first.code != 'warm' ||
              s.blocks.last.code != 'cool') {
            fail('Sai cấu trúc ${s.id}');
          }
          for (final b in s.blocks) {
            if (b.seconds <= 0 || b.move.name.isEmpty || b.move.tip.isEmpty) {
              fail('Thiếu nội dung');
            }
            final r = mix.exercise(b.code);
            if (r == null) continue;
            used.add(r['id']);
            if (r['buoc'].length != 2 || r['anh'].length != 2) {
              fail('Thiếu ảnh hoặc hướng dẫn');
            }
            if (i == 0 &&
                !['Không dụng cụ', 'Tường', 'Ghế'].contains(r['dung_cu'])) {
              fail('Sai dụng cụ ${r["id"]}');
            }
            if (i == 3 && !mix.canUse(r['id'], 0, true, true, 0)) {
              fail('Không đúng chế độ nhẹ');
            }
          }
          rows.add(s.blocks.map((b) => b.code).join('-'));
        }
        if (i == 0) unique.add(rows.join('|'));
      }
    }
    expect(unique.length, 22);
    expect(used.length, greaterThan(45));
    // ignore: avoid_print
    print('Đã duyệt $sessions buổi mẫu với ${used.length} mã từ thư viện.');
  });
  test('Ẩn động tác qua Admin, đổi nội dung hướng dẫn', () {
    mix.exercises['95']!['an'] = true;
    expect(mix.canUse('95', 2, false, false, 3), isFalse);
    mix.exercises['109']!['buoc'] = ['Nội dung cập nhật', 'Thử'];
    expect(mix.translate('109').tip, contains('cập nhật'));
    final j = sample(goals.last, 2, false, false);
    for (int i = 0; i < j.count; i++) {
      final s = j.session(addDays(d, i));
      if (s != null &&
          s.blocks.any((b) => b.code == 'squat' || b.code == '95')) {
        fail('Hiện bài ẩn');
      }
    }
  });
  test('Hai màn hình cùng khóa lượt đo. Cờ duoc_do cũ không tự mở khóa.', () {
    final j = sample(goals.last, 0, false, true);
    final state = <String, dynamic>{'ht3': jsonEncode(j.data), 'duoc_do': true};
    expect(mayRecord(state, d, addDays(d, 1)), false);
    expect(mayRecord({'duoc_do': true}, d, addDays(d, 2)), false);
    expect(mayRecord(null, null, d), true);
    expect(mayRecord(state, d, DateTime(2027, 2, 28)), true);
    expect(
      mayRecord({...state, 'phien': 'old'}, d, DateTime(2027, 2, 28)),
      false,
    );
    j.measure(DateTime(2027, 2, 28), 170, 70);
    expect(
      mayRecord({'ht3': jsonEncode(j.data)}, d, DateTime(2027, 3, 1)),
      false,
    );
  });
  test('Tạm dừng, nghỉ hiệp không tích lũy giờ', () async {
    final c = Counter()..start();
    expect(c.work.isRunning, true);
    c.hold();
    expect(c.work.isRunning, false);
    c.start();
    c.beginRest(15);
    expect(c.work.isRunning, false);
    expect(c.pause.isRunning, true);
    c.skip();
    expect(c.work.isRunning, true);
    c.hold();
  });
}
