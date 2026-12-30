part of 'lo_trinh_tap_luyen.dart';

String? _clip(_J row) =>
    row['video'] is String && row['video'].startsWith('https://')
    ? row['video']
    : null;
bool _noVideo(_J r) =>
    _clip(r) == null &&
    !_nguonPhim.containsKey(r['id']) &&
    !videoTrucTuyen.containsKey(r['id']);
const _sections = {
  'x': 'Bài tập',
  'p': 'Lộ trình mẫu',
  'j': 'Hành trình',
  'users': 'Tài khoản',
  'stats': 'Thống kê',
  'news': 'Thông báo',
  'audit': 'Nhật ký',
};
const _spacing = EdgeInsets.fromLTRB(16, 14, 16, 44);
String _when(dynamic t) => t == null
    ? '—'
    : DateTime.fromMillisecondsSinceEpoch(t)
          .toLocal()
          .toString()
          .substring(0, 16);
Future<_J> _callAdmin(String uid, String op, [_J args = const {}]) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null || user.uid != uid) throw 'Phiên đăng nhập đã thay đổi.';
  const pin = String.fromEnvironment('ADMIN_CERT');
  if (pin.isEmpty) {
    throw 'Quản trị cần kết nối máy tính. Hãy chạy Mo_Admin.ps1.';
  }
  final client =
      HttpClient(
          context: SecurityContext(withTrustedRoots: false)
            ..setTrustedCertificatesBytes(
              utf8.encode(
                '-----BEGIN CERTIFICATE-----\n$pin\n-----END CERTIFICATE-----\n',
              ),
            ),
        )
        ..connectionTimeout = const Duration(seconds: 8)
        ..findProxy = (_) => 'DIRECT';
  try {
    final token = await user.getIdToken();
    final req = await client.postUrl(Uri.https('127.0.0.1:18743', '/adminV4'));
    req.followRedirects = false;
    req.headers.set('Authorization', 'Bearer $token');
    req.headers.set('Content-Type', 'application/json');
    req.add(utf8.encode(jsonEncode({'op': op, ...args})));
    final res = await req.close().timeout(const Duration(seconds: 65));
    final data = jsonDecode(
      await res
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 20)),
    ) as _J;
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw 'Hãy đăng nhập lại.';
    }
    if (res.statusCode != 200) throw data['error'] ?? 'Không thể thực hiện.';
    return data;
  } on String {
    rethrow;
  } catch (_) {
    throw 'Không kết nối được adminV4. Kiểm tra cửa sổ máy chủ trên laptop và kết nối ADB. Tải lại dữ liệu trước khi thử lại.';
  } finally {
    client.close(force: true);
  }
}

Future<bool> _ask4(BuildContext c, String label, String message) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(label),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    ) ??
    false;
void _toast4(BuildContext c, Object m) {
  if (c.mounted) {
    ScaffoldMessenger.of(c)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$m')));
  }
}

List<_J> _journeys4() {
  final all = {
    for (final g in htmove.goals)
      g.id: <String, dynamic>{
        'id': g.id,
        'ten': g.name,
        'mo_ta': g.description,
        'pattern': g.pattern,
        'accent': g.accent,
        'months': g.months,
        'phases': List.filled(5, ''),
        'cadence': 1,
        'links': [],
        'band': -1,
        'an': false,
      },
    ...htmove.revisions,
  };
  return all.values.toList();
}

class _QuanTri extends StatefulWidget {
  const _QuanTri(this.uid);
  final String uid;
  @override
  State<_QuanTri> createState() => _AdminHome();
}

