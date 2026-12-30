import 'hanh_trinh/firestore_store.dart' as ht;
import 'phong_cach.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

typedef RefTap = DocumentReference<Map<String, dynamic>>;
RefTap trangThaiTap(String uid) => FirebaseFirestore.instance
    .collection('nguoi_dung')
    .doc(uid)
    .collection('trang_thai')
    .doc('tap');

String dongHo(int s) {
  String hai(int v) => v.toString().padLeft(2, '0');
  return '${hai(s ~/ 3600)}:${hai(s ~/ 60 % 60)}:${hai(s % 60)}';
}

int giay(Map<String, dynamic> d, String key) => (d[key] as int?) ?? 0;

int congGio(int old, DateTime start, DateTime end) {
  final elapsed = end.difference(start).inSeconds;
  if (elapsed < 1) {
    throw StateError('Hãy chờ ít nhất 1 giây và kiểm tra giờ thiết bị.');
  }
  return old + elapsed;
}

Future<int> doiPhien(
  RefTap plan,
  RefTap session,
  bool stop, {
  Timestamp? expected,
}) async {
  final state = trangThaiTap(plan.parent.parent!.id);
  final now = DateTime.now();
  return plan.firestore.runTransaction<int>((tx) async {
    final p = (await tx.get(plan)).data();
    final b = (await tx.get(session)).data();
    final s = (await tx.get(state)).data();
    if (p == null || b == null) throw StateError('Không tìm thấy buổi tập.');
    final goal = giay(p, 'muc_tieu_giay');
    final stamp = FieldValue.serverTimestamp();
    if (!stop) {
      if (s?['phien'] != null || p['dang_tap'] != null) {
        throw StateError('Hãy dừng buổi đang chạy trước khi tập buổi khác.');
      }
      if (p['tam_dung'] == true || p['dat_muc_tieu'] == true || goal <= 0) {
        throw StateError('Hãy kiểm tra mục tiêu và trạng thái lộ trình.');
      }
      if ((p['ngay_bat_dau'] as Timestamp).toDate().isAfter(now)) {
        throw StateError('Chưa đến ngày bắt đầu lộ trình.');
      }
      tx.set(state, {'phien': session.path}, SetOptions(merge: true));
      tx.update(plan, {
        'dang_tap': session.id,
        'nghi_den': null,
        'so_hiep': {},
        'vi_tri': 0,
        'nghi_luc': null,
        'ms_nghi': 0,
        'moc_dat': null,
        'bat_dau_luc': stamp,
        'cap_nhat_luc': stamp,
      });
      return 0;
    }
    if (expected == null ||
        p['bat_dau_luc'] != expected ||
        s?['phien'] != session.path ||
        p['dang_tap'] != session.id) {
      throw StateError('Buổi tập đã dừng hoặc đã thay đổi.');
    }
    final start = (p['bat_dau_luc'] as Timestamp).toDate();
    final old = giay(p, 'tong_giay');
    final end = (p['nghi_luc'] as Timestamp?)?.toDate() ?? now;
    final total = congGio(
      old,
      start.add(Duration(milliseconds: giay(p, 'ms_nghi'))),
      end,
    );
    final hit =
        (p['moc_dat'] as Timestamp?)?.toDate() ??
        start.add(
          Duration(seconds: goal - old, milliseconds: giay(p, 'ms_nghi')),
        );
    final elapsed = total - old;
    final deadline = (p['han_tap'] as Timestamp).toDate();
    final reached = total >= goal;
    tx.update(plan, {
      'dang_tap': null,
      'nghi_den': null,
      'nghi_luc': null,
      'ms_nghi': 0,
      'moc_dat': null,
      'bat_dau_luc': null,
      'tong_giay': total,
      'dat_muc_tieu': reached,
      'cap_nhat_luc': stamp,
      if (reached) 'dat_luc': Timestamp.fromDate(hit),
      if (reached) 'dung_han': hit.compareTo(deadline) <= 0,
    });
    tx.update(session, {
      if (b['bai_tap'] is List)
        'so_bai_xong': soBaiXong(p, b['bai_tap'] as List),
      'giay_thuc_te': giay(b, 'giay_thuc_te') + elapsed,
      'lan_cuoi_giay': elapsed,
      'hoan_thanh': true,
      'hoan_thanh_luc': stamp,
      'cap_nhat_luc': stamp,
    });
    tx.set(state, {
      'phien': null,
      'duoc_do': false,
      'ket_thuc_luc': stamp,
      'buoi_vua_tap': session.path,
    }, SetOptions(merge: true));
    return elapsed;
  });
}

Future<void> luuLanDo(
  CollectionReference<Map<String, dynamic>> ds,
  Map<String, dynamic> data,
) => ht.addMetric(ds, data);

DateTime themThang(DateTime start, int months) {
  final last = DateTime(start.year, start.month + months + 1, 0).day;
  return DateTime(
    start.year,
    start.month + months,
    start.day > last ? last : start.day,
  );
}

class MucTieuGio extends StatelessWidget {
  const MucTieuGio(this.plan, this.data, {super.key});
  final RefTap plan;
  final Map<String, dynamic> data;

