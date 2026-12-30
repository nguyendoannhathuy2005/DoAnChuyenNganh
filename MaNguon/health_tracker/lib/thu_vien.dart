part of 'lo_trinh_tap_luyen.dart';

typedef _J = Map<String, dynamic>;
String _gon(String s) {
  var v = s.toLowerCase();
  const bang = {
    'a': 'àáảãạăằắẳẵặâầấẩẫậ',
    'e': 'èéẻẽẹêềếểễệ',
    'i': 'ìíỉĩị',
    'o': 'òóỏõọôồốổỗộơờớởỡợ',
    'u': 'ùúủũụưừứửữự',
    'y': 'ỳýỷỹỵ',
    'd': 'đ',
  };
  bang.forEach((k, t) => v = v.replaceAll(RegExp('[$t]'), k));
  return v.trim();
}

String _lieu(_J b) =>
    '${b["hiep"]} hiệp × ${b["lan"] > 0 ? "${b['lan']} lần" : "${b['giay']} giây"}';
Widget _anh(
  String key, {
  double? cao,
  double? rong,
  BoxFit fit = BoxFit.cover,
}) => key.startsWith('https://')
    ? Image.network(
        key,
        height: cao,
        width: rong,
        fit: fit,
        errorBuilder: (_, e, s) => SizedBox(
          width: rong,
          height: cao,
          child: const Center(child: Icon(Icons.broken_image_outlined)),
        ),
      )
    : Image.asset(
        'assets/ht_premium/$key.webp',
        height: cao,
        width: rong,
        fit: fit,
        errorBuilder: (_, e, s) => SizedBox(
          width: rong,
          height: cao,
          child: const Center(child: Icon(Icons.fitness_center)),
        ),
      );
void _mo(BuildContext c, Widget page) {
  Navigator.push(c, MaterialPageRoute<void>(builder: (_) => page));
}

class _KhamPha extends StatefulWidget {
  const _KhamPha(this.uid, {this.bai = false, this.nhom});
  final String uid;
  final bool bai;
  final String? nhom;
  @override
  State<_KhamPha> createState() => _Kho();
}

class _Kho extends State<_KhamPha> {
  late final data = _theoDoiDanhMuc();
  late final stream = trangThaiTap(widget.uid).snapshots();
  String q = '';
  bool saved = false;
  Map<String, String> loc = {};
  late List<_J> plans, items;
  late _J db;
  late List fav;
  bool get bai => widget.bai;
  List<String> values(_J x, String k) {
    if (k == 'dc')
      return [
        (x['dung_cu'].toString().contains('Không dụng cụ'))
            ? 'Không dụng cụ'
            : 'Có dụng cụ',
      ];
    final v = x[k];
    return v is List ? v.cast<String>() : ['$v'];
  }