class _AdminHome extends State<_QuanTri> {
  late final access = _adminAccess(widget.uid);
  late final stream = _theoDoiDanhMuc();
  String section = '', q = '', filter = 'Tất cả';
  void choose(String s, [String f = 'Tất cả']) => setState(() {
    section = s;
    filter = f;
    q = '';
  });
  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
    stream: access,
    builder: (c, a) {
      if (a.data != true || a.hasError) {
        return Scaffold(
          appBar: AppBar(),
          body: Center(
            child: Text(
              a.hasData
                  ? 'Cần quyền quản trị và kết nối mạng.'
                  : 'Đang kiểm tra quyền…',
            ),
          ),
        );
      }
      return StreamBuilder<_DanhMuc>(
        stream: stream,
        builder: (c, s) {
          if (!s.hasData) {
            return Scaffold(
              appBar: AppBar(),
              body: Center(
                child: Text(
                  s.hasError ? 'Không đọc được thư viện.' : 'Đang tải…',
                ),
              ),
            );
          }
          final db = s.requireData;
          final rows = {
            'x': db.exercises.values.toList(),
            'p': db.plans,
            'j': _journeys4(),
          };
          final missing = rows['x']!.where(_noVideo).length;
          final list = rows[section] ?? [];
          final hits = list
              .where(
                (r) =>
                    _gon(
                      '${r["ten"]} ${r["id"]} ${r["nhom"] ?? ""} ${r["chinh"] ?? ""}',
                    ).contains(q) &&
                    (filter == 'Tất cả' ||
                        filter == 'Thiếu video' && _noVideo(r) ||
                        filter == 'Đang hiện' && db.visible(r) ||
                        filter == 'Đã ẩn' && !db.visible(r)),
              )
              .toList();
          void edit(_J? r) => _mo(c, _Editor4(widget.uid, section, db, r));
          return PopScope(
            canPop: section == '',
            onPopInvokedWithResult: (done, _) {
              if (!done) choose('');
            },
            child: Scaffold(
              appBar: AppBar(
                title: Text(_sections[section] ?? 'Quản trị'),
                leading: section == ''
                    ? null
                    : BackButton(onPressed: () => choose('')),
              ),
              body: SafeArea(
                child: section == ''
                    ? ListView(
                        padding: _spacing,
                        children: [
                          Text('Thư viện', style: dam.copyWith(fontSize: 24)),
                          if (db.localOnly)
                            const Text('Dữ liệu trên máy • Chờ kết nối để sửa'),
                          for (final k in rows.keys)
                            Card(
                              child: ListTile(
                                leading: Icon(
                                  {
                                    'x': Icons.fitness_center,
                                    'p': Icons.calendar_month,
                                    'j': Icons.route,
                                  }[k],
                                  color: lime,
                                ),
                                title: Text(_sections[k]!),
                                subtitle: Text(
                                  '${rows[k]!.where(db.visible).length} đang hiện / ${rows[k]!.length}',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => choose(k),
                              ),
                            ),
                          TextButton.icon(
                            onPressed: () => choose('x', 'Thiếu video'),
                            icon: const Icon(Icons.video_library_outlined),
                            label: Text('$missing bài chưa gắn video'),
                          ),
                          cach,
                          const Text('Hệ thống', style: dam),
                          for (final k in ['stats', 'users', 'news', 'audit'])
                            ListTile(
                              leading: Icon(
                                {
                                  'stats': Icons.bar_chart,
                                  'users': Icons.group_outlined,
                                  'news': Icons.campaign_outlined,
                                  'audit': Icons.history,
                                }[k],
                                color: lime,
                              ),
                              title: Text(_sections[k]!),
                              subtitle: k == 'users'
                                  ? const Text('Chỉ chủ quản trị')
                                  : null,
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _mo(c, _System4(widget.uid, k, db)),
                            ),
                        ],
                      )
                    : Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: TextField(
                              decoration: const InputDecoration(
                                hintText: 'Tìm theo tên, mã hoặc nhóm',
                                prefixIcon: Icon(Icons.search),
                              ),
                              onChanged: (v) => setState(() => q = _gon(v)),
                            ),
                          ),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                for (final f in [
                                  'Tất cả',
                                  'Đang hiện',
                                  'Đã ẩn',
                                  if (section == 'x') 'Thiếu video',
                                ])
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ChoiceChip(
                                      label: Text(f),
                                      selected: f == filter,
                                      onSelected: (_) =>
                                          setState(() => filter = f),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: hits.isEmpty
                                ? const Center(child: Text('Không có kết quả'))
                                : ListView.builder(
                                    itemCount: hits.length,
                                    itemBuilder: (_, i) {
                                      final r = hits[i];
                                      return ListTile(
                                        leading: section == 'j'
                                            ? const Icon(
                                                Icons.route,
                                                color: lime,
                                              )
                                            : ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                child: _anh(
                                                  section == 'p'
                                                      ? r['anh']
                                                      : r['anh'][0],
                                                  cao: 48,
                                                  rong: 60,
                                                ),
                                              ),
                                        title: Text(r['ten']),
                                        subtitle: Text(
                                          '${r["id"]} · ${db.blocked(r)
                                              ? "Có bài đang ẩn"
                                              : r["an"] == true
                                              ? "Đã ẩn"
                                              : "Đang hiện"}${section == "x" && _noVideo(r) ? " · Thiếu video" : ""}',
                                        ),
                                        trailing: const Icon(
                                          Icons.edit_outlined,
                                        ),
                                        onTap: db.localOnly
                                            ? null
                                            : () => edit(r),
                                      );
                                    },
                                  ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: FilledButton.icon(
                              onPressed: db.localOnly ? null : () => edit(null),
                              icon: const Icon(Icons.add),
                              label: Text(
                                db.localOnly
                                    ? 'Chờ kết nối'
                                    : 'Thêm mới • ${hits.length} kết quả',
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          );
        },
      );
    },
  );
}

class _System4 extends StatefulWidget {
  const _System4(this.uid, this.kind, this.db);
  final String uid, kind;
  final _DanhMuc db;
  @override
  State<_System4> createState() => _SystemState4();
}

class _SystemState4 extends State<_System4> {
  _J? data;
  String error = '', q = '', title = '', body = '';
  bool busy = false;
  late final access = _adminAccess(widget.uid);
  String get k => widget.kind;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load([String? op, _J args = const {}]) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      if (op != null) {
        await _callAdmin(widget.uid, op, args);
        if (mounted) _toast4(context, 'Đã cập nhật');
      }
      final result = await _callAdmin(widget.uid, k);
      if (mounted) setState(() => data = result);
    } catch (e) {
      if (mounted) {
        setState(() {
          data = null;
          error = '$e';
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> change(String label, String desc, String op, _J args) async {
    if (await _ask4(context, label, desc) && mounted) await load(op, args);
  }

  List<Widget> chart(String heading, Map m) {
    final max = m.values.fold<int>(1, (a, b) => a > b ? a : b);
    return [
      cach,
      Text(heading, style: dam),
      if (m.isEmpty) const Text('Chưa có dữ liệu'),
      for (final item in m.entries) ...[
        cach,
        Text('${item.key}   ·   ${item.value}'),
        const SizedBox(height: 5),
        LinearProgressIndicator(
          value: item.value / max,
          minHeight: 7,
          color: lime,
          borderRadius: BorderRadius.circular(8),
        ),
      ],
      cach,
    ];
  }

  List<Widget> content(_J d) {
    if (k == 'stats') {
      final names = {
        for (final r in [...widget.db.plans, ...widget.db.exercises.values])
          r['id']: r['ten'],
      };
      Map named(Map m) => {
        for (final e in m.entries)
          '${names[e.key] ?? "Khác"} (${e.key})': e.value,
      };
      return [
        Text('${d["users"]} tài khoản • ${d["disabled"]} đã khóa', style: dam),
        Text(
          '${d["completed"]} buổi hoàn thành • ${d["journeys"]} hồ sơ có hành trình',
        ),
        ...chart('Đăng ký theo tháng', d['signup']),
        ...chart('Buổi hoàn thành theo tháng', d['monthly']),
        ...chart('Top 5 mẫu theo lượt sao chép', named(d['plans'])),
        ...chart(
          'Top 5 bài trong buổi cá nhân đã hoàn thành',
          named(d['exercises']),
        ),
        Text(d['scope'], style: nho),
      ];
    }
    if (k == 'news') {
      return [
        const Text('Bản tin chung', style: dam),
        Text(
          d['active'] == true
              ? 'Đến ${_when(d["expires"])}\n${d["title"]}\n${d["body"]}'
              : 'Chưa có bản tin đang phát.',
        ),
        if (d['active'] == true)
          TextButton(
            onPressed: () => change(
              'Thu hồi',
              'Dừng phát cho người chưa nhận?',
              'publish',
              {'active': false},
            ),
            child: const Text('Thu hồi'),
          ),
        cach,
        const Text(
          'Gửi khi ứng dụng kết nối, trong 7 ngày. Tin mới thay thế tin trước. Không đưa dữ liệu cá nhân vào bản tin.',
          style: nho,
        ),
        cach,
        TextField(
          maxLength: 70,
          decoration: const InputDecoration(labelText: 'Tiêu đề'),
          onChanged: (v) => title = v.trim(),
        ),
        TextField(
          maxLength: 240,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Nội dung'),
          onChanged: (v) => body = v.trim(),
        ),
        FilledButton(
          onPressed: () => change(
            'Gửi đến mọi tài khoản',
            '$title\n$body',
            'publish',
            {'active': true, 'title': title, 'body': body},
          ),
          child: const Text('Xem lại và phát tin'),
        ),
      ];
    }
    if (k == 'audit') {
      return [
        const Text('100 thao tác mới nhất', style: nho),
        for (final a in d['items'])
          Card(
            child: ListTile(
              title: Text(a['action']),
              subtitle: SelectableText(
                '${_when(a["time"])}\nNgười thực hiện: ${a["actor"]}\nĐối tượng: ${a["target"]}',
              ),
            ),
          ),
      ];
    }
    final users = (d['items'] as List)
        .where(
          (u) => _gon('${u["email"]} ${u["name"]} ${u["uid"]}').contains(q),
        )
        .toList();
    return [
      TextField(
        decoration: const InputDecoration(hintText: 'Tên, email hoặc UID'),
        onChanged: (v) => setState(() => q = _gon(v)),
      ),
      cach,
      Text('${users.length} tài khoản'),
      for (final u in users)
        Card(
          child: ExpansionTile(
            title: Text(u['email'] ?? u['uid']),
            subtitle: Text(
              '${u["name"] ?? ""} · ${u["owner"]
                  ? "Chủ quản trị"
                  : u["admin"]
                  ? "Quản trị viên"
                  : "Người dùng"}${u["disabled"] ? " · Đã khóa" : ""}',
            ),
            children: [
              SelectableText(
                'UID: ${u["uid"]}\nTạo ngày ${_when(u["created"])}',
              ),
              if (!u['owner'])
                for (final f in ['admin', 'disabled'])
                  Builder(
                    builder: (_) {
                      final label = f == 'admin'
                          ? (u[f] ? 'Thu hồi quyền' : 'Cấp quyền quản trị')
                          : (u[f] ? 'Mở khóa' : 'Khóa tài khoản');
                      return TextButton(
                        onPressed: () => change(
                          label,
                          '${u["email"] ?? u["uid"]}\n$label?',
                          f,
                          {'target': u['uid'], 'value': !u[f]},
                        ),
                        child: Text(label),
                      );
                    },
                  ),
            ],
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
    stream: access,
    builder: (_, a) => Scaffold(
      appBar: AppBar(
        title: Text(_sections[k]!),
        actions: [
          IconButton(
            onPressed: busy ? null : () => load(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: a.data != true || a.hasError
            ? const Center(child: Text('Đang xác minh quyền…'))
            : ListView(
                padding: _spacing,
                children: [
                  if (busy) const LinearProgressIndicator(),
                  if (error != '') Text(error),
                  if (data != null)
                    AbsorbPointer(
                      absorbing: busy,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: content(data!),
                      ),
                    ),
                ],
              ),
      ),
    ),
  );
}

class _Editor4 extends StatefulWidget {
  const _Editor4(this.uid, this.k, this.db, this.old);
  final String uid, k;
  final _DanhMuc db;
  final _J? old;
  @override
  State<_Editor4> createState() => _Form4();
}

class _Form4 extends State<_Editor4> {
  String get k => widget.k;
  bool get fresh => widget.old == null;
  late final _J d;
  late final access = _adminAccess(widget.uid);
  bool busy = false;
  int day = 0;
  Object rev = 0;
  final form = GlobalKey<FormState>();
  List get days => d['lich'];
  @override
  void initState() {
    super.initState();
    d = widget.old == null
        ? {
            'id': '${k}_${_edits.doc().id}',
            'ten': '',
            'an': false,
            ...switch (k) {
              'p' => <String, dynamic>{
                'lich': [],
                'ngay': 14,
                'phut': 15,
                'do_kho': 'Người mới',
                'dia_diem': 'Tại nhà',
                'nguon': [],
              },
              'x' => <String, dynamic>{
                'do_kho': 'Người mới',
                'anh': ['', ''],
                'buoc': ['', ''],
                'lan': 0,
                'giay': 20,
                'hiep': 1,
                'nghi': 45,
              },
              _ => <String, dynamic>{
                'phases': List.filled(5, ''),
                'months': 3,
                'band': -1,
                'cadence': 1,
                'links': [],
                'pattern': 'walk easy legs move',
                'accent': 'march heel',
              },
            },
          }
        : jsonDecode(jsonEncode({...widget.old!}..remove('sua_luc')));
    rev = d.remove('_rev') ?? 0;
    d['an'] ??= false;
  }

  Widget field(
    String key,
    String label, {
    int lines = 1,
    bool optional = false,
    int? min,
    int max = 800,
    bool many = false,
    int? at,
  }) {
    final value = at != null ? d[key][at] : d[key];
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextFormField(
        key: ValueKey('$key-$at'),
        initialValue: value is List
            ? value.join(key == 'nguon' ? '\n' : ', ')
            : value?.toString() ?? '',
        minLines: lines,
        maxLines: lines + 1,
        keyboardType: min != null
            ? TextInputType.number
            : TextInputType.multiline,
        decoration: InputDecoration(labelText: label, alignLabelWithHint: true),
        validator: (v) {
          final t = v!.trim();
          if (t.isEmpty && !optional) return 'Vui lòng nhập $label';
          if (min != null) {
            final n = int.tryParse(t);
            if (n == null || n < min || n > max) {
              return 'Nhập số nguyên $min–$max';
            }
          } else if (t.length > max) {
            return 'Tối đa $max ký tự';
          }
          return null;
        },
        onChanged: (v) {
          final t = v.trim();
          if (at != null) {
            d[key][at] = t;
          } else if (many) {
            d[key] = t
                .split(key == 'nguon' ? '\n' : ',')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList();
          } else {
            d[key] = min == null ? t : int.tryParse(t) ?? 0;
          }
        },
      ),
    );
  }

  Widget pick(
    String label,
    dynamic current,
    Map entries,
    ValueChanged<dynamic> change,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: DropdownButtonFormField<dynamic>(
      isExpanded: true,
      initialValue: current,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final e in entries.entries)
          DropdownMenuItem(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => setState(() => change(v)),
    ),
  );
  Widget options(String key, String label, List values) =>
      pick(label, d[key], {for (final v in values) v: '$v'}, (v) => d[key] = v);
  Future<_J?> choose(List<_J> choices) async {
    String search = '';
    return showModalBottomSheet<_J>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => StatefulBuilder(
        builder: (c, update) {
          final list = choices
              .where((r) => _gon('${r["ten"]} ${r["id"]}').contains(search))
              .toList();
          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              22,
              16,
              MediaQuery.viewInsetsOf(c).bottom,
            ),
            child: SizedBox(
              height: 480,
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Tìm theo tên hoặc mã',
                    ),
                    onChanged: (v) => update(() => search = _gon(v)),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (_, i) => ListTile(
                        title: Text(list[i]['ten']),
                        subtitle: Text(list[i]['id']),
                        onTap: () => Navigator.pop(c, list[i]),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> schedule() {
    final n = (d['ngay'] as int).clamp(1, 90);
    day = day.clamp(0, n - 1);
    final current = days.where((r) => r['ngay'] == day).firstOrNull;
    final List items = current?['bai'] ?? [];
    return [
      const Text('Lịch từng ngày', style: dam),
      Text(
        '${days.length} buổi • Ngày trống là ngày nghỉ. Bấm cập nhật sau khi nhập số ngày.',
        style: nho,
      ),
      TextButton(
        onPressed: () => setState(() {}),
        child: const Text('Cập nhật lịch'),
      ),
      Wrap(
        spacing: 6,
        children: [
          for (int i = 0; i < n; i++)
            ChoiceChip(
              showCheckmark: false,
              label: Text(
                '${i + 1}${days.any((r) => r["ngay"] == i) ? " •" : ""}',
              ),
              selected: i == day,
              onSelected: (_) => setState(() => day = i),
            ),
        ],
      ),
      cach,
      Text(
        'Ngày ${day + 1} · ${items.isEmpty ? "Nghỉ" : "${items.length} bài"}',
        style: dam,
      ),
      for (int i = 0; i < items.length; i++)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${i + 1}. ${widget.db.exercises[items[i]["id"]]?["ten"] ?? "Đã thiếu bài"}',
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    DropdownButton<int>(
                      value: items[i]['hiep'],
                      items: [
                        for (int h = 1; h <= 10; h++)
                          DropdownMenuItem(value: h, child: Text('$h hiệp')),
                      ],
                      onChanged: (v) => setState(() => items[i]['hiep'] = v),
                    ),
                    IconButton(
                      icon: const Icon(Icons.arrow_upward),
                      onPressed: i == 0
                          ? null
                          : () => setState(
                              () => items.insert(i - 1, items.removeAt(i)),
                            ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.arrow_downward),
                      onPressed: i == items.length - 1
                          ? null
                          : () => setState(
                              () => items.insert(i + 1, items.removeAt(i)),
                            ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => setState(() {
                        items.removeAt(i);
                        if (items.isEmpty) days.remove(current);
                      }),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      OutlinedButton.icon(
        icon: const Icon(Icons.add),
        label: const Text('Thêm bài vào ngày này'),
        onPressed: () async {
          final ex = await choose(
            widget.db.exercises.values.where(widget.db.visible).toList(),
          );
          if (ex == null || !mounted) return;
          setState(() {
            if (current == null) days.add({'ngay': day, 'bai': items});
            items.add({'id': ex['id'], 'hiep': ex['hiep']});
          });
        },
      ),
    ];
  }

  List<Widget> journey() => [
    field('mo_ta', 'Mục tiêu và mô tả', lines: 3),
    options('months', 'Thời hạn gợi ý (tháng)', htmove.lengths),
    options('cadence', 'Khoảng cách mốc BMI (tháng)', [1, 2, 3, 6]),
    pick('Ưu tiên theo nhóm BMI', d['band'], {
      -1: 'Theo gợi ý mặc định',
      0: 'Dưới 18,5',
      1: '18,5 đến dưới 23',
      2: '23 đến dưới 25',
      3: '25 đến dưới 30',
      4: 'Từ 30 trở lên',
    }, (v) => d['band'] = v),
    const Text('Trọng tâm theo giai đoạn', style: dam),
    cach,
    for (int i = 0; i < 5; i++)
      pick(htmove.phases[i], d['phases'][i], {
        '': 'Luân phiên mặc định',
        for (final t in htmove.themes.entries) t.key: t.value.$1,
      }, (v) => d['phases'][i] = v),
    const Text('Nguồn bài tập ưu tiên', style: dam),
    const Text(
      'Chỉ dùng các bài phù hợp dụng cụ và mức vận động. Buổi hồi phục giữ lịch nhẹ.',
      style: nho,
    ),
    for (final id in d['links'])
      ListTile(
        title: Text(
          widget.db.plans.where((r) => r['id'] == id).firstOrNull?['ten'] ?? id,
        ),
        trailing: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => setState(() => d['links'].remove(id)),
        ),
      ),
    OutlinedButton(
      onPressed: () async {
        final r = await choose(
          widget.db.plans
              .where(
                (r) => widget.db.visible(r) && !d['links'].contains(r['id']),
              )
              .toList(),
        );
        if (r != null && mounted) setState(() => d['links'].add(r['id']));
      },
      child: const Text('Liên kết lộ trình mẫu'),
    ),
  ];
  List<Widget> fields() => [
    field('ten', 'Tên', max: 80),
    if (k != 'j')
      options('do_kho', 'Độ khó', ['Người mới', 'Trung bình', 'Nâng cao'])
    else
      ...journey(),
    if (k == 'x') ...[
      field('en', 'Tên tiếng Anh'),
      field('chinh', 'Cơ chính, cách nhau bằng dấu phẩy', many: true),
      field('phu', 'Cơ phụ (tùy chọn)', many: true, optional: true),
      field('dung_cu', 'Dụng cụ'),
      const Text(
        'Chỉ nhập số lần hoặc số giây, đặt mục còn lại bằng 0.',
        style: nho,
      ),
      cach,
      field('hiep', 'Số hiệp', min: 1, max: 10),
      field('lan', 'Số lần', min: 0, max: 200),
      field('giay', 'Giây thực hiện', min: 0, max: 900),
      field('nghi', 'Giây nghỉ', min: 0, max: 600),
      for (int i = 0; i < 2; i++) ...[
        field('buoc', 'Hướng dẫn bước ${i + 1}', at: i, lines: 3),
        field('anh', 'Ảnh ${i + 1} • mã có sẵn hoặc HTTPS', at: i, max: 2048),
      ],
      field(
        'video',
        'Video MP4 qua HTTPS (tùy chọn)',
        optional: true,
        max: 2048,
      ),
      const Text(
        'Để trống để dùng video gốc nếu có. Dùng liên kết trực tiếp đã được phép chia sẻ.',
        style: nho,
      ),
      cach,
      for (final e in {
        'tho': 'Hít thở',
        'loi': 'Lỗi thường gặp',
        'an_toan': 'An toàn',
        'de': 'Biến thể dễ hơn',
        'nguon': 'Nguồn và bản quyền',
      }.entries)
        field(e.key, e.value, lines: 2),
    ],
    if (k == 'p') ...[
      field('anh', 'Ảnh bìa • mã có sẵn hoặc HTTPS', max: 2048),
      field('mo_ta', 'Mô tả', lines: 3),
      field('nhom', 'Mục tiêu'),
      options('dia_diem', 'Địa điểm', ['Tại nhà', 'Phòng gym', 'Ngoài trời']),
      field(
        'nguon',
        'Nguồn (mỗi dòng một nguồn)',
        many: true,
        lines: 2,
        max: 4000,
      ),
      field('phut', 'Phút mỗi buổi', min: 1, max: 180),
      field('ngay', 'Tổng số ngày', min: 1, max: 90),
      ...schedule(),
    ],
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Hiển thị cho người dùng'),
      value: !d['an'],
      onChanged: (v) => setState(() => d['an'] = !v),
    ),
    if (k == 'x')
      Text(
        'Có ${widget.db.affected(d["id"])} mẫu dùng bài này. Ẩn bài cũng ẩn các mẫu liên quan.',
        style: nho,
      ),
  ];
  Future<void> save({bool reset = false}) async {
    if (busy) return;
    if (!reset) {
      if (!form.currentState!.validate()) {
        _toast4(context, 'Kiểm tra các trường chưa hợp lệ.');
        return;
      }
      if (k == 'p') {
        if (days.isEmpty || days.any((r) => r['ngay'] >= d['ngay'])) {
          _toast4(
            context,
            'Cần ít nhất một buổi, các buổi phải nằm trong số ngày đã chọn.',
          );
          return;
        }
        days.sort((a, b) => a['ngay'].compareTo(b['ngay']));
      }
      if (k == 'x' && ((d['lan'] == 0) == (d['giay'] == 0))) {
        _toast4(
          context,
          'Chỉ một trong hai mục số lần và giây phải lớn hơn 0.',
        );
        return;
      }
      d['phu'] ??= <String>[];
      if (k != 'x') d.remove('phu');
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(reset ? 'Khôi phục bản gốc?' : 'Xem trước'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(d['ten'], style: dam),
              cach,
              if (reset)
                const Text(
                  'Bỏ chỉnh sửa trên thư viện chung và dùng lại nội dung đi kèm ứng dụng.',
                )
              else ...[
                Text(
                  d['an']
                      ? 'Sẽ ẩn khỏi thư viện'
                      : 'Sẽ hiển thị nếu các bài liên quan đang mở',
                ),
                if (k == 'p') ...[
                  _anh(d['anh'], cao: 125),
                  Text(
                    '${days.length} buổi • ${d["ngay"]} ngày • ${days.length * d["phut"]} phút',
                  ),
                  for (final r in days)
                    Text(
                      'Ngày ${r["ngay"] + 1}: ${(r["bai"] as List).map((b) => "${widget.db.exercises[b["id"]]?["ten"]} × ${b["hiep"]}").join(", ")}',
                    ),
                ],
                if (k == 'x') ...[
                  Text(_lieu(d)),
                  for (int i = 0; i < 2; i++) ...[
                    _anh(d['anh'][i], cao: 125, fit: BoxFit.contain),
                    Text(d['buoc'][i]),
                  ],
                  if (_clip(d) != null)
                    _PhimTap(_clip(d)!, () {
                      _toast4(
                        context,
                        'Không phát được video. Kiểm tra lại liên kết.',
                      );
                    }),
                ],
                if (k == 'j')
                  Text(
                    '${d["months"]} tháng • Mốc BMI mỗi ${d["cadence"]} tháng\n${d["mo_ta"]}',
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(reset ? 'Khôi phục' : 'Lưu thay đổi'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => busy = true);
    try {
      await _callAdmin(widget.uid, reset ? 'reset' : 'save', {
        'kind': k,
        'id': d['id'],
        'rev': rev,
        if (!reset) 'row': d,
      });
      if (mounted) {
        _toast4(context, 'Đã lưu thư viện');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) _toast4(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
    stream: access,
    builder: (_, a) => Scaffold(
      appBar: AppBar(
        title: Text('${fresh ? "Thêm" : "Sửa"} • ${_sections[k]}'),
      ),
      body: SafeArea(
        child: a.data != true || a.hasError
            ? const Center(child: Text('Đang xác minh quyền…'))
            : AbsorbPointer(
                absorbing: busy,
                child: SingleChildScrollView(
                  padding: _spacing,
                  child: Form(
                    key: form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ...fields(),
                        cach,
                        if (busy) const LinearProgressIndicator(),
                        FilledButton(
                          onPressed: () => save(),
                          child: const Text('Xem trước và lưu'),
                        ),
                        if (!fresh && !d['id'].startsWith('${k}_'))
                          TextButton(
                            onPressed: () => save(reset: true),
                            child: const Text('Khôi phục bản gốc'),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    ),
  );
}
