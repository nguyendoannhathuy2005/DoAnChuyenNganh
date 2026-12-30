import 'video_truc_tuyen.dart';
import 'video_danh_muc.dart';
import 'hanh_trinh/catalog.dart' as htmove;
import 'hanh_trinh/journey.dart' as htui;
import 'hanh_trinh/notifier.dart' as nhac3;
import 'hanh_trinh/engine.dart' as engine;
import 'hanh_trinh/firestore_store.dart' as ht;
import 'hanh_trinh/style.dart' as skin;
import 'hanh_trinh/mix.dart' as catalog_v3;

import 'package:video_player/video_player.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'dart:async';
import 'dart:io' show HttpClient, SecurityContext;
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'phong_cach.dart';
import 'gio_tap.dart';
import 'nhac_lich_tap.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

part 'thu_vien.dart';
part 'quan_tri.dart';
part 'admin_plus.dart';
part 'hanh_trinh_entry.dart';

const _cacMucTieu = [
  'Giảm mỡ toàn thân',
  'Bụng và cơ trung tâm',
  'Ngực',
  'Lưng và vai',
  'Tay',
  'Chân và mông',
  'Cardio và sức bền',
  'Tập tại nhà',
  'Yoga và giãn cơ',
  'Vận động nhẹ',
  'Thử thách',
  'Duy trì vận động',
  'Giảm mỡ bụng',
  'Tăng cơ',
  'Cardio',
  'Tập luyện tại nhà',
  'Giãn cơ và phục hồi',
  'Tăng sức mạnh',
  'Cải thiện độ linh hoạt',
];

CollectionReference<Map<String, dynamic>> _cacLoTrinh(String uid) =>
    FirebaseFirestore.instance
        .collection('nguoi_dung')
        .doc(uid)
        .collection('lo_trinh_ca_nhan');

String _chu(Map<String, dynamic> d, String k, [String macDinh = '']) =>
    d[k] is String ? d[k] as String : macDinh;

DateTime? _docNgay(dynamic giaTri) =>
    giaTri is Timestamp ? giaTri.toDate() : null;

String _ngay(DateTime? n) => n == null
    ? 'Chưa chọn ngày'
    : '${n.day.toString().padLeft(2, '0')}/${n.month.toString().padLeft(2, '0')}/${n.year}';

String _loi(Object e) {
  if (e is StateError) return e.message;
  if (e is FirebaseException) {
    switch (e.code) {
      case 'permission-denied':
        return 'Chưa có quyền truy cập. Hãy kiểm tra Rules đã Publish.';
      case 'unauthenticated':
        return 'Vui lòng đăng nhập lại.';
      case 'unavailable':
        return 'Chưa kết nối được máy chủ. Vui lòng kiểm tra mạng.';
      default:
        return 'Không thực hiện được (${e.code}). Vui lòng thử lại.';
    }
  }
  return 'Có lỗi xảy ra. Vui lòng thử lại.';
}

void moLoTrinhTapLuyen(
  BuildContext context, {
  String? maLoTrinh,
  bool caNhan = false,
}) {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Vui lòng đăng nhập lại.')));
    return;
  }
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => maLoTrinh == null
          ? ManHinhLoTrinh(uid: uid, caNhan: caNhan)
          : _ChiTietLoTrinh(uid: uid, ref: _cacLoTrinh(uid).doc(maLoTrinh)),
    ),
  );
}

class _BaoVePhien extends StatefulWidget {
  const _BaoVePhien({required this.uid, required this.child});
  final String uid;
  final Widget child;
  @override
  State<_BaoVePhien> createState() => _BaoVePhienState();
}

class _BaoVePhienState extends State<_BaoVePhien> {
  late final Stream<User?> _phien = FirebaseAuth.instance.authStateChanges();
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: _phien,
    initialData: FirebaseAuth.instance.currentUser,
    builder: (context, snapshot) => snapshot.data?.uid == widget.uid
        ? widget.child
        : Scaffold(
            appBar: AppBar(title: const Text('Phiên đăng nhập')),
            body: const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Phiên đăng nhập đã thay đổi. Hãy quay lại trang chủ.',
                ),
              ),
            ),
          ),
  );
}

void _moForm(
  BuildContext context,
  String uid,
  DocumentReference<Map<String, dynamic>> ref, {
  Map<String, dynamic>? duLieu,
  bool laBuoiTap = false,
  String? goiY,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => _FormTapLuyen(
        uid: uid,
        ref: ref,
        duLieu: duLieu,
        laBuoiTap: laBuoiTap,
        goiY: goiY,
      ),
    ),
  );
}

// Các mẫu được đóng gói trong app, không cần tạo thêm collection công khai.
// Lịch một tuần là cách sắp xếp của ứng dụng, không phải giáo án do NHS cấp.
const _nguonSucManh =
    'https://www.nhs.uk/live-well/exercise/strength-exercises/';
const _nguonLinhHoat =
    'https://www.nhs.uk/live-well/exercise/flexibility-exercises/';
const _nguonDiBo = 'https://www.nhs.uk/live-well/exercise/walking-for-health/';

class _BaiTapMau {
  const _BaiTapMau(this.ten, this.dinhLuong, this.huongDan, this.nguon);
  final String ten;
  final String dinhLuong;
  final String huongDan;
  final String nguon;

  Map<String, dynamic> toMap() => {
    'ten': ten,
    'dinh_luong': dinhLuong,
    'huong_dan': huongDan,
    'nguon': nguon,
  };
}

class _BuoiTapMau {
  const _BuoiTapMau(this.ten, this.sauSoNgay, this.soPhut, this.cacBai);
  final String ten;
  final int sauSoNgay;
  final int soPhut;
  final List<_BaiTapMau> cacBai;

  DateTime ngayTap(DateTime batDau) =>
      DateTime(batDau.year, batDau.month, batDau.day + sauSoNgay);
}

class _LoTrinhMau {
  const _LoTrinhMau({
    required this.id,
    required this.ten,
    required this.mucTieu,
    required this.moTa,
    required this.dungCu,
    required this.cacBuoi,
  });
  final String id;
  final String ten;
  final String mucTieu;
  final String moTa;
  final String dungCu;
  final List<_BuoiTapMau> cacBuoi;

  List<String> get cacNguon =>
      cacBuoi.expand((b) => b.cacBai).map((b) => b.nguon).toSet().toList();
}