  Future<void> filters() async {
    final tmp = {...loc};
    final keys = {
      'do_kho': 'Trình độ',
      if (bai) 'chinh': 'Nhóm cơ' else 'co': 'Nhóm cơ',
      'dc': 'Dụng cụ',
      'dung_cu': 'Loại dụng cụ',
      if (!bai) ...{
        'nhom': 'Mục tiêu',
        'dia_diem': 'Địa điểm',
        'phut': 'Phút mỗi buổi',
        'tan_suat': 'Buổi mỗi tuần',
        'ngay': 'Số ngày',
      },
    };
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: .83,
        child: StatefulBuilder(
          builder: (c, update) => SafeArea(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Bộ lọc', style: dam),
                  trailing: TextButton(
                    onPressed: () => update(tmp.clear),
                    child: const Text('Xóa lọc'),
                  ),
                ),
                Expanded(
                  child: ListView(
                    children: [
                      for (final k in keys.keys)
                        ExpansionTile(
                          title: Text(tmp[k] ?? keys[k]!),
                          children: [
                            Wrap(
                              spacing: 6,
                              children: [
                                for (final v
                                    in (bai ? items : plans)
                                        .expand((x) => values(x, k))
                                        .toSet())
                                  ChoiceChip(
                                    label: Text(v),
                                    selected: tmp[k] == v,
                                    onSelected: (yes) => update(() {
                                      if (yes) {
                                        tmp[k] = v;
                                      } else {
                                        tmp.remove(k);
                                      }
                                    }),
                                  ),
                              ],
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: () {
                    setState(() => loc = tmp);
                    Navigator.pop(ctx);
                  },
                  child: const Text('Áp dụng'),
                ),
                cach,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget card(_J x) {
    final id = x['id'];
    final liked = fav.contains(id);
    return Card(
      child: InkWell(
        onTap: () =>
            _mo(context, bai ? _ChiDan([x], 0) : _ChiTietV2(x, db, widget.uid)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _anh(bai ? x['anh'][1] : x['anh']),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xe6000000)],
                  stops: [.15, 1],
                ),
              ),
            ),
            if (bai &&
                (_clip(x) != null ||
                    _nguonPhim.containsKey(id) ||
                    videoTrucTuyen.containsKey(id)))
              Positioned(
                left: 12,
                top: 12,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xe6101214),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: 10,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _clip(x) == null && _nguonPhim.containsKey(id)
                              ? Icons.offline_pin_outlined
                              : Icons.ondemand_video_outlined,
                          size: 17,
                          color: lime,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _clip(x) == null && _nguonPhim.containsKey(id)
                              ? 'Có sẵn'
                              : 'Trực tuyến',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Positioned(right: 8, top: 8, child: _Tim(widget.uid, id, liked)),
            Positioned(
              left: 14,
              right: 10,
              bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    x['ten'],
                    style: dam,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    bai
                        ? '${x["do_kho"]} · ${x["dung_cu"]}'
                        : '${x["do_kho"]} · ${x["lich"].length} buổi · ${x["phut"]} phút',
                    style: const TextStyle(fontSize: 13, color: Colors.white),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final page = bai || widget.nhom != null;
    final body = StreamBuilder<_DanhMuc>(
      stream: data,
      builder: (c, s) {
        if (s.hasError)
          return const Center(
            child: Text(
              'Không đọc được thư viện. Kiểm tra thư mục ảnh và JSON.',
            ),
          );
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final catalog = s.requireData;
        plans = catalog.plans.where((x) => catalog.visible(x)).toList();
        db = catalog.exercises;
        items = db.values.cast<_J>().where((x) => catalog.visible(x)).toList();
        return StreamBuilder<DocumentSnapshot<_J>>(
          stream: stream,
          builder: (c, ss) {
            fav = ss.data?.data()?['yeu_thich'] ?? [];
            final groups = <String, bool Function(_J)>{
              'Gợi ý dành cho bạn': (x) =>
                  x['do_kho'] == 'Người mới' && x['phut'] <= 15,
              'Dành cho người mới': (x) => x['do_kho'] == 'Người mới',
              'Tập nhanh trong 10 phút': (x) => x['phut'] == 10,
              'Tập luyện tại nhà': (x) => x['dia_diem'] == 'Tại nhà',
              'Tập tại phòng gym': (x) => x['dia_diem'] == 'Phòng gym',
              'Thử thách tập luyện': (x) => x['nhom'] == 'Thử thách',
              for (final n in plans.map((x) => x['nhom'] as String).toSet())
                n: (x) => x['nhom'] == n,
            };
            bool match(_J x) =>
                (!saved || fav.contains(x['id'])) &&
                loc.keys.every((k) => values(x, k).contains(loc[k])) &&
                _gon(
                  [
                    x['ten'],
                    x['en'] ?? '',
                    x['nhom'] ?? '',
                    x['co'] ?? x['chinh'],
                  ].join(' '),
                ).contains(q);
            final result = (bai ? items : plans)
                .where(
                  (x) => match(x) && (groups[widget.nhom]?.call(x) ?? true),
                )
                .toList();
            final browse = !page && q.isEmpty && loc.isEmpty && !saved;
            final hits = !page && q.isNotEmpty
                ? items
                      .where(
                        (x) =>
                            _gon('${x["ten"]} ${x["en"]}').contains(q) &&
                            (!saved || fav.contains(x['id'])),
                      )
                      .toList()
                : <_J>[];
            return ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 40),
              children: [
                if (!page) const Text('Khám phá lộ trình', style: dam),
                cach,
                TextField(
                  onChanged: (v) => setState(() => q = _gon(v)),
                  decoration: InputDecoration(
                    hintText: bai
                        ? 'Tìm động tác'
                        : 'Tìm lộ trình hoặc bài tập',
                    prefixIcon: const Icon(Icons.search),
                  ),
                ),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: filters,
                      icon: const Icon(Icons.tune),
                      label: Text('Lọc (${loc.length})'),
                    ),
                    IconButton(
                      tooltip: 'Yêu thích',
                      onPressed: () => setState(() => saved = !saved),
                      icon: Icon(
                        saved ? Icons.favorite : Icons.favorite_border,
                        color: lime,
                      ),
                    ),
                    if (!bai)
                      Expanded(
                        child: TextButton(
                          onPressed: () =>
                              _mo(context, _KhamPha(widget.uid, bai: true)),
                          child: const Text('Thư viện bài tập'),
                        ),
                      ),
                  ],
                ),
                if (bai && q.isEmpty && !saved && loc.isEmpty)
                  const _XemTruocDauCuoi(),
                if (catalog.localOnly)
                  const Text('Đang dùng thư viện có sẵn trên máy.', style: nho),
                if (ss.hasError) const Text('Không tải được mục yêu thích.'),
                if (browse) ...[
                  AnhTap(
                    14,
                    height: 150,
                    child: const Text('Tìm nhịp tập của bạn', style: dam),
                  ),
                  cach,
                  const Text('Khám phá theo nhóm cơ', style: dam),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final v
                            in plans.expand((x) => values(x, 'co')).toSet())
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ActionChip(
                              label: Text(v),
                              onPressed: () => setState(() => loc = {'co': v}),
                            ),
                          ),
                      ],
                    ),
                  ),
                  for (final k in groups.keys) ...[
                    Row(
                      children: [
                        Expanded(child: Text(k, style: dam)),
                        TextButton(
                          onPressed: () =>
                              _mo(context, _KhamPha(widget.uid, nhom: k)),
                          child: const Text('Xem tất cả'),
                        ),
                      ],
                    ),
                    SizedBox(
                      height: 195,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final x in plans.where(groups[k]!).take(6))
                            SizedBox(width: 285, child: card(x)),
                        ],
                      ),
                    ),
                  ],
                  ListTile(
                    title: const Text('Tất cả lộ trình', style: dam),
                    trailing: const Icon(Icons.arrow_forward),
                    onTap: () => _mo(
                      context,
                      _KhamPha(widget.uid, nhom: 'Tất cả lộ trình'),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _mo(
                      context,
                      Scaffold(
                        appBar: AppBar(title: const Text('Mẫu ban đầu')),
                        body: _DanhSachMau(uid: widget.uid),
                      ),
                    ),
                    child: const Text('Xem 3 mẫu ban đầu'),
                  ),
                ] else ...[
                  for (final b in hits)
                    ListTile(
                      leading: _anh(b['anh'][1], rong: 60, cao: 48),
                      title: Text(b['ten']),
                      onTap: () => _mo(context, _ChiDan(hits, hits.indexOf(b))),
                    ),
                  Text(
                    '${result.length} ${bai ? "bài tập" : "lộ trình"}',
                    style: nho,
                  ),
                  for (final x in result) SizedBox(height: 205, child: card(x)),
                ],
              ],
            );
          },
        );
      },
    );
    return page
        ? Scaffold(
            appBar: AppBar(title: Text(widget.nhom ?? 'Thư viện bài tập')),
            body: body,
          )
        : body;
  }
}

