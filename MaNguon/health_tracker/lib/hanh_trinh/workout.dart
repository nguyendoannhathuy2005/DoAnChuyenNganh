import 'catalog.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'ports.dart';
import 'engine.dart';
import 'style.dart';

class Workout extends StatefulWidget {
  final Session session;
  final Guide? guide;
  const Workout(this.session, {super.key, this.guide});
  @override
  State<Workout> createState() => _WorkoutState();
}

class _WorkoutState extends State<Workout> with WidgetsBindingObserver {
  final counter = Counter();
  late final Timer ticker;
  final tts = FlutterTts();
  bool speaking = false, dialog = false, popping = false;
  int speechId = 0, finished = 0;
  List<Block> get items => widget.session.blocks;
  Block get current => items[counter.index];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    counter.start();
    ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted || counter.frozen || counter.finished) return;
      if (counter.rest > 0 && counter.remaining == 0) {
        // Đợi xác nhận đã quay lại, không tự cộng thời gian nếu người tập đi vắng.
        counter.hold();
        counter.skip();
      } else if (counter.rest == 0 && counter.spent >= current.seconds) {
        counter.hold();
      }
      setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted) {
      counter.hold();
      stopSpeech();
      setState(() {});
    }
  }

  @override
  void dispose() {
    ticker.cancel();
    counter.hold();
    WidgetsBinding.instance.removeObserver(this);
    stopSpeech();
    super.dispose();
  }

  Future<void> stopSpeech() async {
    speechId++;
    speaking = false;
    try {
      await tts.stop();
    } catch (_) {}
  }

  Future<void> read() async {
    if (speaking) {
      await stopSpeech();
      if (mounted) setState(() {});
      return;
    }
    final id = ++speechId;
    setState(() => speaking = true);
    try {
      await tts.awaitSpeakCompletion(true);
      await tts.setLanguage('vi-VN');
      await tts.setVolume(1);
      if (!mounted || id != speechId) return;
      final result = await tts.speak(
        '${current.move.name}. ${current.move.tip}',
      );
      if (result == 0) throw StateError('Thiếu giọng đọc');
    } catch (_) {
      if (mounted) {
        say(
          context,
          'Không phát được. Kiểm tra giọng đọc tiếng Việt trên thiết bị.',
        );
      }
    } finally {
      if (mounted && id == speechId) setState(() => speaking = false);
    }
  }

  void advance() {
    if (dialog || counter.rest > 0 || counter.finished) return;
    if (counter.spent < 1) {
      say(context, 'Hãy bắt đầu hiệp trước.');
      return;
    }
    if (counter.spent < current.seconds && current.reps == 0) {
      say(
        context,
        'Đang tập theo thời gian. Bạn có thể dừng sớm và lưu phần đã tập.',
      );
      return;
    }
    stopSpeech();
    counter.hold();
    final delay = current.rest;
    if (counter.set < current.sets) {
      counter.set++;
      counter.frozen = false;
      counter.beginRest(delay);
    } else {
      finished++;
      if (finished == items.length) {
        counter.finished = true;
        end();
        return;
      }
      counter.index++;
      counter.set = 1;
      counter.base = counter.total;
      // Chờ người tập sẵn sàng để không tính nhầm thời gian chuyển bài.
    }
    setState(() {});
  }

  Future<void> end() async {
    if (dialog || popping) return;
    dialog = true;
    counter.hold();
    stopSpeech();
    setState(() {});
    final full = finished == items.length;
    int effort = 1;
    final int? result = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(full ? 'Bạn đã hoàn thành!' : 'Kết thúc buổi tập?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title(clock(counter.total), color: lime),
                sm,
                note(
                  'Thời gian thực tập • $finished/${items.length} phần hoàn thành.',
                ),
                if (!full) ...[
                  sm,
                  note(
                    finished > 0
                        ? 'Lưu buổi dở dang sẽ giữ thời gian và khép lại buổi hôm nay, không tính trọn buổi.'
                        : 'Chưa hoàn thành phần nào. Nếu thoát, buổi này sẽ không được lưu.',
                  ),
                ],
                if (finished > 0) ...[
                  gap,
                  const Text('Bạn thấy buổi tập thế nào?'),
                  sm,
                  options(
                    [0, 1, 2, 3],
                    effort,
                    (v) => update(() => effort = v),
                    (v) => ratings[v],
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(full ? 'Xem lại' : 'Quay lại'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, effort),
              child: Text(finished > 0 ? 'Lưu kết quả' : 'Thoát buổi tập'),
            ),
          ],
        ),
      ),
    );
    dialog = false;
    if (!mounted || result == null) return;
    setState(() => popping = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.pop(
          context,
          finished == 0 ? null : RunResult(counter.total, result, finished),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = current, c = counter, rest = c.rest > 0;
    final timeUp = c.spent >= b.seconds;
    return PopScope<RunResult>(
      canPop: popping,
      onPopInvokedWithResult: (ok, _) {
        if (!ok) end();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(widget.session.name)),
        body: SafeArea(
          child: page([
            Row(
              children: [
                Expanded(child: label('Bài ${c.index + 1} / ${items.length}')),
                note('Đã tập  ${clock(c.total)}'),
              ],
            ),
            sm,
            meter((c.index + (c.set - 1) / b.sets) / items.length),
            gap,
            title(b.move.name),
            sm,
            note(
              'Hiệp ${c.set}/${b.sets}   •   ${b.reps == 0 ? "${b.seconds} giây" : "${b.reps} lần trong tối đa ${b.seconds} giây"}',
            ),
            if (widget.guide != null) ...[
              sm,
              KeyedSubtree(
                key: ValueKey(b.code),
                child: widget.guide!(context, b.code, b.move, () {
                  counter.hold();
                  stopSpeech();
                  setState(() {});
                }, b),
              ),
            ],
            gap,
            panel([
              Center(
                child: label(
                  rest
                      ? 'Nghỉ giữa hiệp'
                      : c.finished
                      ? 'Đã hoàn thành'
                      : timeUp
                      ? 'Đã đủ thời gian'
                      : c.frozen
                      ? 'Đang tạm dừng'
                      : 'Thời gian còn lại',
                ),
              ),
              sm,
              Center(
                child: title(
                  clock(
                    rest
                        ? c.remaining
                        : (b.seconds - c.spent).clamp(0, b.seconds),
                  ).substring(3),
                  size: 46,
                ),
              ),
              sm,
              note(b.move.tip, color: Colors.white),
              TextButton.icon(
                onPressed: read,
                icon: Icon(
                  speaking
                      ? Icons.stop_circle_outlined
                      : Icons.volume_up_outlined,
                ),
                label: Text(speaking ? 'Dừng đọc' : 'Nghe hướng dẫn'),
              ),
            ]),
            gap,
            if (rest) ...[
              button(
                'Bỏ qua nghỉ',
                () => setState(() {
                  c.skip();
                  c.start();
                }),
                icon: Icons.skip_next,
              ),
              if (c.frozen)
                TextButton(
                  onPressed: () => setState(c.start),
                  child: const Text('Tiếp tục nghỉ'),
                ),
              note(
                'Thời gian nghỉ không được cộng. Hết giờ nghỉ, nhấn Tiếp tục để bắt đầu hiệp kế tiếp.',
              ),
            ] else if (c.finished)
              button('Xem tổng kết', end)
            else ...[
              if (!timeUp)
                button(
                  c.frozen ? 'Tiếp tục' : 'Tạm dừng',
                  () => setState(c.frozen ? c.start : c.hold),
                  icon: c.frozen ? Icons.play_arrow : Icons.pause,
                ),
              if (b.reps != 0 || timeUp) ...[
                sm,
                button(
                  c.set < b.sets ? 'Hoàn thành hiệp' : 'Hoàn thành bài',
                  advance,
                  icon: Icons.check,
                ),
              ],
            ],
            TextButton(
              onPressed: end,
              child: const Text(
                'Kết thúc buổi tập',
                style: TextStyle(color: Color(0xffff9191)),
              ),
            ),
            note(
              'Dừng khi đau hoặc thấy không khỏe. Đồng hồ tạm dừng khi bạn rời ứng dụng.',
              size: 13,
            ),
          ]),
        ),
      ),
    );
  }
}
