import 'hanh_trinh/firestore_store.dart' as ht;
import 'hanh_trinh/notifier.dart' as nhac3;
import 'hanh_trinh/engine.dart' as htengine;

import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

CollectionReference<Map<String, dynamic>> danhSachNhac(String uid) =>
    FirebaseFirestore.instance
        .collection('nguoi_dung')
        .doc(uid)
        .collection('nhac_lich_tap');

String loiNhacLich(Object error) {
  if (error is FirebaseException) {
    if (error.code == 'permission-denied') {
      return 'Chưa có quyền truy cập lịch nhắc. Kiểm tra Rules của Firestore.';
    }
    if (error.code == 'unavailable') {
      return 'Chưa kết nối được Firebase. Kiểm tra Internet.';
    }
    return 'Không xử lý được lịch nhắc (${error.code}).';
  }
  if (error is PlatformException) {
    return 'Android chưa xử lý được thông báo (${error.code}).';
  }
  if (error is StateError) return error.message.toString();
  return 'Chưa xử lý được lịch nhắc. Thử làm mới.';
}

/// Chỉ quản lý thông báo của ứng dụng này. Nội dung trên màn hình khóa
/// không chứa tên buổi tập hay thông tin sức khỏe của người dùng.
class DichVuNhacLich extends ChangeNotifier with WidgetsBindingObserver {
  DichVuNhacLich._();
  static final instance = DichVuNhacLich._();

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _khoiTaoFuture;
  Future<void> _hangDoi = Future<void>.value();
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _duLieuSub;
  bool _batDau = false;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _hanhTrinh;
  htengine.Journal? _plan;
  bool _coHT = false;
  Future<void> _capNhatHT() async {
    final uid = _uid;
    if (!_coHT || uid == null) return;
    await _khoiTao();
    if (_uid != uid) return;
    await nhac3.AndroidAlerts(owner: uid)
        .sync(_plan, nhac3.AndroidAlerts.vietnam());
  }

  int _phien = 0;
  String? _uid;
  bool _coDuLieu = false;
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _ds = [];
  Set<String> _daHen = {};
  bool daChoPhep = false;
  bool henChinhXac = false;
  String? loi;

  bool daHen(String id) => _daHen.contains(id);

  static const _chiTiet = NotificationDetails(
    android: AndroidNotificationDetails(
      'nhac_tap_luyen_v1',
      'Nhắc lịch tập',
      channelDescription: 'Lời nhắc vận động theo lịch cá nhân',
      icon: 'ic_stat_health',
      importance: Importance.high,
      priority: Priority.high,
      color: Color(0xFF167D66),
      visibility: NotificationVisibility.private,
    ),
  );

  AndroidFlutterLocalNotificationsPlugin get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()!;

  Future<void> _khoiTao() =>
      _khoiTaoFuture ??= _taoPlugin().catchError((Object e) {
        _khoiTaoFuture = null;
        throw e;
      });

