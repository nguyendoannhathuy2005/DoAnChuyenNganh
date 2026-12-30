import 'package:flutter/material.dart';

import 'engine.dart';
import 'style.dart';
import 'catalog.dart';

class MeasureForm extends StatefulWidget {
  final DateTime day;
  final Data? previous;
  final String heading, action;
  final ValueChanged<Data> onNext;
  final bool locked;
  const MeasureForm({
    super.key,
    required this.day,
    required this.onNext,
    required this.heading,
    required this.action,
    this.previous,
    this.locked = false,
  });
  @override
  State<MeasureForm> createState() => _MeasureState();
}

class _MeasureState extends State<MeasureForm> {
  late final cm = TextEditingController(
    text: widget.previous?['cm']?.toString() ?? '',
  );
  final kg = TextEditingController();
  String? error;
  @override
  void dispose() {
    cm.dispose();
    kg.dispose();
    super.dispose();
  }

  Widget input(TextEditingController controller, String name, String unit) =>
      TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: controller == cm
            ? TextInputAction.next
            : TextInputAction.done,
        decoration: InputDecoration(labelText: name, suffixText: unit),
      );
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      title(widget.heading),
      sm,
      note(
        widget.previous == null
            ? 'Nhập chiều cao và cân nặng để xem vùng BMI của bạn. Dành cho người trưởng thành.'
            : 'Đo trong điều kiện tương tự lần trước. Bạn vẫn có thể tập nếu chưa muốn cập nhật.',
      ),
      gap,
      input(cm, 'Chiều cao', 'cm'),
      gap,
      input(kg, 'Cân nặng', 'kg'),
      gap,
      if (error != null) ...[note(error!, color: palette.last), sm],
      button(
        widget.action,
        widget.locked
            ? null
            : () {
                double value(TextEditingController c) =>
                    double.tryParse(c.text.trim().replaceAll(',', '.')) ??
                    double.nan;
                try {
                  final r = reading(widget.day, value(cm), value(kg));
                  FocusScope.of(context).unfocus();
                  widget.onNext(r);
                } on ArgumentError catch (e) {
                  setState(() => error = e.message.toString());
                }
              },
        icon: Icons.monitor_weight_outlined,
      ),
    ],
  );
}

class Configure extends StatefulWidget {
  final Data? initial;
  final DateTime day;
  final Future<void> Function(Journal j) onCreate;
  final bool busy, demo;
  const Configure({
    super.key,
    required this.day,
    required this.onCreate,
    this.initial,
    this.busy = false,
    this.demo = false,
  });
  @override
  State<Configure> createState() => _ConfigState();
}

