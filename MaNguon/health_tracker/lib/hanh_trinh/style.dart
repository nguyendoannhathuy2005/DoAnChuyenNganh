import 'package:flutter/material.dart';

import 'catalog.dart';
import 'engine.dart';

const lime = Color(0xffc1ff38),
    ink = Color(0xff101214),
    surface = Color(0xff1c1f23),
    soft = Color(0xffb6bdc4),
    edge = Color(0xff32373d);
const palette = [
  Color(0xff65bcff),
  lime,
  Color(0xffffd558),
  Color(0xffff9953),
  Color(0xffff7079),
];
const gap = SizedBox(height: 16), sm = SizedBox(height: 8);
ThemeData htTheme() {
  final theme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'Inter',
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: lime,
          brightness: Brightness.dark,
          surface: surface,
        ).copyWith(
          primary: lime,
          onPrimary: ink,
          secondary: lime,
          onSecondary: ink,
          secondaryContainer: lime,
          onSecondaryContainer: ink,
        ),
    scaffoldBackgroundColor: ink,
  );
  return theme.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: ink,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Colors.white,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        fontFamily: 'Inter',
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: surface,
      indicatorColor: lime,
      height: 70,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: edge),
      ),
    ),
    chipTheme: theme.chipTheme.copyWith(
      selectedColor: lime,
      backgroundColor: surface,
      showCheckmark: false,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      side: const BorderSide(color: edge),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        foregroundColor: ink,
        backgroundColor: lime,
        minimumSize: const Size(80, 54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(
          fontSize: 16,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

Widget title(String s, {double size = 24, Color color = Colors.white}) => Text(
  s,
  style: TextStyle(
    color: color,
    fontSize: size,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    height: 1.23,
  ),
);
Widget note(String s, {Color color = soft, double size = 14}) => Text(
  s,
  style: TextStyle(color: color, height: 1.45, fontSize: size),
);
Widget label(String s, {Color color = lime}) => Text(
  s.toUpperCase(),
  style: TextStyle(
    color: color,
    fontSize: 11,
    letterSpacing: 1.25,
    fontWeight: FontWeight.w700,
  ),
);
Widget panel(
  List<Widget> children, {
  Color color = surface,
  Color line = edge,
  EdgeInsets padding = const EdgeInsets.all(18),
}) => Material(
  color: color,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(22),
    side: BorderSide(color: line),
  ),
  clipBehavior: Clip.antiAlias,
  child: Padding(
    padding: padding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  ),
);
Widget button(
  String s,
  VoidCallback? tap, {
  IconData icon = Icons.arrow_forward_rounded,
}) => SizedBox(
  width: double.infinity,
  child: FilledButton.icon(
    onPressed: tap,
    icon: Icon(icon),
    label: Text(s, textAlign: TextAlign.center),
  ),
);
Widget page(List<Widget> content, {Key? key}) => Align(
  alignment: Alignment.topCenter,
  child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 580),
    child: ListView(
      key: key,
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 38),
      children: content,
    ),
  ),
);
Widget options<T>(
  List<T> all,
  T value,
  void Function(T) change,
  String Function(T) display,
) => Wrap(
  spacing: 8,
  runSpacing: 3,
  children: [
    for (final v in all)
      ChoiceChip(
        label: Text(
          display(v),
          style: TextStyle(
            color: value == v ? ink : Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        selected: value == v,
        onSelected: (_) => change(v),
      ),
  ],
);
Widget meter(double ratio) => ClipRRect(
  borderRadius: BorderRadius.circular(6),
  child: LinearProgressIndicator(
    value: ratio.clamp(0, 1),
    backgroundColor: edge,
    minHeight: 7,
    color: lime,
  ),
);
Widget bmiCard(Data r, {String? subtitle}) {
  final b = (r['bmi'] as num).toDouble(), i = level(b);
  final limits = [0.0, 18.5, 23.0, 25.0, 30.0, 45.0];
  final start = i == 0 ? 12.0 : limits[i];
  final frac = ((b - start) / (limits[i + 1] - start)).clamp(.05, .95);
  return panel([
    label('Chỉ số BMI', color: soft),
    sm,
    Row(
      children: [
        title(showBmi(b), size: 36),
        const SizedBox(width: 14),
        Expanded(child: title(levels[i], color: palette[i], size: 19)),
      ],
    ),
    sm,
    Semantics(
      label: 'BMI ${showBmi(b)}. ${levels[i]}',
      child: LayoutBuilder(
        builder: (_, c) => SizedBox(
          height: 54,
          child: Stack(
            children: [
              Positioned(
                top: 16,
                left: 0,
                right: 0,
                child: Row(
                  children: [
                    for (final color in palette)
                      Expanded(
                        child: Container(
                          height: 9,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(
                top: 0,
                left: ((i + frac) * c.maxWidth / 5 - 10).clamp(
                  0,
                  c.maxWidth - 20,
                ),
                child: const Icon(
                  Icons.arrow_drop_down,
                  size: 20,
                  color: Colors.white,
                ),
              ),
              for (int n = 1; n < 5; n++)
                Positioned(
                  top: 30,
                  left: n * c.maxWidth / 5 - 21,
                  width: 42,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: note(['18,5', '23', '25', '30'][n - 1], size: 12),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
    note(
      '${r["cm"]} cm   ·   ${r["kg"]} kg   ·   ${dmy(DateTime.parse(r["date"]))}',
    ),
    if (subtitle != null) ...[sm, note(subtitle, color: Colors.white)],
  ]);
}

Future<bool> confirm(BuildContext context, String text, String action) =>
    showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(action),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(action),
          ),
        ],
      ),
    ).then((ok) => ok == true);
void say(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}
