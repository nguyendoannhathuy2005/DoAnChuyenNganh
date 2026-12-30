import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'video_danh_muc.dart';

const _xanh = Color(0xffc1ff38);

class NutVideoMang extends StatelessWidget {
  const NutVideoMang(this.ma, this.ten, {required this.truocKhiMo, super.key});
  final String ma, ten;
  final VoidCallback truocKhiMo;

  @override
  Widget build(BuildContext context) {
    final video = videoTrucTuyen[ma];
    if (video == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 52),
            backgroundColor: _xanh,
            foregroundColor: Colors.black,
          ),
          onPressed: () {
            truocKhiMo();
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => _XemVideo(ten, video)),
            );
          },
          icon: const Icon(Icons.play_circle_fill_rounded, size: 27),
          label: const Text(
            'Xem video · Cần mạng',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

class _XemVideo extends StatefulWidget {
  final String ten;
  final PhimMang video;
  const _XemVideo(this.ten, this.video);
  @override
  State<_XemVideo> createState() => _XemVideoState();
}

class _XemVideoState extends State<_XemVideo> with WidgetsBindingObserver {
  WebViewController? _trinh;
  Timer? _hen;
  bool _loi = false, _cho = true;
  int _lan = 0;
  Uri get link =>
      Uri.https('www.youtube.com', '/watch', {'v': widget.video.id});

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _nap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lan++;
    _hen?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _dungPhat();
    }
  }

  void _dungPhat() {
    if (_trinh == null && !_cho) return;
    _lan++;
    _hen?.cancel();
    if (mounted) {
      setState(() {
        _cho = false;
        _trinh = null;
      });
    }
  }

  Future<void> _nap() async {
    final lan = ++_lan;
    bool conMo() => mounted && lan == _lan;
    void thatBai() {
      if (!conMo()) return;
      _hen?.cancel();
      _lan++;
      setState(() {
        _loi = true;
        _cho = false;
        _trinh = null;
      });
    }

    _hen?.cancel();
    setState(() {
      _loi = false;
      _cho = true;
      _trinh = null;
    });
    if (kIsWeb ||
        !{
          TargetPlatform.android,
          TargetPlatform.iOS,
        }.contains(defaultTargetPlatform) ||
        WebViewPlatform.instance == null) {
      thatBai();
      return;
    }
    _hen = Timer(const Duration(seconds: 20), thatBai);
    try {
      final info = await PackageInfo.fromPlatform();
      if (!conMo()) return;
      final id = info.packageName;
      if (!RegExp(r'^[a-zA-Z0-9_.-]+$').hasMatch(id)) {
        thatBai();
        return;
      }
      final controller = WebViewController();
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (!conMo()) return;
            _hen?.cancel();
            setState(() => _cho = false);
          },
          onWebResourceError: (e) {
            if (e.isForMainFrame == true) thatBai();
          },
          onNavigationRequest: (req) {
            final uri = Uri.tryParse(req.url);
            if (uri == null || uri.scheme != 'https') {
              return NavigationDecision.prevent;
            }
            if (!req.isMainFrame ||
                (uri.host == 'www.youtube.com' &&
                    uri.path == '/embed/${widget.video.id}')) {
              return NavigationDecision.navigate;
            }
            if (conMo() &&
                (uri.host == 'www.youtube.com' ||
                    uri.host == 'm.youtube.com' ||
                    uri.host == 'youtu.be')) {
              unawaited(_ngoai(uri));
            }
            return NavigationDecision.prevent;
          },
        ),
      );
      if (!conMo()) return;
      setState(() => _trinh = controller);
      await controller.loadRequest(
        Uri.https('www.youtube.com', '/embed/${widget.video.id}', {
          'playsinline': '1',
          'rel': '0',
          'autoplay': '0',
        }),
        headers: {'Referer': 'https://$id/'},
      );
    } catch (_) {
      thatBai();
    }
  }

  Future<void> _ngoai(Uri uri) async {
    _dungPhat();
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Chưa mở được YouTube. Hãy sao chép liên kết và mở trong trình duyệt.',
        ),
      ),
    );
  }

  Future<void> _chep() async {
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: link.toString()));
      message = 'Đã sao chép liên kết video.';
    } catch (_) {
      message = 'Chưa sao chép được liên kết.';
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.video;
    return Scaffold(
      backgroundColor: const Color(0xff101214),
      appBar: AppBar(title: const Text('Video hướng dẫn')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (ctx, box) => ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
            children: [
              Text(
                widget.ten,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'YouTube  •  ${v.tacGia}',
                style: const TextStyle(color: Colors.white70),
              ),
              if (v.luuY.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(v.luuY, style: const TextStyle(color: _xanh)),
                ),
              const SizedBox(height: 14),
              if (_trinh != null && box.maxWidth >= 224)
                SizedBox(
                  height: ((box.maxWidth - 24) * 9 / 16)
                      .clamp(216.0, 720.0)
                      .toDouble(),
                  child: WebViewWidget(
                    key: ObjectKey(_trinh),
                    controller: _trinh!,
                  ),
                ),
              if (_cho) const LinearProgressIndicator(color: _xanh),
              if (_loi || _trinh == null && !_cho || box.maxWidth < 224)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Text(
                          _loi
                              ? 'Chưa tải được trình phát. Kiểm tra mạng hoặc mở trên YouTube.'
                              : 'Phát lại khi bạn đã sẵn sàng.',
                        ),
                        TextButton.icon(
                          onPressed: _nap,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Tải lại'),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              const Text(
                'Nếu video bị giới hạn phát trong ứng dụng, hãy mở trên YouTube.',
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: () => _ngoai(link),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Mở trên YouTube'),
              ),
              TextButton.icon(
                onPressed: _chep,
                icon: const Icon(Icons.link),
                label: const Text('Sao chép liên kết'),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Quay lại bài tập'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
