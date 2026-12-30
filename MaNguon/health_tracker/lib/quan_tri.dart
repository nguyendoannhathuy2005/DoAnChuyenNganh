part of 'lo_trinh_tap_luyen.dart';

CollectionReference<_J> get _edits =>
    FirebaseFirestore.instance.collection('thu_vien_v2');

Stream<bool> _adminAccess(String uid) => FirebaseFirestore.instance
    .collection('quan_tri')
    .doc(uid)
    .snapshots(includeMetadataChanges: true)
    .map(
      (snap) =>
          !snap.metadata.isFromCache &&
          snap.data()?['hoat_dong'] == true &&
          FirebaseAuth.instance.currentUser?.uid == uid,
    )
    .distinct();

class MucQuanTri extends StatelessWidget {
  const MucQuanTri({super.key, required this.uid});
  final String uid;
  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
    stream: _adminAccess(uid),
    builder: (context, s) {
      if (s.data != true || s.hasError) return const SizedBox.shrink();
      return ListTile(
        leading: const Icon(Icons.admin_panel_settings_outlined, color: lime),
        title: const Text('Quản trị'),
        subtitle: const Text('Thư viện, hành trình và hệ thống'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _mo(context, _QuanTri(uid)),
      );
    },
  );
}

bool _plan(_J row) => row.containsKey('lich');

class _DanhMuc {
  final List<_J> plans;
  final Map<String, _J> exercises;
  final bool localOnly;
  _DanhMuc(this.plans, this.exercises, this.localOnly);
  bool blocked(_J row) =>
      _plan(row) &&
      (row['lich'] as List).any(
        (day) => (day['bai'] as List).any(
          (item) =>
              !exercises.containsKey(item['id']) ||
              exercises[item['id']]?['an'] == true,
        ),
      );
  bool visible(_J row) => row['an'] != true && !blocked(row);
  int affected(String id) => plans
      .where(
        (plan) => (plan['lich'] as List).any(
          (day) => (day['bai'] as List).any((ex) => ex['id'] == id),
        ),
      )
      .length;
}

Stream<_DanhMuc> _theoDoiDanhMuc() async* {
  final basePlans = (jsonDecode(
    await rootBundle.loadString('assets/ht_premium/lo_trinh.json'),
  ) as List).cast<_J>();
  final baseExercises = (jsonDecode(
    await rootBundle.loadString('assets/ht_premium/bai_tap.json'),
  ) as _J).cast<String, _J>();
  _DanhMuc merge(Map<String, _J> edits, bool local) {
    _J apply(_J original) {
      final patch = edits[original['id']];
      if (patch == null) return original;
      return {
        ...original,
        'ten': patch['ten'],
        'an': patch['an'],
        'sua_luc': patch['sua_luc'],
        if (_plan(original))
          'mo_ta': patch['noi_dung']
        else
          'buoc': [patch['noi_dung'], patch['buoc_hai']],
      };
    }

    final plans = {for (final r in basePlans) r['id'] as String: apply(r)};
    final items = baseExercises.map((k, v) => MapEntry(k, apply(v)));
    final journeys = <String, _J>{};
    for (final e in edits.entries) {
      if (!e.key.startsWith('v4_') || e.value['row'] is! Map) continue;
      final row = Map<String, dynamic>.from(e.value['row']);
      final id = row['id'];
      if (e.key != 'v4_$id') continue;
      row['_rev'] = e.value['rev'];
      switch (e.value['kind']) {
        case 'x':
          items[id] = row;
          break;
        case 'p':
          plans[id] = row;
          break;
        case 'j':
          journeys[id] = row;
          break;
      }
    }
    htmove.revisions = journeys;
    return _DanhMuc(plans.values.toList(), items, local);
  }

  try {
    await for (final snap in _edits.snapshots(includeMetadataChanges: true)) {
      yield merge({
        for (final doc in snap.docs) doc.id: doc.data(),
      }, snap.metadata.isFromCache || snap.metadata.hasPendingWrites);
    }
  } on FirebaseException {
    yield merge({}, true);
  }
}
