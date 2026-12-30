import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_tracker/hanh_trinh/catalog.dart';
import 'package:health_tracker/hanh_trinh/engine.dart';
import 'package:health_tracker/hanh_trinh/mix.dart' show Mix, sourceByCode;
import 'package:health_tracker/hanh_trinh/style.dart';
import 'package:health_tracker/hanh_trinh/workout.dart';
import 'package:health_tracker/lo_trinh_tap_luyen.dart' show minhHoaV3;
import 'package:health_tracker/video_danh_muc.dart';
import 'package:health_tracker/video_truc_tuyen.dart';

void main() {
  final exercises = (jsonDecode(
    File('assets/ht_premium/bai_tap.json').readAsStringSync(),
  ) as Map).cast<String, Map<String, dynamic>>();
  final old = File('lib/thu_vien.dart')
      .readAsStringSync()
      .split('const _nguonPhim = {')
      .last
      .split('};')
      .first;
  final previous = RegExp(r"""['"](\d+)['"]\s*:""")
      .allMatches(old)
      .map((m) => m[1]!)
      .toSet();
  test('127 mã thư viện và toàn bộ động tác bổ sung có nguồn riêng', () {
    expect(previous, hasLength(52));
    final local = videoNgoaiTuyenMoi.keys.toSet();
    final net = videoTrucTuyen.keys.toSet();
    expect(local.intersection(net), isEmpty);
    expect(previous.intersection({...local, ...net}), isEmpty);
    expect(exercises.keys.where((k) => local.contains(k)), hasLength(5));
    expect(exercises.keys.where((k) => net.contains(k)), hasLength(70));
    expect(
      exercises.keys.toSet().difference({...local, ...net, ...previous}),
      isEmpty,
    );
    for (final code in moves.keys) {
      expect(
        {...previous, ...local, ...net},
        contains(sourceByCode[code] ?? code),
        reason: code,
      );
    }
    expect(videoTrucTuyen.values.map((v) => v.id).toSet(), hasLength(80));
    for (final e in videoTrucTuyen.entries) {
      expect(e.value.id, matches(RegExp(r'^[a-zA-Z0-9_-]{11}$')));
      expect(e.value.tacGia, isNotEmpty);
    }
    for (final k in local) {
      final file = File('assets/ht_premium/ht_video_$k.mp4');
      expect(file.lengthSync(), greaterThan(32000));
      expect(ascii.decode(file.readAsBytesSync().sublist(4, 8)), 'ftyp');
    }
  });

  testWidgets('Video trong Hành trình giữ trạng thái tạm dừng khi quay lại', (
    t,
  ) async {
    final b = Block('bird', 1, 60, 0, 5);
    final s = Session(DateTime(2026, 12, 25), 'Buổi tập thử', [b], 0, false);
    await t.pumpWidget(
      MaterialApp(
        theme: htTheme(),
        home: Workout(s, guide: minhHoaV3),
      ),
    );
    await t.pump();
    expect(find.text('Tạm dừng'), findsOneWidget);
    await t.tap(find.byType(NutVideoMang));
    await t.pumpAndSettle();
    expect(find.text('Mở trên YouTube'), findsOneWidget);
    expect(find.text('Sao chép liên kết'), findsOneWidget);
    await t.tap(find.text('Quay lại bài tập'));
    await t.pumpAndSettle();
    expect(find.text('Tiếp tục'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Giữ ảnh và tôn trọng trạng thái ẩn của bài', (t) async {
    addTearDown(() => Mix.current = null);
    final ex = {...exercises['9']!};
    Mix.current = Mix([], {'9': ex});
    int count = 0;
    Future<void> show() async {
      const b = Block('9', 1, 40, 0, 6, Move('Cuốn búa', 'Hướng dẫn', ''));
      await t.pumpWidget(
        MaterialApp(
          theme: htTheme(),
          home: Scaffold(
            body: Builder(
              builder: (c) => minhHoaV3(c, b.code, b.move, () {
                count++;
              }, b),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    await show();
    expect(find.byType(PageView), findsOneWidget);
    expect(find.text('Xem hướng dẫn'), findsOneWidget);
    await t.tap(find.byType(NutVideoMang));
    await t.pumpAndSettle();
    expect(count, 1);
    await t.pageBack();
    await t.pumpAndSettle();
    ex['an'] = true;
    await show();
    expect(find.byType(NutVideoMang), findsNothing);
  });
}