const _diBo = _BaiTapMau(
  'Đi bộ',
  '10 phút, giảm thời gian nếu chưa quen',
  'Đi trên đường bằng, mang giày vừa chân. Chọn tốc độ vẫn nói chuyện được; '
      'tăng quãng đường dần khi đã quen.',
  _nguonDiBo,
);
const _dungLenNgoiXuong = _BaiTapMau(
  'Đứng lên, ngồi xuống ghế',
  '5 lần, thực hiện chậm',
  'Dùng ghế chắc, không bánh xe. Ngồi sát mép, bàn chân đặt vững; '
      'đứng lên bằng chân rồi từ từ ngồi lại.',
  _nguonSucManh,
);
const _chongDayTuong = _BaiTapMau(
  'Chống đẩy vào tường',
  '3 hiệp × 5 lần; nghỉ giữa các hiệp theo sức',
  'Đứng cách tường một cánh tay, tay ngang ngực. Giữ lưng thẳng, '
      'gập khuỷu đưa người gần tường rồi đẩy trở lại.',
  _nguonSucManh,
);
const _nhonGot = _BaiTapMau(
  'Nhón gót có điểm tựa',
  '5 lần',
  'Vịn lưng ghế chắc. Nâng hai gót lên rồi hạ chậm, giữ thăng bằng.',
  _nguonSucManh,
);
const _squatNhe = _BaiTapMau(
  'Khuỵu gối nhẹ có điểm tựa',
  '5 lần',
  'Vịn ghế, chân rộng bằng hông. Khuỵu gối trong tầm thoải mái, '
      'lưng thẳng; từ từ đứng lên.',
  _nguonSucManh,
);
const _xoayCo = _BaiTapMau(
  'Quay đầu nhẹ sang hai bên',
  '3 lần mỗi bên, giữ 5 giây',
  'Ngồi thẳng, thả vai. Quay đầu chậm sang trái trong tầm thoải mái, '
      'về giữa rồi đổi bên.',
  _nguonLinhHoat,
);
const _nghiengNguoi = _BaiTapMau(
  'Nghiêng người sang bên',
  '3 lần mỗi bên, giữ 2 giây',
  'Đứng chân rộng bằng hông. Trượt tay dọc đùi khi nghiêng nhẹ sang bên, '
      'sau đó đổi bên.',
  _nguonLinhHoat,
);
const _gianBapChan = _BaiTapMau(
  'Giãn bắp chân',
  '3 lần mỗi bên',
  'Chống tay vào tường, chân trước hơi gập, chân sau thẳng và gót chạm sàn. '
      'Giãn nhẹ rồi đổi chân.',
  _nguonLinhHoat,
);

const _cacLoTrinhMau = <_LoTrinhMau>[
  _LoTrinhMau(
    id: 'di_bo_khoi_dau_v1',
    ten: 'Bắt đầu thói quen đi bộ',
    mucTieu: 'Duy trì vận động',
    dungCu: 'Giày vừa chân, đường bằng an toàn',
    moTa: 'Một tuần với ba buổi đi bộ ngắn, phù hợp để làm quen với lịch vận động.',
    cacBuoi: [
      _BuoiTapMau('Buổi 1 · Làm quen đi bộ', 0, 10, [_diBo]),
      _BuoiTapMau('Buổi 2 · Giữ nhịp vận động', 2, 10, [_diBo]),
      _BuoiTapMau('Buổi 3 · Duy trì thói quen', 4, 10, [_diBo]),
    ],
  ),
  _LoTrinhMau(
    id: 'suc_manh_tai_nha_v1',
    ten: 'Sức mạnh cơ bản tại nhà',
    mucTieu: 'Tăng sức mạnh',
    dungCu: 'Ghế chắc không bánh xe và tường vững',
    moTa: 'Hai buổi trong một tuần, cách nhau ba ngày, với các động tác cơ bản có điểm tựa.',
    cacBuoi: [
      _BuoiTapMau('Buổi 1 · Làm quen động tác', 0, 20, [
        _dungLenNgoiXuong,
        _chongDayTuong,
        _nhonGot,
      ]),
      _BuoiTapMau('Buổi 2 · Tập toàn thân cơ bản', 3, 20, [
        _dungLenNgoiXuong,
        _squatNhe,
        _chongDayTuong,
        _nhonGot,
      ]),
    ],
  ),
  _LoTrinhMau(
    id: 'linh_hoat_co_ban_v1',
    ten: 'Linh hoạt cơ thể',
    mucTieu: 'Cải thiện độ linh hoạt',
    dungCu: 'Ghế chắc, tường và chỗ đứng thoáng',
    moTa: 'Ba buổi ngắn trong một tuần, tập chậm trong tầm vận động thoải mái.',
    cacBuoi: [
      _BuoiTapMau('Buổi 1 · Làm quen giãn cơ', 0, 10, [
        _xoayCo,
        _nghiengNguoi,
        _gianBapChan,
      ]),
      _BuoiTapMau('Buổi 2 · Duy trì độ linh hoạt', 2, 10, [
        _xoayCo,
        _nghiengNguoi,
        _gianBapChan,
      ]),
      _BuoiTapMau('Buổi 3 · Ôn lại động tác', 4, 10, [
        _xoayCo,
        _nghiengNguoi,
        _gianBapChan,
      ]),
    ],
  ),
];

Future<DocumentReference<Map<String, dynamic>>> _saoChepMau(
  FirebaseFirestore firestore,
  String uid,
  _LoTrinhMau mau,
  DateTime batDau, {
  List<List<Map<String, dynamic>>>? chiTiet,
  int? giayMucTieu,
  int? thang,
  TimeOfDay? gioTap,
  int? truoc,
  String? capDo,
  String? maBanSao,
}) async {
  final ref = firestore
      .collection('nguoi_dung')
      .doc(uid)
      .collection('lo_trinh_ca_nhan')
      .doc(maBanSao);
  final batch = firestore.batch();
  // Một lần ghi nguyên tử: không tạo lộ trình thiếu các buổi tập.
  batch.set(ref, <String, dynamic>{
    'ten_lo_trinh': mau.ten,
    'muc_tieu': mau.mucTieu,
    'ngay_bat_dau': Timestamp.fromDate(batDau),
    'ghi_chu': mau.moTa,
    'tam_dung': false,
    'lo_trinh_mau_id': mau.id,
    'phien_ban_mau': 1,
    'do_kho': capDo ?? 'Người mới bắt đầu',
    if (giayMucTieu != null && thang != null) ...{
      'muc_tieu_giay': giayMucTieu,
      'so_thang': thang,
      'han_tap': Timestamp.fromDate(themThang(batDau, thang)),
    },
    'dung_cu': mau.dungCu,
    'nguon_tham_khao': mau.cacNguon,
    'tao_luc': FieldValue.serverTimestamp(),
    'cap_nhat_luc': FieldValue.serverTimestamp(),
  });
  for (var i = 0; i < mau.cacBuoi.length; i++) {
    final buoi = mau.cacBuoi[i];
    final day = buoi.ngayTap(batDau);
    final session = ref
        .collection('buoi_tap')
        .doc(chiTiet == null ? null : 'ngay_${buoi.sauSoNgay}');
    if (gioTap != null && truoc != null) {
      final at = DateTime(
        day.year,
        day.month,
        day.day,
        gioTap.hour,
        gioTap.minute,
      );
      final alarm = at.subtract(Duration(minutes: truoc));
      if (!alarm.isAfter(DateTime.now())) {
        throw StateError(
          'Giờ nhắc đầu tiên đã qua. Chọn giờ muộn hơn hoặc đổi ngày bắt đầu.',
        );
      }
      batch.set(
        ref.parent.parent!
            .collection('nhac_lich_tap')
            .doc('${ref.id}_${session.id}'),
        {
          'ten_nhac': '${mau.ten} · Buổi ${i + 1}',
          'gio_tap': Timestamp.fromDate(at),
          'phut_truoc': truoc,
          'thoi_diem': Timestamp.fromDate(alarm),
          'dang_bat': true,
          'tao_luc': FieldValue.serverTimestamp(),
          'cap_nhat_luc': FieldValue.serverTimestamp(),
        },
      );
    }
    batch.set(session, <String, dynamic>{
      'ten_buoi': buoi.ten,
      'ngay_tap': Timestamp.fromDate(buoi.ngayTap(batDau)),
      'thoi_luong_phut': buoi.soPhut,
      'noi_dung': '',
      'bai_tap': chiTiet?[i] ?? buoi.cacBai.map((b) => b.toMap()).toList(),
      'hoan_thanh': false,
      'hoan_thanh_luc': null,
      'tao_luc': FieldValue.serverTimestamp(),
      'cap_nhat_luc': FieldValue.serverTimestamp(),
    });
  }
  await batch.commit();
  return ref;
}

