import 'hanh_trinh/notifier.dart' as nhac3;
import 'hanh_trinh/engine.dart' as engine;
import 'phong_cach.dart';
import 'gio_tap.dart';

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'xac_thuc.dart';
import 'theo_doi_suc_khoe.dart';
import 'lo_trinh_tap_luyen.dart';
import 'nhac_lich_tap.dart';
import 'dich_vu_nhac_lich.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
  // Khởi tạo riêng để lỗi quyền thông báo không chặn mở toàn bộ ứng dụng.
  DichVuNhacLich.instance.batDau();
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Sức khỏe và Tập luyện',
      theme: giaoDien(),
      home: CongXacThuc(trangChu: (context) => const ManHinhChao()),
    );
  }
}

DateTime? _ngayTrangChu(Object? value) =>
    value is Timestamp ? value.toDate() : null;
String _ngayGon(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/'
    '${d.month.toString().padLeft(2, '0')}/${d.year}';
String _gioGon(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';
String _soTrangChu(num d) => d.toStringAsFixed(1).replaceAll('.', ',');

class _BanGhiTongQuan {
  const _BanGhiTongQuan(this.id, this.duLieu, {this.choDongBo = false});
  final String id;
  final Map<String, dynamic> duLieu;
  final bool choDongBo;

  DateTime get capNhat =>
      _ngayTrangChu(duLieu['cap_nhat_luc']) ??
      _ngayTrangChu(duLieu['tao_luc']) ??
      DateTime(1970);
}

List<_BanGhiTongQuan> _cacBanGhi(
  QuerySnapshot<Map<String, dynamic>> snapshot,
) => snapshot.docs
    .map(
      (d) => _BanGhiTongQuan(
        d.id,
        d.data(),
        choDongBo: d.metadata.hasPendingWrites,
      ),
    )
    .toList();

int _moiNhatTruoc(_BanGhiTongQuan a, _BanGhiTongQuan b) {
  if (a.choDongBo != b.choDongBo) return a.choDongBo ? -1 : 1;
  final c = b.capNhat.compareTo(a.capNhat);
  return c != 0 ? c : b.id.compareTo(a.id);
}

_BanGhiTongQuan? _chonChiSo(List<_BanGhiTongQuan> docs) {
  if (docs.isEmpty) return null;
  return (docs.toList()..sort(_moiNhatTruoc)).first;
}

bool _chiSoHopLe(Map<String, dynamic> d) {
  final can = d['can_nang'];
  final cao = d['chieu_cao'];
  return can is num &&
      can.isFinite &&
      can > 0 &&
      can <= 500 &&
      cao is num &&
      cao.isFinite &&
      cao > 0 &&
      cao <= 300 &&
      d['ngay_do'] is Timestamp;
}

({List<_BanGhiTongQuan> dangTap, List<_BanGhiTongQuan> sapBatDau})
_phanLoaiLoTrinh(List<_BanGhiTongQuan> docs, DateTime bayGio) {
  final ngay = DateUtils.dateOnly(bayGio);
  final dangTap = <_BanGhiTongQuan>[];
  final sapBatDau = <_BanGhiTongQuan>[];
  for (final doc in docs) {
    if (doc.duLieu['dat_muc_tieu'] == true || doc.duLieu['tam_dung'] == true) {
      continue;
    }
    final batDau = _ngayTrangChu(doc.duLieu['ngay_bat_dau']);
    if (batDau == null) continue;
    (DateUtils.dateOnly(batDau).isAfter(ngay) ? sapBatDau : dangTap).add(doc);
  }
  dangTap.sort(_moiNhatTruoc);
  sapBatDau.sort((a, b) {
    final c = _ngayTrangChu(a.duLieu['ngay_bat_dau'])!
        .compareTo(_ngayTrangChu(b.duLieu['ngay_bat_dau'])!);
    return c == 0 ? _moiNhatTruoc(a, b) : c;
  });
  return (dangTap: dangTap, sapBatDau: sapBatDau);
}

_BanGhiTongQuan? _chonNhac(List<_BanGhiTongQuan> docs, DateTime bayGio) {
  final cacNhac = docs
      .where(
        (d) =>
            d.duLieu['dang_bat'] == true &&
            (_ngayTrangChu(d.duLieu['thoi_diem'])?.isAfter(bayGio) ?? false),
      )
      .toList();
  cacNhac.sort((a, b) {
    final c = _ngayTrangChu(a.duLieu['thoi_diem'])!
        .compareTo(_ngayTrangChu(b.duLieu['thoi_diem'])!);
    return c == 0 ? a.id.compareTo(b.id) : c;
  });
  return cacNhac.isEmpty ? null : cacNhac.first;
}

Widget _nhanDongBo(
  QuerySnapshot<Map<String, dynamic>> kq, {
  bool tuCache = false,
}) {
  if (kq.metadata.hasPendingWrites) {
    return const Padding(
      padding: EdgeInsets.only(top: 10),
      child: Text(
        'Có dữ liệu đang chờ đồng bộ.',
        style: TextStyle(fontSize: 12),
      ),
    );
  }
  if (tuCache || kq.metadata.isFromCache) {
    return const Padding(
      padding: EdgeInsets.only(top: 10),
      child: Text(
        'Dữ liệu lưu trên máy; đang chờ xác nhận từ Firebase.',
        style: TextStyle(fontSize: 12),
      ),
    );
  }
  return const SizedBox.shrink();
}

Widget _loiTongQuan(BuildContext context, Object loi) => Text(
  loi is FirebaseException && loi.code == 'permission-denied'
      ? 'Chưa có quyền đọc mục này. Hãy kiểm tra tài khoản và Firestore Rules.'
      : 'Chưa tải được mục này. Kiểm tra mạng rồi bấm làm mới.',
  style: TextStyle(color: Theme.of(context).colorScheme.error),
);

class ManHinhChao extends StatelessWidget {
  const ManHinhChao({super.key});
  @override
  Widget build(BuildContext context) {
    final u = FirebaseAuth.instance.currentUser;
    return u == null
        ? const SizedBox.shrink()
        : _Premium(u, key: ValueKey(u.uid));
  }
}

class _Premium extends StatefulWidget {
  const _Premium(this.u, {super.key});
  final User u;
  @override
  State<_Premium> createState() => _PremiumState();
}

class _PremiumState extends State<_Premium> {
  int tab = 0, slide = 0;
  void _nhanHanhTrinh() {
    final payload = nhac3.htPayload.value;
    if (payload == null || !mounted) return;
    if (payload.split('|').last != widget.u.uid) {
      nhac3.htPayload.value = null;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && nhac3.htPayload.value == payload) moHanhTrinh(context);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  final pages = PageController();
  late final root = FirebaseFirestore.instance
      .collection('nguoi_dung')
      .doc(widget.u.uid);
  late final plans = root
      .collection('lo_trinh_ca_nhan')
      .snapshots(includeMetadataChanges: true);
  late final metrics = root
      .collection('chi_so_suc_khoe')
      .orderBy('ngay_do', descending: true)
      .limit(100)
      .snapshots();
  late final reminders = root.collection('nhac_lich_tap').snapshots();
  StreamSubscription? news;
  Future<void> showNews(DocumentSnapshot<Map<String, dynamic>> snap) async {
    final msg = snap.data();
    if (!mounted ||
        snap.metadata.isFromCache ||
        msg == null ||
        msg['active'] != true) {
      return;
    }
    try {
      if ((msg['expires'] as Timestamp).toDate().isBefore(DateTime.now())) {
        return;
      }
      final state = root.collection('trang_thai').doc('tap');
      if ((await state.get(const GetOptions(source: Source.server)))
                  .data()?['da_doc_tin'] ==
              msg['key'] ||
          !mounted) {
        return;
      }
      await DichVuNhacLich.instance.tinChung(
        widget.u.uid,
        msg['title'],
        msg['body'],
      );
      await state.set({'da_doc_tin': msg['key']}, SetOptions(merge: true));
    } catch (_) {}
  }

  late final Timer refresh;
  @override
  void initState() {
    super.initState();
    news = FirebaseFirestore.instance
        .collection('thu_vien_v2')
        .doc('tin_chung')
        .snapshots(includeMetadataChanges: true)
        .listen(showNews, onError: (_) {});
    nhac3.htPayload.addListener(_nhanHanhTrinh);
    _nhanHanhTrinh();
    refresh = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    nhac3.htPayload.removeListener(_nhanHanhTrinh);
    news?.cancel();
    refresh.cancel();
    pages.dispose();
    super.dispose();
  }

  String get name {
    final n = widget.u.displayName?.trim() ?? '';
    return n.isNotEmpty ? n : (widget.u.email?.split('@').first ?? 'bạn');
  }

  void notify() => moNhacLichTap(context);
  void select(int i) => setState(() => tab = i);
  Widget title(String label, VoidCallback action) => InkWell(
    onTap: action,
    child: Padding(
      padding: const EdgeInsets.only(top: 21, bottom: 12),
      child: Row(
        children: [
          Expanded(child: Text(label, style: dam)),
          const Icon(Icons.chevron_right, color: phu),
        ],
      ),
    ),
  );
  Widget avatar() => CircleAvatar(
    backgroundColor: lime,
    foregroundColor: than,
    radius: 22,
    foregroundImage: widget.u.photoURL == null
        ? null
        : NetworkImage(widget.u.photoURL!),
    child: Text(
      name.isEmpty ? 'H' : name.characters.first.toUpperCase(),
      style: dam,
    ),
  );
  Widget profile() => SafeArea(
    child: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text('Cá nhân', style: dam),
        cach,
        const AnhTap(8, height: 175),
        cach,
        ListTile(
          leading: avatar(),
          title: Text(name, style: dam),
          subtitle: Text(widget.u.email ?? ''),
        ),
        cach,
        Card(
          child: Column(
            children: [
              MucQuanTri(uid: widget.u.uid),
              ListTile(
                leading: const Icon(Icons.route, color: lime),
                title: const Text('Hành trình dài hạn'),
                onTap: () => moHanhTrinh(context),
              ),
              ListTile(
                leading: const Icon(Icons.route_outlined, color: lime),
                title: const Text('Lộ trình của tôi'),
                onTap: () => moLoTrinhTapLuyen(context, caNhan: true),
              ),
              ListTile(
                leading: const Icon(Icons.notifications_none, color: lime),
                title: const Text('Lịch nhắc'),
                onTap: notify,
              ),
              ListTile(
                leading: const Icon(Icons.monitor_heart_outlined, color: lime),
                title: const Text('Theo dõi sức khỏe'),
                onTap: () => select(3),
              ),
              ListTile(
                leading: const Icon(Icons.photo_outlined),
                title: const Text('Nguồn ảnh'),
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Nguồn ảnh'),
                    content: const SingleChildScrollView(
                      child: SelectableText(
                        'Cristiano Ronaldo warming up — goatling, CC BY-SA 2.0. Ảnh đã thu nhỏ, chuyển WebP và căn khung.\nhttps://commons.wikimedia.org/wiki/File:Cristiano_Ronaldo_warming_up.jpg\nhttps://creativecommons.org/licenses/by-sa/2.0/\n\nẢnh thể thao: Pexels. Ảnh động tác: Free Exercise DB, chưa xác minh quyền phát hành công khai.\nhttps://github.com/yuhonas/free-exercise-db',
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(c),
                        child: const Text('Đóng'),
                      ),
                    ],
                  ),
                ),
              ),
              const ListTile(title: Text('Đăng xuất'), trailing: NutDangXuat()),
            ],
          ),
        ),
      ],
    ),
  );
  Widget banner(VoidCallback action, bool active) => Column(
    children: [
      SizedBox(
        height: MediaQuery.textScalerOf(context).scale(16) > 19 ? 315 : 223,
        child: PageView.builder(
          controller: pages,
          itemCount: 3,
          onPageChanged: (i) => setState(() => slide = i),
          itemBuilder: (_, i) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: AnhTap(
              [0, 7, 13][i],
              child: FractionallySizedBox(
                widthFactor: .67,
                alignment: Alignment.centerLeft,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final t in [
                      ['BỨT PHÁ', 'GIỚI HẠN'],
                      ['GIỮ VỮNG', 'NHỊP ĐỘ'],
                      ['BỀN BỈ', 'MỖI NGÀY'],
                    ][i])
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          t,
                          style: TextStyle(
                            fontStyle: FontStyle.italic,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1.3,
                            height: 1.05,
                            fontSize: 34,
                            color:
                                ['GIỚI HẠN', 'NHỊP ĐỘ', 'MỖI NGÀY'].contains(t)
                                ? lime
                                : Colors.white,
                          ),
                        ),
                      ),
                    const SizedBox(height: 7),
                    const Text(
                      'Mỗi ngày một phiên bản tốt hơn',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12),
                    ),
                    cach,
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      onPressed: action,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(active ? 'Vào buổi tập' : 'Bắt đầu tập'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(
          3,
          (i) => Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            height: 6,
            width: i == slide ? 18 : 6,
            decoration: BoxDecoration(
              color: i == slide ? lime : Colors.white30,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
      ),
    ],
  );
  Widget health() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: metrics,
    builder: (c, s) {
      if (s.hasError) return _loiTongQuan(c, s.error!);
      if (!s.hasData) return const LinearProgressIndicator();
      final rows = _cacBanGhi(s.data!)
          .where((r) => _chiSoHopLe(r.duLieu))
          .toList();
      if (rows.isEmpty) {
        return Card(
          child: ListTile(
            onTap: () => select(3),
            leading: const Icon(Icons.add_circle_outline, color: lime),
            title: Text(
              s.data!.docs.isEmpty ? 'Ghi chỉ số lần đầu' : 'Kiểm tra số đo',
            ),
            subtitle: const Text('Cân nặng, chiều cao và BMI'),
          ),
        );
      }
      final day = _ngayTrangChu(rows.first.duLieu['ngay_do'])!;
      final d = _chonChiSo(
        rows
            .where(
              (r) =>
                  DateUtils.isSameDay(day, _ngayTrangChu(r.duLieu['ngay_do'])),
            )
            .toList(),
      )!.duLieu;
      final kg = d['can_nang'] as num, cm = d['chieu_cao'] as num;
      Widget tile(IconData icon, String label, String value) => Expanded(
        child: Card(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: lime),
                const SizedBox(height: 8),
                Text(label, style: nho),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(value, style: dam),
                ),
              ],
            ),
          ),
        ),
      );
      String so(num n) => _soTrangChu(n).replaceFirst(RegExp(r',0$'), '');
      return InkWell(
        onTap: () => select(3),
        child: Column(
          children: [
            Row(
              children: [
                tile(Icons.monitor_weight_outlined, 'Cân nặng', '${so(kg)} kg'),
                tile(Icons.straighten, 'Chiều cao', '${so(cm)} cm'),
                tile(Icons.speed, 'BMI', engine.showBmi(engine.bmi(cm, kg))),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: Text('Lần đo gần nhất · ${_ngayGon(day)}', style: nho),
            ),
            cach,
            BieuDoNho(root.collection('chi_so_suc_khoe')),
            _nhanDongBo(s.data!),
          ],
        ),
      );
    },
  );
  Widget reminder() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: reminders,
    builder: (c, s) {
      if (s.hasError) return _loiTongQuan(c, s.error!);
      if (!s.hasData) return const LinearProgressIndicator();
      final d = _chonNhac(_cacBanGhi(s.data!), DateTime.now())?.duLieu;
      final alarm = _ngayTrangChu(d?['thoi_diem']);
      final start = _ngayTrangChu(d?['gio_tap']);
      return Card(
        child: ListTile(
          onTap: notify,
          leading: const Icon(Icons.notifications_outlined, color: lime),
          title: Text(
            d == null
                ? 'Thêm lịch nhắc'
                : '${_gioGon(start ?? alarm!)} · ${d["ten_nhac"]}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Text(
            alarm == null
                ? 'Chưa có lời nhắc sắp tới'
                : 'Nhắc ${dinhDangGio(alarm)}${start == null ? "" : " · Trước ${d?["phut_truoc"]} phút"}',
          ),
          trailing: const Icon(Icons.edit_outlined),
        ),
      );
    },
  );
  Widget progress(_BanGhiTongQuan rec, VoidCallback open) {
    final d = rec.duLieu;
    final total = giay(d, 'tong_giay'), goal = giay(d, 'muc_tieu_giay');
    final until = _ngayTrangChu(d['han_tap']);
    final days = until?.difference(DateTime.now()).inMinutes;
    final ratio = goal > 0 ? total / goal : 0.0;
    return Card(
      child: InkWell(
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Vong(ratio, '${(ratio * 100).floor()}%'),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Tiến độ lộ trình', style: dam),
                    const SizedBox(height: 6),
                    Text(
                      '${d["ten_lo_trinh"]}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (goal == 0)
                      const Text(
                        'Đặt mục tiêu giờ tập ›',
                        style: TextStyle(color: lime),
                      )
                    else ...[
                      Text(
                        '${dongHo(total)} / ${dongHo(goal)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text('Còn ${dongHo(goal - total)}', style: nho),
                      if (days != null)
                        Text(
                          days < 0
                              ? 'Đã quá hạn'
                              : 'Còn ${(days / 1440).ceil()} ngày',
                          style: nho,
                        ),
                      if (d['dang_tap'] != null)
                        const Text('Chưa tính buổi đang mở', style: nho),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar: SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: const BoxDecoration(
          color: the,
          border: Border(top: BorderSide(color: Colors.white12)),
        ),
        child: Row(
          children: List.generate(5, (i) {
            final col = i == tab ? lime : Colors.white70;
            return Expanded(
              child: InkWell(
                onTap: () => select(i),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 44,
                      child: i == 2
                          ? const CircleAvatar(
                              radius: 22,
                              backgroundColor: lime,
                              child: Icon(
                                Icons.play_arrow_rounded,
                                color: than,
                                size: 32,
                              ),
                            )
                          : Icon(
                              [
                                Icons.home_rounded,
                                Icons.route_outlined,
                                Icons.play_arrow,
                                Icons.bar_chart,
                                Icons.person_outline,
                              ][i],
                              color: col,
                            ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        [
                          'Trang chủ',
                          'Lộ trình',
                          'Tập luyện',
                          'Thống kê',
                          'Cá nhân',
                        ][i],
                        style: TextStyle(fontSize: 11, color: col),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    ),
    body: tab == 1
        ? ManHinhLoTrinh(uid: widget.u.uid)
        : tab == 3
        ? ManHinhSucKhoe(uid: widget.u.uid)
        : tab == 4
        ? profile()
        : SafeArea(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: plans,
              builder: (c, s) {
                final list = _phanLoaiLoTrinh(
                  s.hasData ? _cacBanGhi(s.data!) : [],
                  DateTime.now(),
                );
                final items = [...list.dangTap, ...list.sapBatDau];
                final current =
                    items
                        .where((v) => v.duLieu['dang_tap'] != null)
                        .firstOrNull ??
                    items.firstOrNull;
                void open() =>
                    moLoTrinhTapLuyen(context, maLoTrinh: current?.id);
                return ListView(
                  key: PageStorageKey(tab),
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                  children: [
                    if (tab == 0) ...[
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => select(4),
                            child: avatar(),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Xin chào, $name!',
                                  style: dam,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const Text(
                                  'Sẵn sàng chinh phục mục tiêu hôm nay?',
                                  style: TextStyle(color: phu, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: notify,
                            tooltip: 'Lịch nhắc',
                            icon: const Icon(
                              Icons.notifications_none_rounded,
                              size: 27,
                            ),
                          ),
                        ],
                      ),
                      cach,
                      TheHanhTrinh(widget.u.uid),
                      cach,
                      banner(
                        () => select(2),
                        current?.duLieu['dang_tap'] != null,
                      ),
                      title('Sức khỏe của bạn', () => select(3)),
                      health(),
                      cach,
                    ] else ...[
                      const Text('Tập luyện', style: dam),
                      cach,
                      TheHanhTrinh(widget.u.uid),
                      cach,
                    ],
                    if (s.hasError)
                      _loiTongQuan(c, s.error!)
                    else if (!s.hasData)
                      const LinearProgressIndicator()
                    else if (current == null)
                      FilledButton(
                        onPressed: open,
                        child: const Text('Chọn lộ trình để bắt đầu'),
                      )
                    else ...[
                      progress(current, open),
                      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        key: ValueKey(current.id),
                        stream: root
                            .collection('lo_trinh_ca_nhan')
                            .doc(current.id)
                            .collection('buoi_tap')
                            .orderBy('ngay_tap')
                            .snapshots(),
                        builder: (c, q) {
                          if (q.hasError) return _loiTongQuan(c, q.error!);
                          if (!q.hasData) {
                            return const LinearProgressIndicator();
                          }
                          final docs = q.data!.docs;
                          final running = current.duLieu['dang_tap'];
                          final today = DateUtils.dateOnly(DateTime.now());
                          final pending = docs.where(
                            (v) => v.data()['hoan_thanh'] != true,
                          );
                          final b =
                              docs.where((v) => v.id == running).firstOrNull ??
                              pending.where((v) {
                                final date = _ngayTrangChu(
                                  v.data()['ngay_tap'],
                                );
                                return date != null && !date.isBefore(today);
                              }).firstOrNull ??
                              pending.lastOrNull ??
                              docs.lastOrNull;
                          if (b == null) {
                            return OutlinedButton(
                              onPressed: open,
                              child: const Text('Mở lộ trình để thêm buổi'),
                            );
                          }
                          final x = b.data(),
                              date = _ngayTrangChu(x['ngay_tap']);
                          final count = (x['bai_tap'] as List?)?.length ?? 0;
                          final label = x['ten_buoi']?.toString() ?? 'Buổi tập';
                          void start() {
                            if (current.duLieu['muc_tieu_giay'] == null) {
                              open();
                              return;
                            }
                            moDongHo(context, b.reference);
                          }

                          return Column(
                            children: [
                              title(
                                running != null
                                    ? 'Buổi đang mở'
                                    : DateUtils.isSameDay(today, date)
                                    ? 'Buổi tập hôm nay'
                                    : date != null && date.isAfter(today)
                                    ? 'Buổi tập sắp tới'
                                    : 'Buổi tập gần nhất',
                                open,
                              ),
                              GestureDetector(
                                onTap: start,
                                child: AnhTap(
                                  anhTheoTen(label),
                                  height: 210,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const SizedBox(height: 104),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(label, style: dam),
                                                Text(
                                                  '${x["thoi_luong_phut"]} phút${count > 0 ? " · $count bài tập" : ""}',
                                                ),
                                                if (date != null)
                                                  Text(
                                                    _ngayGon(date),
                                                    style: nho,
                                                  ),
                                              ],
                                            ),
                                          ),
                                          IconButton.filled(
                                            onPressed: start,
                                            tooltip: 'Mở buổi tập',
                                            icon: const Icon(
                                              Icons.play_arrow_rounded,
                                              size: 30,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              title(
                                'Lộ trình của bạn',
                                () => moLoTrinhTapLuyen(context, caNhan: true),
                              ),
                              Card(
                                child: ListTile(
                                  onTap: open,
                                  leading: SizedBox(
                                    width: 60,
                                    child: AnhTap(
                                      anhTheoTen(
                                        '${current.duLieu["ten_lo_trinh"]}',
                                      ),
                                      height: 52,
                                      radius: 11,
                                    ),
                                  ),
                                  title: Text(
                                    '${current.duLieu["ten_lo_trinh"]}',
                                  ),
                                  subtitle: Text(
                                    '${docs.where((e) => e.data()["hoan_thanh"] == true).length}/${docs.length} buổi · ${items.length} lộ trình',
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      _nhanDongBo(s.data!),
                    ],
                    title('Lời nhắc sắp tới', notify),
                    reminder(),
                  ],
                );
              },
            ),
          ),
  );
}