class _Tim extends StatelessWidget {
  const _Tim(this.uid, this.id, this.on);
  final String uid, id;
  final bool on;
  @override
  Widget build(BuildContext context) => IconButton.filled(
    tooltip: 'Yêu thích',
    style: IconButton.styleFrom(
      backgroundColor: Colors.black87,
      foregroundColor: lime,
    ),
    icon: Icon(on ? Icons.favorite : Icons.favorite_border),
    onPressed: () async {
      try {
        await trangThaiTap(uid).set({
          'yeu_thich': on
              ? FieldValue.arrayRemove([id])
              : FieldValue.arrayUnion([id]),
        }, SetOptions(merge: true));
      } catch (e) {
        if (context.mounted)
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(_loi(e))));
      }
    },
  );
}

List<_J> _baiNgay(_J day, _J db) => [
  for (final row in day['bai']) _dayDu({...db[row['id']] as _J, ...row as _J}),
];
_J _dayDu(_J b) => {
  ...b,
  'dinh_luong': _lieu(b),
  'huong_dan': b['buoc'].join('. '),
};

class _ChiTietV2 extends StatelessWidget {
  const _ChiTietV2(this.x, this.db, this.uid);
  final _J x, db;
  final String uid;
  @override
  Widget build(BuildContext context) {
    final days = <int, List<_J>>{
      for (final day in x['lich']) day['ngay']: _baiNgay(day, db),
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết lộ trình'),
        actions: [
          StreamBuilder<DocumentSnapshot<_J>>(
            stream: trangThaiTap(uid).snapshots(),
            builder: (c, s) => _Tim(
              uid,
              x['id'],
              s.data?.data()?['yeu_thich']?.contains(x['id']) == true,
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            onPressed: () =>
                _mo(context, _ThemV2(uid, x, days.values.toList())),
            child: const Text('Thêm vào lộ trình của tôi'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: _anh(x['anh'], cao: 220),
          ),
          cach,
          Text(x['ten'], style: dam),
          Text(
            '${x["do_kho"]} · ${x["dia_diem"]} · ${x["ngay"]} ngày',
            style: const TextStyle(color: lime),
          ),
          cach,
          Text(x['mo_ta']),
          cach,
          Text(
            '${days.length} buổi × ${x["phut"]} phút · Dự kiến ${x["tong_phut"]} phút',
          ),
          Text('Nhóm cơ · ${x["co"].join(", ")}'),
          Text('Dụng cụ · ${x["dung_cu"].join(", ")}'),
          cach,
          for (int w = 0; w < x['tuan']; w++)
            Card(
              child: ExpansionTile(
                initiallyExpanded: w == 0,
                title: Text('Tuần ${w + 1}'),
                children: [
                  for (int i = w * 7; i < (w + 1) * 7 && i < x['ngay']; i++)
                    if (!days.containsKey(i))
                      ListTile(title: Text('Ngày ${i + 1} · Nghỉ', style: nho))
                    else
                      ExpansionTile(
                        title: Text('Ngày ${i + 1} · ${days[i]!.length} bài'),
                        children: [
                          for (final b in days[i]!)
                            ListTile(
                              leading: _anh(b['anh'][1], cao: 48, rong: 56),
                              title: Text(b['ten']),
                              subtitle: Text('${_lieu(b)} · Xem hướng dẫn'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _mo(
                                context,
                                _ChiDan(days[i]!, days[i]!.indexOf(b)),
                              ),
                            ),
                        ],
                      ),
                ],
              ),
            ),
          ExpansionTile(
            title: const Text('Nguồn động tác'),
            children: [SelectableText(x['nguon'].join('\n'))],
          ),
        ],
      ),
    );
  }
}

class _ThemV2 extends StatefulWidget {
  const _ThemV2(this.uid, this.x, this.days);
  final String uid;
  final _J x;
  final List<List<_J>> days;
  @override
  State<_ThemV2> createState() => _ThemState();
}

class _ThemState extends State<_ThemV2> {
  DateTime day = DateUtils.dateOnly(DateTime.now());
  TimeOfDay? time;
  late String mins = widget.x['tong_phut'].toString(),
      months = (widget.x['ngay'] / 28).ceil().toString();
  String before = '15', err = '';
  bool busy = false;
  late final id = _cacLoTrinh(widget.uid).doc().id;
  Future<void> save() async {
    if (busy) return;
    setState(() {
      busy = true;
      err = '';
    });
    try {
      final x = widget.x;
      final t = int.tryParse(mins) ?? 0,
          m = int.tryParse(months) ?? 0,
          n = int.tryParse(before) ?? -1;
      if (t < 1 || m < 1 || m > 120 || (time != null && (n < 0 || n > 10080)))
        throw StateError(
          'Nhập phút dương, hạn 1–120 tháng và nhắc trước 0–10080 phút.',
        );
      final mau = _LoTrinhMau(
        id: x['id'],
        ten: x['ten'],
        mucTieu: x['nhom'],
        moTa: x['mo_ta'],
        dungCu: x['dung_cu'].join(', '),
        cacBuoi: [
          for (int i = 0; i < widget.days.length; i++)
            _BuoiTapMau(
              'Buổi ${i + 1} · ${x["ten"]}',
              x['lich'][i]['ngay'],
              x['phut'],
              [
                for (final b in widget.days[i])
                  _BaiTapMau(
                    b['ten'],
                    b['dinh_luong'],
                    b['huong_dan'],
                    b['nguon'],
                  ),
              ],
            ),
        ],
      );
      final ref = await _saoChepMau(
        FirebaseFirestore.instance,
        widget.uid,
        mau,
        day,
        chiTiet: widget.days,
        giayMucTieu: t * 60,
        thang: m,
        gioTap: time,
        truoc: time == null ? null : n,
        capDo: x['do_kho'],
        maBanSao: id,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => _ChiTietLoTrinh(uid: widget.uid, ref: ref),
        ),
      );
    } catch (e) {
      if (mounted)
        setState(() {
          err = _loi(e);
          busy = false;
        });
    }
  }

  Widget field(String label, String v, ValueChanged<String> f) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      initialValue: v,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label),
      onChanged: f,
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Lịch cá nhân')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(widget.x['ten'], style: dam),
        cach,
        OutlinedButton(
          onPressed: () async {
            final v = await showDatePicker(
              context: context,
              initialDate: day,
              firstDate: DateUtils.dateOnly(DateTime.now()),
              lastDate: DateTime(DateTime.now().year + 5),
            );
            if (v != null && mounted) setState(() => day = v);
          },
          child: Text('Bắt đầu · ${_ngay(day)}'),
        ),
        cach,
        const Text(
          'Bạn có thể đổi mục tiêu dự kiến. Thời gian nghỉ không được tính.',
          style: nho,
        ),
        cach,
        field(
          'Mục tiêu tính bằng phút (100 giờ = 6000 phút)',
          mins,
          (s) => mins = s,
        ),
        field('Thời hạn (tháng)', months, (s) => months = s),
        OutlinedButton(
          onPressed: () async {
            final v = await showTimePicker(
              context: context,
              initialTime: time ?? const TimeOfDay(hour: 18, minute: 0),
            );
            if (v != null && mounted) setState(() => time = v);
          },
          child: Text(
            time == null
                ? 'Chọn giờ tập để bật nhắc'
                : 'Giờ tập · ${time!.format(context)}',
          ),
        ),
        if (time != null) ...[
          cach,
          field('Nhắc trước (phút)', before, (s) => before = s),
          TextButton(
            onPressed: () => setState(() => time = null),
            child: const Text('Tắt nhắc'),
          ),
        ],
        if (err.isNotEmpty)
          Text(err, style: const TextStyle(color: Colors.orange)),
        cach,
        FilledButton(
          onPressed: busy ? null : save,
          child: Text(busy ? 'Đang lưu…' : 'Tạo lịch tập'),
        ),
      ],
    ),
  );
}