List<Map<String, dynamic>> _docBaiTap(Map<String, dynamic> d) {
  final value = d['bai_tap'];
  if (value is! List) return const [];
  return value.whereType<Map<String, dynamic>>().toList();
}

class _NoiDungChiTietBai {
  const _NoiDungChiTietBai(
    this.tepAnh,
    this.chuanBi,
    this.cacBuoc,
    this.loiCanTranh,
    this.nhanTuThe,
  );
  final String tepAnh;
  final String chuanBi;
  final List<String> cacBuoc;
  final List<String> loiCanTranh;
  final List<String> nhanTuThe;
}

// Tên bài được giữ nguyên để những lộ trình đã lưu từ bản cũ cũng mở được.
// Hình là sơ đồ tự vẽ; không sao chép hình ảnh của nguồn tham khảo.
const _chiTietTheoTen = <String, _NoiDungChiTietBai>{
  'Đi bộ': _NoiDungChiTietBai(
    'di_bo',
    'Giày vừa chân, đường bằng an toàn.',
    [
      'Bắt đầu chậm, bước tự nhiên.',
      'Chọn tốc độ vẫn nói chuyện được.',
      'Tăng quãng đường dần khi quen.',
    ],
    ['Đi quá sức ngay buổi đầu.', 'Mang giày gây đau hoặc phồng chân.'],
    ['Nhịp bước đầu', 'Đổi chân, tiếp tục bước'],
  ),
  'Đứng lên, ngồi xuống ghế': _NoiDungChiTietBai(
    'dung_len_ngoi_xuong',
    'Ghế chắc, không bánh xe.',
    [
      'Ngồi sát mép, chân đặt vững.',
      'Dùng sức chân đứng dậy chậm.',
      'Từ từ ngồi lại.',
    ],
    ['Bật dậy hoặc ngồi rơi xuống.', 'Để ghế trượt.'],
    ['Ngồi chuẩn bị', 'Đứng lên chậm'],
  ),
  'Chống đẩy vào tường': _NoiDungChiTietBai(
    'chong_day_tuong',
    'Tường vững, sàn không trơn.',
    [
      'Đặt tay ngang ngực lên tường.',
      'Gập khuỷu, lưng giữ thẳng.',
      'Đẩy người về vị trí đầu.',
    ],
    ['Võng lưng.', 'Dang khuỷu ra xa thân.'],
    ['Tay duỗi, lưng thẳng', 'Gập khuỷu chậm'],
  ),
  'Nhón gót có điểm tựa': _NoiDungChiTietBai(
    'nhon_got',
    'Ghế chắc để vịn.',
    [
      'Đứng thẳng, tay vịn ghế.',
      'Nâng hai gót lên chậm.',
      'Hạ gót có kiểm soát.',
    ],
    ['Nhún bật người.', 'Bỏ điểm tựa khi chưa vững.'],
    ['Hai chân đặt vững', 'Nâng gót, vẫn vịn ghế'],
  ),
  'Khuỵu gối nhẹ có điểm tựa': _NoiDungChiTietBai(
    'squat_nhe',
    'Ghế chắc để vịn.',
    [
      'Vịn ghế, chân rộng bằng hông.',
      'Khuỵu gối nhẹ, hướng ra trước.',
      'Lưng thẳng, đứng lên chậm.',
    ],
    ['Hạ sâu gây khó chịu.', 'Cong lưng hoặc chụm gối.'],
    ['Đứng chuẩn bị', 'Khuỵu gối nhẹ'],
  ),
  'Quay đầu nhẹ sang hai bên': _NoiDungChiTietBai(
    'xoay_co',
    'Ghế chắc, ngồi thoải mái.',
    [
      'Ngồi thẳng, thả lỏng vai.',
      'Quay đầu chậm sang bên, giữ theo hướng dẫn.',
      'Về giữa rồi đổi bên.',
    ],
    ['Quay giật hoặc ép quá tầm.', 'Xoay cả thân theo đầu.'],
    ['Nhìn thẳng, thả vai', 'Quay đầu nhẹ sang bên'],
  ),
  'Nghiêng người sang bên': _NoiDungChiTietBai(
    'nghieng_nguoi',
    'Chỗ đứng bằng phẳng.',
    [
      'Đứng chân rộng bằng hông.',
      'Nghiêng nhẹ, tay trượt dọc đùi.',
      'Trở lại rồi đổi bên.',
    ],
    ['Nghiêng quá tầm thoải mái.', 'Giật mạnh người.'],
    ['Đứng thẳng', 'Nghiêng nhẹ sang một bên'],
  ),
  'Giãn bắp chân': _NoiDungChiTietBai(
    'gian_bap_chan',
    'Tường vững để chống tay.',
    [
      'Chống tay vào tường.',
      'Gập chân trước, chân sau thẳng; gót sau chạm sàn.',
      'Giãn nhẹ rồi đổi chân.',
    ],
    ['Nhấc gót chân sau.', 'Ép giãn đến đau.'],
    ['Chống tay chuẩn bị', 'Bước một chân ra sau'],
  ),
};

Widget _huongDanBaiTap(
  Map<String, dynamic> bai,
  int thuTu, {
  bool trongBuoi = false,
}) => Builder(
  builder: (context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    leading: CircleAvatar(
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      child: Text(
        '$thuTu',
        style: TextStyle(
          color: Theme.of(context).colorScheme.onPrimaryContainer,
        ),
      ),
    ),
    title: Text(
      _chu(bai, 'ten', 'Bài tập'),
      style: const TextStyle(fontWeight: FontWeight.w600),
    ),
    subtitle: Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text('${_chu(bai, 'dinh_luong')}\nXem hướng dẫn'),
    ),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => bai['id'] != null && bai['anh'] is List
            ? _ChiDan([bai], 0, trongBuoi: trongBuoi)
            : _ChiTietBaiTap(bai: bai),
      ),
    ),
  ),
);

class _ChiTietBaiTap extends StatelessWidget {
  const _ChiTietBaiTap({required this.bai});
  final Map<String, dynamic> bai;

