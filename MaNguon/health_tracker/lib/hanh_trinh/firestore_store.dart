import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'ports.dart';
import 'engine.dart';
import 'notifier.dart';

typedef Ref = DocumentReference<Data>;
typedef Records = CollectionReference<Data>;
Ref statusFor(String uid) => FirebaseFirestore.instance
    .collection('nguoi_dung')
    .doc(uid)
    .collection('trang_thai')
    .doc('tap');
Records metricsFor(String uid) => FirebaseFirestore.instance
    .collection('nguoi_dung')
    .doc(uid)
    .collection('chi_so_suc_khoe');
Journal? planFrom(Data? state) {
  final text = state?['ht3'];
  return text == null ? null : Journal(jsonDecode(text as String) as Data);
}

DateTime? metricDate(Data? d) => (d?['ngay_do'] as Timestamp?)?.toDate();
Data? importReading(String id, Data? d) {
  if (d == null ||
      d['can_nang'] is! num ||
      d['chieu_cao'] is! num ||
      metricDate(d) == null) {
    return null;
  }
  try {
    return {
      ...reading(metricDate(d)!, d['chieu_cao'], d['can_nang']),
      'ref': id,
    };
  } on ArgumentError {
    return null;
  }
}

DateTime? nextDate(Data? state, DateTime? latest) {
  final j = planFrom(state);
  if (j != null && j.nextMeasurement != null) return j.nextMeasurement;
  final stored = DateTime.tryParse(state?['ht3_do_lai'] ?? '');
  if (latest == null) return stored;
  final basedOnHistory = monthMark(latest, 1);
  return stored == null || basedOnHistory.isAfter(stored)
      ? basedOnHistory
      : stored;
}

bool mayRecord(Data? state, DateTime? latest, DateTime now) {
  if (state?['phien'] != null) return false;
  final j = planFrom(state);
  if (j != null && j.last < j.months) return j.due(now) != null;
  final next = nextDate(state, latest);
  return next == null || diff(now, next) >= 0;
}

Data stateReading(Data metric, String id, DateTime? due) => {
  'duoc_do': false,
  'da_do': true,
  'lan_do': id,
  'ht3_do_lai': key(due ?? monthMark(DateTime.parse(metric['date']), 1)),
};
Data healthRow(Data r, int milestone) => {
  'chieu_cao': r['cm'],
  'can_nang': r['kg'],
  'ngay_do': FieldValue.serverTimestamp(),
  'tao_luc': FieldValue.serverTimestamp(),
  'cap_nhat_luc': FieldValue.serverTimestamp(),
  'ghi_chu': milestone == 0 ? 'Bắt đầu hành trình' : 'Mốc tháng $milestone',
  'moc_ht3': milestone,
};

class JourneyFirestore implements Store {
  final String uid;
  JourneyFirestore(this.uid);
  Ref get ref => statusFor(uid);
  Records get metrics => metricsFor(uid);
  void verify() {
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('Đã đổi tài khoản');
    }
  }

  Future<Data?> initial() async {
    verify();
    final q = await metrics.orderBy('ngay_do', descending: true).limit(1).get();
    verify();
    if (q.docs.isEmpty) return null;
    final first = q.docs.first;
    final initial = importReading(first.id, first.data());
    if (initial == null) {
      throw StateError(
        'Hãy chỉnh lại chiều cao hoặc cân nặng trong mục Thống kê.',
      );
    }
    return initial;
  }

  @override
  Future<Data?> load() async {
    verify();
    final doc = await ref.get();
    verify();
    return planFrom(doc.data())?.data;
  }

  @override
  Future<void> save(Data next, int previous, {bool archive = false}) async {
    verify();
    final fresh = metrics.doc();
    final created = previous == 0;
    final candidate = Journal(next);
    final firstId = candidate.readings['0']['ref'] as String?;
    if (created && firstId == null && await initial() != null) {
      throw RevisionConflict();
    }
    final written = await FirebaseFirestore.instance.runTransaction<Data>((
      tx,
    ) async {
      verify();
      final s = (await tx.get(ref)).data();
      final old = planFrom(s), j = Journal(clone(next));
      if ((old?.data['rev'] ?? 0) != previous) throw RevisionConflict();
      final now = AndroidAlerts.vietnam();
      final changes = <String, dynamic>{};
      if ((created || archive) && firstId != null) {
        final existing = (await tx.get(metrics.doc(firstId))).data();
        final baseline = importReading(firstId, existing);
        if (baseline == null ||
            baseline['kg'] != j.latest['kg'] ||
            baseline['cm'] != j.latest['cm']) {
          throw RevisionConflict();
        }
        j.readings['0'] = baseline;
      }
      if (archive && old != null) {
        if (firstId != old.latest['ref'] ||
            (old.logs.containsKey(key(now)) && diff(j.start, now) <= 0)) {
          throw RevisionConflict();
        }
        changes['ht3_da_qua'] = FieldValue.arrayUnion([
          {
            'goal': old.goal.id,
            'start': key(old.start),
            'end': key(old.end),
            'archived': key(now),
            'seconds': old.seconds,
            'done': old.complete,
            'total': old.total,
            'weeks': old.activeWeeks,
            'logs': jsonEncode(old.logs),
          },
        ]);
      }
      final newMeasurement =
          ((created || archive) && firstId == null) ||
          (!archive && old != null && j.last > old.last);
      if (newMeasurement) {
        if (!mayRecord(s, null, now) ||
            j.latest['date'] != key(now) ||
            (!archive && old != null && old.due(now) != j.last)) {
          throw RevisionConflict();
        }
        j.latest['ref'] = fresh.id;
        tx.set(fresh, healthRow(j.latest, j.last));
        changes.addAll(stateReading(j.latest, fresh.id, j.nextMeasurement));
      }
      if (!archive &&
          old != null &&
          j.logs.length > old.logs.length &&
          s?['phien'] != null) {
        throw StateError('Đang có buổi tập khác.');
      }
      changes['ht3'] = jsonEncode(j.data);
      tx.set(ref, changes, SetOptions(merge: true));
      return j.data;
    });
    next
      ..clear()
      ..addAll(written);
  }
}