class _ChiDan extends StatefulWidget {
  const _ChiDan(this.list, this.index, {this.trongBuoi = false});
  final List<_J> list;
  final int index;
  final bool trongBuoi;
  @override
  State<_ChiDan> createState() => _XemBai();
}

class _XemBai extends State<_ChiDan> with WidgetsBindingObserver {
  late int i = widget.index;
  final page = PageController();
  Timer? timer;
  int step = 0;
  bool busy = false;
  bool _anhTinh = false;
  bool _loiClip = false;
  void _doiKieu(bool anh) {
    timer?.cancel();
    timer = null;
    setState(() => _anhTinh = anh);
  }

  FlutterTts? _doc;
  int _luot = 0;
  int? _dangDoc;
  Future<void> _choDung = Future<void>.value();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _dung();
  }

  Future<void> _ngat(FlutterTts doc) async {
    try {
      await doc.stop();
    } catch (_) {
      // Có thể thiết bị chưa cài dịch vụ đọc.
    }
  }

  void _dung({bool capNhat = true}) {
    _luot++;
    if (_dangDoc == null) return;
    _dangDoc = null;
    final doc = _doc;
    if (doc != null) _choDung = _ngat(doc);
    if (capNhat && mounted) setState(() {});
  }

  Future<void> _nghe({int? rieng}) async {
    _dung();
    final luot = ++_luot;
    bool conDoc() => mounted && luot == _luot;
    final bai = widget.list[i];
    final buoc = List<String>.from(bai['buoc']);
    final soAnh = (bai['anh'] as List).length;
    timer?.cancel();
    timer = null;
    setState(() => _dangDoc = rieng ?? 0);
    try {
      await _choDung;
      if (!conDoc()) return;
      final doc = _doc ??= FlutterTts();
      await doc.awaitSpeakCompletion(true);
      if (!conDoc()) return;
      if (await doc.isLanguageAvailable('vi-VN') != true) {
        throw StateError('vi-VN');
      }
      if (!conDoc()) return;
      await doc.setLanguage('vi-VN');
      if (!conDoc()) return;
      await doc.setSpeechRate(0.45);
      final cuoi = rieng == null ? buoc.length : rieng + 1;
      for (int j = rieng ?? 0; j < cuoi; j++) {
        if (!conDoc()) return;
        setState(() => _dangDoc = j);
        if (page.hasClients && j < soAnh) page.jumpToPage(j);
        final ok = await doc.speak('Bước ${j + 1}. ${buoc[j]}');
        if (!conDoc()) return;
        if (ok != 1) throw StateError('TTS');
        if (j + 1 < cuoi) {
          await Future<void>.delayed(const Duration(milliseconds: 700));
        }
      }
    } catch (_) {
      if (mounted && luot == _luot) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Chưa đọc được. Hãy kiểm tra dịch vụ đọc văn bản và giọng tiếng Việt trên máy.',
            ),
          ),
        );
      }
    } finally {
      if (conDoc()) setState(() => _dangDoc = null);
    }
  }

  void go(int v) {
    _dung();
    if (page.hasClients) {
      page.animateToPage(
        v,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void change(int n) {
    _dung();
    timer?.cancel();
    timer = null;
    _anhTinh = false;
    _loiClip = false;
    if (page.hasClients) page.jumpToPage(0);
    setState(() {
      i = n;
      step = 0;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dung(capNhat: false);
    timer?.cancel();
    page.dispose();
    super.dispose();
  }

  Future<void> quick(_J b) async {
    _dung();
    if (_nguonPhim.containsKey(b["id"].toString())) _doiKieu(true);
    if (widget.trongBuoi) {
      Navigator.pop(context);
      return;
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Tập riêng động tác này?'),
        content: const Text(
          'Tạo một lộ trình cá nhân một buổi. Bạn sẽ đặt mục tiêu thời gian trước khi bấm bắt đầu.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Tạo buổi'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true || busy) return;
    setState(() => busy = true);
    try {
      final ref = await _saoChepMau(
        FirebaseFirestore.instance,
        uid,
        _LoTrinhMau(
          id: 'bai_${b["id"]}',
          ten: b['ten'],
          mucTieu: 'Duy trì vận động',
          moTa: b['en'],
          dungCu: b['dung_cu'],
          cacBuoi: [
            _BuoiTapMau(b['ten'], 0, 5, [
              _BaiTapMau(b['ten'], _lieu(b), b['buoc'].join('. '), b['nguon']),
            ]),
          ],
        ),
        DateUtils.dateOnly(DateTime.now()),
        chiTiet: [
          [_dayDu(b)],
        ],
        capDo: b['do_kho'],
      );
      if (mounted) moDongHo(context, ref.collection('buoi_tap').doc('ngay_0'));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_loi(e))));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.list[i];
    final ma = b['id'].toString();
    final nguon = _clip(b) != null
        ? 'Video do quản trị viên cung cấp'
        : _nguonPhim[ma];
    final phim = nguon != null && !_anhTinh;
    final imgs = b['anh'] as List;
    return Scaffold(
      appBar: AppBar(title: const Text('Hướng dẫn động tác')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_clip(b) == null && videoTrucTuyen.containsKey(ma))
              NutVideoMang(
                ma,
                b['ten'],
                truocKhiMo: () {
                  _dung();
                  _doiKieu(true);
                },
              ),
            if (nguon != null) ...[
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.videocam_outlined),
                    label: Text('Video'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.photo_library_outlined),
                    label: Text('Ảnh'),
                  ),
                ],
                selected: {_anhTinh},
                onSelectionChanged: (v) {
                  _loiClip = false;
                  _doiKieu(v.first);
                },
              ),
              cach,
              if (_loiClip)
                const Text('Không phát được video. Đang hiển thị ảnh.'),
              if (phim)
                _PhimTap(_clip(b) ?? ma, () {
                  if (mounted && widget.list[i]['id'].toString() == ma) {
                    _loiClip = true;
                    _doiKieu(true);
                  }
                }, key: ValueKey(ma)),
              if (phim && (ma == '53' || ma == '172' || ma == '44'))
                const Text(
                  'Khi tập, hãy nhờ người hỗ trợ theo hướng dẫn bên dưới.',
                ),
              if (phim && ma == '349')
                const Text('Dùng bục cố định, chắc chắn để chống tay.'),
            ],
            Offstage(
              offstage: phim,
              child: Column(
                children: [
                  SizedBox(
                    height: 260,
                    child: PageView(
                      controller: page,
                      onPageChanged: (v) {
                        if (_dangDoc != null && v != _dangDoc) _dung();
                        setState(() => step = v);
                      },
                      children: [
                        for (final key in imgs)
                          InteractiveViewer(
                            key: ValueKey(key),
                            maxScale: 4,
                            child: _anh(key, fit: BoxFit.contain),
                          ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        onPressed: () =>
                            go((step + imgs.length - 1) % imgs.length),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text('Ảnh ${step + 1}/${imgs.length}'),
                      IconButton(
                        onPressed: () => go((step + 1) % imgs.length),
                        icon: const Icon(Icons.chevron_right),
                      ),
                      TextButton(
                        onPressed: () => setState(() {
                          if (timer == null) {
                            _dung(capNhat: false);
                            timer = Timer.periodic(
                              const Duration(seconds: 3),
                              (_) => go((step + 1) % imgs.length),
                            );
                          } else {
                            timer!.cancel();
                            timer = null;
                          }
                        }),
                        child: Text(timer == null ? 'Tự chuyển' : 'Dừng ảnh'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Text(b['ten'], style: dam),
            Text('${b["en"]} · ${b["do_kho"]}', style: nho),
            cach,
            Text(
              '${_lieu(b)} · Nghỉ ${b["nghi"]} giây',
              style: const TextStyle(color: lime),
            ),
            Text('${b["chinh"].join(", ")} · ${b["dung_cu"]}'),
            if (b['phu'].isNotEmpty)
              Text('Cơ phụ · ${b["phu"].join(", ")}', style: nho),
            cach,
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 50),
                foregroundColor: lime,
              ),
              onPressed: _dangDoc == null ? () => _nghe() : () => _dung(),
              icon: Icon(
                _dangDoc == null
                    ? Icons.volume_up_rounded
                    : Icons.stop_circle_outlined,
              ),
              label: Text(
                _dangDoc == null
                    ? 'Nghe tất cả các bước'
                    : 'Dừng đọc · Bước ${_dangDoc! + 1}',
              ),
            ),
            for (int j = 0; j < b['buoc'].length; j++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: j == step ? lime : the,
                  foregroundColor: j == step ? than : Colors.white,
                  child: Text('${j + 1}'),
                ),
                title: Text(b['buoc'][j]),
                trailing: IconButton(
                  tooltip: _dangDoc == j ? 'Dừng đọc' : 'Nghe bước ${j + 1}',
                  color: lime,
                  onPressed: () {
                    if (_dangDoc == j) {
                      _dung();
                    } else {
                      _nghe(rieng: j);
                    }
                  },
                  icon: Icon(
                    _dangDoc == j
                        ? Icons.stop_circle_outlined
                        : Icons.volume_up_outlined,
                  ),
                ),
                onTap: () {
                  if (phim) _doiKieu(true);
                  go(j);
                },
              ),
            for (final k in {
              'tho': 'Hít thở',
              'loi': 'Lỗi thường gặp',
              'an_toan': 'Lưu ý',
              'de': 'Cách tập dễ hơn',
            }.entries) ...[cach, Text(k.value, style: dam), Text(b[k.key])],
            ExpansionTile(
              title: const Text('Nguồn tham khảo'),
              children: [
                SelectableText(b['nguon']),
                if (nguon != null) SelectableText(nguon),
                if (videoTrucTuyen[ma] case final v?)
                  SelectableText(
                    'YouTube · ${v.tacGia}\nhttps://www.youtube.com/watch?v=${v.id}',
                  ),
              ],
            ),
            if (nguon != null && nguon.contains('DVIDS'))
              const Text(
                'Video trích từ DVIDS, đã cắt và tắt tiếng.\nThe appearance of U.S. Department of War (DoW) visual information does not imply or constitute DoW endorsement.',
                style: TextStyle(fontSize: 12, color: Colors.white70),
              ),
            if (nguon != null && nguon.contains('wger'))
              const Text(
                'Video của Goulart · wger · CC BY-SA 4.0 · Đã biên tập. Xem nguồn ở trên.',
                style: TextStyle(fontSize: 12, color: Colors.white70),
              ),
            if (widget.list.length > 1)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: i > 0 ? () => change(i - 1) : null,
                    child: const Text('‹ Bài trước'),
                  ),
                  TextButton(
                    onPressed: i + 1 < widget.list.length
                        ? () => change(i + 1)
                        : null,
                    child: const Text('Bài tiếp ›'),
                  ),
                ],
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: busy ? null : () => quick(b),
            icon: const Icon(Icons.play_arrow),
            label: Text(widget.trongBuoi ? 'Về buổi tập' : 'Bắt đầu tập'),
          ),
        ),
      ),
    );
  }
}

