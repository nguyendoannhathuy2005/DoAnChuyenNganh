import 'lo_trinh_tap_luyen.dart' show moHanhTrinh;
import 'hanh_trinh/firestore_store.dart' as ht;
import 'hanh_trinh/style.dart' as skin;
import 'hanh_trinh/engine.dart' as engine;
import 'hanh_trinh/notifier.dart' as nhac3;
import 'phong_cach.dart';
import 'gio_tap.dart';

import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

void moTheoDoiSucKhoe(BuildContext context) {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Vui lòng đăng nhập lại.')));
    return;
  }
  Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => ManHinhSucKhoe(uid: uid)));
}

class ManHinhSucKhoe extends StatefulWidget {
  const ManHinhSucKhoe({super.key, required this.uid});
  final String uid;

  @override
  State<ManHinhSucKhoe> createState() => _ManHinhSucKhoeState();
}

class _ManHinhSucKhoeState extends State<ManHinhSucKhoe> {
  final _form = GlobalKey<FormState>();
  final _canNang = TextEditingController();
  final _chieuCao = TextEditingController();
  final _ghiChu = TextEditingController();
  final _cuon = ScrollController();
  late final CollectionReference<Map<String, dynamic>> _duLieu;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _lichSu;
  late final Stream<User?> _phien;
  DateTime _ngayDo = DateUtils.dateOnly(DateTime.now());
  String? _maDangSua;
  bool _dangXuLy = false;
  String? _thongBao;
  bool _laLoi = false;

  @override
  void initState() {
    super.initState();
    _duLieu = FirebaseFirestore.instance
        .collection('nguoi_dung')
        .doc(widget.uid)
        .collection('chi_so_suc_khoe');
    _lichSu = _duLieu
        .orderBy('ngay_do', descending: true)
        .limit(100)
        .snapshots(includeMetadataChanges: true);
    _phien = FirebaseAuth.instance.authStateChanges();
  }