  Future<void> _taoPlugin() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw StateError('Phần nhắc lịch này hiện dành cho ứng dụng Android.');
    }
    tz_data.initializeTimeZones();
    final thanhCong = await _plugin.initialize(
      onDidReceiveNotificationResponse: (r) {
        if (r.payload?.startsWith('ht3|') == true &&
            r.payload!.split('|').last == _uid) {
          nhac3.routeJourney(r.payload);
        }
      },
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_health'),
      ),
    );
    if (thanhCong == false) {
      throw StateError('Chưa khởi tạo được thông báo Android.');
    }
    await nhac3.AndroidAlerts(owner: _uid ?? "").open();
    await _android.createNotificationChannel(
      const AndroidNotificationChannel(
        'nhac_tap_luyen_v1',
        'Nhắc lịch tập',
        description: 'Lời nhắc vận động theo lịch cá nhân',
        importance: Importance.high,
      ),
    );
  }

  Future<void> _xep(Future<void> Function() viec) {
    final tiep = _hangDoi.then((_) => viec());
    _hangDoi = tiep.catchError((Object e, StackTrace st) {
      loi = loiNhacLich(e);
      debugPrint('Nhac lich: $e');
      notifyListeners();
    });
    return tiep;
  }

  void _nen(Future<void> Function() viec) {
    unawaited(_xep(viec).catchError((Object _, StackTrace _) {}));
  }

  void batDau() {
    if (_batDau) return;
    _batDau = true;
    WidgetsBinding.instance.addObserver(this);
    // Singleton sống suốt phiên chạy ứng dụng, không gắn với một màn hình.
    FirebaseAuth.instance.authStateChanges().listen(
      _doiTaiKhoan,
      onError: (Object e) {
        _doiTaiKhoan(null);
      },
    );
  }

  void _doiTaiKhoan(User? user) {
    final phien = ++_phien;
    final uid = user?.uid;
    _uid = uid;
    unawaited(_hanhTrinh?.cancel());
    _hanhTrinh = null;
    _plan = null;
    _coHT = false;
    if (uid == null) nhac3.htPayload.value = null;
    _coDuLieu = false;
    _ds = [];
    _daHen = {};
    loi = null;
    final cu = _duLieuSub;
    _duLieuSub = null;
    if (cu != null) unawaited(cu.cancel());
    notifyListeners();
    _nen(() async {
      await _khoiTao();
      if (phien != _phien) return;
      // Hủy cả lịch chờ và thông báo cũ khi đăng xuất/đổi tài khoản.
      await _plugin.cancelAll();
      if (phien == _phien) await _dongBo();
    });
    if (uid == null) return;
    _hanhTrinh = ht
        .statusFor(uid)
        .snapshots()
        .listen(
          (snap) {
            if (phien != _phien) return;
            _coHT = true;
            _plan = ht.planFrom(snap.data());
            _nen(_capNhatHT);
          },
          onError: (Object e) {
            if (phien == _phien) {
              _coHT = false;
              _plan = null;
            }
          },
        );
    _duLieuSub = danhSachNhac(uid)
        .snapshots(includeMetadataChanges: true)
        .listen(
          (snapshot) {
            if (phien != _phien) return;
            _ds = snapshot.docs;
            _coDuLieu = true;
            _nen(_dongBo);
          },
          onError: (Object e) {
            if (phien != _phien) return;
            _coDuLieu = false;
            _ds = [];
            _daHen = {};
            _nen(() async {
              await _khoiTao();
              if (phien != _phien) return;
              for (final n in await _plugin.pendingNotificationRequests()) {
                if (n.payload?.startsWith('ht3|') != true) {
                  await _plugin.cancel(id: n.id);
                }
              }
              throw e;
            });
          },
        );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _nen(_dongBo);
      _nen(_capNhatHT);
    }
  }

  Future<void> lamMoi() => _xep(_dongBo);

  Future<void> xinQuyenThongBao() => _xep(() async {
    await _khoiTao();
    await _android.requestNotificationsPermission();
    await _capNhatHT();
    await _dongBo();
  });

  Future<void> xinQuyenDungGio() => _xep(() async {
    await _khoiTao();
    await _android.requestExactAlarmsPermission();
    await _capNhatHT();
    await _dongBo();
  });

  void kiemTraChu(String uid) {
    if (FirebaseAuth.instance.currentUser?.uid != uid || _uid != uid) {
      throw StateError(
        'Phiên đăng nhập đã đổi. Hãy mở lại màn hình nhắc lịch.',
      );
    }
  }

  // ID ổn định theo cả tài khoản và bản ghi; phát hiện trùng trước khi đặt lịch.
  int _maThongBao(String uid, String id) {
    var h = 2166136261;
    for (final c in '$uid/$id'.codeUnits) {
      h = ((h ^ c) * 16777619) & 0xffffffff;
    }
    return h % 2147483646 + 1;
  }

  Future<void> _dongBo() async {
    final phien = _phien;
    await _khoiTao();
    if (phien != _phien) return;
    daChoPhep = await _android.areNotificationsEnabled() == true;
    henChinhXac = await _android.canScheduleExactNotifications() == true;
    final muiGio = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(muiGio.identifier));
    if (phien != _phien) return;
    final uid = _uid;
    if (uid == null || !_coDuLieu) {
      loi = null;
      notifyListeners();
      return;
    }
    final bayGio = DateTime.now();
    final sapToi =
        _ds.where((d) {
          final data = d.data();
          final luc = data['thoi_diem'];
          return data['dang_bat'] == true &&
              luc is Timestamp &&
              luc.toDate().isAfter(bayGio);
        }).toList()..sort(
          (a, b) => (a.data()['thoi_diem'] as Timestamp).compareTo(
            b.data()['thoi_diem'] as Timestamp,
          ),
        );
    final canHen = <int, QueryDocumentSnapshot<Map<String, dynamic>>>{};
    if (daChoPhep) {
      for (final d in sapToi.take(100)) {
        final ma = _maThongBao(uid, d.id);
        if (canHen.containsKey(ma)) {
          throw StateError(
            'Hai lịch trùng mã thông báo. Hãy xóa và tạo lại một lịch.',
          );
        }
        canHen[ma] = d;
      }
    }
    final dangCho = await _plugin.pendingNotificationRequests();
    final daCo = {for (final p in dangCho) p.id: p.payload};
    for (final p in dangCho) {
      if (phien != _phien) return;
      if (p.payload?.startsWith('ht3|') == true) {
        if (canHen.containsKey(p.id)) {
          throw StateError('Hai lịch trùng mã. Hãy tạo lại lời nhắc cá nhân.');
        }
        continue;
      }
      if (!canHen.containsKey(p.id)) await _plugin.cancel(id: p.id);
    }
    _daHen = {};
    try {
      for (final e in canHen.entries) {
        if (phien != _phien) return;
        final luc = (e.value.data()['thoi_diem'] as Timestamp).toDate();
        if (!luc.isAfter(DateTime.now())) continue;
        final minutes = e.value.data()['phut_truoc'] ?? 0;
        final payload = jsonEncode({
          'truoc': minutes,
          'chu': uid,
          'ban_ghi': e.value.id,
          'luc': luc.millisecondsSinceEpoch,
          'dung_gio': henChinhXac,
        });
        if (daCo[e.key] != payload) {
          await _plugin.zonedSchedule(
            id: e.key,
            title: minutes == 0
                ? 'Đến giờ vận động'
                : 'Còn $minutes phút đến giờ tập',
            body: 'Mở Sức khỏe và Tập luyện để xem lịch của bạn.',
            scheduledDate: tz.TZDateTime.from(luc, tz.local),
            notificationDetails: _chiTiet,
            androidScheduleMode: henChinhXac
                ? AndroidScheduleMode.exactAllowWhileIdle
                : AndroidScheduleMode.inexactAllowWhileIdle,
            payload: payload,
          );
        }
        if (phien == _phien) _daHen.add(e.value.id);
      }
      if (phien == _phien) loi = null;
    } finally {
      if (phien == _phien) notifyListeners();
    }
  }

  Future<void> tinChung(String uid, String title, String body) =>
      _xep(() async {
        await _khoiTao();
        kiemTraChu(uid);
        if (await _android.areNotificationsEnabled() != true) {
          throw StateError('Chưa bật thông báo');
        }
        await _plugin.show(
          id: 2147483646,
          title: title,
          body: body,
          notificationDetails: _chiTiet,
        );
      });
  Future<void> thongBaoThu(String uid) => _xep(() async {
    await _khoiTao();
    kiemTraChu(uid);
    if (await _android.areNotificationsEnabled() != true) {
      throw StateError('Hãy bật quyền thông báo trước khi gửi thử.');
    }
    await _plugin.show(
      id: 2147483647,
      title: 'Thông báo thử',
      body: 'Nhắc lịch tập đã có thể hiển thị thông báo trên máy này.',
      notificationDetails: _chiTiet,
    );
  });
}
