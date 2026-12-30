import 'phong_cach.dart';
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'dich_vu_nhac_lich.dart';

String dinhDangGio(DateTime d) {
  String hai(int n) => n.toString().padLeft(2, '0');
  return '${hai(d.day)}/${hai(d.month)}/${d.year} · ${hai(d.hour)}:${hai(d.minute)}';
}

Future<void> moNhacLichTap(BuildContext context) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Hãy đăng nhập để quản lý lịch nhắc.')),
    );
    return;
  }
  await Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => ManHinhNhacLich(uid: uid),
  ));
}

class ManHinhNhacLich extends StatefulWidget {
  const ManHinhNhacLich({super.key, required this.uid, this.tenBuoi, this.ngayTap});
  final String? tenBuoi;
  final DateTime? ngayTap;
  final String uid;

  @override
  State<ManHinhNhacLich> createState() => _ManHinhNhacLichState();
}

class _ManHinhNhacLichState extends State<ManHinhNhacLich> {
  final _dichVu = DichVuNhacLich.instance;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream;
  StreamSubscription<User?>? _authSub;
  bool _dangLam = false;
  DateTime? locNgay;

  @override
  void initState() {
    super.initState();
    if(widget.tenBuoi != null) {
      WidgetsBinding.instance.addPostFrameCallback((_){if(mounted) _sua();});
    }
    _stream = danhSachNhac(widget.uid).snapshots(includeMetadataChanges: true);
    _dichVu.batDau();
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user?.uid != widget.uid && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
        });
      }
    });
    unawaited(_dichVu.lamMoi().catchError((Object _) {}));
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  void _bao(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _lam(Future<void> Function() viec) async {
    if (_dangLam) return;
    setState(() => _dangLam = true);
    try {
      _dichVu.kiemTraChu(widget.uid);
      await viec();
    } catch (e) {
      _bao(loiNhacLich(e));
    } finally {
      if (mounted) setState(() => _dangLam = false);
    }
  }

  Future<void> _sua([QueryDocumentSnapshot<Map<String, dynamic>>? doc]) async {
    if (_dangLam) return;
    final data = doc?.data();
    final luc = data?['gio_tap'] ?? data?['thoi_diem'];
    final ngay = widget.ngayTap;
    final ketQua = await showDialog<_NoiDungNhac>(
      context: context,
      builder: (_) => _HopThoaiNhac(
        ten: data?['ten_nhac'] is String ? data!['ten_nhac'] as String : (widget.tenBuoi ?? ''),
        truoc: (data?['phut_truoc'] as int?) ?? (doc == null ? 15 : 0),
        luc: luc is Timestamp ? luc.toDate().toLocal() :
            ngay == null ? null : DateTime(ngay.year,ngay.month,ngay.day,18),
        laSua: doc != null,
      ),
    );
    if (ketQua == null || !mounted) return;
    await _lam(() async {
      if (!ketQua.luc.isAfter(DateTime.now().add(const Duration(seconds: 30)))) {
        throw StateError('Chọn thời điểm cách hiện tại ít nhất 1 phút.');
      }
      final ref = doc?.reference ?? danhSachNhac(widget.uid).doc();
      final banGhi = <String, dynamic>{
        'ten_nhac': ketQua.ten,
        'thoi_diem': Timestamp.fromDate(ketQua.luc),
        'gio_tap': Timestamp.fromDate(ketQua.tap),
        'phut_truoc': ketQua.truoc,
        'dang_bat': true,
        'cap_nhat_luc': FieldValue.serverTimestamp(),
        if (doc == null) 'tao_luc': FieldValue.serverTimestamp(),
      };
      if (doc == null) {
        await ref.set(banGhi);
      } else {
        await ref.update(banGhi);
      }
      // Stream đồng bộ Android; không báo thành công việc đặt lịch trước
      // khi màn hình xác nhận trạng thái riêng của nó.
      _bao('Đã lưu lịch nhắc. Xem trạng thái đặt lịch bên dưới.');
    });
  }

  Future<void> _xoa(QueryDocumentSnapshot<Map<String, dynamic>> doc) async {
    final dongY = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Xóa lịch nhắc?'),
        content: const Text('Lời nhắc này sẽ được xóa và hủy trên máy đang dùng.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Giữ lại')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (dongY != true || !mounted) return;
    await _lam(() async {
      await doc.reference.delete();
      _bao('Đã xóa lịch nhắc.');
    });
  }

  Widget _quyen() => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Thông báo trên máy này',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(_dichVu.daChoPhep ? 'Đã bật quyền thông báo.' : 'Chưa bật quyền thông báo.'),
        const SizedBox(height: 6),
        Text(_dichVu.henChinhXac
            ? 'Đã cho phép đặt lịch chính xác.'
            : 'Chưa cho phép đặt lịch chính xác; lời nhắc có thể đến trễ.'),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          if (!_dichVu.daChoPhep)
            OutlinedButton(onPressed: _dangLam ? null : () => _lam(
              _dichVu.xinQuyenThongBao), child: const Text('Bật thông báo')),
          if (!_dichVu.henChinhXac)
            OutlinedButton(onPressed: _dangLam ? null : () => _lam(
              _dichVu.xinQuyenDungGio), child: const Text('Cho phép đúng giờ')),
          OutlinedButton.icon(
            onPressed: _dangLam ? null : () => _lam(() async {
              await _dichVu.thongBaoThu(widget.uid);
              _bao('Đã gửi thông báo thử. Kéo thanh thông báo Android xuống để xem.');
            }),
            icon: const Icon(Icons.notifications_active_outlined),
            label: const Text('Thông báo thử'),
          ),
          TextButton(onPressed: _dangLam ? null : () => _lam(_dichVu.lamMoi),
            child: const Text('Làm mới')),
        ]),
        if (_dichVu.loi != null) ...[
          const SizedBox(height: 8),
          Text(_dichVu.loi!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
      ]),
    ),
  );

  Widget _theNhac(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final raw = data['thoi_diem'];
    final luc = raw is Timestamp ? raw.toDate().toLocal() : null;
    final bat = data['dang_bat'] == true;
    final conHan = luc != null && luc.isAfter(DateTime.now());
    final choLuu = doc.metadata.hasPendingWrites;
    final trangThai = !bat ? 'Đã tắt'
        : !conHan ? 'Đã qua giờ nhắc'
        : _dichVu.daHen(doc.id) ? 'Đã đặt lịch trên máy này'
        : !_dichVu.daChoPhep ? 'Chưa đặt trên máy: cần quyền thông báo'
        : 'Chưa xác nhận đặt lịch trên máy; bấm Làm mới';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(data['ten_nhac'] is String
                ? data['ten_nhac'] as String : 'Lịch nhắc',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
            Switch(
              value: bat,
              onChanged: _dangLam || (!bat && !conHan) ? null : (value) => _lam(() async {
                await doc.reference.update({
                  'dang_bat': value,
                  'cap_nhat_luc': FieldValue.serverTimestamp(),
                });
              }),
            ),
          ]),
          if(data['gio_tap'] is Timestamp)
            Text('Tập: ${dinhDangGio((data["gio_tap"] as Timestamp).toDate())}'),
          Text(luc == null ? 'Thời điểm không hợp lệ; hãy sửa lại.' : 'Nhắc: ${dinhDangGio(luc)}'),
          const SizedBox(height: 8),
          Text(trangThai),
          if (choLuu) const Text('Đang chờ lưu lên Firebase…'),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton.icon(onPressed: _dangLam ? null : () => _sua(doc),
              icon: const Icon(Icons.edit_outlined), label: const Text('Sửa')),
            TextButton.icon(onPressed: _dangLam ? null : () => _xoa(doc),
              icon: const Icon(Icons.delete_outline), label: const Text('Xóa')),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _dichVu,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('Nhắc lịch tập')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const AnhTap(3,height:140),cach,
          _quyen(),
          const SizedBox(height: 20),
          const Text('Lời nhắc của bạn',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('Mỗi lịch nhắc một lần. Máy đặt tối đa 100 lịch sắp tới gần nhất. '
            'Khi đăng xuất, lời nhắc trên máy được hủy; dữ liệu vẫn lưu trong tài khoản.'),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: _dangLam ? null : () => _sua(),
            icon: const Icon(Icons.add), label: const Text('Thêm lịch nhắc')),
          if (_dangLam) const Padding(padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator()),
          const SizedBox(height: 16),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _stream,
            builder: (context, snapshot) {
              if (snapshot.hasError) return Text(loiNhacLich(snapshot.error!));
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final docs = snapshot.data!.docs.toList();
              final now = DateTime.now();
              docs.sort((a, b) {
                final ar = a.data()['thoi_diem'];
                final br = b.data()['thoi_diem'];
                final ad = ar is Timestamp ? ar.toDate() : DateTime(2000);
                final bd = br is Timestamp ? br.toDate() : DateTime(2000);
                final af = ad.isAfter(now);
                final bf = bd.isAfter(now);
                if (af != bf) return af ? -1 : 1;
                return af ? ad.compareTo(bd) : bd.compareTo(ad);
              });
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (snapshot.data!.metadata.isFromCache)
                  const Padding(padding: EdgeInsets.only(bottom: 12),
                    child: Text('Đang hiển thị dữ liệu lưu trên máy; chưa xác nhận kết nối Firebase.')),
                if (docs.isEmpty) const Text('Chưa có lịch nhắc. Bấm Thêm lịch nhắc để tạo.'),
                Tuan(docs.map((d)=>d.data()['gio_tap']??d.data()['thoi_diem']).whereType<Timestamp>().map((t)=>t.toDate()).toList(),
                  onChanged:(x)=>setState(()=>locNgay=x)),
                for (final doc in docs)
                  if(locNgay==null||DateUtils.isSameDay(locNgay,((doc.data()['gio_tap']??doc.data()['thoi_diem']) as Timestamp?)?.toDate())) _theNhac(doc),
              ]);
            },
          ),
        ]),
      ),
    ),
  );
}

