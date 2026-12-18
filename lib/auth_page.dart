import 'package:flutter/material.dart';

import 'data/study_firebase_service.dart';
import 'data/study_user.dart';

const _authNavy = Color(0xFF20213B);
const _authTeal = Color(0xFF3547B8);
const _authLemon = Color(0xFFDDF36D);

class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.service, required this.onSignedIn});

  final StudyFirebaseService service;
  final Future<void> Function(StudyUser) onSignedIn;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = _register
          ? await widget.service.register(
              name: _name.text.trim(),
              email: _email.text.trim(),
              password: _password.text,
            )
          : await widget.service.login(
              email: _email.text.trim(),
              password: _password.text,
            );
      if (mounted) await widget.onSignedIn(user);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = firebaseAuthMessage(error);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          color: _authTeal,
                          borderRadius: BorderRadius.circular(28),
                        ),
                        child: const Icon(
                          Icons.auto_stories_rounded,
                          color: _authLemon,
                          size: 42,
                        ),
                      ),
                      Positioned(
                        top: -7,
                        right: -11,
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: const BoxDecoration(
                            color: _authLemon,
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: Text(
                              '✦',
                              style: TextStyle(color: _authNavy),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'StudyFlow ☀️',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _authNavy,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  _register
                      ? 'Mulai kebiasaan belajar seru, sedikit demi sedikit!'
                      : 'Siap lanjutkan misi belajarmu hari ini?',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFF728097)),
                ),
                const SizedBox(height: 28),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _register
                                ? 'Yuk, bikin akun! 🎉'
                                : 'Halo lagi, pejuang belajar! 👋',
                            style: const TextStyle(
                              color: _authNavy,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (_register) ...[
                            TextFormField(
                              controller: _name,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Nama',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? 'Nama perlu diisi.'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: Icon(Icons.alternate_email),
                            ),
                            validator: (value) =>
                                value == null || !value.trim().contains('@')
                                ? 'Masukkan email yang valid.'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _password,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Kata sandi',
                              prefixIcon: Icon(Icons.lock_outline),
                            ),
                            validator: (value) =>
                                value == null || value.length < 8
                                ? 'Gunakan minimal 8 karakter.'
                                : null,
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFEEEE),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  color: Color(0xFFB23A3A),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: _busy ? null : _submit,
                            child: _busy
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(_register ? 'Buat akun' : 'Masuk'),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => setState(() {
                                    _register = !_register;
                                    _error = null;
                                  }),
                            child: Text(
                              _register
                                  ? 'Sudah punya akun? Masuk'
                                  : 'Belum punya akun? Daftar',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Satu langkah kecil hari ini, satu lompatan besar nanti 🌱',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF8793A5), fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
