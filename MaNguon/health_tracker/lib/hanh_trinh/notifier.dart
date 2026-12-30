import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'ports.dart';
import 'engine.dart';

final htPayload = ValueNotifier<String?>(null);
bool routeJourney(String? payload) {
  if (payload == null || !payload.startsWith('ht3|')) return false;
  htPayload.value = payload;
  return true;
}

class AndroidAlerts implements Alerts {
  final String owner;
  AndroidAlerts({this.owner = ''});
  final plugin = FlutterLocalNotificationsPlugin();
  static bool ready = false;
  static Future<void> _chain = Future.value();
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static DateTime vietnam() {
    final u = DateTime.now().toUtc().add(const Duration(hours: 7));
    return DateTime(u.year, u.month, u.day, u.hour, u.minute, u.second);
  }

  Future<void> open({bool standalone = false}) async {
    if (!supported) return;
    if (!ready) {
      tzdata.initializeTimeZones();
      ready = true;
    }
    if (standalone) {
      await plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (r) {
          routeJourney(r.payload);
        },
      );
    }
    final launch = await plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      routeJourney(launch?.notificationResponse?.payload);
    }
  }

  @override
  Future<String?> sync(Journal? journal, DateTime now, {bool ask = false}) {
    if (!supported) {
      return Future.value(
        journal?.data['alerts'] == true
            ? 'Bản xem trên trình duyệt chỉ mô phỏng thông báo. Nhắc hệ thống dùng trên Android.'
            : null,
      );
    }
    final op = _chain.then((_) => _replace(journal, now, ask));
    _chain = op.then<void>((_) {}, onError: (Object _) {});
    return op;
  }

  Future<String?> _replace(Journal? j, DateTime now, bool ask) async {
    bool current() =>
        owner.isEmpty || FirebaseAuth.instance.currentUser?.uid == owner;
    if (!current()) return null;
    if (!ready) {
      tzdata.initializeTimeZones();
      ready = true;
    }
    final pending = await plugin.pendingNotificationRequests();
    final managed = pending
        .where((n) => n.payload?.startsWith('ht3|') == true)
        .toList();
    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final enabled = j != null && j.data['alerts'] == true;
    final allowed =
        enabled &&
        (ask
                ? await android?.requestNotificationsPermission()
                : await android?.areNotificationsEnabled()) ==
            true;
    final exact =
        allowed && await android?.canScheduleExactNotifications() == true;
    final zone = tz.getLocation('Asia/Ho_Chi_Minh');
    final events = allowed ? notices(j, now) : <Notice>[];
    final wanted = <int, Notice>{};
    for (final n in events) {
      final id =
          1703000000 +
          diff(n.at, DateTime(2020)) * 4 +
          ['tap', 'do', 'tuan'].indexOf(n.type);
      wanted[id] = n;
    }
    String payload(Notice n) =>
        '${n.payload}|${n.at.millisecondsSinceEpoch}|$exact|$owner';
    for (final old in managed) {
      if (!current()) return null;
      final n = wanted[old.id];
      if (n != null &&
          old.payload == payload(n) &&
          old.body == n.message &&
          old.title == n.title) {
        wanted.remove(old.id);
      } else {
        await plugin.cancel(id: old.id);
      }
    }
    if (!enabled) return null;
    if (!allowed) {
      return 'Chưa có quyền thông báo. Bật quyền trong Cài đặt Android rồi mở lại ứng dụng.';
    }
    for (final item in wanted.entries) {
      if (!current()) return null;
      final n = item.value, d = n.at;
      if (pending.any(
        (x) => x.id == item.key && x.payload?.startsWith('ht3|') != true,
      )) {
        throw StateError('Mã nhắc đã được dùng.');
      }
      final stamp = tz.TZDateTime(
        zone,
        d.year,
        d.month,
        d.day,
        d.hour,
        d.minute,
      );
      if (!stamp.isAfter(tz.TZDateTime.now(zone))) continue;
      await plugin.zonedSchedule(
        id: item.key,
        title: n.title,
        body: n.message,
        payload: payload(n),
        scheduledDate: stamp,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'ht3_hanh_trinh',
            'Hành trình tập luyện',
            importance: Importance.high,
            priority: Priority.high,
            icon: 'ic_stat_health',
            visibility: NotificationVisibility.private,
          ),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
      if (!current()) {
        await plugin.cancel(id: item.key);
        return null;
      }
    }
    return exact
        ? null
        : 'Đã đặt lịch. Android có thể báo trễ nếu chưa cấp quyền Báo thức và lời nhắc.';
  }
}