class _NoiDungNhac {
  const _NoiDungNhac(this.ten, this.tap, this.truoc);
  final DateTime tap;
  final int truoc;
  final String ten;
  DateTime get luc => tap.subtract(Duration(minutes:truoc));
}

class _HopThoaiNhac extends StatefulWidget {
  const _HopThoaiNhac({required this.ten, required this.luc, required this.laSua, required this.truoc});
  final int truoc;
  final String ten;
  final DateTime? luc;
  final bool laSua;

  @override
  State<_HopThoaiNhac> createState() => _HopThoaiNhacState();
}

class _HopThoaiNhacState extends State<_HopThoaiNhac> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _ten;
  late DateTime _luc;
  late int _truoc;
  String? _loi;

  @override
  void initState() {
    super.initState();
    _ten = TextEditingController(text: widget.ten);
    _truoc = widget.truoc;
    final now = DateTime.now();
    final cu = widget.luc;
    _luc = cu != null && cu.isAfter(now) ? cu : now.add(const Duration(minutes: 60));
    _luc = DateTime(_luc.year, _luc.month, _luc.day, _luc.hour, _luc.minute);
  }

  @override
  void dispose() { _ten.dispose(); super.dispose(); }

  Future<void> _chonNgay() async {
    final now = DateUtils.dateOnly(DateTime.now());
    final ngay = await showDatePicker(context: context,
      initialDate: _luc.isBefore(now) ? now : _luc,
      firstDate: now, lastDate: DateTime(now.year + 5, 12, 31));
    if (ngay != null && mounted) setState(() {
      _luc = DateTime(ngay.year, ngay.month, ngay.day, _luc.hour, _luc.minute);
      _loi = null;
    });
  }

  Future<void> _chonGio() async {
    final gio = await showTimePicker(context: context,
      initialTime: TimeOfDay.fromDateTime(_luc),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ));
    if (gio != null && mounted) setState(() {
      _luc = DateTime(_luc.year, _luc.month, _luc.day, gio.hour, gio.minute);
      _loi = null;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.laSua ? 'Sửa lịch nhắc' : 'Thêm lịch nhắc'),
    content: SingleChildScrollView(child: Form(key: _form,
      child: Column(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextFormField(controller: _ten, maxLength: 80,
            decoration: const InputDecoration(labelText: 'Tên lời nhắc', hintText: 'Ví dụ: Tập ngực'),
            validator: (v) => v == null || v.trim().isEmpty ? 'Nhập tên lời nhắc.' : null),
          const SizedBox(height: 12),
          Text('Giờ tập: ${dinhDangGio(_luc)}'),
          TextFormField(initialValue:'$_truoc',keyboardType:TextInputType.number,
            decoration:const InputDecoration(labelText:'Nhắc trước (phút)', helperText:'Mặc định 15 phút. Nhập 0 để nhắc đúng giờ.'),
            onChanged:(v)=>setState(()=>_truoc=int.tryParse(v.trim()) ?? -1),
            validator:(_)=>_truoc<0 || _truoc>10080 ? 'Nhập từ 0 đến 10080 phút' : null),
          if(_truoc>=0 && _truoc<=10080)
            Text('Giờ báo: ${dinhDangGio(_luc.subtract(Duration(minutes:_truoc)))}'),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: _chonNgay,
            icon: const Icon(Icons.calendar_today_outlined), label: const Text('Chọn ngày')),
          OutlinedButton.icon(onPressed: _chonGio,
            icon: const Icon(Icons.access_time), label: const Text('Chọn giờ')),
          if (_loi != null) Text(_loi!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ]))),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
      FilledButton(onPressed: () {
        if (!_form.currentState!.validate()) return;
        if (!_luc.subtract(Duration(minutes:_truoc)).isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
          setState(() => _loi = 'Giờ báo phải sau hiện tại ít nhất 1 phút. Hãy đổi giờ tập hoặc giảm số phút nhắc trước.');
          return;
        }
        Navigator.pop(context, _NoiDungNhac(_ten.text.trim(), _luc, _truoc));
      }, child: const Text('Lưu')),
    ],
  );
}