  double? _docSo(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  bool _hopLe(double? so, double toiDa) =>
      so != null && so.isFinite && so > 0 && so <= toiDa;

  double _bmi(double can, double cao) => can / ((cao / 100) * (cao / 100));

  String _ngay(DateTime ngay) =>
      '${ngay.day.toString().padLeft(2, '0')}/'
      '${ngay.month.toString().padLeft(2, '0')}/${ngay.year}';

  String _loi(Object loi) {
    if (loi is StateError) return loi.message;
    if (loi is FirebaseException) {
      if (loi.code == 'permission-denied') {
        return 'Chưa có quyền truy cập. Hãy kiểm tra Rules đã Publish '
            'và đăng nhập đúng tài khoản.';
      }
      if (loi.code == 'unavailable' || loi.code == 'deadline-exceeded') {
        return 'Chưa kết nối được máy chủ. Vui lòng kiểm tra mạng.';
      }
      if (loi.code == 'unauthenticated') return 'Vui lòng đăng nhập lại.';
      return 'Không thực hiện được (${loi.code}). Vui lòng thử lại.';
    }
    return 'Có lỗi xảy ra. Vui lòng thử lại.';
  }

  void _bao(String text, {bool laLoi = false}) {
    if (!mounted) return;
    setState(() {
      _thongBao = text;
      _laLoi = laLoi;
    });
  }

  void _datLaiForm() {
    _form.currentState?.reset();
    _canNang.clear();
    _chieuCao.clear();
    _ghiChu.clear();
    setState(() {
      _maDangSua = null;
      _ngayDo = DateUtils.dateOnly(DateTime.now());
    });
  }

  Future<void> _chonNgay() async {
    final ngay = await showDatePicker(
      context: context,
      initialDate: _ngayDo,
      firstDate: DateTime(1970),
      lastDate: DateTime.now(),
      helpText: 'Chọn ngày đo',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
    );
    if (ngay != null && mounted) setState(() => _ngayDo = ngay);
  }

  Future<void> _luu() async {
    if (_dangXuLy || !(_form.currentState?.validate() ?? false)) return;
    if (FirebaseAuth.instance.currentUser?.uid != widget.uid) {
      _bao('Phiên đăng nhập đã thay đổi. Hãy mở lại trang này.', laLoi: true);
      return;
    }
    FocusScope.of(context).unfocus();
    final maSua = _maDangSua;
    final duLieu = <String, dynamic>{
      'can_nang': _docSo(_canNang.text)!,
      'chieu_cao': _docSo(_chieuCao.text)!,
      'ngay_do': Timestamp.fromDate(_ngayDo),
      'ghi_chu': _ghiChu.text.trim(),
      'cap_nhat_luc': FieldValue.serverTimestamp(),
      if (maSua == null) 'tao_luc': FieldValue.serverTimestamp(),
    };
    setState(() {
      _dangXuLy = true;
      _thongBao = 'Đang lưu lên máy chủ… Cần có kết nối mạng để hoàn tất.';
      _laLoi = false;
    });
    try {
      if (maSua == null) {
        await luuLanDo(_duLieu, duLieu);
      } else {
        await ht.changeMetric(_duLieu.doc(maSua), duLieu);
      }
      if (!mounted) return;
      _datLaiForm();
      _bao(maSua == null ? 'Đã lưu lần đo.' : 'Đã cập nhật lần đo.');
      if (_cuon.hasClients) {
        _cuon.animateTo(
          0,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
      if (maSua == null) {
        final r = engine.reading(
          nhac3.AndroidAlerts.vietnam(),
          duLieu['chieu_cao'],
          duLieu['can_nang'],
        );
        final open = await showModalBottomSheet<bool>(
          context: context,
          useSafeArea: true,
          isScrollControlled: true,
          builder: (c) => SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                skin.bmiCard(
                  r,
                  subtitle: 'BMI dùng để tham khảo cho người trưởng thành, không dùng khi mang thai.',
                ),
                cach,
                skin.button(
                  'Xem hành trình dành cho bạn',
                  () => Navigator.pop(c, true),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Để sau'),
                ),
              ],
            ),
          ),
        );
        if (open == true && mounted) await moHanhTrinh(context);
      }
    } catch (loi) {
      _bao(_loi(loi), laLoi: true);
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  void _sua(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    _form.currentState?.reset();
    _canNang.text = (d['can_nang'] as num).toString();
    _chieuCao.text = (d['chieu_cao'] as num).toString();
    _ghiChu.text = d['ghi_chu'] is String ? d['ghi_chu'] as String : '';
    setState(() {
      _maDangSua = doc.id;
      _ngayDo = (d['ngay_do'] as Timestamp).toDate();
      _thongBao = null;
    });
    if (_cuon.hasClients) {
      _cuon.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _xoa(QueryDocumentSnapshot<Map<String, dynamic>> doc) async {
    if (_dangXuLy) return;
    final dongY = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa lần đo?'),
        content: const Text('Lần đo này sẽ bị xóa khỏi lịch sử.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Giữ lại'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (dongY != true || !mounted || _dangXuLy) return;
    if (FirebaseAuth.instance.currentUser?.uid != widget.uid) return;
    setState(() => _dangXuLy = true);
    _bao('Đang xóa lần đo…');
    try {
      await ht.changeMetric(doc.reference, null);
      if (!mounted) return;
      if (_maDangSua == doc.id) _datLaiForm();
      _bao('Đã xóa lần đo.');
    } catch (loi) {
      _bao(_loi(loi), laLoi: true);
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  Widget _oNhap(
    TextEditingController controller,
    String ten,
    String donVi,
    double toiDa,
  ) {
    return TextFormField(
      controller: controller,
      enabled: !_dangXuLy,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: ten,
        suffixText: donVi,
        border: const OutlineInputBorder(),
      ),
      validator: (v) =>
          _hopLe(_docSo(v ?? ''), toiDa) &&
              _docSo(v!)! >= (donVi == 'kg' ? 20 : 80)
          ? null
          : 'Nhập từ ${donVi == 'kg' ? 20 : 80} đến ${toiDa.toInt()} $donVi.',
    );
  }

  Widget _theLichSu(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    final can = d['can_nang'] is num ? (d['can_nang'] as num).toDouble() : null;
    final cao = d['chieu_cao'] is num
        ? (d['chieu_cao'] as num).toDouble()
        : null;
    final ngay = d['ngay_do'];
    if (!_hopLe(can, 500) || !_hopLe(cao, 300) || ngay is! Timestamp) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Một lần đo có dữ liệu chưa hợp lệ. Hãy kiểm tra trên Firestore.',
          ),
        ),
      );
    }
    final canHopLe = can!;
    final caoHopLe = cao!;
    final ghiChu = d['ghi_chu'] is String ? d['ghi_chu'] as String : '';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _ngay(ngay.toDate()),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text('Cân nặng: ${canHopLe.toStringAsFixed(1)} kg'),
            Text('Chiều cao: ${caoHopLe.toStringAsFixed(1)} cm'),
            Text(
              'BMI: ${_bmi(canHopLe, caoHopLe).toStringAsFixed(1)}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            if (ghiChu.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(ghiChu),
              ),
            if (doc.metadata.hasPendingWrites)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Đang đồng bộ…'),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: _dangXuLy ? null : () => _sua(doc),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Sửa'),
                ),
                TextButton.icon(
                  onPressed: _dangXuLy ? null : () => _xoa(doc),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Xóa'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _noiDung() {
    final can = _docSo(_canNang.text);
    final cao = _docSo(_chieuCao.text);
    final hienBMI =
        _hopLe(can, 500) && _hopLe(cao, 260) && can! >= 20 && cao! >= 80;
    return ListView(
      controller: _cuon,
      padding: const EdgeInsets.all(20),
      children: [
        if (_maDangSua == null) ...[
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _lichSu,
            builder: (context, snap) {
              final last = snap.data?.docs.firstOrNull;
              if (last == null) return const SizedBox.shrink();
              final row = ht.importReading(last.id, last.data());
              if (row == null) {
                return const Text('Kiểm tra lại số đo trong lịch sử.');
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  skin.bmiCard(
                    row,
                    subtitle: 'Mốc sàng lọc dành cho người trưởng thành châu Á, không dùng khi mang thai.',
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () => moHanhTrinh(context),
                    icon: const Icon(Icons.route_outlined),
                    label: const Text('Hành trình dành cho bạn'),
                  ),
                  cach,
                ],
              );
            },
          ),
          _BieuDoCanNang(duLieu: _duLieu, layNgay: DateTime.now),
          cach,
        ],
        Text(
          _maDangSua == null ? 'Chỉ số sức khỏe' : 'Chỉnh sửa lần đo',
          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          'Nhập cân nặng bằng kg và chiều cao bằng cm. Ví dụ: 65,5 kg và 170 cm.',
        ),
        const SizedBox(height: 20),
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: trangThaiTap(widget.uid).snapshots(),
          builder: (context, st) =>
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _lichSu,
                builder: (context, ls) {
                  final state = st.data?.data();
                  if (_maDangSua == null) {
                    if (st.hasError || ls.hasError) {
                      return const Text(
                        'Không kiểm tra được lượt đo. Kiểm tra mạng và quyền Firestore.',
                      );
                    }
                    if (!st.hasData || !ls.hasData) {
                      return const LinearProgressIndicator();
                    }
                    final latest = ht.metricDate(
                      ls.data!.docs.firstOrNull?.data(),
                    );
                    final now = nhac3.AndroidAlerts.vietnam();
                    if (!ht.mayRecord(state, latest, now)) {
                      final next = ht.nextDate(state, latest);
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                state?['phien'] != null
                                    ? 'Hãy kết thúc buổi đang tập.'
                                    : next == null
                                    ? 'Chưa đến mốc đo.'
                                    : 'Lần đo tiếp theo • ${engine.dmy(next)}',
                              ),
                              if (_thongBao != null) Text(_thongBao!),
                            ],
                          ),
                        ),
                      );
                    }
                  }
                  final linked =
                      _maDangSua != null &&
                      (ht
                              .planFrom(state)
                              ?.readings
                              .values
                              .any((r) => r['ref'] == _maDangSua) ??
                          false);
                  return Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _oNhap(_canNang, 'Cân nặng', 'kg', 500),
                        const SizedBox(height: 16),
                        _oNhap(_chieuCao, 'Chiều cao', 'cm', 260),
                        const SizedBox(height: 12),
                        if (_maDangSua == null)
                          const Text('Ngày đo được ghi tự động khi lưu.')
                        else if (linked)
                          Text(
                            'Ngày đo ${_ngay(_ngayDo)} đã gắn với hành trình.',
                          )
                        else
                          OutlinedButton.icon(
                            onPressed: _dangXuLy ? null : _chonNgay,
                            icon: const Icon(Icons.calendar_today_outlined),
                            label: Text('Ngày đo: ${_ngay(_ngayDo)}'),
                          ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _ghiChu,
                          enabled: !_dangXuLy,
                          maxLength: 500,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Ghi chú (không bắt buộc)',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) => (v ?? '').trim().length > 500
                              ? 'Ghi chú tối đa 500 ký tự.'
                              : null,
                        ),
                        if (hienBMI)
                          skin.bmiCard(
                            engine.reading(
                              nhac3.AndroidAlerts.vietnam(),
                              cao,
                              can,
                            ),
                            subtitle: 'Chỉ tham khảo cho người trưởng thành, không áp dụng khi mang thai.',
                          ),
                        if (_thongBao != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              _thongBao!,
                              style: TextStyle(
                                color: _laLoi
                                    ? Theme.of(context).colorScheme.error
                                    : Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                        FilledButton.icon(
                          onPressed: _dangXuLy ? null : _luu,
                          icon: _dangXuLy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.save_outlined),
                          label: Text(
                            _dangXuLy
                                ? 'Đang xử lý…'
                                : (_maDangSua == null
                                      ? 'Lưu lần đo'
                                      : 'Lưu thay đổi'),
                          ),
                        ),
                        if (_maDangSua != null)
                          TextButton(
                            onPressed: _dangXuLy
                                ? null
                                : () {
                                    _datLaiForm();
                                    setState(() => _thongBao = null);
                                  },
                            child: const Text('Hủy chỉnh sửa'),
                          ),
                      ],
                    ),
                  );
                },
              ),
        ),
        const SizedBox(height: 28),

        const SizedBox(height: 28),
        const Text(
          'Lịch sử theo dõi',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const Text('Hiển thị tối đa 100 lần đo gần nhất theo ngày đo.'),
        const SizedBox(height: 14),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _lichSu,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text(
                _loi(snapshot.error!),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final ketQua = snapshot.data!;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (ketQua.metadata.isFromCache)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Đang hiển thị dữ liệu trên thiết bị. Dữ liệu sẽ cập nhật khi kết nối máy chủ.',
                    ),
                  ),
                if (ketQua.docs.isEmpty)
                  const Text(
                    'Chưa có lần đo nào. Hãy nhập chỉ số ở phía trên.',
                  ),
                ...ketQua.docs.map(_theLichSu),
              ],
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Theo dõi sức khỏe')),
    body: SafeArea(
      child: StreamBuilder<User?>(
        stream: _phien,
        initialData: FirebaseAuth.instance.currentUser,
        builder: (context, snapshot) {
          if (snapshot.data?.uid != widget.uid) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Phiên đăng nhập đã thay đổi. Hãy quay lại trang chủ.',
                ),
              ),
            );
          }
          return _noiDung();
        },
      ),
    ),
  );

  @override
  void dispose() {
    _canNang.dispose();
    _chieuCao.dispose();
    _ghiChu.dispose();
    _cuon.dispose();
    super.dispose();
  }
}

