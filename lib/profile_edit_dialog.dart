import 'package:flutter/material.dart';

import 'data/study_firebase_service.dart';
import 'data/study_user.dart';

const _ink = Color(0xFF20213B);
const _blue = Color(0xFF3547B8);
const _cream = Color(0xFFFFFCF4);
const _lemon = Color(0xFFDDF36D);

class ProfileEditDialog extends StatefulWidget {
  const ProfileEditDialog({
    super.key,
    required this.service,
    required this.user,
  });

  final StudyFirebaseService service;
  final StudyUser user;

  @override
  State<ProfileEditDialog> createState() => _ProfileEditDialogState();
}

class _ProfileEditDialogState extends State<ProfileEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _email;
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  bool get _emailChanged =>
      _email.text.trim().toLowerCase() != widget.user.email.toLowerCase();

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.user.name);
    _email = TextEditingController(text: widget.user.email);
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.service.updateProfile(
        name: _name.text,
        email: _email.text,
        currentPassword: _emailChanged ? _password.text : null,
      );
      if (mounted) Navigator.of(context).pop(result);
    } catch (error) {
      if (mounted) {
        setState(() => _error = firebaseAuthMessage(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: _cream,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
    icon: Container(
      width: 62,
      height: 62,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: _lemon, shape: BoxShape.circle),
      child: const Text('👋', style: TextStyle(fontSize: 32)),
    ),
    title: const Text(
      'Profil pejuang belajar',
      textAlign: TextAlign.center,
      style: TextStyle(color: _ink, fontWeight: FontWeight.w800),
    ),
    content: SingleChildScrollView(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama kamu',
                  prefixIcon: Icon(Icons.person_rounded),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Nama perlu diisi.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.alternate_email_rounded),
                ),
                onChanged: (_) => setState(() {}),
                validator: (value) => value == null || !value.contains('@')
                    ? 'Masukkan email yang valid.'
                    : null,
              ),
              if (_emailChanged) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Kata sandi saat ini',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                  ),
                  validator: (value) => value == null || value.isEmpty
                      ? 'Isi kata sandi untuk memastikan ini akunmu.'
                      : null,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Kami akan mengirim tautan verifikasi ke email baru. Email akun berubah setelah tautan dibuka.',
                  style: TextStyle(color: _ink, fontSize: 12, height: 1.4),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Color(0xFFB23A3A))),
              ],
            ],
          ),
        ),
      ),
    ),
    actionsAlignment: MainAxisAlignment.spaceBetween,
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
        child: const Text('Batal'),
      ),
      FilledButton.icon(
        onPressed: _busy ? null : _save,
        style: FilledButton.styleFrom(backgroundColor: _blue),
        icon: _busy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.check_rounded),
        label: Text(_emailChanged ? 'Simpan & verifikasi' : 'Simpan profil'),
      ),
    ],
  );
}