  Widget _tieuDe(String text) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 10),
    child: Text(
      text,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final ten = _chu(bai, 'ten', 'Bài tập');
    final chiTiet = _chiTietTheoTen[ten];
    final mau = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết bài tập')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              ten,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              _chu(bai, 'dinh_luong'),
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: mau.primary,
              ),
            ),
            const SizedBox(height: 20),
            if (chiTiet != null) ...[
              _tieuDe('Chuẩn bị'),
              Text(chiTiet.chuanBi),
              _tieuDe('Cách thực hiện'),
              for (var i = 0; i < chiTiet.cacBuoc.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: mau.primaryContainer,
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(color: mau.onPrimaryContainer),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            chiTiet.cacBuoc[i],
                            style: const TextStyle(fontSize: 16, height: 1.4),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              _tieuDe('Lỗi cần tránh'),
              for (final loi in chiTiet.loiCanTranh)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.error_outline, color: mau.error, size: 21),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          loi,
                          style: const TextStyle(fontSize: 16, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
            ] else ...[
              _tieuDe('Cách thực hiện'),
              Text(_chu(bai, 'huong_dan', 'Chưa có hướng dẫn cho bài này.')),
            ],
            _tieuDe('Lưu ý khi tập'),
            const Text(
              'Tập trong tầm thoải mái, dừng nếu đau hoặc chóng mặt. '
              'Nếu có bệnh nền hoặc chấn thương, hãy hỏi chuyên viên y tế trước khi tập.',
            ),
            if (_chu(bai, 'nguon').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Nguồn hướng dẫn'),
                  children: [SelectableText(_chu(bai, 'nguon'))],
                ),
              ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Quay lại danh sách bài'),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _DanhSachMau extends StatefulWidget {
  const _DanhSachMau({required this.uid});
  final String uid;
  @override
  State<_DanhSachMau> createState() => _DanhSachMauState();
}

class _DanhSachMauState extends State<_DanhSachMau> {
  String? _mucTieu;

  @override
  Widget build(BuildContext context) {
    final cacMau = _cacLoTrinhMau.where(
      (m) => _mucTieu == null || m.mucTieu == _mucTieu,
    );
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Chọn lộ trình phù hợp',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          'Đã có sẵn bài tập và lịch từng buổi. Bạn chỉ cần xem chi tiết và chọn ngày bắt đầu.',
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Tất cả'),
                selected: _mucTieu == null,
                onSelected: (_) => setState(() => _mucTieu = null),
              ),
              ..._cacMucTieu.map(
                (m) => ChoiceChip(
                  label: Text(m),
                  selected: _mucTieu == m,
                  onSelected: (_) => setState(() => _mucTieu = m),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (cacMau.isEmpty)
          Card(
            child: ListTile(
              title: Text('$_mucTieu · Tạo lộ trình riêng'),
              subtitle: const Text(
                'Chưa có mẫu cho mục tiêu này. Bấm để lập kế hoạch riêng.',
              ),
              leading: SizedBox(
                width: 62,
                child: AnhTap(anhTheoTen(_mucTieu ?? ''), height: 52),
              ),
              onTap: () => _moForm(
                context,
                widget.uid,
                _cacLoTrinh(widget.uid).doc(),
                goiY: _mucTieu,
              ),
            ),
          ),
        ...cacMau.map(
          (m) => Card(
            margin: const EdgeInsets.only(bottom: 16),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnhTap(anhTheoTen(m.ten), height: 155),
                  cach,
                  Text(
                    m.ten,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    m.mucTieu,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('Người mới bắt đầu · 1 tuần · ${m.cacBuoi.length} buổi'),
                  const SizedBox(height: 8),
                  Text(m.moTa),
                  const SizedBox(height: 8),
                  Text('Cần chuẩn bị: ${m.dungCu}'),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => _ChiTietMau(uid: widget.uid, mau: m),
                        ),
                      ),
                      icon: const Icon(Icons.visibility_outlined),
                      label: const Text('Xem lộ trình'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ChiTietMau extends StatefulWidget {
  const _ChiTietMau({required this.uid, required this.mau});
  final String uid;
  final _LoTrinhMau mau;
  @override
  State<_ChiTietMau> createState() => _ChiTietMauState();
}

class _ChiTietMauState extends State<_ChiTietMau> {
  DateTime _batDau = DateUtils.dateOnly(DateTime.now());
  bool _dangLuu = false;
  String? _thongBao;

  Future<void> _chonNgay() async {
    final homNay = DateUtils.dateOnly(DateTime.now());
    final initial = _batDau.isBefore(homNay) ? homNay : _batDau;
    final n = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: homNay,
      lastDate: DateTime(homNay.year + 2, 12, 31),
      helpText: 'Chọn ngày bắt đầu',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
    );
    if (n != null && mounted) setState(() => _batDau = n);
  }

  Future<void> _chonMau() async {
    if (_dangLuu) return;
    if (FirebaseAuth.instance.currentUser?.uid != widget.uid) {
      setState(
        () =>
            _thongBao = 'Phiên đăng nhập đã thay đổi. Hãy quay lại trang chủ.',
      );
      return;
    }
    setState(() {
      _dangLuu = true;
      _thongBao = null;
    });
    try {
      final ref = await _saoChepMau(
        FirebaseFirestore.instance,
        widget.uid,
        widget.mau,
        _batDau,
      );
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != widget.uid) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã thêm lộ trình vào kế hoạch của bạn.')),
      );
      await Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute<void>(
          builder: (_) => _ChiTietLoTrinh(uid: widget.uid, ref: ref),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _thongBao = _loi(e));
    } finally {
      if (mounted) setState(() => _dangLuu = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mau = widget.mau;
    return _BaoVePhien(
      uid: widget.uid,
      child: Scaffold(
        appBar: AppBar(title: const Text('Chi tiết lộ trình mẫu')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              AnhTap(anhTheoTen(mau.ten)),
              cach,
              Text(
                mau.ten,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text('Mục tiêu: ${mau.mucTieu}'),
              Text('Người mới bắt đầu · 1 tuần · ${mau.cacBuoi.length} buổi'),
              const SizedBox(height: 12),
              Text(mau.moTa),
              const SizedBox(height: 8),
              Text('Cần chuẩn bị: ${mau.dungCu}'),
              const SizedBox(height: 16),
              const Text(
                'Đây là mẫu tham khảo, bạn có thể giảm khối lượng theo sức. '
                'Nếu có bệnh nền hoặc chấn thương, hãy hỏi chuyên viên y tế trước khi tập; dừng nếu đau hoặc chóng mặt.',
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _dangLuu ? null : _chonNgay,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text('Ngày bắt đầu: ${_ngay(_batDau)}'),
              ),
              const SizedBox(height: 16),
              const Text(
                'Lịch tập và hướng dẫn',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Thời lượng là dự kiến, đã tính cả thời gian nghỉ. Bấm vào bài tập để xem cách thực hiện.',
              ),
              const SizedBox(height: 12),
              ...mau.cacBuoi.map(
                (buoi) => Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text(
                            buoi.ten,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                          child: Text(
                            '${_ngay(buoi.ngayTap(_batDau))} · Khoảng ${buoi.soPhut} phút',
                          ),
                        ),
                        for (var i = 0; i < buoi.cacBai.length; i++)
                          _huongDanBaiTap(buoi.cacBai[i].toMap(), i + 1),
                      ],
                    ),
                  ),
                ),
              ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Nguồn hướng dẫn bài tập'),
                children: [
                  const Text(
                    'Động tác tham khảo từ NHS. Lịch và thời lượng mỗi buổi do ứng dụng sắp xếp.',
                  ),
                  const SizedBox(height: 8),
                  for (final nguon in mau.cacNguon)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SelectableText(nguon),
                    ),
                ],
              ),
              if (_thongBao != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    _thongBao!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (_dangLuu)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Đang lưu lộ trình và các buổi tập… Cần có kết nối mạng để hoàn tất.',
                  ),
                ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _dangLuu ? null : _chonMau,
                icon: _dangLuu
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.playlist_add_check),
                label: Text(_dangLuu ? 'Đang lưu…' : 'Chọn lộ trình này'),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class ManHinhLoTrinh extends StatefulWidget {
  const ManHinhLoTrinh({super.key, required this.uid, this.caNhan = false});
  final bool caNhan;
  final String uid;
  @override
  State<ManHinhLoTrinh> createState() => _ManHinhLoTrinhState();
}

class _ManHinhLoTrinhState extends State<ManHinhLoTrinh> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _luong =
      _cacLoTrinh(widget.uid)
          .orderBy('tao_luc', descending: true)
          .snapshots(includeMetadataChanges: true);

  @override
  Widget build(BuildContext context) => _BaoVePhien(
    uid: widget.uid,
    child: DefaultTabController(
      initialIndex: widget.caNhan ? 2 : 0,
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Lộ trình tập luyện'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Hành trình'),
              Tab(text: 'Mẫu'),
              Tab(text: 'Của bạn'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const AnhTap(8, height: 155),
                cach,
                TheHanhTrinh(widget.uid),
                cach,
                const Text('Lịch tập theo mục tiêu', style: dam),
                cach,
                const Text(
                  'Chọn mục tiêu và ngày rảnh một lần. Mỗi tuần bạn có tổng kết riêng, mỗi tháng có một mốc cập nhật chỉ số.',
                ),
                cach,
                OutlinedButton.icon(
                  onPressed: () =>
                      _mo(context, _KhamPha(widget.uid, bai: true)),
                  icon: const Icon(Icons.fitness_center),
                  label: const Text('Thư viện bài tập'),
                ),
              ],
            ),
            _KhamPha(widget.uid),
            _keHoachCaNhan(),
          ],
        ),
      ),
    ),
  );

  Widget _keHoachCaNhan() => SafeArea(
    child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _luong,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(_loi(snapshot.error!)),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final duLieu = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TheHanhTrinh(widget.uid),
            cach,
            const Text(
              'Kế hoạch của bạn',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Các lộ trình đã chọn và lộ trình bạn tự tạo đều nằm ở đây.',
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () =>
                  _moForm(context, widget.uid, _cacLoTrinh(widget.uid).doc()),
              icon: const Icon(Icons.edit_note),
              label: const Text('Tự tạo lộ trình riêng'),
            ),
            if (duLieu.metadata.isFromCache)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Đang hiển thị dữ liệu trên thiết bị; sẽ cập nhật khi kết nối máy chủ.',
                ),
              ),
            const SizedBox(height: 20),
            if (duLieu.docs.isEmpty)
              const Text(
                'Chưa có lộ trình. Mở tab “Lộ trình mẫu” để chọn một kế hoạch có sẵn.',
              ),
            ...duLieu.docs.map((doc) {
              final d = doc.data();
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  leading: SizedBox(
                    width: 60,
                    child: AnhTap(
                      anhTheoTen(_chu(d, 'ten_lo_trinh')),
                      height: 54,
                      radius: 12,
                    ),
                  ),
                  title: Text(
                    _chu(d, 'ten_lo_trinh', 'Lộ trình'),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '${_chu(d, 'muc_tieu')}\nBắt đầu: ${_ngay(_docNgay(d['ngay_bat_dau']))}\n'
                      '${d['dat_muc_tieu'] == true
                          ? 'Hoàn thành'
                          : d['dang_tap'] != null
                          ? 'Đang bấm giờ'
                          : d['tam_dung'] == true
                          ? 'Tạm dừng'
                          : 'Đang thực hiện'}'
                      '${doc.metadata.hasPendingWrites ? ' · Đang đồng bộ…' : ''}',
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          _ChiTietLoTrinh(uid: widget.uid, ref: doc.reference),
                    ),
                  ),
                ),
              );
            }),
          ],
        );
      },
    ),
  );
}

