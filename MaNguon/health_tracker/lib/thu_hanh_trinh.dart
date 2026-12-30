// Chạy riêng để kiểm tra các mốc mà không ghi vào tài khoản thật.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'hanh_trinh/engine.dart';
import 'hanh_trinh/journey.dart';
import 'hanh_trinh/mix.dart' show Mix;
import 'hanh_trinh/ports.dart';
import 'hanh_trinh/style.dart';
import 'lo_trinh_tap_luyen.dart' show minhHoaV3;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(await banThu());
}

Future<Widget> banThu() async {
  final plans = (jsonDecode(
    await rootBundle.loadString('assets/ht_premium/lo_trinh.json'),
  ) as List).cast<Data>();
  final moves = (jsonDecode(
    await rootBundle.loadString('assets/ht_premium/bai_tap.json'),
  ) as Data).cast<String, Data>();
  Mix.current = Mix(plans, moves);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: htTheme(),
    home: Journey(
      store: MemoryStore(),
      alerts: NoAlerts(),
      demo: true,
      guide: minhHoaV3,
    ),
  );
}