class _ConfigState extends State<Configure> {
  late Data? r = widget.initial;
  int step = 0, place = 0, minute = 1080, cap = 30;
  int? overrideMonths;
  int get proposed => suggestedMonths(goal!, days.length, cap);
  int get months => overrideMonths ?? proposed;
  bool beginner = true, gentle = false, alerts = true, adult = false;
  Goal? goal;
  final days = <int>{1, 3, 5};
  late DateTime start = widget.day;
  int get band => level((r!['bmi'] as num).toDouble());
  bool get low => gentle || band >= 3;
  Widget question(String name, Widget content) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [gap, title(name, size: 16), sm, content],
  );
  void choose(Goal g) {
    setState(() {
      goal = g;
      overrideMonths = null;
      step = 2;
    });
  }

  Journal create() => Journal.start(
    goal: goal!,
    start: start,
    months: months,
    minute: minute,
    weekdays: days.toList(),
    minutes: cap,
    initial: r!,
    gentle: low,
    place: place,
    beginner: beginner,
    alerts: alerts,
  );
  @override
  Widget build(BuildContext context) {
    return page(key: ValueKey(step), [
      Row(
        children: [
          if (step != 0)
            IconButton(
              onPressed: () => setState(() => step--),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          Expanded(
            child: label(
              ['Thông tin của bạn', 'Chọn mục tiêu', 'Lịch của bạn'][step],
            ),
          ),
          note('0${step + 1} / 03'),
        ],
      ),
      sm,
      meter((step + 1) / 3),
      gap,
      if (step == 0) ...[
        if (widget.demo) ...[
          note(
            'Bản trải nghiệm • Dữ liệu chỉ dùng trên thiết bị này.',
            size: 13,
          ),
          gap,
        ],
        if (widget.initial == null)
          MeasureForm(
            day: widget.day,
            heading: 'Bắt đầu từ hôm nay',
            action: 'Xem BMI và gợi ý',
            locked: !adult,
            onNext: (data) => setState(() {
              r = data;
              step = 1;
            }),
          )
        else ...[
          bmiCard(r!),
          gap,
          button(
            'Chọn hành trình',
            adult ? () => setState(() => step = 1) : null,
          ),
        ],
        gap,
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: adult,
          onChanged: (v) => setState(() => adult = v!),
          title: const Text('Tôi là người trưởng thành và không mang thai.'),
        ),
        note(
          'BMI là chỉ số sàng lọc, không phân biệt cơ và mỡ. Các mốc dưới đây dành cho người trưởng thành châu Á. Nếu có bệnh nền, chấn thương hoặc giới hạn vận động, hãy trao đổi với chuyên gia trước khi tập.',
        ),
      ],
      if (step == 1) ...[
        bmiCard(
          r!,
          subtitle: [
            'Ưu tiên rèn sức mạnh. Nếu sụt cân ngoài ý muốn, hãy hỏi nhân viên y tế trước khi bắt đầu.',
            'Bạn có thể chọn mục tiêu theo sở thích và khả năng.',
            'Có thể bắt đầu với đi bộ và sức mạnh vừa sức.',
            'Ưu tiên các bài ít va chạm và điểm tựa chắc chắn.',
            'Nên trao đổi với chuyên gia y tế để xác định mức vận động phù hợp.',
          ][band],
        ),
        sm,
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Cách đọc thanh BMI'),
          children: [
            for (int i = 0; i < 5; i++)
              ListTile(
                leading: Icon(Icons.circle, size: 12, color: palette[i]),
                title: Text(levels[i]),
                trailing: Text(
                  [
                    '< 18,5',
                    '18,5 – < 23',
                    '23 – < 25',
                    '25 – < 30',
                    '≥ 30',
                  ][i],
                ),
              ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Ưu tiên vận động nhẹ'),
          subtitle: const Text('Hạn chế bài nằm sàn và động tác khó'),
          value: low,
          onChanged: band >= 3 ? null : (v) => setState(() => gentle = v),
        ),
        gap,
        title('Gợi ý cho bạn'),
        sm,
        note(
          'Thời hạn là thời gian rèn luyện dự kiến. Kết quả còn tùy từng người.',
        ),
        gap,
        ...goalList(),
      ],
      if (step == 2) ...[
        title(goal!.name),
        sm,
        note(goal!.description),
        question(
          'Thời hạn',
          options(
            lengths,
            months,
            (v) => setState(() => overrideMonths = v),
            (v) => '$v tháng',
          ),
        ),
        sm,
        note(
          'Gợi ý $proposed tháng theo quỹ thời gian. Nếu chỉ tập 2 ngày mỗi tuần hoặc tối đa 15 phút mỗi buổi, lịch tự dài thêm một mức, tối đa 24 tháng.',
        ),
        if (overrideMonths != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => overrideMonths = null),
              child: const Text('Dùng thời hạn tự động'),
            ),
          ),
        question(
          'Kinh nghiệm',
          options(
            [true, false],
            beginner,
            (v) => setState(() => beginner = v),
            (v) => v ? 'Mới tập' : 'Đã tập đều',
          ),
        ),
        question(
          'Điều kiện tập',
          options(
            [0, 1, 2],
            place,
            (v) => setState(() => place = v),
            (v) => places[v],
          ),
        ),
        question(
          'Thời gian tối đa mỗi buổi',
          options(
            [10, 15, 20, 30, 45, 60],
            cap,
            (v) => setState(() => cap = v),
            (v) => '$v phút',
          ),
        ),
        question(
          'Ngày tập • 2 đến 5 buổi/tuần',
          Wrap(
            spacing: 6,
            children: [
              for (int d = 1; d <= 7; d++)
                FilterChip(
                  showCheckmark: false,
                  selected: days.contains(d),
                  label: Text(
                    d == 7 ? 'CN' : 'T${d + 1}',
                    style: TextStyle(
                      color: days.contains(d) ? ink : Colors.white,
                    ),
                  ),
                  onSelected: (v) => setState(() {
                    if (v && days.length < 5) {
                      days.add(d);
                    } else if (!v) {
                      days.remove(d);
                    }
                  }),
                ),
            ],
          ),
        ),
        if (days.length < 2)
          note('Chọn ít nhất 2 ngày trong tuần.', color: palette[2]),
        gap,
        panel([
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_month_outlined, color: lime),
            title: const Text('Bắt đầu'),
            trailing: Text(dmy(start)),
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: start,
                firstDate: widget.day,
                lastDate: addDays(widget.day, 30),
              );
              if (mounted && d != null) setState(() => start = d);
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.alarm, color: lime),
            title: const Text('Giờ tập'),
            trailing: Text(hhmm(minute)),
            onTap: () async {
              final t = await selectTime(context, minute);
              if (mounted && t != null) setState(() => minute = t);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Nhắc lịch'),
            subtitle: Text(
              'Trước 15 phút, lúc ${hhmm((minute + 1425) % 1440)}${minute < 15 ? " hôm trước" : ""}. Kèm tổng kết tuần và mốc BMI.',
            ),
            value: alerts,
            onChanged: (v) => setState(() => alerts = v),
          ),
        ]),
        gap,
        if (days.length >= 2) ...[
          note(
            '${create().total} buổi  •  Mốc cuối ${dmy(create().end)}. Mỗi tuần thứ 4 là tuần nhẹ hơn. Các ngày tập liền nhau sẽ được giảm tải.',
          ),
          gap,
          button(
            'Tạo hành trình',
            widget.busy ? null : () => widget.onCreate(create()),
            icon: Icons.check_rounded,
          ),
        ],
      ],
    ]);
  }

  List<Widget> goalList() {
    final list = suggest(band, low);
    if (list.isEmpty) return [const Text('Chưa có hành trình đang mở.')];
    return [
      for (int i = 0; i < list.length; i++) ...[
        if (i == 4) ...[gap, title('Khám phá thêm', size: 21), gap],
        Material(
          color: surface,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => choose(list[i]),
            child: Padding(
              padding: const EdgeInsets.all(17),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        label(
                          '${list[i].months} tháng   •   ${i < 4 ? "Gợi ý" : "Chương trình"}',
                        ),
                        sm,
                        title(list[i].name, size: 19),
                        sm,
                        note(list[i].description),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Icon(Icons.arrow_forward_rounded, color: lime),
                ],
              ),
            ),
          ),
        ),
        sm,
      ],
    ];
  }
}

Future<int?> selectTime(BuildContext context, int m) async {
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
    builder: (c, w) => MediaQuery(
      data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
      child: w!,
    ),
  );
  return t == null ? null : t.hour * 60 + t.minute;
}