String _ngayCan(DateTime n, {bool coNam = true}) =>
    '${n.day.toString().padLeft(2, '0')}/${n.month.toString().padLeft(2, '0')}'
    '${coNam ? '/${n.year}' : ''}';

String _soCan(double n) => n.toStringAsFixed(1).replaceAll('.', ',');

DateTime _dauKhoangCan(DateTime homNay, int soNgay) =>
    DateTime(homNay.year, homNay.month, homNay.day - soNgay + 1);

int _cachNgayCan(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

class _LanCan {
  const _LanCan({
    required this.id,
    required this.ngay,
    required this.can,
    required this.capNhat,
    this.choDongBo = false,
  });
  final String id;
  final DateTime ngay;
  final double can;
  final DateTime capNhat;
  final bool choDongBo;
}

_LanCan? _docLanCan(
  String id,
  Map<String, dynamic> d, {
  bool choDongBo = false,
}) {
  final ngay = d['ngay_do'];
  final can = d['can_nang'];
  if (ngay is! Timestamp ||
      can is! num ||
      !can.isFinite ||
      can <= 0 ||
      can > 500) {
    return null;
  }
  final capNhat = d['cap_nhat_luc'] is Timestamp
      ? d['cap_nhat_luc'] as Timestamp
      : d['tao_luc'] is Timestamp
      ? d['tao_luc'] as Timestamp
      : ngay;
  return _LanCan(
    id: id,
    ngay: DateUtils.dateOnly(ngay.toDate()),
    can: can.toDouble(),
    capNhat: capNhat.toDate(),
    choDongBo: choDongBo,
  );
}

// Dùng một điểm mỗi ngày; dữ liệu gốc và lịch sử vẫn giữ nguyên.
List<_LanCan> _gomLanCan(
  Iterable<_LanCan> cacLan,
  DateTime batDau,
  DateTime homNay,
) {
  final theoNgay = <DateTime, _LanCan>{};
  for (final lan in cacLan) {
    if (lan.ngay.isBefore(batDau) || lan.ngay.isAfter(homNay)) continue;
    final cu = theoNgay[lan.ngay];
    final uuTienDongBo = cu != null && lan.choDongBo != cu.choDongBo;
    final moiHon =
        cu == null ||
        (uuTienDongBo
            ? lan.choDongBo
            : lan.capNhat.isAfter(cu.capNhat) ||
                  (lan.capNhat.isAtSameMomentAs(cu.capNhat) &&
                      lan.id.compareTo(cu.id) > 0));
    if (moiHon) theoNgay[lan.ngay] = lan;
  }
  return theoNgay.values.toList()..sort((a, b) => a.ngay.compareTo(b.ngay));
}

Query<Map<String, dynamic>> _truyVanCan(
  CollectionReference<Map<String, dynamic>> duLieu,
  DateTime homNay,
  int soNgay,
) => duLieu
    .where(
      'ngay_do',
      isGreaterThanOrEqualTo: Timestamp.fromDate(_dauKhoangCan(homNay, soNgay)),
    )
    .where(
      'ngay_do',
      isLessThan: Timestamp.fromDate(
        DateTime(homNay.year, homNay.month, homNay.day + 1),
      ),
    )
    .orderBy('ngay_do');

class _BieuDoCanNang extends StatefulWidget {
  const _BieuDoCanNang({required this.duLieu, required this.layNgay});
  final CollectionReference<Map<String, dynamic>> duLieu;
  final DateTime Function() layNgay;
  @override
  State<_BieuDoCanNang> createState() => _BieuDoCanNangState();
}

class _BieuDoCanNangState extends State<_BieuDoCanNang> {
  int _soNgay = 30;
  late DateTime _homNay;
  late Stream<QuerySnapshot<Map<String, dynamic>>> _luong;
  String? _idChon;
  int _lanLamMoi = 0;

  @override
  void initState() {
    super.initState();
    _taoLuong();
  }

  void _taoLuong() {
    _homNay = DateUtils.dateOnly(widget.layNgay());
    _luong = _truyVanCan(
      widget.duLieu,
      _homNay,
      _soNgay,
    ).snapshots(includeMetadataChanges: true);
    _idChon = null;
  }

  @override
  void didUpdateWidget(covariant _BieuDoCanNang oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duLieu.path != widget.duLieu.path ||
        _homNay != DateUtils.dateOnly(widget.layNgay())) {
      _taoLuong();
    }
  }

  void _doiKhoang(int soNgay) {
    if (_soNgay == soNgay) return;
    setState(() {
      _soNgay = soNgay;
      _taoLuong();
    });
  }

  Widget _chiSo(String ten, _LanCan lan) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(ten, style: const TextStyle(fontSize: 13)),
      const SizedBox(height: 4),
      Text(
        '${_soCan(lan.can)} kg',
        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
      ),
      Text(_ngayCan(lan.ngay), style: const TextStyle(fontSize: 12)),
    ],
  );

  Widget _coDuLieu(List<_LanCan> cacLan) {
    final mau = Theme.of(context).colorScheme;
    final dau = cacLan.first;
    final cuoi = cacLan.last;
    final tim = cacLan.indexWhere((d) => d.id == _idChon);
    final index = tim < 0 ? cacLan.length - 1 : tim;
    final chon = cacLan[index];
    final chenh = (cuoi.can - dau.can);
    final daLamTron = double.parse(chenh.toStringAsFixed(1));
    final nhanChenh = daLamTron == 0
        ? '0,0'
        : '${daLamTron > 0 ? '+' : ''}${_soCan(daLamTron)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${cacLan.length} ngày có dữ liệu',
          style: TextStyle(color: mau.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _chiSo('Đầu khoảng có số đo', dau)),
            const SizedBox(width: 12),
            Expanded(child: _chiSo('Gần nhất trong khoảng', cuoi)),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          cacLan.length < 2
              ? 'Cần số đo ở ít nhất 2 ngày để so sánh.'
              : 'Chênh lệch: $nhanChenh kg',
          key: const ValueKey('chenh-lech-can-nang'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, box) {
            final cao = MediaQuery.textScalerOf(context).scale(1) > 1.3
                ? 290.0
                : 250.0;
            final painter = _VeCanNang(
              cacLan: cacLan,
              batDau: _dauKhoangCan(_homNay, _soNgay),
              homNay: _homNay,
              idChon: chon.id,
              mauChinh: mau.primary,
              mauChu: mau.onSurfaceVariant,
              mauLuoi: mau.outlineVariant,
              textScaler: MediaQuery.textScalerOf(context),
              fontFamily: Theme.of(context).textTheme.bodySmall?.fontFamily,
            );
            return Semantics(
              label:
                  'Biểu đồ cân nặng, ${cacLan.length} ngày có số đo. '
                  'Có thể dùng nút lần đo trước hoặc lần đo sau để xem từng điểm.',
              child: GestureDetector(
                key: const ValueKey('vung-bieu-do-can-nang'),
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) {
                  final diem = painter.viTri(Size(box.maxWidth, cao));
                  var gan = -1;
                  var khoang = 28.0;
                  for (var i = 0; i < diem.length; i++) {
                    final k = (diem[i] - d.localPosition).distance;
                    if (k < khoang) {
                      gan = i;
                      khoang = k;
                    }
                  }
                  if (gan >= 0) setState(() => _idChon = cacLan[gan].id);
                },
                child: CustomPaint(
                  painter: painter,
                  size: Size(box.maxWidth, cao),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Row(
            children: [
              IconButton(
                tooltip: 'Lần đo trước',
                onPressed: index == 0
                    ? null
                    : () => setState(() => _idChon = cacLan[index - 1].id),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  '${_ngayCan(chon.ngay)} · ${_soCan(chon.can)} kg',
                  key: const ValueKey('diem-can-dang-chon'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: mau.primary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Lần đo sau',
                onPressed: index == cacLan.length - 1
                    ? null
                    : () => setState(() => _idChon = cacLan[index + 1].id),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Chạm vào một điểm để xem số đo. Trục kg tự điều chỉnh theo dữ liệu.',
          style: TextStyle(fontSize: 12),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Biểu đồ cân nặng',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: 'Làm mới biểu đồ',
                onPressed: () => setState(() {
                  _lanLamMoi++;
                  _taoLuong();
                }),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          Text(
            '${_ngayCan(_dauKhoangCan(_homNay, _soNgay))} – ${_ngayCan(_homNay)}',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final so in [7, 30, 365])
                ChoiceChip(
                  label: Text(so == 365 ? '1 năm' : '$so ngày'),
                  selected: _soNgay == so,
                  onSelected: (_) => _doiKhoang(so),
                ),
            ],
          ),
          const SizedBox(height: 16),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            key: ValueKey(
              '${widget.duLieu.path}:$_soNgay:$_homNay:$_lanLamMoi',
            ),
            stream: _luong,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                final e = snapshot.error;
                final noiDung =
                    e is FirebaseException && e.code == 'permission-denied'
                    ? 'Chưa có quyền đọc dữ liệu cân nặng. Hãy kiểm tra tài khoản và Firestore Rules.'
                    : 'Chưa tải được biểu đồ. Kiểm tra mạng rồi bấm làm mới.';
                return Text(
                  noiDung,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                );
              }
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final kq = snapshot.data!;
              final cacLan = _gomLanCan(
                kq.docs
                    .map(
                      (d) => _docLanCan(
                        d.id,
                        d.data(),
                        choDongBo: d.metadata.hasPendingWrites,
                      ),
                    )
                    .whereType<_LanCan>(),
                _dauKhoangCan(_homNay, _soNgay),
                _homNay,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (kq.metadata.isFromCache)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Đang xem dữ liệu trên thiết bị; sẽ cập nhật khi kết nối máy chủ.',
                      ),
                    ),
                  if (kq.metadata.hasPendingWrites)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text('Có lần đo đang chờ đồng bộ.'),
                    ),
                  if (cacLan.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                        children: [
                          Icon(
                            Icons.show_chart,
                            size: 42,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Chưa có số đo hợp lệ trong $_soNgay ngày.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Bạn có thể thêm lần đo bằng biểu mẫu phía dưới.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
                    _coDuLieu(cacLan),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          const Text(
            'Mỗi ngày dùng bản ghi được cập nhật gần nhất. Mỗi chấm là một ngày có số đo; '
            'đường nối chỉ giúp theo dõi. Lịch sử bên dưới vẫn giữ tất cả bản ghi.',
            style: TextStyle(fontSize: 12, height: 1.4),
          ),
        ],
      ),
    ),
  );
}

class _VeCanNang extends CustomPainter {
  const _VeCanNang({
    required this.cacLan,
    required this.batDau,
    required this.homNay,
    required this.idChon,
    required this.mauChinh,
    required this.mauChu,
    required this.mauLuoi,
    required this.textScaler,
    required this.fontFamily,
  });
  final List<_LanCan> cacLan;
  final DateTime batDau;
  final DateTime homNay;
  final String idChon;
  final Color mauChinh;
  final Color mauChu;
  final Color mauLuoi;
  final TextScaler textScaler;
  final String? fontFamily;

  (double, double) get _gioiHan {
    final nho = cacLan.map((d) => d.can).reduce(math.min);
    final lon = cacLan.map((d) => d.can).reduce(math.max);
    final dem = math.max(1.0, (lon - nho) * 0.15);
    final minY = math.max(0.0, (nho - dem).floorToDouble());
    final maxY = minY + ((lon + dem - minY) / 2).ceil() * 2.0;
    return (minY, maxY);
  }

  TextPainter _chuVe(String text) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(fontSize: 11, color: mauChu, fontFamily: fontFamily),
    ),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
  )..layout();

  Rect _khung(Size size) {
    final (minY, maxY) = _gioiHan;
    final rong = math.max(
      _chuVe(_soCan(minY)).width,
      _chuVe(_soCan(maxY)).width,
    );
    return Rect.fromLTRB(
      rong + 12,
      24,
      math.max(rong + 13, size.width - 12),
      size.height - _chuVe('00/00').height - 16,
    );
  }

  List<Offset> viTri(Size size) {
    final r = _khung(size);
    final (minY, maxY) = _gioiHan;
    final ngay = math.max(1, _cachNgayCan(batDau, homNay));
    return cacLan
        .map(
          (d) => Offset(
            r.left + _cachNgayCan(batDau, d.ngay) / ngay * r.width,
            r.bottom - (d.can - minY) / (maxY - minY) * r.height,
          ),
        )
        .toList();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (cacLan.isEmpty) return;
    final r = _khung(size);
    final (minY, maxY) = _gioiHan;
    final luoi = Paint()
      ..color = mauLuoi
      ..strokeWidth = 1;
    _chuVe('kg').paint(canvas, const Offset(0, 0));
    for (var i = 0; i <= 4; i++) {
      final y = r.bottom - i / 4 * r.height;
      canvas.drawLine(Offset(r.left, y), Offset(r.right, y), luoi);
      final chu = _chuVe(_soCan(minY + (maxY - minY) * i / 4));
      chu.paint(canvas, Offset(r.left - chu.width - 8, y - chu.height / 2));
    }
    final cacMoc = r.width > _chuVe('00/00').width * 3.5
        ? [0.0, 0.5, 1.0]
        : [0.0, 1.0];
    final soNgay = _cachNgayCan(batDau, homNay);
    for (final f in cacMoc) {
      final n = DateTime(
        batDau.year,
        batDau.month,
        batDau.day + (soNgay * f).round(),
      );
      final chu = _chuVe(_ngayCan(n, coNam: false));
      final x =
          (r.left +
                  r.width * (soNgay == 0 ? 0 : (soNgay * f).round() / soNgay) -
                  chu.width / 2)
              .clamp(0.0, size.width - chu.width)
              .toDouble();
      chu.paint(canvas, Offset(x, r.bottom + 10));
    }
    final cacDiem = viTri(size);
    if (cacDiem.length > 1) {
      final duong = Path()..moveTo(cacDiem.first.dx, cacDiem.first.dy);
      for (final p in cacDiem.skip(1)) {
        duong.lineTo(p.dx, p.dy);
      }
      final nen = Path.from(duong)
        ..lineTo(cacDiem.last.dx, r.bottom)
        ..lineTo(cacDiem.first.dx, r.bottom)
        ..close();
      canvas.drawPath(
        nen,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              mauChinh.withValues(alpha: 0.15),
              mauChinh.withValues(alpha: 0.02),
            ],
          ).createShader(r),
      );
      canvas.drawPath(
        duong,
        Paint()
          ..color = mauChinh
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );
    }
    for (var i = 0; i < cacDiem.length; i++) {
      final chon = cacLan[i].id == idChon;
      if (chon) {
        canvas.drawCircle(
          cacDiem[i],
          9,
          Paint()..color = mauChinh.withValues(alpha: 0.15),
        );
      }
      canvas.drawCircle(
        cacDiem[i],
        chon ? 5.5 : 3.5,
        Paint()..color = mauChinh,
      );
      if (chon) {
        canvas.drawCircle(
          cacDiem[i],
          2,
          Paint()..color = const Color(0xFFFFFFFF),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _VeCanNang old) =>
      old.cacLan != cacLan ||
      old.idChon != idChon ||
      old.batDau != batDau ||
      old.homNay != homNay ||
      old.mauChinh != mauChinh ||
      old.mauChu != mauChu ||
      old.mauLuoi != mauLuoi ||
      old.textScaler != textScaler;
}

class BieuDoNho extends StatelessWidget {
  const BieuDoNho(this.ds, {super.key});
  final CollectionReference<Map<String, dynamic>> ds;
  @override
  Widget build(BuildContext context) {
    final now = DateUtils.dateOnly(DateTime.now());
    final from = _dauKhoangCan(now, 7);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _truyVanCan(ds, now, 7).snapshots(),
      builder: (c, s) {
        if (!s.hasData) return const SizedBox.shrink();
        final rows = _gomLanCan(
          s.data!.docs
              .map((e) => _docLanCan(e.id, e.data()))
              .whereType<_LanCan>(),
          from,
          now,
        );
        if (rows.isEmpty) return const SizedBox.shrink();
        final delta = rows.last.can - rows.first.can;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Expanded(child: Text('Cân nặng', style: dam)),
                    Text('7 ngày qua', style: nho),
                  ],
                ),
                Text(
                  rows.length < 2
                      ? 'Chưa đủ hai ngày để so sánh'
                      : '${delta > 0 ? "+" : ""}${_soCan(delta)} kg',
                  style: const TextStyle(color: lime),
                ),
                SizedBox(
                  height: 152,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _VeCanNang(
                      cacLan: rows,
                      batDau: from,
                      homNay: now,
                      idChon: rows.last.id,
                      mauChinh: lime,
                      mauChu: phu,
                      mauLuoi: Colors.white12,
                      textScaler: MediaQuery.textScalerOf(c),
                      fontFamily: 'Inter',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