class _ChiTietLoTrinh extends StatefulWidget {
  const _ChiTietLoTrinh({required this.uid, required this.ref});
  final String uid;
  final DocumentReference<Map<String, dynamic>> ref;
  @override
  State<_ChiTietLoTrinh> createState() => _ChiTietLoTrinhState();
}

class _ChiTietLoTrinhState extends State<_ChiTietLoTrinh> {
  DateTime? locNgay;
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _loTrinh = widget
      .ref
      .snapshots(includeMetadataChanges: true);
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _buoiTap = widget.ref
      .collection('buoi_tap')
      .orderBy('ngay_tap')
      .snapshots(includeMetadataChanges: true);
  bool _dangXuLy = false;
  String? _thongBao;
  bool _laLoi = false;

  Future<void> _thucHien(Future<void> Function() viec, String thongBao) async {
    if (_dangXuLy || FirebaseAuth.instance.currentUser?.uid != widget.uid) {
      return;
    }
    setState(() {
      _dangXuLy = true;
      _laLoi = false;
      _thongBao = 'Đang đồng bộ… Cần có kết nối mạng để hoàn tất.';
    });
    try {
      await viec();
      if (mounted) setState(() => _thongBao = thongBao);
    } catch (e) {
      if (mounted) {
        setState(() {
          _thongBao = _loi(e);
          _laLoi = true;
        });
      }
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  Future<void> _xoaBuoi(QueryDocumentSnapshot<Map<String, dynamic>> doc) async {
    final dongY = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Xóa buổi tập?'),
        content: Text(
          'Xóa “${_chu(doc.data(), 'ten_buoi', 'Buổi tập')}” khỏi lộ trình?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Giữ lại'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (dongY == true && mounted) {
      await _thucHien(
        () => widget.ref.firestore.runTransaction<void>((tx) async {
          final p = (await tx.get(widget.ref)).data();
          final b = (await tx.get(doc.reference)).data();
          if (p?['dang_tap'] == doc.id || b?['giay_thuc_te'] != null) {
            throw StateError('Không thể xóa buổi đang tập hoặc đã có giờ tập.');
          }
          tx.delete(doc.reference);
        }),
        'Đã xóa buổi tập.',
      );
    }
  }

  Widget _theBuoi(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
    bool tamDung,
    Map<String, dynamic> plan,
  ) {
    final d = doc.data();
    final xong = d['hoan_thanh'] == true;
    final phut = d['thoi_luong_phut'];
    final cacBai = _docBaiTap(d);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 62,
                  child: AnhTap(
                    anhTheoTen(_chu(d, 'ten_buoi')),
                    height: 64,
                    radius: 12,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _chu(d, 'ten_buoi', 'Buổi tập'),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${_ngay(_docNgay(d['ngay_tap']))} · Dự kiến ${phut is num ? phut : '—'} phút',
                        ),
                      ],
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  enabled:
                      !_dangXuLy &&
                      plan['dang_tap'] != doc.id &&
                      d['giay_thuc_te'] == null,
                  onSelected: (v) {
                    if (v == 'sua') {
                      _moForm(
                        context,
                        widget.uid,
                        doc.reference,
                        duLieu: d,
                        laBuoiTap: true,
                      );
                    } else {
                      _xoaBuoi(doc);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'sua', child: Text('Sửa buổi tập')),
                    PopupMenuItem(value: 'xoa', child: Text('Xóa buổi tập')),
                  ],
                ),
              ],
            ),
            Text('Đã tập: ${dongHo(giay(d, "giay_thuc_te"))}'),
            Wrap(
              spacing: 8,
              children: [
                if (plan['dat_muc_tieu'] != true)
                  FilledButton.icon(
                    onPressed:
                        _dangXuLy ||
                            tamDung ||
                            (plan['dang_tap'] != null &&
                                plan['dang_tap'] != doc.id)
                        ? null
                        : () {
                            if (plan['muc_tieu_giay'] == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Hãy đặt mục tiêu giờ tập ở đầu trang.',
                                  ),
                                ),
                              );
                              return;
                            }
                            moDongHo(context, doc.reference);
                          },
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(
                      plan['dang_tap'] == doc.id
                          ? 'Vào buổi tập'
                          : xong
                          ? 'Tập thêm'
                          : 'Bắt đầu',
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ManHinhNhacLich(
                        uid: widget.uid,
                        tenBuoi: _chu(d, 'ten_buoi', 'Buổi tập'),
                        ngayTap: _docNgay(d['ngay_tap']),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.notifications_outlined),
                  label: const Text('Đặt nhắc'),
                ),
              ],
            ),
            for (var i = 0; i < cacBai.length; i++)
              _huongDanBaiTap(cacBai[i], i + 1),
            if (_chu(d, 'noi_dung').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 12, top: 8),
                child: Text(_chu(d, 'noi_dung')),
              ),
            Padding(
              padding: const EdgeInsets.only(left: 12, top: 10),
              child: Text(
                doc.metadata.hasPendingWrites
                    ? 'Đang đồng bộ…'
                    : plan['dang_tap'] == doc.id
                    ? (plan['nghi_luc'] == null ? 'Đang tập' : 'Đang nghỉ')
                    : (xong ? 'Đã hoàn thành' : 'Chưa hoàn thành'),
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _danhSachBuoi(
    bool tamDung,
    Map<String, dynamic> plan,
  ) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: _buoiTap,
    builder: (context, snapshot) {
      if (snapshot.hasError) return Text(_loi(snapshot.error!));
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final ketQua = snapshot.data!;
      final cacBuoi = ketQua.docs;
      final soXong = cacBuoi
          .where((d) => d.data()['hoan_thanh'] == true)
          .length;
      final tienDo = cacBuoi.isEmpty ? 0.0 : soXong / cacBuoi.length;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Đã hoàn thành $soXong/${cacBuoi.length} buổi · ${(tienDo * 100).round()}%',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: tienDo,
            minHeight: 9,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(height: 22),
          if (ketQua.metadata.isFromCache)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Đang hiển thị dữ liệu trên thiết bị; sẽ cập nhật khi kết nối máy chủ.',
              ),
            ),
          FilledButton.icon(
            onPressed: _dangXuLy || tamDung
                ? null
                : () => _moForm(
                    context,
                    widget.uid,
                    widget.ref.collection('buoi_tap').doc(),
                    laBuoiTap: true,
                  ),
            icon: const Icon(Icons.add),
            label: const Text('Thêm buổi tập'),
          ),
          if (tamDung && plan["dat_muc_tieu"] != true)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                'Lộ trình đang tạm dừng. Bấm “Tiếp tục” để thêm và hoàn thành buổi tập.',
              ),
            ),
          const SizedBox(height: 18),
          if (cacBuoi.isEmpty)
            const Text('Chưa có buổi tập. Hãy thêm buổi đầu tiên.'),
          Tuan(
            cacBuoi
                .map((e) => _docNgay(e.data()['ngay_tap']))
                .whereType<DateTime>()
                .toList(),
            onChanged: (x) => setState(() => locNgay = x),
          ),
          if (locNgay != null &&
              !cacBuoi.any(
                (e) => DateUtils.isSameDay(
                  locNgay,
                  _docNgay(e.data()['ngay_tap']),
                ),
              ))
            const Text('Không có buổi tập ngày này.'),
          ...cacBuoi
              .where(
                (e) =>
                    locNgay == null ||
                    DateUtils.isSameDay(
                      locNgay,
                      _docNgay(e.data()['ngay_tap']),
                    ),
              )
              .map((d) => _theBuoi(d, tamDung, plan)),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) => _BaoVePhien(
    uid: widget.uid,
    child: Scaffold(
      appBar: AppBar(title: const Text('Lộ trình cá nhân')),
      body: SafeArea(
        child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _loTrinh,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(child: Text(_loi(snapshot.error!)));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final d = snapshot.data!.data();
            if (d == null) {
              return const Center(child: Text('Lộ trình không còn tồn tại.'));
            }
            final tamDung = d['tam_dung'] == true;
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                AnhTap(anhTheoTen(_chu(d, 'ten_lo_trinh')), height: 180),
                cach,
                Text(
                  _chu(d, 'ten_lo_trinh', 'Lộ trình'),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                MucTieuGio(widget.ref, d),
                Text('Mục tiêu: ${_chu(d, 'muc_tieu')}'),
                Text('Bắt đầu: ${_ngay(_docNgay(d['ngay_bat_dau']))}'),
                if (_chu(d, 'ghi_chu').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(_chu(d, 'ghi_chu')),
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed:
                          _dangXuLy ||
                              d['dang_tap'] != null ||
                              d['dat_muc_tieu'] == true
                          ? null
                          : () => _moForm(
                              context,
                              widget.uid,
                              widget.ref,
                              duLieu: d,
                            ),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Sửa lộ trình'),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          _dangXuLy ||
                              d['dang_tap'] != null ||
                              d['dat_muc_tieu'] == true
                          ? null
                          : () => _thucHien(
                              () => widget.ref.update({
                                'tam_dung': !tamDung,
                                'cap_nhat_luc': FieldValue.serverTimestamp(),
                              }),
                              tamDung
                                  ? 'Đã tiếp tục lộ trình.'
                                  : 'Đã tạm dừng lộ trình.',
                            ),
                      icon: Icon(tamDung ? Icons.play_arrow : Icons.pause),
                      label: Text(tamDung ? 'Tiếp tục' : 'Tạm dừng'),
                    ),
                  ],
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
                const SizedBox(height: 20),
                _danhSachBuoi(tamDung || d['dat_muc_tieu'] == true, d),
              ],
            );
          },
        ),
      ),
    ),
  );
}