  Future<void> _chon(BuildContext context) async {
    var hours = giay(data, 'muc_tieu_giay') / 3600;
    var text = hours == 0 ? '100' : hours.toString();
    var months = (data['so_thang'] as int?) ?? 1;
    final key = GlobalKey<FormState>();
    final start = (data['ngay_bat_dau'] as Timestamp).toDate();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Mục tiêu tập luyện'),
        content: SingleChildScrollView(
          child: Form(
            key: key,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Tính từ ${start.day}/${start.month}/${start.year}'),
                TextFormField(
                  initialValue: text,
                  decoration: const InputDecoration(labelText: 'Tổng số giờ'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (v) {
                    hours =
                        double.tryParse((v ?? '').replaceAll(',', '.')) ?? 0;
                    return hours.isFinite && hours >= 0.001 && hours <= 100000
                        ? null
                        : 'Nhập từ 0,001 đến 100000 giờ';
                  },
                ),
                TextFormField(
                  initialValue: '$months',
                  decoration: const InputDecoration(labelText: 'Số tháng'),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    months = int.tryParse(v ?? '') ?? 0;
                    return months > 0 && months <= 120
                        ? null
                        : 'Nhập từ 1 đến 120 tháng';
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) Navigator.pop(c, true);
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await plan.firestore.runTransaction<void>((tx) async {
        final p = (await tx.get(plan)).data()!;
        final goal = (hours * 3600).round();
        if (p['dang_tap'] != null ||
            p['dat_muc_tieu'] == true ||
            goal <= giay(p, 'tong_giay')) {
          throw StateError(
            'Dừng buổi tập và chọn mục tiêu cao hơn số giờ đã tập.',
          );
        }
        final from = (p['ngay_bat_dau'] as Timestamp).toDate();
        tx.update(plan, {
          'muc_tieu_giay': goal,
          'so_thang': months,
          'han_tap': Timestamp.fromDate(themThang(from, months)),
          'cap_nhat_luc': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is StateError
                  ? e.message
                  : 'Không lưu được mục tiêu. Kiểm tra mạng và quyền truy cập.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final goal = giay(data, 'muc_tieu_giay');
    final start = (data['bat_dau_luc'] as Timestamp?)?.toDate();
    final end = (data['han_tap'] as Timestamp?)?.toDate();
    final done = data['dat_muc_tieu'] == true;
    return StreamBuilder<int>(
      stream: start == null
          ? null
          : Stream<int>.periodic(const Duration(seconds: 1), (i) => i),
      builder: (context, _) {
        final now = DateTime.now();
        final running = giayDangTap(data, now);
        final total = giay(data, 'tong_giay') + running;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (goal > 0 && end != null) ...[
                  Row(
                    children: [
                      Vong(
                        total / goal,
                        '${(total * 100 / goal).floor()}%',
                        size: 64,
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Đã tích lũy', style: nho),
                            Text(dongHo(total), style: dam),
                            Text('Mục tiêu ${dongHo(goal)}', style: nho),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    value: (total / goal).clamp(0.0, 1.0).toDouble(),
                    minHeight: 8,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${data["so_thang"]} tháng · Hạn 00:00 ngày ${end.day}/${end.month}/${end.year}',
                  ),
                  if (start != null)
                    Text(
                      '${data["nghi_luc"] == null ? "Đang tập" : "Đang nghỉ"} · ${dongHo(running)}',
                    ),
                  Text(
                    done
                        ? (data['dung_han'] == true
                              ? 'Hoàn thành đúng hạn'
                              : 'Hoàn thành sau hạn')
                        : total >= goal
                        ? 'Đã đủ giờ. Bấm Dừng để lưu cả phần tập thêm.'
                        : '${now.isAfter(end) ? "Quá hạn · " : ""}Còn ${dongHo(goal - total)}',
                  ),
                ],
                if (!done && start == null)
                  OutlinedButton(
                    onPressed: () => _chon(context),
                    child: Text(
                      goal == 0
                          ? 'Đặt mục tiêu giờ tập'
                          : 'Sửa mục tiêu giờ tập',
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

int giayDangTap(Map<String, dynamic> d, DateTime now) {
  final start = (d['bat_dau_luc'] as Timestamp?)?.toDate();
  if (start == null) return 0;
  final end = (d['nghi_luc'] as Timestamp?)?.toDate() ?? now;
  final ms = end.difference(start).inMilliseconds - giay(d, 'ms_nghi');
  return ms > 0 ? ms ~/ 1000 : 0;
}

Future<void> doiNghi(
  RefTap plan,
  RefTap session,
  Timestamp start,
  bool resume,
) async {
  final now = DateTime.now();
  await plan.firestore.runTransaction<void>((tx) async {
    final p = (await tx.get(plan)).data();
    if (p == null ||
        p['dang_tap'] != session.id ||
        p['bat_dau_luc'] != start ||
        (p['nghi_luc'] != null) != resume) {
      throw StateError('Trạng thái đã thay đổi. Hãy mở lại buổi tập.');
    }
    if (resume) {
      final diff = now
          .difference((p['nghi_luc'] as Timestamp).toDate())
          .inMilliseconds;
      if (diff < 0) throw StateError('Hãy kiểm tra giờ trên thiết bị.');
      tx.update(plan, {
        'nghi_luc': null,
        'nghi_den': null,
        'ms_nghi': giay(p, 'ms_nghi') + diff,
        'cap_nhat_luc': FieldValue.serverTimestamp(),
      });
    } else {
      final left = giay(p, 'muc_tieu_giay') - giay(p, 'tong_giay');
      tx.update(plan, {
        'nghi_luc': Timestamp.fromDate(now),
        'cap_nhat_luc': FieldValue.serverTimestamp(),
        if (p['moc_dat'] == null && giayDangTap(p, now) >= left)
          'moc_dat': Timestamp.fromDate(
            start.toDate().add(
              Duration(seconds: left, milliseconds: giay(p, 'ms_nghi')),
            ),
          ),
      });
    }
  });
}

int soBaiXong(Map<String, dynamic> plan, List bai) {
  final done = plan['so_hiep'] as Map? ?? {};
  int n = 0;
  for (int i = 0; i < bai.length; i++) {
    if (bai[i] is Map && (done['$i'] ?? 0) >= (bai[i]['hiep'] ?? 1)) n++;
  }
  return n;
}