// Điểm ghi dùng chung cho màn hình Thống kê. Giao dịch ngăn ghi trùng từ hai thiết bị.
Future<void> addMetric(Records list, Data input) async {
  final uid = list.parent!.id,
      state = statusFor(list.parent!.id),
      record = list.doc();
  final latest =
      (await list
              .orderBy('ngay_do', descending: true)
              .limit(1)
              .get(const GetOptions(source: Source.server)))
          .docs
          .firstOrNull;
  await list.firestore.runTransaction<void>((tx) async {
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('Tài khoản đã đổi.');
    }
    final s = (await tx.get(state)).data(), now = AndroidAlerts.vietnam();
    if (!mayRecord(s, metricDate(latest?.data()), now)) {
      throw StateError('Chưa đến mốc đo tiếp theo hoặc còn buổi tập đang mở.');
    }
    final j = planFrom(s);
    final r = {
      ...reading(now, input['chieu_cao'], input['can_nang']),
      'ref': record.id,
    };
    final n = j?.due(now);
    if (n != null) {
      j!.readings['$n'] = r;
      j.data['rev'] = (j.data['rev'] as int) + 1;
    }
    tx.set(record, {
      ...input,
      'ngay_do': FieldValue.serverTimestamp(),
      'moc_ht3': ?n,
    });
    tx.set(state, {
      ...stateReading(r, record.id, j?.nextMeasurement),
      if (n != null) 'ht3': jsonEncode(j!.data),
    }, SetOptions(merge: true));
  });
}

// Sửa/xóa bản ghi lịch sử không mở lượt đo mới và không thay đổi mốc kế tiếp.
Future<void> changeMetric(Ref doc, Data? input) async {
  final uid = doc.parent.parent!.id;
  final state = statusFor(uid);
  await doc.firestore.runTransaction<void>((tx) async {
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('Tài khoản đã đổi.');
    }
    final s = (await tx.get(state)).data(), prev = (await tx.get(doc)).data();
    if (prev == null) throw StateError('Bản ghi đã bị xóa.');
    final j = planFrom(s);
    bool changed = false;
    if (j != null) {
      for (final k in j.readings.keys.toList()) {
        final old = j.readings[k] as Data;
        if (old['ref'] != doc.id) continue;
        j.readings[k] = input == null
            ? {'date': old['date'], 'deleted': true}
            : {
                ...reading(
                  DateTime.parse(old['date']),
                  input['chieu_cao'],
                  input['can_nang'],
                ),
                'ref': doc.id,
              };
        changed = true;
      }
      if (changed) j.data['rev'] = (j.data['rev'] as int) + 1;
    }
    if (input == null) {
      tx.delete(doc);
    } else {
      tx.update(doc, {...input, if (changed) 'ngay_do': prev['ngay_do']});
    }
    tx.set(state, {
      'da_do': true,
      if (changed) 'ht3': jsonEncode(j!.data),
      if (s?['ht3_do_lai'] == null &&
          (s?['lan_do'] == doc.id || s?['lan_do'] == null))
        'ht3_do_lai': key(
          monthMark(metricDate(prev) ?? AndroidAlerts.vietnam(), 1),
        ),
    }, SetOptions(merge: true));
  });
}
