import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class CongXacThuc extends StatefulWidget {
  const CongXacThuc({super.key, required this.trangChu});
  final WidgetBuilder trangChu;

  @override
  State<CongXacThuc> createState() => _CongXacThucState();
}

class _CongXacThucState extends State<CongXacThuc> {
  late final Stream<User?> _phien = FirebaseAuth.instance.authStateChanges();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _phien,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(child: Text('Không tải được phiên đăng nhập. Hãy mở lại app.')),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        return snapshot.data == null
            ? const ManHinhDangNhap()
            : widget.trangChu(context);
      },
    );
  }
}

String _noiDungLoi(FirebaseAuthException loi) {
  switch (loi.code) {
    case 'invalid-email':
      return 'Email chưa đúng định dạng.';
    case 'email-already-in-use':
      return 'Email này đã có tài khoản. Bạn hãy đăng nhập.';
    case 'weak-password':
      return 'Mật khẩu chưa đủ mạnh theo yêu cầu của hệ thống.';
    case 'invalid-credential':
    case 'wrong-password':
    case 'user-not-found':
      return 'Email hoặc mật khẩu chưa đúng.';
    case 'user-disabled':
      return 'Tài khoản đã bị vô hiệu hóa.';
    case 'network-request-failed':
      return 'Không kết nối được mạng. Vui lòng thử lại.';
    case 'too-many-requests':
      return 'Bạn thao tác quá nhiều lần. Vui lòng thử lại sau.';
    case 'operation-not-allowed':
      return 'Phương thức đăng nhập chưa được bật trong Firebase.';
    default:
      return 'Không thực hiện được (${loi.code}). Vui lòng thử lại.';
  }
}

class ManHinhDangNhap extends StatefulWidget {
  const ManHinhDangNhap({super.key});

  @override
  State<ManHinhDangNhap> createState() => _ManHinhDangNhapState();
}

class _ManHinhDangNhapState extends State<ManHinhDangNhap> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _matKhau = TextEditingController();
  final _nhapLai = TextEditingController();
  bool _dangKy = false;
  bool _dangXuLy = false;
  bool _anMatKhau = true;
  String? _thongBao;
  bool _laLoi = true;

  String? _kiemTraEmail(String? giaTri) {
    final email = (giaTri ?? '').trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Vui lòng nhập email hợp lệ.';
    }
    return null;
  }

  void _bao(String noiDung, {bool laLoi = true}) {
    if (!mounted) return;
    setState(() {
      _thongBao = noiDung;
      _laLoi = laLoi;
    });
  }

  Future<void> _gui() async {
    if (_dangXuLy || !(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _dangXuLy = true;
      _thongBao = null;
    });
    try {
      if (_dangKy) {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _email.text.trim(),
          password: _matKhau.text,
        );
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _email.text.trim(),
          password: _matKhau.text,
        );
      }
    } on FirebaseAuthException catch (loi) {
      _bao(_noiDungLoi(loi));
    } catch (_) {
      _bao('Có lỗi xảy ra. Vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  Future<void> _quenMatKhau() async {
    if (_dangXuLy) return;
    final loiEmail = _kiemTraEmail(_email.text);
    if (loiEmail != null) {
      _bao('Nhập email vào ô phía trên trước khi đặt lại mật khẩu.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _dangXuLy = true;
      _thongBao = null;
    });
    try {
      await FirebaseAuth.instance.setLanguageCode('vi');
      await FirebaseAuth.instance.sendPasswordResetEmail(email: _email.text.trim());
      _bao('Nếu email đã đăng ký, bạn sẽ nhận được thư đặt lại mật khẩu. '
          'Hãy kiểm tra cả thư rác.', laLoi: false);
    } on FirebaseAuthException catch (loi) {
      if (loi.code == 'user-not-found') {
        _bao('Nếu email đã đăng ký, bạn sẽ nhận được thư đặt lại mật khẩu.', laLoi: false);
      } else {
        _bao(_noiDungLoi(loi));
      }
    } catch (_) {
      _bao('Chưa gửi được yêu cầu. Vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _matKhau.dispose();
    _nhapLai.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mau = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Sức khỏe và Tập luyện')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(Icons.favorite_outline, size: 64, color: mau.primary),
                    const SizedBox(height: 20),
                    Text(_dangKy ? 'Tạo tài khoản' : 'Chào mừng bạn trở lại',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    const Text('Cùng xây dựng thói quen khỏe hơn mỗi ngày.',
                        textAlign: TextAlign.center),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _email,
                      enabled: !_dangXuLy,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined), border: OutlineInputBorder()),
                      validator: _kiemTraEmail,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _matKhau,
                      enabled: !_dangXuLy,
                      obscureText: _anMatKhau,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: InputDecoration(
                        labelText: 'Mật khẩu',
                        helperText: _dangKy ? 'Ít nhất 6 ký tự' : null,
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: _anMatKhau ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                          onPressed: _dangXuLy ? null : () => setState(() => _anMatKhau = !_anMatKhau),
                          icon: Icon(_anMatKhau ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Vui lòng nhập mật khẩu.';
                        if (_dangKy && v.length < 6) return 'Mật khẩu cần ít nhất 6 ký tự.';
                        return null;
                      },
                    ),
                    if (_dangKy) ...[
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _nhapLai,
                        enabled: !_dangXuLy,
                        obscureText: _anMatKhau,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: const InputDecoration(labelText: 'Nhập lại mật khẩu',
                            prefixIcon: Icon(Icons.lock_outline), border: OutlineInputBorder()),
                        validator: (v) => v == _matKhau.text ? null : 'Hai mật khẩu chưa khớp.',
                      ),
                    ],
                    if (!_dangKy)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(onPressed: _dangXuLy ? null : _quenMatKhau,
                            child: const Text('Quên mật khẩu?')),
                      ),
                    if (_thongBao != null) ...[
                      const SizedBox(height: 12),
                      Text(_thongBao!, style: TextStyle(color: _laLoi ? mau.error : mau.primary)),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _dangXuLy ? null : _gui,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: _dangXuLy
                            ? const SizedBox(width: 22, height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2))
                            : Text(_dangKy ? 'Đăng ký' : 'Đăng nhập'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _dangXuLy ? null : () {
                        _form.currentState?.reset();
                        _matKhau.clear();
                        _nhapLai.clear();
                        setState(() {
                          _dangKy = !_dangKy;
                          _thongBao = null;
                          _anMatKhau = true;
                        });
                      },
                      child: Text(_dangKy ? 'Đã có tài khoản? Đăng nhập' : 'Chưa có tài khoản? Đăng ký'),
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
}

class NutDangXuat extends StatefulWidget {
  const NutDangXuat({super.key});

  @override
  State<NutDangXuat> createState() => _NutDangXuatState();
}

class _NutDangXuatState extends State<NutDangXuat> {
  bool _dangXuLy = false;

  Future<void> _dangXuat() async {
    if (_dangXuLy) return;
    setState(() => _dangXuLy = true);
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Chưa đăng xuất được. Vui lòng thử lại.')),
        );
      }
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Đăng xuất',
    onPressed: _dangXuLy ? null : _dangXuat,
    icon: const Icon(Icons.logout),
  );
}
