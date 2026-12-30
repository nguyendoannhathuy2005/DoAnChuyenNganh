import 'package:flutter_test/flutter_test.dart';

import 'package:health_tracker/hanh_trinh/catalog.dart';
import 'package:health_tracker/hanh_trinh/engine.dart';
import 'package:health_tracker/hanh_trinh/ports.dart';

void main() {
  final d = DateTime(2027, 1, 31);
  Journal plan({
    int m = 6,
    int minute = 1080,
    List<int> days = const [1, 3, 5],
  }) => Journal.start(
    goal: goals[9],
    start: d,
    months: m,
    minute: minute,
    weekdays: days,
    minutes: 30,
    initial: reading(d, 170, 70),
  );
  test('Các mốc BMI và tránh làm tròn nhầm nhóm', () {
    expect(
      [18.49, 18.5, 22.5, 22.99, 23.0, 24.999, 25.0, 29.9, 30.0].map(level),
      [0, 1, 1, 1, 2, 2, 3, 3, 4],
    );
    expect(showBmi(22.99), '< 23,0');
    expect(() => reading(d, 0, 70), throwsArgumentError);
    expect(() => reading(d, 170, double.nan), throwsArgumentError);
  });
  test('Mốc cuối tháng và năm nhuận', () {
    expect(monthMark(d, 1), DateTime(2027, 2, 28));
    expect(monthMark(d, 2), DateTime(2027, 3, 31));
    expect(monthMark(DateTime(2028, 1, 31), 1), DateTime(2028, 2, 29));
    expect(monthMark(DateTime(2028, 2, 29), 12), DateTime(2029, 2, 28));
    expect(plan(m: 24).end, DateTime(2029, 1, 31));
  });
  test('Không đo trước hạn hoặc đo trùng, bỏ lỡ chỉ ghi mốc hiện tại', () {
    final j = plan();
    expect(() => j.measure(DateTime(2027, 2, 27), 170, 70), throwsStateError);
    j.measure(DateTime(2027, 2, 28), 170, 69);
    expect(() => j.measure(DateTime(2027, 2, 28), 170, 69), throwsStateError);
    expect(j.nextMeasurement, DateTime(2027, 3, 31));
    j.measure(DateTime(2027, 5, 30), 170, 69);
    expect(j.last, 3);
    expect(j.readings.length, 3);
    expect(j.due(DateTime(2027, 5, 31)), isNull);
    expect(j.nextMeasurement, DateTime(2027, 6, 27));
    j.measure(DateTime(2027, 8, 1), 170, 68);
    expect(j.last, 6);
    expect(j.nextMeasurement, isNull);
  });
  test(
    'Lịch trên toàn bộ 22 chương trình x 8 thời hạn, khác biệt và thời lượng',
    () {
      final signatures = <String>{};
      for (final g in goals) {
        for (final m in lengths) {
          final plan = Journal.start(
            goal: g,
            start: d,
            months: m,
            minute: 1080,
            weekdays: [1, 3, 5],
            minutes: 30,
            initial: reading(d, 170, 70),
          );
          final sessions = [
            for (int i = 0; i < plan.count; i++) ?plan.session(addDays(d, i)),
          ];
          if (m == 6) {
            signatures.add(
              sessions
                  .map((s) => s.blocks.map((b) => b.code).join('/'))
                  .join(';'),
            );
          }
          expect(sessions.length, plan.total);
          expect(
            sessions.every(
              (s) =>
                  s.minutes <= 30 &&
                  s.minutes > 0 &&
                  s.blocks.first.code == 'warm' &&
                  s.blocks.last.code == 'cool' &&
                  s.blocks.every(
                    (b) =>
                        moves.containsKey(b.code) &&
                        b.code != 'curl' &&
                        b.sets > 0 &&
                        b.seconds > 0,
                  ),
            ),
            isTrue,
          );
          expect(plan.session(plan.end), isNull);
        }
      }
      expect(signatures.length, goals.length);
    },
  );
  test('Chế độ nhẹ, dụng cụ và giới hạn thời gian', () {
    for (final cap in [10, 15, 20, 30, 45, 60]) {
      final j = plan(m: 24)..data['gentle'] = true;
      j.data['minutes'] = cap;
      for (int i = 0; i < j.count; i++) {
        final s = j.session(addDays(d, i));
        if (s != null) {
          expect(
            s.minutes <= cap &&
                s.blocks.every(
                  (b) => ![
                    'plank',
                    'bird',
                    'squat',
                    'push',
                    'bridge',
                    'crunch',
                    'curl',
                  ].contains(b.code),
                ),
            isTrue,
          );
        }
      }
    }
  });
  test(
    'Nhắc trước 15 phút kể cả qua nửa đêm, không nhắc tập vào ngày nghỉ',
    () {
      final j = plan(minute: 5);
      final ns = notices(j, d);
      expect(ns.first.at, DateTime(2027, 1, 31, 23, 50));
      expect(ns.first.payload, 'ht3|tap|2027-02-01');
      expect(ns.where((n) => n.type == 'do').length, 6);
      expect(
        ns.where((n) => n.type == 'tuan').first.at,
        DateTime(2027, 2, 7, 19),
      );
      expect(
        ns
            .where((n) => n.type == 'tap')
            .every((n) => j.hasSession(DateTime.parse(n.ref))),
        isTrue,
      );
      expect(notices(plan(), d).first.at, DateTime(2027, 2, 1, 17, 45));
      j.data['alerts'] = false;
      expect(notices(j, d), isEmpty);
    },
  );
  test('Buổi kết thúc không mở lượt BMI và không cộng trùng thời gian', () {
    final j = plan(), s = j.next(d)!;
    expect(() => j.finish(s, 1, 0, s.blocks.length, s.at), throwsStateError);
    j.finish(s, s.seconds, 1, s.blocks.length, s.at);
    expect(j.due(s.at), isNull);
    expect(
      () => j.finish(s, s.seconds, 1, s.blocks.length, s.at),
      throwsStateError,
    );
    expect(j.summary(0).full, 1);
    expect(j.summary(0).seconds, s.seconds);
    expect(notices(j, d).any((n) => n.ref == s.id), isFalse);
    final second = j.next(d)!;
    j.finish(second, 360, 3, 1, second.at);
    expect(j.complete, 1);
    expect(j.advice, -1);
    j.adjust(second.at, -1);
    expect(j.advice, 0);
    expect(j.adjustment(addDays(second.at, 1)), -1);
  });
  test('Dời buổi không làm tăng số buổi hoặc trùng ngày', () {
    final j = plan();
    final total = j.total;
    final last = DateTime(2027, 2, 5);
    final target = j.available(last, addDays(last, 1))!;
    j.move(last, target, addDays(last, 1));
    expect(j.total, total);
    expect(j.session(last), isNull);
    expect(j.session(target), isNotNull);
    expect(() => j.move(last, target, target), throwsStateError);
  });
  test('Chống ghi đè khi lưu từ hai phiên', () async {
    final store = MemoryStore();
    final j = plan()..data['rev'] = 1;
    await store.save(j.data, 0);
    expect(() => store.save(j.data, 0), throwsA(isA<RevisionConflict>()));
  });

  test('Lịch bận sẽ kéo dài thời gian gợi ý nhưng không vượt 24 tháng', () {
    final g = goals.firstWhere((g) => g.id == 'abs');
    expect(suggestedMonths(g, 3, 30), 6);
    expect(suggestedMonths(g, 2, 30), 9);
    expect(suggestedMonths(g, 4, 10), 9);
    expect(suggestedMonths(goals.last, 2, 10), 24);
  });
  test('Đo muộn không dồn thông báo, chuyển vận động nhẹ từ ngày sau', () {
    final j = plan();
    final now = DateTime(2027, 5, 30);
    j.measure(now, 170, 80);
    final alerts = notices(j, now).where((e) => e.type == 'do').toList();
    expect(alerts.first.at.day, 27);
    for (int i = 1; i < alerts.length; i++) {
      expect(diff(alerts[i].at, alerts[i - 1].at), greaterThanOrEqualTo(28));
    }
    j.preferLight(now);
    expect(j.gentleAt(now), false);
    expect(j.gentleAt(addDays(now, 1)), true);
  });
}
