import 'package:flutter/material.dart';

const lime = Color(0xffc1ff38);
const than = Color(0xff101214);
const the = Color(0xff1c1f23);
const phu = Color(0xffb7bcc1);
const dam = TextStyle(
  fontSize: 19,
  fontWeight: FontWeight.w700,
  letterSpacing: -.4,
);
const nho = TextStyle(fontSize: 13, color: phu);
const cach = SizedBox(height: 14);
ThemeData giaoDien() {
  final colors =
      ColorScheme.fromSeed(
        seedColor: lime,
        brightness: Brightness.dark,
      ).copyWith(
        primary: lime,
        onPrimary: than,
        surface: the,
        onSurface: Colors.white,
        surfaceContainerLow: the,
        secondary: lime,
        onSecondary: than,
        outline: const Color(0xff535a60),
      );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    colorScheme: colors,
    scaffoldBackgroundColor: than,
    appBarTheme: const AppBarTheme(
      backgroundColor: than,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontWeight: FontWeight.bold,
        fontSize: 21,
      ),
    ),
    cardTheme: CardThemeData(
      color: the,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(19)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(44, 46),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: the,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}

int anhTheoTen(String name) {
  final v = name.toLowerCase();
  if (RegExp('tay trước|cuốn|bắp tay').hasMatch(v)) return 9;
  if (RegExp('đi bộ|máy chạy').hasMatch(v)) return 12;
  if (RegExp('plank|leo núi').hasMatch(v)) return 10;
  if (RegExp('yoga').hasMatch(v)) return 11;
  if (RegExp('tạ đòn|chân|mông').hasMatch(v)) return 13;
  if (RegExp('phòng gym|tại gym').hasMatch(v)) return 8;
  if (RegExp('bụng|bung|core').hasMatch(v)) return 4;
  if (RegExp('chạy|đi bộ|cardio|vận động').hasMatch(v)) return 3;
  if (RegExp('giãn|linh hoạt|phục hồi').hasMatch(v)) return 5;
  if (RegExp('nguc|ngực|tăng cơ|tay sau').hasMatch(v)) return 1;
  return 2;
}

class AnhTap extends StatelessWidget {
  const AnhTap(
    this.so, {
    super.key,
    this.height = 158,
    this.child,
    this.radius = 18,
  });
  final int so;
  final double height, radius;
  final Widget? child;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/ht_premium/h$so.webp',
              fit: BoxFit.cover,
              alignment: so == 0 ? const Alignment(.5, -.3) : Alignment.center,
              errorBuilder: (_, __, ___) => const ColoredBox(
                color: the,
                child: Icon(Icons.fitness_center, color: lime),
              ),
            ),
          ),
          if (child != null)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: so == 0
                        ? Alignment.centerLeft
                        : Alignment.bottomLeft,
                    end: so == 0 ? Alignment.centerRight : Alignment.topRight,
                    colors: const [
                      Color(0xef090a0b),
                      Color(0x88090a0b),
                      Colors.transparent,
                    ],
                    stops: const [0, .49, .85],
                  ),
                ),
              ),
            ),
          SizedBox(width: double.infinity, height: height),
          if (child != null)
            Padding(padding: const EdgeInsets.all(16), child: child!),
        ],
      ),
    ),
  );
}

class Vong extends StatelessWidget {
  const Vong(this.ratio, this.label, {super.key, this.size = 74});
  final double ratio, size;
  final String label;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: CircularProgressIndicator(
            value: ratio.clamp(0, 1).toDouble(),
            strokeWidth: 7,
            strokeCap: StrokeCap.round,
            backgroundColor: const Color(0xff41464b),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(10),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: dam.copyWith(fontSize: size > 120 ? 34 : 18),
            ),
          ),
        ),
      ],
    ),
  );
}

class Tuan extends StatefulWidget {
  const Tuan(this.dates, {super.key, this.onChanged});
  final List<DateTime> dates;
  final ValueChanged<DateTime?>? onChanged;
  @override
  State<Tuan> createState() => _TuanState();
}

class _TuanState extends State<Tuan> {
  DateTime current = DateUtils.dateOnly(DateTime.now());
  DateTime? chosen;
  @override
  Widget build(BuildContext context) {
    final first = DateTime(
      current.year,
      current.month,
      current.day + 1 - current.weekday,
    );
    void shift(int n) => setState(() {
      current = DateTime(current.year, current.month, current.day + n);
      chosen = null;
      widget.onChanged?.call(null);
    });
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => shift(-7),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Center(
                child: Text(
                  'Tháng ${current.month} / ${current.year}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
            IconButton(
              onPressed: () => shift(7),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: List.generate(7, (i) {
            final date = DateTime(first.year, first.month, first.day + i);
            final on = DateUtils.isSameDay(date, chosen ?? DateTime.now());
            final mark = widget.dates.any((a) => DateUtils.isSameDay(a, date));
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() {
                  chosen = DateUtils.isSameDay(date, chosen) ? null : date;
                  widget.onChanged?.call(chosen);
                }),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: on ? lime : the,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Text(
                        i == 6 ? 'CN' : 'T${i + 2}',
                        style: TextStyle(fontSize: 11, color: on ? than : phu),
                      ),
                      Text(
                        '${date.day}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: on ? than : Colors.white,
                        ),
                      ),
                      CircleAvatar(
                        radius: 2.5,
                        backgroundColor: mark
                            ? (on ? than : lime)
                            : Colors.transparent,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
        if (chosen != null)
          TextButton(
            onPressed: () => shift(0),
            child: const Text('Hiện tất cả'),
          ),
        cach,
      ],
    );
  }
}
