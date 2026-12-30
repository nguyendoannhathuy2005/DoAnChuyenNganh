import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_tracker/hanh_trinh/catalog.dart';
import 'package:health_tracker/hanh_trinh/engine.dart';
import 'package:health_tracker/hanh_trinh/mix.dart';

void main() {
  final d = DateTime(2026, 1, 31);
  final custom = {
    'id': 'j_A',
    'ten': 'Kiểm thử',
    'mo_ta': 'Mô tả',
    'months': 6,
    'band': 2,
    'cadence': 2,
    'links': ['ht2_01'],
    'pattern': 'easy walk',
    'accent': 'march heel',
    'phases': ['core', '', '', '', ''],
  };
  Journal start(Goal g) => Journal.start(
    goal: g,
    start: d,
    months: 3,
    minute: 1080,
    weekdays: [1, 3, 5],
    minutes: 30,
    initial: reading(d, 170, 70),
  );
  setUp(() {
    revisions = {
      'j_A': {...custom},
    };
  });
  tearDown(() {
    revisions = {};
    Mix.current = null;
  });
  test('Ưu tiên theo nhóm và bảo toàn chế độ nhẹ', () {
    expect(suggest(2, false).first.id, 'j_A');
    expect(suggest(2, true).first.id, 'steady');
    revisions['j_A']!['an'] = true;
    expect(suggest(2, false).any((g) => g.id == 'j_A'), false);
  });
  test('Hành trình mới giữ cấu hình sau ẩn, sửa và đọc lại', () {
    Mix.current = Mix([
      {
        'id': 'ht2_01',
        'lich': [
          {
            'bai': [
              {'id': '25'},
            ],
          },
        ],
      },
    ], {});
    final j = start(suggest(2, false).first);
    revisions.clear();
    final restored = Journal(jsonDecode(jsonEncode(j.data)));
    expect(restored.goal.name, 'Kiểm thử');
    expect(restored.data['edition']['pool'], ['25']);
    expect(restored.nextMeasurement, DateTime(2026, 3, 31));
    expect(restored.due(DateTime(2026, 2, 28)), isNull);
    expect(
      notices(
        restored,
        d,
        ahead: 120,
      ).where((e) => e.type == 'do').map((n) => n.ref),
      ['2', '3'],
    );
    restored.measure(DateTime(2026, 3, 31), 170, 70);
    expect(restored.nextMeasurement, DateTime(2026, 4, 30));
    expect(restored.session(DateTime(2026, 2, 2))!.name, contains('Bụng'));
  });
  test('Hành trình cũ không nhận thay đổi mốc và tên', () {
    final old = start(goals.first);
    revisions[goals.first.id] = {...custom, 'id': goals.first.id, 'an': true};
    expect(old.goal.name, goals.first.name);
    expect(old.nextMeasurement, DateTime(2026, 2, 28));
  });
  test('Không lấy bài ẩn hoặc sai dụng cụ dù mẫu được ưu tiên', () {
    final db = Mix([], {
      '25': {'an': true},
      '26': {'dung_cu': 'Tạ đơn'},
      '27': {'dung_cu': 'Không dụng cụ'},
    });
    expect(
      db.select('easy', 0, 0, false, false, 3, preferred: ['25', '26', '27']),
      ['27'],
    );
  });
}