class _FormTapLuyen extends StatefulWidget {
  const _FormTapLuyen({
    required this.uid,
    required this.ref,
    this.duLieu,
    this.laBuoiTap = false,
    this.goiY,
  });
  final String uid;
  final DocumentReference<Map<String, dynamic>> ref;
  final Map<String, dynamic>? duLieu;
  final bool laBuoiTap;
  final String? goiY;
  @override
  State<_FormTapLuyen> createState() => _FormTapLuyenState();
}

class _FormTapLuyenState extends State<_FormTapLuyen> {
  bool get _coBaiTapMau =>
      widget.laBuoiTap &&
      _docBaiTap(widget.duLieu ?? <String, dynamic>{}).isNotEmpty;

  final _form = GlobalKey<FormState>();
  late final TextEditingController _ten;
  late final TextEditingController _noiDung;
  late final TextEditingController _soPhut;
  late DateTime _ngayChon;
  late String _mucTieu;
  bool _dangLuu = false;
  String? _thongBao;

  @override
  void initState() {
    super.initState();
    final d = widget.duLieu ?? <String, dynamic>{};
    _ten = TextEditingController(
      text: _chu(d, widget.laBuoiTap ? 'ten_buoi' : 'ten_lo_trinh'),
    );
    _noiDung = TextEditingController(
      text: _chu(d, widget.laBuoiTap ? 'noi_dung' : 'ghi_chu'),
    );
    final phut = d['thoi_luong_phut'];
    _soPhut = TextEditingController(text: phut is num ? phut.toString() : '');
    _ngayChon = DateUtils.dateOnly(
      _docNgay(d[widget.laBuoiTap ? 'ngay_tap' : 'ngay_bat_dau']) ??
          DateTime.now(),
    );
    _mucTieu = _cacMucTieu.contains(d['muc_tieu'])
        ? d['muc_tieu'] as String
        : widget.goiY ?? _cacMucTieu.first;
  }