const _nguonPhim = {
  ...videoNgoaiTuyenMoi,
  "25": "Arm Circles, by CPT Matthew Holfinger · DVIDS\nhttps://www.dvidshub.net/video/551356/arm-circles",
  "337": "Inchworm, by CPT Matthew Holfinger · DVIDS\nhttps://www.dvidshub.net/video/551396/inchworm",
  "475": "Mountain Climbers, by CPT Matthew Holfinger · DVIDS\nhttps://www.dvidshub.net/video/558587/mountain-climbers",
  "280": "Flutter kicks, by CPT Matthew Holfinger · DVIDS\nhttps://www.dvidshub.net/video/639942/flutter-kicks",
  "311": "Dumbbell Hammer Curl, by CPT Matthew Holfinger · DVIDS\nhttps://www.dvidshub.net/video/636924/dumbbell-hammer-curl",
  "225": "Dumbbell Bicep Curl, by CPT Matthew Holfinger · DVIDS\nhttps://www.dvidshub.net/video/679653/dumbbell-bicep-curl",
  "231": "Dumbbell Lunge, by CPT Matthew Holfinger · DVIDS\nhttps://www.dvidshub.net/video/549334/dumbbell-lunge",
  "160": "Fit for Duty: Yoga · DVIDS\nhttps://www.dvidshub.net/video/154394/fit-duty-yoga",
  "109": "Fit for Duty: Yoga · DVIDS\nhttps://www.dvidshub.net/video/154394/fit-duty-yoga",
  "841": "Tricep Stretch, by CPT Matthew Holfinger · DVIDS\nhttps://www.dvidshub.net/video/699182/tricep-stretch",
  "669": "Shoulder Stretch, by CPT Matthew Holfinger · DVIDS\nhttps://www.dvidshub.net/video/699176/shoulder-stretch",
  "850": "Upper Back Stretch, by CPT Matthew Holfinger · DVIDS\nhttps://www.dvidshub.net/video/699184/upper-back-stretch",
  "776": "Side Bend Stretch, by CPT Matthew Holfinger · DVIDS\nhttps://www.dvidshub.net/video/699177/side-bend-stretch",
  "115": "Cable Hammer Curls - Rope Attachment · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/275/380b6f5a-73ca-4a8f-afaa-1cca5740599c.mp4",
  "53": "Barbell Incline Bench Press - Medium Grip · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/538/1add5513-4c51-49d1-affe-e8ccfc6a4526.mp4",
  "172": "Close Grip Bench Press, by CPT Matthew Holfinger · DVIDS\nhttps://www.dvidshub.net/video/679638/close-grip-bench-press",
  "44": "Soldiers at GYM · DVIDS\nhttps://www.dvidshub.net/video/48035/soldiers-gym",
  "372": "Mini-Marathon Train-Up · DVIDS\nhttps://www.dvidshub.net/video/23519/mini-marathon-train-up",
  "261": "Mini-Marathon Train-Up · DVIDS\nhttps://www.dvidshub.net/video/23519/mini-marathon-train-up",
  "349": "Fit for Duty: Resistance Band & Chair Workout · DVIDS\nhttps://www.dvidshub.net/video/154366/fit-duty-resistance-band-chair-workout",
  "615": "Fit for Duty: Stretch/Jump Rope · DVIDS\nhttps://www.dvidshub.net/video/154457/fit-duty-stretch-jump-rope",
  "531": "Fit for Duty: Stretch/Jump Rope · DVIDS\nhttps://www.dvidshub.net/video/154457/fit-duty-stretch-jump-rope",
  "7": "Fit for Duty: Ab Attack · DVIDS\nhttps://www.dvidshub.net/video/154433/fit-duty-ab-attack",
  "854": "Fit for Duty: Yoga · DVIDS\nhttps://www.dvidshub.net/video/154394/fit-duty-yoga",
  "21": "Fit for Duty: Stretch/Jump Rope · DVIDS\nhttps://www.dvidshub.net/video/154457/fit-duty-stretch-jump-rope",

  "228": "Fly With Dumbbells · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/238/8b5935a2-0cfb-4579-9e8f-40b6218d1d25.MP4",
  "80": "Bent Over Rowing · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/83/3719fa1a-33f3-44f8-a521-44f26731f7cf.mp4",
  "85": "Bent Over Dumbbell Rows (Two Arms) · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/2669/812acc12-bc73-4fed-b00f-732c43dcf369.mp4",
  "871": "Lat Pull Down (Straight Back) · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/355/f4e760e3-bc34-4aa1-a1b4-650a07338377.mp4",
  "634": "Seated Cable Row · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/1117/164a6d0d-dacf-44f3-81f1-8e74a35b0300.mp4",
  "290": "Front Raise (Cable) · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/1731/9b6c6282-b62a-43aa-98a4-98f236e3a7ee.mp4",
  "112": "Cable Fly Lower Chest · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/1691/d6f679ac-5ab1-489b-97e5-2425d4606698.MP4",
  "246": "Shrugs, Dumbbells · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/572/06aa0297-4619-45d5-bc25-90cce4979d1a.mp4",
  "838": "Triceps Extensions on Cable With Bar · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/660/8dd24e01-ea03-4140-9ffd-361f74ebe38f.MP4",
  "839": "Tricep Rope Pushdowns · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/1900/f7a3e1ae-0cc7-4988-a82e-58e7a5a8e215.MP4",
  "123": "Single-arm cable pushdown · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/1969/27402ef5-fc94-4302-a913-f6dc17dec9a5.MP4",
  "127": "Overhead Cable Tricep Extension · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/1513/fd300c18-73e5-4441-a863-833e5bde49a2.MP4",
  "64": "Squats · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/615/341081aa-218d-4011-8e71-fe3ffde3a20e.mp4",
  "596": "Bent-over Lateral Raises · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/82/47041d26-85e6-427c-93c0-2c8991aa32c1.mp4",
  "674": "Lateral Raises · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/348/db747ec0-6f38-4735-a0e4-5e5048a7536c.mp4",
  "245": "Shoulder Press, Dumbbells · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/567/ef747529-03d3-4cf1-8054-681b6913df44.mp4",
  "223": "Benchpress Dumbbells · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/75/9b11376f-ba10-4e74-b43d-fd22a077e960.mp4",
  "346": "Incline Bench Press - Dumbbell · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/537/e8987644-a057-43e4-a404-b9794dfe23ad.mp4",
  "455": "Leg Curls (laying) · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/365/61c8c988-2a61-4254-b992-52f68b822eff.mp4",
  "419": "Leg Press · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/371/bbc36231-27d3-4038-97eb-29c8c28b4c42.mp4",
  "45": "Biceps Curls With Barbell · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/91/0a3abb12-a716-490b-94b9-990cd7fc62a0.mp4",
  "299": "Front Raises · Goulart · wger\nĐã cắt ngắn, bỏ âm thanh và nén lại. Video theo giấy phép CC BY-SA 4.0.\nhttps://creativecommons.org/licenses/by-sa/4.0/\nhttps://wger.de/media/exercise-video/256/c45375e3-e0a6-4d1b-ac0d-0364c97e399f.mp4",
  "190": "Abdominal Crunch, by CPT Matthew Holfinger · DVIDS\nhttps://www.dvidshub.net/video/639889/abdominal-crunch",
  "546": "Forearm Plank, by SSgt Randall Moose · DVIDS\nhttps://www.dvidshub.net/video/825280/forearm-plank",
  "575": "Follow Me Fitness Normal Base Push-Up, by Sgt David Delgadillo · DVIDS\nhttps://www.dvidshub.net/video/590723/follow-me-fitness-normal-base-push-up",
  "95": "Body Weight Squat, by CPT Matthew Holfinger · DVIDS\nhttps://www.dvidshub.net/video/548443/body-weight-squat",
  "96": "Walking Lunge, by CPT Matthew Holfinger · DVIDS\nhttps://www.dvidshub.net/video/551862/walking-lunge",
};

