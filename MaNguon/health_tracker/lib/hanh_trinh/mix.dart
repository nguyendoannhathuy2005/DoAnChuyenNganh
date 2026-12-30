import 'catalog.dart';

typedef Row = Map<String, dynamic>;

// Danh sách nguồn V2 theo buổi. ID lấy từ lo_trinh.json, không suy ra từ tên.
const sources = <String, List<int>>{
  'easy': [1, 2, 41, 42, 43, 53, 56],
  'walk': [36, 37, 39, 53, 1, 56],
  'move': [47, 50, 51, 52, 54, 55, 46, 49],
  'balance': [31, 32, 33, 43, 50, 55],
  'legs': [31, 32, 33, 34, 35, 45, 58],
  'upper': [16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30],
  'core': [6, 7, 8, 9, 10, 57],
  'cardio': [3, 5, 36, 37, 38, 39, 40, 59],
  'full': [2, 4, 5, 11, 12, 13, 14, 15, 44, 45, 58, 60],
  'light': [47, 48, 49, 50, 51, 52, 53, 54, 55],
};
const sourceByCode = {
  'squat': '95',
  'push': '575',
  'bridge': '109',
  'plank': '546',
  'crunch': '190',
  'curl': '225',
};

class Mix {
  final Map<String, Row> exercises;
  final Map<String, Row> plans;
  Mix(List<Row> visible, this.exercises)
    : plans = {for (final r in visible) r['id']: r};
  static Mix? current;
  Row? exercise(String code) => exercises[sourceByCode[code] ?? code];
  bool canUse(String code, int place, bool gentle, bool beginner, int tier) {
    final ex = exercises[code];
    if (ex == null || ex['an'] == true) return false;
    if (gentle &&
        !const {
          '20',
          '25',
          '141',
          '150',
          '151',
          '153',
          '253',
          '256',
          '531',
          '669',
          '776',
          '841',
          '850',
          '854',
          '362',
        }.contains(code)) {
      return false;
    }
    if ((beginner || tier < 2) &&
        (ex['do_kho'] != 'Người mới' ||
            const {
              '475',
              '337',
              '568',
              '575',
              '574',
              '188',
              '7',
              '280',
              '186',
              '372',
              '621',
              '615',
              '204',
              '96',
              '231',
              '245',
              '236',
              '346',
              '344',
              '80',
              '44',
              '53',
              '172',
              '64',
              '161',
            }.contains(code))) {
      return false;
    }
    if (const {
      '833',
      '615',
      '161',
      '36',
      '349',
      '204',
      '172',
      '44',
      '53',
      '64',
    }.contains(code)) {
      return false;
    }
    final equip = ex['dung_cu'];
    return const {'Không dụng cụ', 'Tường', 'Ghế'}.contains(equip) ||
        (place == 1 && equip == 'Tạ đơn') ||
        (place == 2 && equip != 'Xà và dây');
  }

  List<String> freeze(List links) => <String>{
    for (final id in links)
      if (plans[id] != null)
        for (final d in plans[id]!['lich'])
          for (final e in d['bai']) e['id'] as String,
  }.toList();
  List<String> select(
    String tag,
    int seed,
    int place,
    bool low,
    bool beginner,
    int tier, {
    List preferred = const [],
  }) {
    final pool = [...sources[tag]!];
    // Nếu có tạ hoặc phòng gym, ưu tiên các buổi dùng đúng thiết bị.
    final candidates = <String>{};
    for (int k = 0; k < preferred.length && candidates.length < 4; k++) {
      final id = preferred[(seed + k) % preferred.length];
      if (canUse(id, place, low, beginner, tier)) candidates.add(id);
    }
    for (int k = 0; k < pool.length && candidates.length < 12; k++) {
      final plan =
          plans['ht2_${pool[(seed + k) % pool.length].toString().padLeft(2, "0")}'];
      if (plan == null || plan['an'] == true) continue;
      final list = plan['lich'] as List;
      if (list.isEmpty) continue;
      final day = list[(seed + k) % list.length];
      for (final item in day['bai']) {
        final code = item['id'].toString();
        if (canUse(code, place, low, beginner, tier)) candidates.add(code);
      }
    }
    final ids = candidates.toList();
    bool equipped(String k) => !const {
      'Không dụng cụ',
      'Tường',
      'Ghế',
    }.contains(exercises[k]!['dung_cu']);
    if (place == 0 || low) return ids;
    return [
      ...ids.where(equipped).take(3),
      ...ids.where((id) => !equipped(id)),
      ...ids.where(equipped).skip(3),
    ];
  }

  Move translate(String code) {
    final row = exercise(code)!;
    return Move(
      row['ten'],
      (row['buoc'] as List).join('. '),
      row['en'] ?? '',
      timed: row['giay'] > 0,
    );
  }
}
