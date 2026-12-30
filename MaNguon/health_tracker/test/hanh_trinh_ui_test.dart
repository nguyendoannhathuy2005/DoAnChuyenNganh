import 'dart:io';

import 'package:health_tracker/thu_hanh_trinh.dart' as trial;

import 'dart:ui' as ui;
import 'dart:convert';

import 'package:flutter/material.dart' hide Row;
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:health_tracker/hanh_trinh/engine.dart';
import 'package:health_tracker/hanh_trinh/ports.dart';
import 'package:health_tracker/hanh_trinh/journey.dart';
import 'package:health_tracker/hanh_trinh/mix.dart';
import 'package:health_tracker/hanh_trinh/catalog.dart';
import 'package:health_tracker/hanh_trinh/style.dart';
import 'package:health_tracker/hanh_trinh/notifier.dart';

const snapshot = bool.fromEnvironment('SNAP');
final d = DateTime(2027, 2, 1);
final outer = GlobalKey();
Widget screen(MemoryStore store, {DateTime? day, bool demo = false}) =>
    RepaintBoundary(
      key: outer,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: htTheme(),
        home: Journey(
          store: store,
          alerts: NoAlerts(),
          now: () => day ?? d,
          demo: demo,
        ),
      ),
    );
Future<void> image(WidgetTester t, String file) async {
  if (!snapshot) return;
  await t.pumpAndSettle();
  final boundary =
      outer.currentContext!.findRenderObject() as RenderRepaintBoundary;
  await t.runAsync(() async {
    final capture = await boundary.toImage(pixelRatio: 2);
    final bytes = await capture.toByteData(format: ui.ImageByteFormat.png);
    await Directory('build/kiem_tra').create(recursive: true);
    await File('build/kiem_tra/$file.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    capture.dispose();
  });
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    {
      final loader = FontLoader('Inter')
        ..addFont(rootBundle.load('assets/ht_premium/Inter_400Regular.ttf'))
        ..addFont(rootBundle.load('assets/ht_premium/Inter_700Bold.ttf'));
      await loader.load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    }
    Mix.current = Mix(
      (jsonDecode(
        File('assets/ht_premium/lo_trinh.json').readAsStringSync(),
      ) as List).cast<Row>(),
      (jsonDecode(
        File('assets/ht_premium/bai_tap.json').readAsStringSync(),
      ) as Row).cast<String, Row>(),
    );
  });
  tearDownAll(() {
    Mix.current = null;
  });
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f.first);
    await t.pumpAndSettle();
    await t.tap(f.first);
    await t.pumpAndSettle();
  }

  Future<void> prepare(WidgetTester t, {double w = 390}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = Size(w, 844);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
  }

  Future<void> stop(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
  }

  testWidgets('Tạo mới từ BMI đến lịch, chạy và dừng sớm không hoàn tất buổi', (
    t,
  ) async {
    await prepare(t);
    final store = MemoryStore();
    await t.pumpWidget(screen(store));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, '170');
    await t.enterText(find.byType(TextField).last, '70,0');
    await tap(t, find.byType(CheckboxListTile));
    await tap(t, find.text('Xem BMI và gợi ý'));
    expect(find.text('Thừa cân'), findsOneWidget);
    await image(t, '01_Goi_y');
    await tap(t, find.text('Nhẹ bước, bền sức'));
    await tap(t, find.text('6 tháng'));
    await image(t, '02_Cai_dat');
    await t.dragUntilVisible(
      find.text('Tạo hành trình'),
      find.byType(ListView).first,
      const Offset(0, -260),
    );
    await tap(t, find.text('Tạo hành trình'));
    expect(store.snapshot?['months'], 6);
    await image(t, '03_Hom_nay');
    await tap(t, find.text('Lịch tập'));
    await image(t, '04_Lich_tap');
    await tap(t, find.text('Hôm nay'));
    await tap(t, find.text('Bắt đầu tập'));
    expect(find.text('Tạm dừng'), findsOneWidget);
    await image(t, '06_Dong_ho');
    await tap(t, find.text('Kết thúc buổi tập'));
    await tap(t, find.text('Thoát buổi tập'));
    expect(store.snapshot?['logs'], isEmpty);
    await stop(t);
  });
  testWidgets('Mốc tháng mở đúng một lần, hỗ trợ dấu phẩy, lại khóa sau lưu', (
    t,
  ) async {
    await prepare(t);
    final j = Journal.start(
      goal: goals[9],
      start: d,
      months: 6,
      minute: 1080,
      weekdays: [1, 3, 5],
      minutes: 30,
      initial: reading(d, 170, 70),
    );
    for (int i in [0, 2, 4, 7, 9, 11, 14, 16, 18, 21, 23]) {
      final time = addDays(d, i), s = j.session(time)!;
      j.finish(s, s.seconds, 1, s.blocks.length, time);
    }
    final store = MemoryStore(j.data);
    await t.pumpWidget(screen(store, day: monthMark(d, 1)));
    await t.pumpAndSettle();
    await tap(t, find.text('Tiến độ'));
    await image(t, '05_Tien_do');
    await tap(t, find.text('Cập nhật BMI'));
    await t.enterText(find.byType(TextField).last, '69,5');
    await tap(t, find.text('Lưu chỉ số'));
    expect(Journal(store.snapshot!).last, 1);
    expect(find.text('Cập nhật BMI'), findsNothing);
    await stop(t);
  });
  testWidgets('Mở thông báo khi tải trang và không ghi dữ liệu mô phỏng', (
    t,
  ) async {
    await prepare(t, w: 355);
    final p = Journal.start(
      goal: goals.last,
      start: d,
      months: 24,
      minute: 1080,
      weekdays: [1, 3, 5],
      minutes: 10,
      initial: reading(d, 165, 61),
    );
    final store = MemoryStore(p.data);
    routeJourney('ht3|tap|2027-02-01');
    await t.pumpWidget(screen(store, demo: true));
    await t.pumpAndSettle();
    expect(htPayload.value, isNull);
    expect(find.textContaining('gồm khởi động'), findsOneWidget);
    Navigator.pop(t.element(find.textContaining('gồm khởi động')));
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Thử các cột mốc'));
    await tap(t, find.text('Mốc BMI tiếp theo'));
    await tap(t, find.text('Cập nhật BMI'));
    await t.enterText(find.byType(TextField).last, '60');
    await tap(t, find.text('Lưu chỉ số'));
    expect(Journal(store.snapshot!).last, 0);
    await stop(t);
  });
  testWidgets('Mở điểm vào bản thử cùng thư viện gốc, không cần Firebase', (
    t,
  ) async {
    await prepare(t);
    final demo = await t.runAsync(trial.banThu);
    await t.pumpWidget(demo!);
    await t.pumpAndSettle();
    expect(find.text('Hành trình • Bản thử'), findsOneWidget);
    expect(Mix.current!.exercises.length, 127);
    await stop(t);
  });
  testWidgets('Đổi mục tiêu dùng lại lần đo hiện tại và cần xác nhận', (
    t,
  ) async {
    await prepare(t);
    final j = Journal.start(
      goal: goals.last,
      start: d,
      months: 24,
      minute: 1080,
      weekdays: [1, 3, 5],
      minutes: 30,
      initial: reading(d, 170, 70),
    );
    final store = MemoryStore(j.data);
    await t.pumpWidget(screen(store));
    await t.pumpAndSettle();
    await t.dragUntilVisible(
      find.text('Đổi hành trình'),
      find.byType(ListView).first,
      const Offset(0, -240),
    );
    await tap(t, find.text('Đổi hành trình'));
    await tap(t, find.byType(CheckboxListTile));
    await tap(t, find.text('Chọn hành trình'));
    await tap(t, find.text('Nhẹ bước, bền sức'));
    await t.dragUntilVisible(
      find.text('Tạo hành trình'),
      find.byType(ListView).first,
      const Offset(0, -260),
    );
    await tap(t, find.text('Tạo hành trình'));
    await tap(t, find.text('Quay lại'));
    expect(Journal(store.snapshot!).goal.id, goals.last.id);
    await tap(t, find.text('Tạo hành trình'));
    await tap(
      t,
      find.widgetWithText(FilledButton, 'Chuyển sang hành trình mới'),
    );
    final current = Journal(store.snapshot!);
    expect(current.goal.id, 'lean');
    expect(current.latest['kg'], 70);
    expect(current.due(d), isNull);
    await stop(t);
  });
}