  Future<void> _chonNgay() async {
    final ngay = await showDatePicker(
      context: context,
      initialDate: _ngayChon,
      firstDate: DateTime(1970),
      lastDate: DateTime(2100, 12, 31),
      helpText: widget.laBuoiTap ? 'Chọn ngày tập' : 'Chọn ngày bắt đầu',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
    );
    if (ngay != null && mounted) setState(() => _ngayChon = ngay);
  }

  Future<void> _luu() async {
    if (_dangLuu || !(_form.currentState?.validate() ?? false)) return;
    if (FirebaseAuth.instance.currentUser?.uid != widget.uid) {
      setState(
        () =>
            _thongBao = 'Phiên đăng nhập đã thay đổi. Hãy quay lại trang chủ.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    final taoMoi = widget.duLieu == null;
    final d = <String, dynamic>{
      if (widget.laBuoiTap) ...{
        'ten_buoi': _ten.text.trim(),
        'ngay_tap': Timestamp.fromDate(_ngayChon),
        'thoi_luong_phut': int.parse(_soPhut.text.trim()),
        'noi_dung': _noiDung.text.trim(),
        if (taoMoi) 'hoan_thanh': false,
        if (taoMoi) 'hoan_thanh_luc': null,
      } else ...{
        'ten_lo_trinh': _ten.text.trim(),
        'muc_tieu': _mucTieu,
        'ngay_bat_dau': Timestamp.fromDate(_ngayChon),
        'ghi_chu': _noiDung.text.trim(),
        if (taoMoi) 'tam_dung': false,
      },
      if (taoMoi) 'tao_luc': FieldValue.serverTimestamp(),
      'cap_nhat_luc': FieldValue.serverTimestamp(),
    };
    setState(() {
      _dangLuu = true;
      _thongBao = null;
    });
    try {
      if (taoMoi) {
        await widget.ref.set(d);
      } else {
        await widget.ref.update(d);
      }
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            widget.laBuoiTap ? 'Đã lưu buổi tập.' : 'Đã lưu lộ trình.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _thongBao = _loi(e));
    } finally {
      if (mounted) setState(() => _dangLuu = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sua = widget.duLieu != null;
    final tieuDe = widget.laBuoiTap
        ? (sua ? 'Sửa buổi tập' : 'Thêm buổi tập')
        : (sua ? 'Sửa lộ trình' : 'Tạo lộ trình');
    return _BaoVePhien(
      uid: widget.uid,
      child: Scaffold(
        appBar: AppBar(title: Text(tieuDe)),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _ten,
                    enabled: !_dangLuu,
                    maxLength: 80,
                    decoration: InputDecoration(
                      labelText: widget.laBuoiTap
                          ? 'Tên buổi tập'
                          : 'Tên lộ trình',
                      border: const OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final text = (v ?? '').trim();
                      return text.isEmpty || text.length > 80
                          ? 'Vui lòng nhập tên từ 1 đến 80 ký tự.'
                          : null;
                    },
                  ),
                  const SizedBox(height: 16),
                  if (!widget.laBuoiTap) ...[
                    DropdownButtonFormField<String>(
                      initialValue: _mucTieu,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Mục tiêu',
                        border: OutlineInputBorder(),
                      ),
                      items: _cacMucTieu
                          .map(
                            (m) => DropdownMenuItem(value: m, child: Text(m)),
                          )
                          .toList(),
                      onChanged: _dangLuu
                          ? null
                          : (v) {
                              if (v != null) setState(() => _mucTieu = v);
                            },
                    ),
                    const SizedBox(height: 16),
                  ],
                  OutlinedButton.icon(
                    onPressed:
                        _dangLuu || widget.duLieu?['muc_tieu_giay'] != null
                        ? null
                        : _chonNgay,
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(
                      '${widget.laBuoiTap ? 'Ngày tập' : 'Ngày bắt đầu'}: ${_ngay(_ngayChon)}',
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (widget.laBuoiTap) ...[
                    TextFormField(
                      controller: _soPhut,
                      enabled: !_dangLuu,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Thời lượng dự kiến',
                        suffixText: 'phút',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        final so = int.tryParse((v ?? '').trim());
                        return so == null || so < 1 || so > 600
                            ? 'Nhập số nguyên từ 1 đến 600 phút.'
                            : null;
                      },
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_coBaiTapMau) ...[
                    const Text(
                      'Bài tập có sẵn',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    for (var i = 0; i < _docBaiTap(widget.duLieu!).length; i++)
                      _huongDanBaiTap(_docBaiTap(widget.duLieu!)[i], i + 1),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _noiDung,
                    enabled: !_dangLuu,
                    minLines: 3,
                    maxLines: 7,
                    maxLength: 2000,
                    decoration: InputDecoration(
                      labelText: _coBaiTapMau
                          ? 'Ghi chú thêm (không bắt buộc)'
                          : widget.laBuoiTap
                          ? 'Nội dung buổi tập'
                          : 'Ghi chú (không bắt buộc)',
                      hintText: _coBaiTapMau
                          ? 'Ghi chú của bạn cho buổi tập này.'
                          : widget.laBuoiTap
                          ? 'Ghi các bài tập và số lần hoặc thời gian bạn dự định tập.'
                          : null,
                      border: const OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final text = (v ?? '').trim();
                      if (widget.laBuoiTap && !_coBaiTapMau && text.isEmpty) {
                        return 'Vui lòng nhập nội dung buổi tập.';
                      }
                      return text.length > 2000
                          ? 'Nội dung tối đa 2000 ký tự.'
                          : null;
                    },
                  ),
                  if (_thongBao != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _thongBao!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  if (_dangLuu)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Đang lưu lên máy chủ… Cần có kết nối mạng để hoàn tất.',
                      ),
                    ),
                  FilledButton.icon(
                    onPressed: _dangLuu ? null : _luu,
                    icon: _dangLuu
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(_dangLuu ? 'Đang lưu…' : 'Lưu'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _ten.dispose();
    _noiDung.dispose();
    _soPhut.dispose();
    super.dispose();
  }
}

void moDongHo(BuildContext context, RefTap buoi) {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null || buoi.parent.parent?.parent.parent?.id != uid) return;
  Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => _BaoVePhien(uid: uid, child: _DongHo(buoi)),
    ),
  );
}

class _DongHo extends StatefulWidget {
  const _DongHo(this.buoi);
  final RefTap buoi;
  @override
  State<_DongHo> createState() => _DongHoState();
}

class _DongHoState extends State<_DongHo> {
  late final RefTap plan = widget.buoi.parent.parent!;
  late final pStream = plan.snapshots();
  late final bStream = widget.buoi.snapshots();
  late final tick = Stream<int>.periodic(const Duration(seconds: 1), (i) => i);
  bool busy = false;
  String? error;
  int? summary;
  Future<void> action(Future<void> Function() fn) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await fn();
    } catch (e) {
      if (mounted) setState(() => error = _loi(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> finish(Timestamp start) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kết thúc buổi tập?'),
        content: const Text(
          'Lưu thời gian đã tập. Bạn có thể cập nhật BMI khi đến mốc tháng.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Lưu và kết thúc'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    await action(() async {
      final saved = await doiPhien(plan, widget.buoi, true, expected: start);
      if (mounted) setState(() => summary = saved);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(summary == null ? 'Buổi tập' : 'Tổng kết')),
    body: SafeArea(
      child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: pStream,
        builder: (c, ps) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: bStream,
          builder: (c, bs) {
            if (ps.hasError || bs.hasError) {
              return const Center(child: Text('Chưa tải được buổi tập.'));
            }
            if (!ps.hasData || !bs.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final p = ps.data!.data(), b = bs.data!.data();
            if (p == null || b == null) {
              return const Center(child: Text('Buổi tập không còn tồn tại.'));
            }
            final active = p['dang_tap'] == widget.buoi.id;
            final rest = p['nghi_luc'] != null;
            final start = p['bat_dau_luc'] as Timestamp?;
            final name = _chu(b, 'ten_buoi', 'Buổi tập');
            final minutes = (b['thoi_luong_phut'] as num?)?.toInt() ?? 0;
            final exercises = _docBaiTap(b);
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
              children: [
                if (exercises.isEmpty ||
                    exercises.first['anh'] == null ||
                    summary != null)
                  AnhTap(
                    anhTheoTen(name),
                    height: 190,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 93),
                        Text(name, style: dam.copyWith(fontSize: 24)),
                        Text(
                          'Dự kiến $minutes phút${exercises.isEmpty ? "" : " · ${exercises.length} bài tập"}',
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 26),
                if (summary != null) ...[
                  const Center(
                    child: Icon(
                      Icons.check_circle_rounded,
                      size: 64,
                      color: lime,
                    ),
                  ),
                  cach,
                  Center(child: Text('Đã tập ${dongHo(summary!)}', style: dam)),
                  if (exercises.isNotEmpty && exercises.first['anh'] != null)
                    Center(
                      child: Text(
                        'Hoàn thành ${b["so_bai_xong"] ?? 0}/${exercises.length} bài',
                      ),
                    ),
                  Center(
                    child: Text(
                      'Tổng lộ trình · ${dongHo(giay(p, "tong_giay"))}',
                    ),
                  ),
                  if (p['dat_muc_tieu'] == true)
                    const Center(
                      child: Text(
                        'Đã đạt mục tiêu!',
                        style: TextStyle(color: lime),
                      ),
                    ),
                  cach,
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Xong'),
                  ),
                ] else ...[
                  if (exercises.isNotEmpty && exercises.first['anh'] != null)
                    _Hiep(
                      plan,
                      widget.buoi,
                      p,
                      exercises,
                      active,
                      start,
                      busy,
                      action,
                    ),
                  StreamBuilder<int>(
                    stream: active && !rest ? tick : null,
                    builder: (_, snap) {
                      final sec = active ? giayDangTap(p, DateTime.now()) : 0;
                      return Column(
                        children: [
                          Vong(
                            minutes > 0 ? sec / (minutes * 60) : 0.0,
                            dongHo(sec),
                            size: 193,
                          ),
                          cach,
                          Text(
                            active
                                ? (rest
                                      ? 'Đang nghỉ · Đã dừng tính giờ'
                                      : 'Đang tập · Đồng hồ vẫn chạy khi rời màn hình')
                                : 'Sẵn sàng khi bạn bắt đầu',
                            style: nho,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      );
                    },
                  ),
                  cach,
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (busy)
                    const LinearProgressIndicator()
                  else if (active && start != null) ...[
                    if (p['nghi_den'] == null)
                      FilledButton.icon(
                        onPressed: () => action(
                          () => doiNghi(plan, widget.buoi, start, rest),
                        ),
                        icon: Icon(rest ? Icons.play_arrow : Icons.pause),
                        label: Text(rest ? 'Tiếp tục' : 'Tạm dừng'),
                      ),
                    cach,
                    OutlinedButton(
                      onPressed: () => finish(start),
                      child: const Text('Kết thúc buổi tập'),
                    ),
                  ] else if (active)
                    const LinearProgressIndicator()
                  else if (p['dat_muc_tieu'] == true)
                    const Text('Đã đạt mục tiêu lộ trình.')
                  else if (p['dang_tap'] != null)
                    const Text('Một buổi khác đang mở trong lộ trình.')
                  else if (p['muc_tieu_giay'] == null)
                    MucTieuGio(plan, p)
                  else
                    FilledButton.icon(
                      onPressed: () => action(() async {
                        await doiPhien(plan, widget.buoi, false);
                      }),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(
                        b['hoan_thanh'] == true ? 'Tập thêm' : 'Bắt đầu',
                      ),
                    ),
                  cach,
                  for (var i = 0; i < exercises.length; i++)
                    _huongDanBaiTap(exercises[i], i + 1, trongBuoi: true),
                  if (_chu(b, 'noi_dung').isNotEmpty) Text(_chu(b, 'noi_dung')),
                ],
              ],
            );
          },
        ),
      ),
    ),
  );
}