class _PhimTap extends StatefulWidget {
  const _PhimTap(this.ma, this.loi, {this.khiMoRong, super.key});
  final VoidCallback? khiMoRong;
  final String ma;
  final VoidCallback loi;
  @override
  State<_PhimTap> createState() => _PhimTapState();
}

class _PhimTapState extends State<_PhimTap> with WidgetsBindingObserver {
  VideoPlayerController? _may;
  bool _sanSang = false, _nen = false, _hong = false;
  static const _host = String.fromEnvironment('VIDEO_BASE_URL');
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _nap();
  }

  void _kiemTra() {
    if (mounted && !_hong && _may?.value.hasError == true && _sanSang) {
      _hong = true;
      scheduleMicrotask(() {
        if (mounted) widget.loi();
      });
    }
  }

  Future<void> _nap() async {
    final ten = 'ht_video_${widget.ma}.mp4';
    final opts = VideoPlayerOptions(mixWithOthers: true);
    for (final net in [
      if (widget.ma.startsWith('https://'))
        true
      else if (!videoNgoaiTuyenMoi.containsKey(widget.ma) &&
          _host.startsWith('https://'))
        true,
      if (!widget.ma.startsWith('https://')) false,
    ]) {
      if (!mounted) return;
      try {
        final c = net
            ? VideoPlayerController.networkUrl(
                Uri.parse(
                  widget.ma.startsWith('https://')
                      ? widget.ma
                      : '${_host.replaceFirst(RegExp(r"/+$"), "")}/$ten',
                ),
                videoPlayerOptions: opts,
              )
            : VideoPlayerController.asset(
                'assets/ht_premium/$ten',
                videoPlayerOptions: opts,
              );
        _may = c;
        await c.initialize().timeout(const Duration(seconds: 8));
        if (!mounted) return;
        await c.setVolume(0);
        if (!mounted) return;
        await c.setLooping(true);
        if (!mounted) return;
        if (!_nen) await c.play();
        if (!mounted) return;
        c.addListener(_kiemTra);
        setState(() => _sanSang = true);
        _kiemTra();
        return;
      } catch (_) {
        if (!mounted) return;
        final cu = _may;
        _may = null;
        if (cu != null) {
          cu.removeListener(_kiemTra);
          // Một số lỗi khởi tạo khiến dispose chờ mãi, vẫn phải trả về ảnh.
          unawaited(_giaiPhong(cu));
        }
      }
    }
    if (mounted) widget.loi();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _nen = state != AppLifecycleState.resumed;
    if (_nen && _sanSang) _may?.pause();
  }

  Future<void> _giaiPhong(VideoPlayerController controller) async {
    try {
      await controller.dispose().timeout(const Duration(seconds: 2));
    } catch (_) {
      // Thiết bị có thể đã hủy bộ giải mã.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final c = _may;
    if (c != null) {
      c.removeListener(_kiemTra);
      unawaited(_giaiPhong(c));
    }
    super.dispose();
  }

  Widget _khung(VideoPlayerController c, {bool lon = false}) {
    return Column(
      mainAxisSize: lon ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (lon)
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: c.value.aspectRatio,
                child: VideoPlayer(c),
              ),
            ),
          )
        else
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AspectRatio(
              aspectRatio: c.value.aspectRatio,
              child: VideoPlayer(c),
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Flexible(
              child: ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: c,
                builder: (_, v, child) => TextButton.icon(
                  onPressed: () async {
                    if (v.isPlaying) {
                      await c.pause();
                    } else {
                      await c.play();
                    }
                  },
                  icon: Icon(
                    v.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                  ),
                  label: Text(v.isPlaying ? 'Tạm dừng video' : 'Phát video'),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Phát lại',
              onPressed: () async {
                await c.seekTo(Duration.zero);
                if (mounted) await c.play();
              },
              icon: const Icon(Icons.replay_rounded),
            ),
            IconButton(
              tooltip: lon ? 'Thu nhỏ' : 'Toàn màn hình',
              onPressed: () {
                if (lon) {
                  Navigator.of(context).pop();
                  return;
                }
                widget.khiMoRong?.call();
                showDialog<void>(
                  context: context,
                  useRootNavigator: false,
                  builder: (_) => Dialog.fullscreen(
                    backgroundColor: Colors.black,
                    child: SafeArea(child: _khung(c, lon: true)),
                  ),
                );
              },
              icon: Icon(lon ? Icons.fullscreen_exit : Icons.fullscreen),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => _sanSang
      ? _khung(_may!)
      : const AspectRatio(
          aspectRatio: 16 / 9,
          child: Center(child: CircularProgressIndicator()),
        );
}

class _Hiep extends StatelessWidget {
  const _Hiep(
    this.plan,
    this.session,
    this.p,
    this.list,
    this.active,
    this.start,
    this.busy,
    this.action,
  );
  final RefTap plan, session;
  final _J p;
  final List<_J> list;
  final bool active, busy;
  final Timestamp? start;
  final Future<void> Function(Future<void> Function()) action;
  @override
  Widget build(BuildContext context) {
    final i = active ? giay(p, 'vi_tri').clamp(0, list.length - 1).toInt() : 0;
    final b = list[i];
    final int target = b['hiep'];
    final int n = active ? (p['so_hiep']?['$i'] ?? 0) : 0;
    final until = _docNgay(p['nghi_den']);
    final ready = active && start != null && !busy && p['nghi_luc'] == null;
    Future<void> move(int delta) => action(() async {
      final now = DateTime.now();
      await plan.firestore.runTransaction<void>((tx) async {
        final d = (await tx.get(plan)).data();
        if (d == null ||
            d['dang_tap'] != session.id ||
            d['bat_dau_luc'] != start ||
            d['nghi_luc'] != null ||
            giay(d, 'vi_tri') != i ||
            (d['so_hiep']?['$i'] ?? 0) != n)
          throw StateError('Buổi tập đã thay đổi.');
        final sets = Map<String, dynamic>.from(d['so_hiep'] ?? {});
        int next = i + delta;
        if (delta == 0) {
          if (n >= target) return;
          sets['$i'] = n + 1;
          if (n + 1 == target && i + 1 < list.length) next++;
        }
        final rest =
            delta == 0 &&
            b['nghi'] > 0 &&
            soBaiXong({'so_hiep': sets}, list) < list.length;
        final left = giay(d, 'muc_tieu_giay') - giay(d, 'tong_giay');
        tx.update(plan, {
          'so_hiep': sets,
          'vi_tri': next,
          'cap_nhat_luc': FieldValue.serverTimestamp(),
          if (rest) ...{
            'nghi_luc': Timestamp.fromDate(now),
            'nghi_den': Timestamp.fromDate(
              now.add(Duration(seconds: b['nghi'])),
            ),
            if (d['moc_dat'] == null && giayDangTap(d, now) >= left)
              'moc_dat': Timestamp.fromDate(
                start!.toDate().add(
                  Duration(seconds: left, milliseconds: giay(d, 'ms_nghi')),
                ),
              ),
          },
        });
      });
    });
    Future<void> huongDan() async {
      if (busy) return;
      if (active && start != null && p['nghi_luc'] == null) {
        var daDung = false;
        await action(() async {
          await doiNghi(plan, session, start!, false);
          daDung = true;
        });
        if (!daDung ||
            !context.mounted ||
            ModalRoute.of(context)?.isCurrent != true)
          return;
      }
      if (context.mounted) _mo(context, _ChiDan(list, i, trongBuoi: true));
    }

    return Column(
      children: [
        GestureDetector(
          onTap: busy ? null : huongDan,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: _anh(b['anh'][1], cao: 180, fit: BoxFit.contain),
          ),
        ),
        cach,
        Text(
          'Bài ${i + 1}/${list.length} · ${b["ten"]}',
          style: dam,
          textAlign: TextAlign.center,
        ),
        Text('${_lieu(b)} · Đã xong $n/$target hiệp'),
        TextButton.icon(
          onPressed: busy ? null : huongDan,
          icon: const Icon(Icons.play_circle_outline_rounded),
          label: Text(ready ? 'Tạm dừng để xem hướng dẫn' : 'Xem hướng dẫn'),
        ),
        if (active)
          Row(
            children: [
              IconButton(
                onPressed: ready && i > 0 ? () => move(-1) : null,
                icon: const Icon(Icons.skip_previous),
              ),
              Expanded(
                child: FilledButton(
                  onPressed: ready && n < target ? () => move(0) : null,
                  child: Text(n >= target ? 'Đã đủ hiệp' : 'Hoàn thành hiệp'),
                ),
              ),
              IconButton(
                onPressed: ready && i + 1 < list.length ? () => move(1) : null,
                icon: const Icon(Icons.skip_next),
              ),
            ],
          ),
        if (active && until != null && start != null)
          StreamBuilder<int>(
            stream: Stream.periodic(const Duration(seconds: 1), (t) => t),
            builder: (c, s) {
              final left =
                  (until.difference(DateTime.now()).inMilliseconds / 1000)
                      .ceil();
              return OutlinedButton(
                onPressed: busy
                    ? null
                    : () => action(() => doiNghi(plan, session, start!, true)),
                child: Text(
                  left > 0
                      ? 'Nghỉ $left giây · Bỏ qua'
                      : 'Hết giờ nghỉ · Tiếp tục',
                ),
              );
            },
          ),
        cach,
      ],
    );
  }
}
