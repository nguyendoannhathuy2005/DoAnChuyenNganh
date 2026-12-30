import 'dart:async';

import 'package:flutter/material.dart';

import 'catalog.dart';
import 'engine.dart';
import 'ports.dart';
import 'setup.dart';
import 'style.dart';
import 'workout.dart';
import 'notifier.dart';

class Journey extends StatefulWidget {
  final Store store;
  final Alerts alerts;
  final Clock now;
  final Guide? guide;
  final bool demo;
  final VoidCallback? openV2;
  final Data? initial;
  final Future<bool> Function()? beforeWorkout;
  final bool startToday;
  const Journey({
    super.key,
    required this.store,
    required this.alerts,
    this.now = AndroidAlerts.vietnam,
    this.guide,
    this.demo = false,
    this.openV2,
    this.initial,
    this.beforeWorkout,
    this.startToday = false,
  });
  @override
  State<Journey> createState() => _JourneyState();
}

class _JourneyState extends State<Journey> with WidgetsBindingObserver {
  Journal? j;
  bool loading = true,
      busy = false,
      newPlan = false,
      failed = false,
      running = false;
  String? warning;
  int tab = 0, w = 0, offset = 0;
  Timer? refresh;
  late String lastDate;
  RunResult? retry;
  Session? sessionRetry;
  DateTime get now => widget.now().add(Duration(days: offset));
  DateTime get today => date(now);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    lastDate = key(now);
    htPayload.addListener(receive);
    refresh = Timer.periodic(const Duration(minutes: 1), (_) => resume());
    load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) resume();
  }

  void resume() {
    if (!mounted || loading || busy || running || j == null) return;
    if (lastDate != key(now)) {
      setState(() {
        lastDate = key(now);
        w = j!.week(today);
      });
      sync();
    }
    receive();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    htPayload.removeListener(receive);
    refresh?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final raw = await widget.store.load();
      if (!mounted) return;
      final plan = raw == null ? null : Journal(raw);
      if (plan != null) {
        plan.goal;
        plan.latest;
        plan.next(today);
      }
      setState(() {
        j = plan;
        w = plan?.week(today) ?? 0;
        loading = false;
        failed = false;
      });
      if (j != null) {
        sync();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          receive();
          if (widget.startToday && plan != null) {
            final s = plan.session(today);
            if (s != null) run(s);
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          failed = true;
        });
      }
    }
  }

  Future<void> sync({bool ask = false}) async {
    if (widget.demo && offset != 0) return;
    String? msg;
    try {
      msg = await widget.alerts.sync(j, now, ask: ask);
    } catch (_) {
      msg =
          'Chưa đồng bộ được nhắc lịch. Kiểm tra quyền thông báo rồi thử lại.';
    }
    if (mounted) setState(() => warning = msg);
  }

  Future<bool> save(
    Journal next, {
    bool archive = false,
    bool ask = false,
  }) async {
    if (busy || !mounted) return false;
    setState(() => busy = true);
    final prev = j?.data['rev'] as int? ?? 0;
    next.data['rev'] = prev + 1;
    try {
      if (!widget.demo || offset == 0) {
        await widget.store.save(next.data, prev, archive: archive);
      }
      if (!mounted) return false;
      setState(() {
        j = next;
        newPlan = false;
      });
      unawaited(sync(ask: ask));
      return true;
    } on RevisionConflict {
      await load();
      if (mounted) {
        say(
          context,
          'Dữ liệu đã đổi ở thiết bị khác. Đã tải lại, hãy kiểm tra trước khi lưu.',
        );
      }
      return false;
    } catch (_) {
      if (mounted) {
        say(
          context,
          'Chưa lưu được. Kiểm tra kết nối và quyền truy cập, sau đó thử lại.',
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Journal copy() => Journal(clone(j!.data));
  void receive() {
    final payload = htPayload.value;
    if (!mounted || j == null || running || busy || payload == null) return;
    final list = payload.split('|');
    if (list.length < 3 || list[0] != 'ht3') return;
    htPayload.value = null;
    final day = DateTime.tryParse(list[2]);
    setState(() {
      tab = list[1] == 'tuan' || list[1] == 'do' ? 2 : 0;
      if (tab == 2) {
        w = (int.tryParse(list[2]) ?? j!.week(today)).clamp(
          0,
          (j!.count - 1) ~/ 7,
        );
      }
      if (list[1] == 'do') w = j!.week(today);
    });
    if (list[1] == 'tap' &&
        day != null &&
        j!.hasSession(day) &&
        !j!.logs.containsKey(key(day)) &&
        diff(day, today) >= 0) {
      final s = j!.session(day)!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) details(s);
      });
    }
  }

  Future<void> measure() async {
    if (j!.due(today) == null || busy) return;
    bool sending = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            22,
            20,
            MediaQuery.viewInsetsOf(ctx).bottom + 28,
          ),
          child: MeasureForm(
            day: today,
            previous: j!.latest,
            heading: 'Mốc tháng ${j!.due(today) ?? j!.last}',
            action: 'Lưu chỉ số',
            locked: sending,
            onNext: (data) async {
              if (sending || busy || j!.due(today) == null) return;
              final next = copy()..measure(today, data['cm'], data['kg']);
              update(() => sending = true);
              final ok = await save(next);
              if (!ctx.mounted) return;
              if (ok) {
                Navigator.pop(ctx);
                setState(() => tab = 2);
              } else {
                update(() => sending = false);
              }
            },
          ),
        ),
      ),
    );
  }

  Future<void> commit(Session s, RunResult result) async {
    if (busy || j!.logs.containsKey(s.id)) return;
    final next = copy()
      ..finish(s, result.seconds, result.rating, result.finished, today);
    final ok = await save(next);
    if (!mounted) return;
    setState(() {
      retry = ok || j!.logs.containsKey(s.id) ? null : result;
      sessionRetry = retry == null ? null : s;
      tab = 0;
    });
    if (ok) {
      say(
        context,
        'Đã lưu ${clock(result.seconds)} thực tập. Cảm ơn bạn đã dành thời gian cho mình!',
      );
    }
  }

  Future<void> run(Session s) async {
    if (running ||
        busy ||
        retry != null ||
        s.id != key(today) ||
        j!.logs.containsKey(s.id)) {
      return;
    }
    running = true;
    if (widget.beforeWorkout != null) {
      try {
        if (!await widget.beforeWorkout!()) {
          if (mounted) {
            say(
              context,
              'Dừng đồng hồ của buổi đang mở trước khi tập hành trình.',
            );
          }
          running = false;
          return;
        }
      } catch (_) {
        if (mounted) say(context, 'Kiểm tra kết nối trước khi tập.');
        running = false;
        return;
      }
      if (!mounted) return;
    }
    final result = await Navigator.push<RunResult>(
      context,
      MaterialPageRoute(builder: (_) => Workout(s, guide: widget.guide)),
    );
    if (mounted && result != null) await commit(s, result);
    running = false;
    resume();
  }

  void details(Session s) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: .84,
        child: page([
          label('${dmy(s.at)}  •  ${hhmm(j!.time)}'),
          gap,
          title(s.name),
          sm,
          note(
            'Khoảng ${s.minutes} phút • ${s.blocks.length} phần, gồm khởi động và thả lỏng.',
          ),
          gap,
          if (s.id == key(today) && !j!.logs.containsKey(s.id) && retry == null)
            button('Bắt đầu tập', () {
              Navigator.pop(ctx);
              run(s);
            }, icon: Icons.play_arrow_rounded),
          sm,
          for (final (i, b) in s.blocks.indexed) ...[
            panel([
              title('${i + 1}. ${b.move.name}', size: 17),
              sm,
              note(
                '${b.dose}${b.sets > 1 ? "  ·  Nghỉ ${b.rest} giây" : ""}',
                color: lime,
              ),
              sm,
              note(b.move.tip),
            ]),
            sm,
          ],
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
        ]),
      ),
    );
  }

  Widget milestone(Journal plan) {
    final n = plan.due(today);
    if (n == null) {
      return panel([
        label('Mốc đo BMI', color: soft),
        sm,
        title(
          plan.nextMeasurement == null
              ? 'Đã ghi nhận mốc cuối'
              : dmy(plan.nextMeasurement!),
          size: 20,
        ),
        sm,
        note(
          plan.nextMeasurement == null
              ? 'Bạn có thể xem lại toàn bộ kết quả bên dưới.'
              : plan.interval > 1
              ? 'Đo lại mỗi ${plan.interval} tháng và tại mốc cuối, cách lần trước ít nhất 28 ngày.'
              : 'Mỗi tháng chỉ mở một lượt. Kết thúc buổi tập không mở thêm lượt đo.',
        ),
      ]);
    }
    return panel([
      label('Mốc tháng $n'),
      sm,
      title('Cùng nhìn lại chặng vừa qua', size: 20),
      sm,
      note(
        'Bạn đã dành ${clock(plan.seconds)} để vận động. Bạn có thể cập nhật chỉ số khi sẵn sàng.',
      ),
      gap,
      button(
        'Cập nhật BMI',
        busy ? null : measure,
        icon: Icons.monitor_weight_outlined,
      ),
    ], line: lime);
  }

  Widget top(Journal p) => panel([
    Row(
      children: [
        Expanded(
          child: label('${p.months} tháng  •  ${phases[p.phase(today)]}'),
        ),
        const Icon(Icons.bolt, color: lime),
      ],
    ),
    sm,
    title(p.goal.name, size: 25),
    gap,
    meter(p.complete / p.total),
    sm,
    note(
      '${p.complete}/${p.total} buổi trọn vẹn  •  ${clock(p.seconds)} thực tập',
    ),
    sm,
    note('${dmy(p.start)}  –  ${dmy(p.end)}', size: 13),
  ]);
  Widget sessionCard(Session s, bool todayCard) {
    final p = j!;
    return panel([
      label(
        todayCard
            ? 'Hôm nay   •   ${hhmm(p.time)}'
            : 'Sắp tới   •   ${dm(s.at)}  ${hhmm(p.time)}',
      ),
      sm,
      title(s.name, size: 22),
      sm,
      note('Khoảng ${s.minutes} phút  •  ${s.blocks.length} phần'),
      gap,
      ...s.blocks
          .take(3)
          .map(
            (b) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                children: [
                  const Icon(Icons.circle, size: 7, color: lime),
                  const SizedBox(width: 10),
                  Expanded(child: note(b.move.name, color: Colors.white)),
                  note(b.dose, size: 12),
                ],
              ),
            ),
          ),
      if (s.blocks.length > 3)
        note('+ ${s.blocks.length - 3} phần nữa', size: 13),
      gap,
      if (todayCard && retry == null)
        button(
          'Bắt đầu tập',
          busy ? null : () => run(s),
          icon: Icons.play_arrow_rounded,
        ),
      TextButton(
        onPressed: () => details(s),
        child: const Text('Xem chi tiết buổi tập'),
      ),
    ]);
  }

  List<Widget> home(Journal p) {
    final started = diff(today, p.start) >= 0, ended = diff(today, p.end) >= 0;
    final s = p.next(today), log = p.logs[key(today)] as Data?;
    final advise = p.advice;
    final missed = [for (int i = 1; i <= 7; i++) addDays(today, -i)]
        .where(
          (d) =>
              p.hasSession(d) &&
              !p.logs.containsKey(key(d)) &&
              p.available(d, today) != null,
        )
        .firstOrNull;
    return [
      label('${daysVi[today.weekday - 1]}  •  ${dmy(today)}', color: soft),
      sm,
      title(
        ended
            ? 'Đến mốc tổng kết'
            : !started
            ? 'Sẵn sàng khởi hành'
            : log != null
            ? 'Bạn đã tập hôm nay'
            : s?.id == key(today)
            ? 'Buổi tập hôm nay'
            : 'Hôm nay nghỉ ngơi',
        size: 26,
      ),
      gap,
      if (retry != null) ...[
        panel([
          note('Kết quả chưa được lưu. Hãy thử lại trước khi thoát.'),
          sm,
          button('Lưu lại', busy ? null : () => commit(sessionRetry!, retry!)),
        ]),
        gap,
      ],
      if (log != null) ...[
        panel([
          label('Kết quả hôm nay'),
          sm,
          title(log['name'], size: 20),
          sm,
          note(
            '${clock(log["s"])}   •   ${log["blocks"]}/${log["total"]} phần   •   ${ratings[log["effort"]]}',
          ),
        ]),
        gap,
      ],
      if (s != null && s.id == key(today)) ...[sessionCard(s, true), gap],
      if (p.due(today) != null) ...[milestone(p), gap],
      top(p),
      gap,
      if (ended) ...[
        completion(p),
        gap,
        if (offset == 0 &&
            (p.latest['deleted'] != true ||
                p.due(today) != null ||
                (p.last == p.months &&
                    diff(
                          today,
                          monthMark(DateTime.parse(p.latest['date']), 1),
                        ) >=
                        0)))
          TextButton(
            onPressed: busy ? null : () => setState(() => newPlan = true),
            child: const Text('Chọn hành trình tiếp theo'),
          ),
      ],
      if (advise != 0 &&
          !ended &&
          p.inPlan(addDays(today, 1)) &&
          p.adjustment(today) != 2 * advise) ...[
        panel([
          title(
            advise > 0 ? 'Thử tăng một mức?' : 'Tập nhẹ hơn một chút?',
            size: 19,
          ),
          sm,
          note(
            'Dựa trên phản hồi của bạn. Thay đổi áp dụng từ ngày mai, trong giới hạn của chương trình.',
          ),
          sm,
          TextButton(
            onPressed: busy ? null : () => save(copy()..adjust(today, advise)),
            child: const Text('Áp dụng từ ngày mai'),
          ),
        ]),
        gap,
      ],
      if (missed != null && !ended) ...[
        panel([
          label('Lịch linh hoạt'),
          sm,
          note(
            'Bạn có thể dời buổi ${dm(missed)} sang ${dm(p.available(missed, today)!)} hoặc tiếp tục lịch hiện tại.',
          ),
          TextButton(
            onPressed: busy
                ? null
                : () => save(
                    copy()..move(missed, p.available(missed, today)!, today),
                  ),
            child: const Text('Dời buổi đã lỡ'),
          ),
        ]),
        gap,
      ],
      if (s != null && s.id != key(today)) ...[sessionCard(s, false), gap],
      if (!ended) ...[
        panel([
          label('Nhắc lịch', color: soft),
          sm,
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule, color: lime),
            title: Text('Giờ tập   ${hhmm(p.time)}'),
            trailing: const Icon(Icons.edit_outlined),
            onTap: busy
                ? null
                : () async {
                    final t = await selectTime(context, p.time);
                    if (mounted && t != null) {
                      final x = copy();
                      x.data['minute'] = t;
                      await save(x);
                    }
                  },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Nhắc lúc ${hhmm((p.time + 1425) % 1440)}${p.time < 15 ? " hôm trước" : ""}',
            ),
            subtitle: const Text(
              'Trước buổi tập 15 phút, kèm tổng kết tuần và mốc tháng • Giờ Việt Nam',
            ),
            value: p.data['alerts'],
            onChanged: busy
                ? null
                : (v) {
                    final x = copy();
                    x.data['alerts'] = v;
                    save(x, ask: v);
                  },
          ),
          if (warning != null) ...[
            note(warning!, color: palette[2]),
            TextButton(
              onPressed: () => sync(ask: true),
              child: const Text('Kiểm tra lại quyền'),
            ),
          ],
        ]),
        if (offset == 0 && p.latest['deleted'] != true && retry == null)
          TextButton.icon(
            onPressed: busy ? null : () => setState(() => newPlan = true),
            icon: const Icon(Icons.swap_horiz_rounded),
            label: const Text('Đổi hành trình'),
          ),
      ],
    ];
  }

  Widget weekSel(Journal p) => Row(
    children: [
      IconButton(
        tooltip: 'Tuần trước',
        onPressed: w > 0 ? () => setState(() => w--) : null,
        icon: const Icon(Icons.chevron_left),
      ),
      Expanded(
        child: Center(
          child: title('Tuần ${w + 1} / ${(p.count + 6) ~/ 7}', size: 19),
        ),
      ),
      IconButton(
        tooltip: 'Tuần sau',
        onPressed: (w + 1) * 7 < p.count ? () => setState(() => w++) : null,
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
  List<Widget> calendar(Journal p) {
    final d = addDays(p.start, w * 7);
    return [
      title('Lịch tập'),
      sm,
      note(
        '${p.months} tháng  •  ${p.days.length} buổi/tuần  •  ${places[p.data["place"]]}',
      ),
      gap,
      weekSel(p),
      Slider(
        min: 0,
        max: ((p.count - 1) ~/ 7).toDouble(),
        divisions: (p.count - 1) ~/ 7,
        value: w.toDouble(),
        label: 'Tuần ${w + 1}',
        onChanged: (v) => setState(() => w = v.round()),
      ),
      if (w != p.week(today))
        TextButton(
          onPressed: () => setState(() => w = p.week(today)),
          child: const Text('Về tuần hiện tại'),
        ),
      label(
        '${phases[p.phase(d)]}   •   ${dm(d)} – ${dm(addDays(d, 6).isBefore(p.end) ? addDays(d, 6) : addDays(p.end, -1))}',
      ),
      gap,
      for (int i = 0; i < 7 && p.inPlan(addDays(d, i)); i++) ...[
        dayCard(p, addDays(d, i)),
        sm,
      ],
    ];
  }

  Widget dayCard(Journal p, DateTime d) {
    final s = p.session(d), id = key(d), log = p.logs[id];
    final past = diff(today, d) > 0, active = diff(today, d) == 0;
    return Material(
      color: surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: active ? lime : edge),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
        leading: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            label(
              d.weekday == 7 ? 'CN' : 'T${d.weekday + 1}',
              color: active ? lime : soft,
            ),
            note(dm(d), size: 12),
          ],
        ),
        title: Text(
          s?.name ??
              (p.shifts.containsKey(id) ? 'Đã dời buổi' : 'Nghỉ phục hồi'),
          style: TextStyle(
            color: s != null ? Colors.white : soft,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: s == null
            ? null
            : Text(
                log != null
                    ? (p.done(id) ? 'Hoàn thành' : 'Đã tập một phần')
                    : past
                    ? 'Đã lỡ'
                    : '${hhmm(p.time)}  •  ${s.minutes} phút',
              ),
        trailing: s == null
            ? null
            : Icon(
                p.done(id) ? Icons.check_circle : Icons.chevron_right,
                color: p.done(id) ? lime : soft,
              ),
        onTap: s == null ? null : () => details(s),
      ),
    );
  }

  Widget completion(Journal p) => panel([
    label('Dấu ấn hành trình'),
    gap,
    title('${p.activeWeeks} tuần vận động', size: 22),
    sm,
    note(
      '${p.complete} buổi trọn vẹn   •   ${p.logs.length - p.complete} buổi một phần',
    ),
    gap,
    Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (ok, s) in [
          (p.logs.isNotEmpty, 'Khởi đầu'),
          (p.complete >= 5, '5 buổi'),
          (p.activeWeeks >= 4, '4 tuần'),
          (p.activeWeeks >= 12, '12 tuần'),
          (p.complete == p.total, 'Trọn hành trình'),
        ])
          Chip(
            avatar: Icon(
              Icons.emoji_events_outlined,
              color: ok ? lime : soft,
              size: 18,
            ),
            label: Text(s, style: TextStyle(color: ok ? lime : soft)),
          ),
      ],
    ),
    sm,
    note(
      'Cân nặng chỉ là một phần. Mỗi buổi vận động đều đáng ghi nhận.',
      size: 13,
    ),
  ]);
  List<Widget> progress(Journal p) {
    final report = p.summary(w);
    final records =
        p.readings.values.where((r) => r['deleted'] != true).toList()
          ..sort((a, b) => b['date'].compareTo(a['date']));
    final items = p.logs.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      title('Tiến độ của bạn'),
      sm,
      weekSel(p),
      sm,
      panel([
        label('Tổng kết tuần ${w + 1}'),
        sm,
        title(clock(report.seconds), size: 32),
        sm,
        note(
          '${report.full}/${report.total} buổi trọn vẹn  •  Thời gian thực tập',
        ),
        gap,
        meter(report.total == 0 ? 0 : report.full / report.total),
      ]),
      gap,
      completion(p),
      gap,
      milestone(p),
      gap,
      if (p.latest['deleted'] != true)
        bmiCard(
          p.latest,
          subtitle: p.last > 0
              ? 'Mốc tháng ${p.last}. Hãy so sánh cả sức bền và nhịp tập.'
              : null,
        )
      else
        note('Lần đo gần nhất đã được xóa. Mốc tiếp theo vẫn giữ nguyên.'),
      gap,
      if (p.last > 0 &&
          p.inPlan(addDays(today, 1)) &&
          p.latest['deleted'] != true &&
          level((p.latest['bmi'] as num).toDouble()) >= 3 &&
          !p.gentleAt(addDays(today, 1))) ...[
        panel([
          title('Bạn muốn giảm độ khó?', size: 19),
          sm,
          note(
            'Bạn có thể ưu tiên vận động nhẹ cho phần còn lại của hành trình. Hãy cân nhắc cảm nhận khi tập cùng với chỉ số BMI.',
          ),
          sm,
          button(
            'Tập nhẹ từ ngày mai',
            busy
                ? null
                : () async {
                    if (await save(copy()..preferLight(today)) && mounted) {
                      say(context, 'Đã ưu tiên vận động nhẹ từ ngày mai.');
                    }
                  },
          ),
        ]),
        gap,
      ],
      if (records.length > 1) ...[
        title('Các lần cập nhật', size: 19),
        sm,
        for (final r in records)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(dmy(DateTime.parse(r['date']))),
            trailing: Text(
              '${r["kg"]} kg   •   BMI ${showBmi((r["bmi"] as num).toDouble())}',
            ),
          ),
      ],
      if (items.isNotEmpty) ...[
        gap,
        title('Các buổi đã tập', size: 19),
        for (final id in items.take(10))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(p.logs[id]['name']),
            subtitle: Text(dmy(DateTime.parse(id))),
            trailing: Text(clock(p.logs[id]['s'])),
          ),
      ],
    ];
  }

  Future<void> preview() async {
    final p = j!;
    final result = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                title('Thử các cột mốc', size: 21),
                sm,
                note(
                  'Chỉ tua ngày trong bản thử. Các thao tác ở ngày mô phỏng sẽ trở về trạng thái ban đầu khi bạn thoát chế độ này.',
                ),
                for (final (name, d) in [
                  ('Về ngày thật', date(widget.now())),
                  ('Buổi tập sắp tới', p.next(today)?.at ?? p.end),
                  ('Tổng kết tuần đầu', addDays(p.start, 7)),
                  ('Mốc BMI tiếp theo', p.nextMeasurement ?? p.end),
                  ('Cuối hành trình', p.end),
                ])
                  ListTile(
                    title: Text(name),
                    trailing: Text(dm(d)),
                    onTap: () => Navigator.pop(ctx, diff(d, widget.now())),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (result == null || !mounted) return;
    if (result == 0) {
      offset = 0;
      await load();
      if (mounted) setState(() => tab = 0);
      return;
    }
    setState(() {
      offset = result;
      lastDate = key(now);
      w = p.week(today);
      tab = p.due(today) != null || diff(today, p.start) == 7 ? 2 : 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = j;
    final config = p == null || newPlan;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.demo ? 'Hành trình • Bản thử' : 'Hành trình'),
        leading: newPlan
            ? IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => newPlan = false),
              )
            : null,
        actions: [
          if (widget.demo && !config)
            IconButton(
              tooltip: 'Thử các cột mốc',
              onPressed: busy ? null : preview,
              icon: const Icon(Icons.fast_forward_rounded, color: lime),
            ),
          if (widget.openV2 != null)
            TextButton(
              onPressed: busy ? null : widget.openV2,
              child: const Text('Về V2'),
            ),
        ],
        bottom: busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      body: SafeArea(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : failed
            ? page([
                title('Chưa đọc được hành trình'),
                gap,
                note(
                  'Kiểm tra kết nối, tài khoản và quy tắc Firestore. Dữ liệu hiện có vẫn được giữ.',
                ),
                gap,
                button('Thử lại', load),
              ])
            : config
            ? Configure(
                day: newPlan && p!.logs.containsKey(key(today))
                    ? addDays(today, 1)
                    : today,
                busy: busy,
                demo: widget.demo,
                initial: newPlan
                    ? (p?.latest['deleted'] == true ? null : p?.latest)
                    : widget.initial,
                onCreate: (x) async {
                  if (newPlan) {
                    final change = await confirm(
                      context,
                      'Lịch hiện tại sẽ dừng. Các buổi đã lưu được giữ trong lịch sử tài khoản. Lịch nhắc và mốc tháng sẽ tính theo hành trình mới.',
                      'Chuyển sang hành trình mới',
                    );
                    if (!change || !mounted) return;
                  }
                  if (await save(x, archive: newPlan, ask: true) && mounted) {
                    setState(() {
                      tab = 0;
                      w = 0;
                    });
                  }
                },
              )
            : page(key: ValueKey(tab), [
                if (widget.demo) ...[
                  panel([
                    Text(
                      offset == 0
                          ? 'Dùng nút ⏩ để thử mốc tuần và tháng.'
                          : 'Ngày mô phỏng • ${dmy(today)}',
                      style: const TextStyle(color: lime, fontSize: 13),
                    ),
                  ], padding: const EdgeInsets.all(12)),
                  sm,
                ],
                ...switch (tab) {
                  0 => home(p),
                  1 => calendar(p),
                  _ => progress(p),
                },
              ]),
      ),
      bottomNavigationBar: config || failed
          ? null
          : NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (v) => setState(() {
                tab = v;
                w = p.week(today);
              }),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.today_outlined),
                  label: 'Hôm nay',
                ),
                NavigationDestination(
                  icon: Icon(Icons.calendar_month_outlined),
                  label: 'Lịch tập',
                ),
                NavigationDestination(
                  icon: Icon(Icons.insights_rounded),
                  label: 'Tiến độ',
                ),
              ],
            ),
    );
  }
}
