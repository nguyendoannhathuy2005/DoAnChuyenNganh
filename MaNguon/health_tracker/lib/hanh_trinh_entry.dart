part of 'lo_trinh_tap_luyen.dart';

bool _moV3 = false;
Future<void> moHanhTrinh(BuildContext context, {bool tapNgay = false}) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (_moV3 || uid == null) return;
  _moV3 = true;
  try {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _BaoVePhien(uid: uid, child: _V3(uid, tapNgay)),
      ),
    );
  } finally {
    _moV3 = false;
  }
}

class _V3 extends StatefulWidget {
  final String uid;
  final bool tapNgay;
  const _V3(this.uid, this.tapNgay);
  @override
  State<_V3> createState() => _V3State();
}

class _V3State extends State<_V3> {
  late final db = ht.JourneyFirestore(widget.uid);
  late final stream = _theoDoiDanhMuc();
  late Future<_J?> baseline = _baseline();
  Future<_J?> _baseline() async {
    final old = await db.load();
    if (old != null) return null;
    return db.initial();
  }

  @override
  void dispose() {
    catalog_v3.Mix.current = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: skin.htTheme(),
    child: FutureBuilder<_J?>(
      future: baseline,
      builder: (ctx, first) => StreamBuilder<_DanhMuc>(
        stream: stream,
        builder: (ctx, snap) {
          if (first.hasError || snap.hasError) {
            return Scaffold(
              appBar: AppBar(title: const Text('Hành trình')),
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        first.error is StateError
                            ? (first.error as StateError).message
                            : 'Chưa tải được thư viện hoặc số đo. Hãy kiểm tra kết nối.',
                      ),
                      FilledButton(
                        onPressed: () => setState(() => baseline = _baseline()),
                        child: const Text('Tải lại'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          if (first.connectionState != ConnectionState.done || !snap.hasData) {
            return Scaffold(
              appBar: AppBar(),
              body: const Center(child: CircularProgressIndicator()),
            );
          }
          final lib = snap.data!;
          catalog_v3.Mix.current = catalog_v3.Mix(
            lib.plans.where(lib.visible).toList(),
            lib.exercises,
          );
          return htui.Journey(
            store: db,
            alerts: nhac3.AndroidAlerts(owner: widget.uid),
            initial: first.data,
            startToday: widget.tapNgay,
            beforeWorkout: () async {
              final s = await ht
                  .statusFor(widget.uid)
                  .get(const GetOptions(source: Source.server));
              return s.data()?['phien'] == null &&
                  FirebaseAuth.instance.currentUser?.uid == widget.uid;
            },
            guide: minhHoaV3,
          );
        },
      ),
    ),
  );
}

class _MinhHoaHanhTrinh extends StatefulWidget {
  final _J row;
  final VoidCallback pause;
  const _MinhHoaHanhTrinh(this.row, this.pause, {super.key});
  @override
  State<_MinhHoaHanhTrinh> createState() => _MinhHoaHanhTrinhState();
}

class _MinhHoaHanhTrinhState extends State<_MinhHoaHanhTrinh> {
  bool photos = false;
  @override
  Widget build(BuildContext context) {
    final id = widget.row['id'].toString();
    final canPlay = _clip(widget.row) != null || _nguonPhim.containsKey(id);
    return Column(
      children: [
        if (canPlay && !photos)
          _PhimTap(
            _clip(widget.row) ?? id,
            () {
              if (mounted) setState(() => photos = true);
            },
            khiMoRong: widget.pause,
            key: ValueKey(id),
          )
        else
          SizedBox(
            height: 165,
            child: PageView(
              children: [
                for (final image in widget.row['anh'])
                  _anh(image, fit: BoxFit.contain),
              ],
            ),
          ),
        if (videoTrucTuyen.containsKey(id))
          NutVideoMang(id, widget.row['ten'], truocKhiMo: widget.pause),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            if (canPlay)
              TextButton(
                onPressed: () => setState(() => photos = !photos),
                child: Text(photos ? 'Xem video' : 'Xem ảnh'),
              ),
            TextButton.icon(
              onPressed: () {
                widget.pause();
                setState(() => photos = true);
                _mo(context, _ChiDan([widget.row], 0, trongBuoi: true));
              },
              icon: const Icon(Icons.help_outline_rounded),
              label: const Text('Xem hướng dẫn'),
            ),
          ],
        ),
      ],
    );
  }
}

class TheHanhTrinh extends StatelessWidget {
  final String uid;
  const TheHanhTrinh(this.uid, {super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<_J>>(
    stream: ht.statusFor(uid).snapshots(),
    builder: (ctx, s) {
      if (s.hasError) return const Text('Chưa đọc được lịch tập cá nhân.');
      if (!s.hasData) return const LinearProgressIndicator();
      final data = s.data!.data(),
          plan = ht.planFrom(data),
          now = nhac3.AndroidAlerts.vietnam();
      if (plan == null) {
        return Card(
          child: ListTile(
            leading: const Icon(Icons.route_rounded, color: lime),
            title: const Text(
              'Khám phá hành trình dài hạn',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: const Text('22 mục tiêu • Từ 1 đến 24 tháng'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => moHanhTrinh(ctx),
          ),
        );
      }
      final current = plan.session(now);
      final recorded = plan.logs.containsKey(engine.key(now));
      final next = plan.next(now);
      final canStart = current != null && !recorded && data?['phien'] == null;
      final due = plan.due(now);
      final ended = !now.isBefore(plan.end);
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              skin.label(
                ended
                    ? 'Tổng kết hành trình'
                    : 'Tuần ${plan.week(now) + 1}    •    ${plan.months} tháng',
              ),
              const SizedBox(height: 6),
              skin.title(plan.goal.name, size: 20),
              const SizedBox(height: 10),
              skin.meter(plan.complete / plan.total),
              const SizedBox(height: 7),
              Text(
                '${plan.complete}/${plan.total} buổi   •   ${engine.clock(plan.seconds)} thực tập',
                style: nho,
              ),
              const SizedBox(height: 10),
              if (!ended)
                Text(
                  recorded
                      ? 'Đã ghi nhận buổi hôm nay'
                      : current != null
                      ? '${engine.hhmm(plan.time)}  •  ${current.name}'
                      : next == null
                      ? 'Nghỉ phục hồi'
                      : 'Buổi tới  ${engine.dm(next.at)}  •  ${engine.hhmm(plan.time)}',
                ),
              if (canStart) ...[
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: () => moHanhTrinh(ctx, tapNgay: true),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Bắt đầu tập'),
                ),
              ],
              TextButton(
                onPressed: () => moHanhTrinh(ctx),
                child: Text(
                  due != null
                      ? 'Đến mốc đo tháng $due • Xem ngay'
                      : 'Xem lịch và tiến độ',
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Widget minhHoaV3(
  BuildContext context,
  String code,
  Object move,
  VoidCallback pause,
  engine.Block block,
) {
  if (code == 'warm' || code == 'cool') {
    return _DoanDauCuoi(code, pause: pause, key: ValueKey(code));
  }
  final ex = catalog_v3.Mix.current?.exercise(code);
  if (ex == null) {
    if (htmove.moves.containsKey(code) && videoTrucTuyen.containsKey(code)) {
      return NutVideoMang(code, htmove.moves[code]!.name, truocKhiMo: pause);
    }
    return const SizedBox.shrink();
  }
  if (ex['an'] == true) return const SizedBox.shrink();
  final row = _dayDu({
    ...ex,
    'hiep': block.sets,
    'lan': block.reps,
    'giay': block.reps == 0 ? block.seconds : 0,
    'nghi': block.rest,
  });
  return _MinhHoaHanhTrinh(row, pause, key: ValueKey(code));
}

class _XemTruocDauCuoi extends StatelessWidget {
  const _XemTruocDauCuoi();
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Trước và sau buổi tập', style: dam),
          const SizedBox(height: 4),
          const Text('Xem trước video có sẵn trên máy', style: nho),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final code in const ['warm', 'cool'])
                OutlinedButton.icon(
                  onPressed: () => _mo(
                    context,
                    Scaffold(
                      appBar: AppBar(title: Text(htmove.moves[code]!.name)),
                      body: SafeArea(
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            _DoanDauCuoi(code, key: ValueKey(code)),
                            const SizedBox(height: 12),
                            Text(htmove.moves[code]!.tip),
                            const SizedBox(height: 12),
                            const Text(
                              'Xem trước không tính giờ tập.',
                              style: nho,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, color: lime),
                  label: Text(htmove.moves[code]!.name),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _DoanDauCuoi extends StatefulWidget {
  const _DoanDauCuoi(this.code, {this.pause, super.key});
  final String code;
  final VoidCallback? pause;
  @override
  State<_DoanDauCuoi> createState() => _DoanDauCuoiState();
}

class _DoanDauCuoiState extends State<_DoanDauCuoi> {
  bool loi = false;
  @override
  Widget build(BuildContext context) {
    final ma = widget.code;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!loi)
          _PhimTap(
            ma,
            () {
              if (mounted) setState(() => loi = true);
            },
            khiMoRong: widget.pause,
            key: ValueKey(ma),
          )
        else ...[
          const Text(
            'Chưa phát được video. Bạn vẫn có thể xem hướng dẫn bằng chữ.',
          ),
          OutlinedButton.icon(
            onPressed: () => setState(() => loi = false),
            icon: const Icon(Icons.refresh),
            label: const Text('Thử lại video'),
          ),
        ],
        if (!loi)
          const Text(
            'Video minh họa lặp lại. Tập theo nhịp riêng của bạn.',
            style: nho,
          ),
        ExpansionTile(
          dense: true,
          tilePadding: EdgeInsets.zero,
          title: const Text('Nguồn video', style: nho),
          children: [
            SelectableText(videoNgoaiTuyenMoi[ma]!, style: nho),
            const Text(
              'The appearance of U.S. Department of War (DoW) visual information does not imply or constitute DoW endorsement.',
              style: nho,
            ),
          ],
        ),
      ],
    );
  }
}
