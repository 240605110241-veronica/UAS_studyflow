import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'learning_data.dart';
import 'study_user.dart';
import 'utbk_planner.dart';

class StudyFirebaseService {
  StudyFirebaseService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _tasks(String uid) =>
      _firestore.collection('users').doc(uid).collection('tasks');

  Future<StudyUser?> currentUser() async {
    final signedInUser = _auth.currentUser;
    if (signedInUser == null) return null;
    await signedInUser.reload();
    final user = _auth.currentUser ?? signedInUser;
    final userRef = _firestore.collection('users').doc(user.uid);
    final profile = await userRef.get();
    final name =
        profile.data()?['name'] as String? ??
        user.displayName ??
        user.email?.split('@').first ??
        'Pengguna';
    await userRef.set({
      'name': name,
      'email': user.email,
    }, SetOptions(merge: true));
    return StudyUser(id: user.uid, name: name, email: user.email ?? '');
  }

  Future<ProfileUpdateResult> updateProfile({
    required String name,
    required String email,
    String? currentPassword,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Akun belum masuk.');

    final cleanName = name.trim();
    final cleanEmail = email.trim();
    final emailChanged = cleanEmail.toLowerCase() != user.email?.toLowerCase();
    if (emailChanged) {
      if (currentPassword == null || currentPassword.isEmpty) {
        throw StateError('Masukkan kata sandi saat ini untuk mengganti email.');
      }
      final oldEmail = user.email;
      if (oldEmail == null) throw StateError('Email akun tidak tersedia.');
      final credential = EmailAuthProvider.credential(
        email: oldEmail,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
    }

    await user.updateDisplayName(cleanName);
    await _firestore.collection('users').doc(user.uid).set({
      'name': cleanName,
      'email': user.email,
    }, SetOptions(merge: true));

    if (emailChanged) await user.verifyBeforeUpdateEmail(cleanEmail);

    return ProfileUpdateResult(
      user: StudyUser(
        id: user.uid,
        name: cleanName,
        email: user.email ?? cleanEmail,
      ),
      emailVerificationSent: emailChanged,
    );
  }

  Future<StudyUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user!;
    await user.updateDisplayName(name);
    await _firestore.collection('users').doc(user.uid).set({
      'name': name,
      'email': user.email,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return StudyUser(id: user.uid, name: name, email: user.email ?? email);
  }

  Future<StudyUser> login({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user!;
    final profile = await _firestore.collection('users').doc(user.uid).get();
    final name =
        profile.data()?['name'] as String? ??
        user.displayName ??
        user.email?.split('@').first ??
        'Pengguna';
    await _firestore.collection('users').doc(user.uid).set({
      'name': name,
      'email': user.email,
    }, SetOptions(merge: true));
    return StudyUser(id: user.uid, name: name, email: user.email ?? email);
  }

  Future<void> logout() => _auth.signOut();

  Future<List<StudyTask>> getTasks(String uid) async {
    final snapshot = await _tasks(uid).orderBy('scheduledAt').get();
    return snapshot.docs
        .map((doc) => StudyTask.fromFirestore(doc.id, doc.data()))
        .toList();
  }

  Future<StudyPlan?> getPlan(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    final data = doc.data()?['studyPlan'];
    if (data is! Map) return null;
    return StudyPlan.fromJson(Map<String, dynamic>.from(data));
  }

  /// Menyimpan rencana baru + semua sesi hasil planner.
  /// Sesi otomatis lama yang belum selesai dihapus; yang sudah selesai
  /// dipertahankan sebagai riwayat. Rencana disimpan terakhir, sehingga bila
  /// proses gagal di tengah jalan pengguna tinggal mengulang dari onboarding.
  Future<List<StudyTask>> replacePlan(
    String uid,
    StudyPlan plan,
    List<StudyTask> generated,
  ) async {
    final oldAuto = await _tasks(uid).where('auto', isEqualTo: true).get();
    final stale = oldAuto.docs.where((doc) => doc.data()['done'] != true);

    final saved = <StudyTask>[];
    var batch = _firestore.batch();
    var ops = 0;
    Future<void> flush() async {
      if (ops == 0) return;
      await batch.commit();
      batch = _firestore.batch();
      ops = 0;
    }

    for (final doc in stale) {
      batch.delete(doc.reference);
      if (++ops >= 400) await flush();
    }
    for (final task in generated) {
      final ref = _tasks(uid).doc();
      final json = task.toJson();
      batch.set(ref, json);
      saved.add(StudyTask.fromFirestore(ref.id, json));
      if (++ops >= 400) await flush();
    }
    await flush();

    await _firestore.collection('users').doc(uid).set({
      'studyPlan': plan.toJson(),
    }, SetOptions(merge: true));
    return saved;
  }

  Future<StudyTask> createTask(String uid, StudyTask task) async {
    final doc = await _tasks(uid).add(task.toJson());
    return StudyTask.fromFirestore(doc.id, task.toJson());
  }

  Future<StudyTask> updateTask(String uid, StudyTask task) async {
    final documentId = task.remoteId;
    if (documentId == null) throw StateError('ID jadwal Firebase tidak ada.');
    await _tasks(uid).doc(documentId).set(task.toJson());
    return task;
  }

  Future<void> deleteTask(String uid, StudyTask task) async {
    final documentId = task.remoteId;
    if (documentId == null) throw StateError('ID jadwal Firebase tidak ada.');
    await _tasks(uid).doc(documentId).delete();
  }
}

class ProfileUpdateResult {
  const ProfileUpdateResult({
    required this.user,
    required this.emailVerificationSent,
  });

  final StudyUser user;
  final bool emailVerificationSent;
}

String firebaseAuthMessage(Object error) {
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'email-already-in-use' => 'Email ini sudah terdaftar.',
      'invalid-email' => 'Format email tidak valid.',
      'weak-password' => 'Kata sandi terlalu mudah ditebak.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' => 'Email atau kata sandi salah.',
      'network-request-failed' => 'Periksa koneksi internet lalu coba lagi.',
      'requires-recent-login' =>
        'Sesi login sudah lama. Keluar dan masuk kembali, lalu coba lagi.',
      _ => error.message ?? 'Autentikasi Firebase gagal (${error.code}).',
    };
  }
  if (error is FirebaseException && error.plugin == 'cloud_firestore') {
    return 'Firestore belum siap atau akses ditolak. Periksa database dan aturan akses Firebase.';
  }
  return error.toString();
}
