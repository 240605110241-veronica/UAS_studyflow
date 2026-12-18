import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'auth_page.dart';
import 'firebase_options.dart';
import 'data/learning_data.dart';
import 'data/reminder_service.dart';
import 'data/study_firebase_service.dart';
import 'data/study_storage.dart';
import 'data/study_user.dart';
import 'data/utbk_planner.dart';
import 'mission_session_page.dart';
import 'onboarding_page.dart';
import 'recap_page.dart';
import 'profile_edit_dialog.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await ReminderService.initialize();
  runApp(const StudyFlowApp());
}

const navy = Color(0xFF20213B);
const teal = Color(0xFF3547B8);
const paper = Color(0xFFFFF8E8);
const muted = Color(0xFF77748C);
const lemon = Color(0xFFDDF36D);
const lilac = Color(0xFFE4E5FF);
const bubblePink = Color(0xFFFFD8EC);
const mint = Color(0xFFDDF4E7);

class StudyFlowApp extends StatelessWidget {
  const StudyFlowApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'StudyFlow',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(
        seedColor: teal,
        primary: teal,
        surface: Colors.white,
      ),
      fontFamily: 'sans-serif',
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        foregroundColor: navy,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: const BorderSide(color: Color(0xFFF0EBD9)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFFEDE8D8)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFFEDE8D8)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: teal, width: 2),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFFFFFCF4),
        surfaceTintColor: Colors.transparent,
        indicatorColor: lemon,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected) ? teal : muted,
            fontSize: 12,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: teal,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        ),
      ),
    ),
    home: const MainPage(),
  );
}

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  final StudyFirebaseService _firebase = StudyFirebaseService();
  int _tab = 0;
  List<StudyTask> _tasks = [];
  int _focusMinutes = 0;
  bool _loading = true;
  bool _firebaseUnavailable = false;
  String? _firebaseError;
  String? _uid;
  StudyUser? _user;
  StudyPlan? _plan;
  bool _sessionOpen = false;

  @override
  void initState() {
    super.initState();
    ReminderService.tappedPayload.addListener(_handleNotificationTap);
    _load();
  }

  @override
  void dispose() {
    ReminderService.tappedPayload.removeListener(_handleNotificationTap);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final user = await _firebase.currentUser();
      if (user == null) {
        if (!mounted) return;
        setState(() {
          _focusMinutes = 0;
          _loading = false;
        });
        return;
      }
      final tasks = await _firebase.getTasks(user.id);
      final plan = await _firebase.getPlan(user.id);
      final focus = await StudyStorage.loadTodayFocusMinutes(user.id);
      if (!mounted) return;
      setState(() {
        _uid = user.id;
        _user = user;
        _tasks = tasks;
        _plan = plan;
        _focusMinutes = focus;
        _loading = false;
        _firebaseUnavailable = false;
      });
      await _recoverInterruptedSession(user.id, tasks);
      await ReminderService.syncUpcoming(tasks);
      _handleNotificationTap();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _firebaseError = firebaseAuthMessage(error);
        _firebaseUnavailable = _uid != null;
        _loading = false;
      });
    }
  }

  Future<void> _signIn(StudyUser user) async {
    final tasks = await _firebase.getTasks(user.id);
    final plan = await _firebase.getPlan(user.id);
    final focus = await StudyStorage.loadTodayFocusMinutes(user.id);
    if (!mounted) return;
    setState(() {
      _uid = user.id;
      _user = user;
      _tasks = tasks;
      _plan = plan;
      _focusMinutes = focus;
      _loading = false;
      _firebaseUnavailable = false;
    });
    await _recoverInterruptedSession(user.id, tasks);
    await ReminderService.syncUpcoming(tasks);
    _handleNotificationTap();
  }

  Future<void> _logout() async {
    await _firebase.logout();
    if (!mounted) return;
    setState(() {
      _uid = null;
      _user = null;
      _tasks = [];
      _plan = null;
      _firebaseUnavailable = false;
      _firebaseError = null;
      _tab = 0;
    });
  }

  Future<void> _retryApi() async {
    setState(() {
      _loading = true;
      _firebaseUnavailable = false;
    });
    await _load();
  }

  /// Inti fitur otomatis: durasi pilihan -> jadwal UTBK -> simpan ke Firestore.
  Future<void> _createPlan(StudyPlanMode mode, TimeOfDay start) async {
    final uid = _uid;
    if (uid == null) return;
    final now = DateTime.now();
    final plan = StudyPlan.create(
      mode: mode,
      startHour: start.hour,
      startMinute: start.minute,
      now: now,
    );
    final generated = UtbkPlanner.generate(plan: plan, now: now);
    final saved = await _firebase.replacePlan(uid, plan, generated);

    final replaced = _tasks.where((task) => task.auto && !task.done).toList();
    for (final task in replaced) {
      try {
        await ReminderService.cancelForTask(task);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _plan = plan;
      _tasks = [
        ..._tasks.where((task) => !(task.auto && !task.done)),
        ...saved,
      ];
      _tab = 0;
    });
    try {
      await ReminderService.requestPermission();
    } catch (_) {}
    await ReminderService.syncUpcoming(saved);
    if (mounted) {
      _message(
        'Rencana ${mode.label} siap: ${saved.length} sesi UTBK dijadwalkan! 🎯',
      );
    }
  }

  Future<void> _changePlan() async {
    final plan = _plan;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (routeContext) => OnboardingPage(
          userName: _user?.name ?? '',
          canCancel: true,
          initialMode: plan?.mode,
          initialTime: plan == null
              ? null
              : TimeOfDay(hour: plan.startHour, minute: plan.startMinute),
          onSubmit: (mode, time) async {
            await _createPlan(mode, time);
            if (routeContext.mounted) Navigator.pop(routeContext);
          },
        ),
      ),
    );
  }

  Future<void> _addTask() async {
    final task = await Navigator.push<StudyTask>(
      context,
      MaterialPageRoute(builder: (_) => const TaskFormPage()),
    );
    if (task == null || _uid == null) return;
    if (task.reminderEnabled && !await ReminderService.requestPermission()) {
      task.reminderEnabled = false;
      if (mounted) {
        _message('Izin notifikasi belum diberikan; jadwal tetap disimpan.');
      }
    }
    try {
      final saved = await _firebase.createTask(_uid!, task);
      setState(() => _tasks.add(saved));
      await ReminderService.updateForTask(saved);
    } catch (error) {
      if (mounted) _message('Jadwal belum tersimpan: $error');
    }
  }

  Future<void> _editTask(StudyTask task) async {
    final updated = await Navigator.push<StudyTask>(
      context,
      MaterialPageRoute(builder: (_) => TaskFormPage(existing: task)),
    );
    if (updated == null || _uid == null) return;
    if (updated.reminderEnabled &&
        !task.reminderEnabled &&
        !await ReminderService.requestPermission()) {
      updated.reminderEnabled = false;
      if (mounted) _message('Izin notifikasi belum diberikan.');
    }
    final index = _tasks.indexWhere((item) => item.id == task.id);
    if (index < 0) return;
    try {
      final saved = await _firebase.updateTask(_uid!, updated);
      setState(() => _tasks[index] = saved);
      await ReminderService.updateForTask(saved);
    } catch (error) {
      if (mounted) _message('Perubahan belum tersimpan: $error');
    }
  }

  Future<void> _deleteTask(StudyTask task) async {
    if (_uid == null) return;
    try {
      await _firebase.deleteTask(_uid!, task);
      setState(() => _tasks.removeWhere((item) => item.id == task.id));
      await ReminderService.cancelForTask(task);
    } catch (error) {
      if (mounted) _message('Jadwal belum terhapus: $error');
    }
  }

  Future<void> _toggleTask(StudyTask task) async {
    if (_uid == null) return;
    final updated = task.copyWith(done: !task.done);
    try {
      final saved = await _firebase.updateTask(_uid!, updated);
      final index = _tasks.indexWhere((item) => item.id == task.id);
      if (index >= 0) setState(() => _tasks[index] = saved);
      await ReminderService.updateForTask(saved);
    } catch (error) {
      if (mounted) _message('Status sesi belum tersimpan: $error');
    }
  }

  /// Ketuk notifikasi pengingat -> buka halaman misi (tombol Mulai di sana).
  void _handleNotificationTap() {
    final payload = ReminderService.tappedPayload.value;
    if (payload == null) return;
    // Data belum siap (masih memuat / belum login): payload ditahan dulu.
    if (_loading || _uid == null || _plan == null || _firebaseUnavailable) {
      return;
    }
    ReminderService.tappedPayload.value = null;
    if (_sessionOpen) return;
    final id = int.tryParse(payload);
    if (id == null) return;
    final index = _tasks.indexWhere((task) => task.id == id);
    if (index < 0) return;
    _openMission(_tasks[index]);
  }

  void _openMission(StudyTask task) {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => TaskDetailPage(
          task: task,
          onToggle: task.auto
              ? null
              : () async {
                  await _toggleTask(task);
                  if (mounted) Navigator.pop(context);
                },
          onStart: () => _startMission(task),
        ),
      ),
    );
  }

  /// [replace] true saat dipanggil dari halaman detail (detail diganti timer).
  void _startMission(StudyTask task, {bool replace = true}) {
    final uid = _uid;
    if (uid == null || _sessionOpen) return;
    _sessionOpen = true;
    final route = MaterialPageRoute<void>(
      builder: (_) => MissionSessionPage(
        task: task,
        onStarted: () => StudyStorage.saveActiveSession(uid, task.id),
        onCompleted: (seconds) => _completeMission(task, seconds),
        onAbandoned: (seconds, reason) =>
            _abandonMission(task, seconds, reason),
      ),
    );
    final navigator = Navigator.of(context);
    final result = replace
        ? navigator.pushReplacement<void, void>(route)
        : navigator.push<void>(route);
    result.whenComplete(() => _sessionOpen = false);
  }

  Future<void> _completeMission(StudyTask task, int studiedSeconds) async {
    final uid = _uid;
    if (uid == null) return;
    await StudyStorage.clearActiveSession(uid);
    final index = _tasks.indexWhere((item) => item.id == task.id);
    if (index < 0) return;
    await _saveMission(
      index,
      _tasks[index].copyWith(done: true),
      studiedSeconds,
    );
  }

  Future<void> _abandonMission(
    StudyTask task,
    int studiedSeconds,
    String reason,
  ) async {
    final uid = _uid;
    if (uid == null) return;
    await StudyStorage.clearActiveSession(uid);
    final index = _tasks.indexWhere((item) => item.id == task.id);
    if (index < 0) return;
    final current = _tasks[index];
    await _saveMission(
      index,
      current.copyWith(
        abandons: [
          ...current.abandons,
          AbandonRecord(
            at: DateTime.now(),
            studiedSeconds: studiedSeconds,
            reason: reason,
          ),
        ],
      ),
      studiedSeconds,
    );
  }

  Future<void> _saveMission(
    int index,
    StudyTask updated,
    int studiedSeconds,
  ) async {
    try {
      final saved = await _firebase.updateTask(_uid!, updated);
      if (mounted) setState(() => _tasks[index] = saved);
      await ReminderService.updateForTask(saved);
    } catch (error) {
      if (mounted) _message('Hasil misi belum tersimpan: $error');
    }
    final minutes = studiedSeconds ~/ 60;
    if (minutes > 0) await _recordFocus(minutes);
  }

  /// Sesi yang masih tercatat aktif saat aplikasi dibuka = aplikasi sempat
  /// tertutup di tengah sesi -> dicatat sebagai ditinggalkan.
  Future<void> _recoverInterruptedSession(
    String uid,
    List<StudyTask> tasks,
  ) async {
    final id = await StudyStorage.loadActiveSession(uid);
    if (id == null) return;
    await StudyStorage.clearActiveSession(uid);
    final index = tasks.indexWhere((task) => task.id == id);
    if (index < 0 || tasks[index].done) return;
    await _abandonMission(tasks[index], 0, 'Aplikasi ditutup saat sesi berjalan');
  }

  Future<void> _recordFocus(int minutes) async {
    final userId = _user?.id;
    if (userId == null) return;
    final total = await StudyStorage.addFocusMinutes(userId, minutes);
    if (!mounted) return;
    setState(() => _focusMinutes = total);
  }

  Future<void> _editProfile() async {
    final user = _user;
    if (user == null) return;
    final result = await showDialog<ProfileUpdateResult>(
      context: context,
      builder: (_) => ProfileEditDialog(service: _firebase, user: user),
    );
    if (result == null || !mounted) return;
    setState(() => _user = result.user);
    _message(
      result.emailVerificationSent
          ? 'Nama tersimpan. Verifikasi tautan di email baru, lalu masuk kembali dengan email itu.'
          : 'Profilmu berhasil diperbarui! ✨',
    );
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_uid == null) {
      return AuthPage(service: _firebase, onSignedIn: _signIn);
    }
    if (_firebaseUnavailable) {
      return _ApiUnavailablePage(
        error: _firebaseError ?? 'Firebase belum terhubung.',
        onRetry: _retryApi,
        onLogout: _logout,
      );
    }
    if (_plan == null) {
      return OnboardingPage(
        userName: _user?.name ?? '',
        onSubmit: (mode, time) => _createPlan(mode, time),
      );
    }
    final plan = _plan!;
    final abandonedCount = _tasks
        .where((task) => !task.done && task.abandons.isNotEmpty)
        .length;
    final pages = [
      DashboardPage(
        tasks: _tasks,
        plan: plan,
        onChangePlan: _changePlan,
        focusMinutes: _focusMinutes,
        user: _user!,
        onToggle: _toggleTask,
        onStartMission: _startMission,
        onOpenSchedule: () => setState(() => _tab = 1),
        onEditProfile: _editProfile,
        onLogout: _logout,
      ),
      SchedulePage(
        tasks: _tasks,
        onAdd: _addTask,
        onEdit: _editTask,
        onDelete: _deleteTask,
        onToggle: _toggleTask,
        onStartMission: _startMission,
      ),
      RecapPage(
        tasks: _tasks,
        onRetry: (task) => _startMission(task, replace: false),
      ),
      FocusPage(
        key: ValueKey(plan.mode),
        initialMinutes: plan.mode.minutesPerSubject,
        onSessionComplete: _recordFocus,
      ),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (value) => setState(() => _tab = value),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Ringkasan',
          ),
          const NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Jadwal',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: abandonedCount > 0,
              label: Text('$abandonedCount'),
              child: const Icon(Icons.history_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: abandonedCount > 0,
              label: Text('$abandonedCount'),
              child: const Icon(Icons.history),
            ),
            label: 'Rekap',
          ),
          const NavigationDestination(
            icon: Icon(Icons.timer_outlined),
            selectedIcon: Icon(Icons.timer),
            label: 'Fokus',
          ),
        ],
      ),
    );
  }
}

class _ApiUnavailablePage extends StatelessWidget {
  const _ApiUnavailablePage({
    required this.error,
    required this.onRetry,
    required this.onLogout,
  });

  final String error;
  final VoidCallback onRetry;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF0D8),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(
                        Icons.cloud_off_outlined,
                        color: Color(0xFFD28A31),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Firebase belum terhubung',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: navy,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      error,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: muted),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Periksa koneksi internet, konfigurasi Firebase, dan aturan Firestore.',
                      textAlign: TextAlign.center,
                      style: TextStyle(height: 1.5),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: onRetry,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Coba lagi'),
                      ),
                    ),
                    TextButton(
                      onPressed: onLogout,
                      child: const Text('Keluar akun'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.tasks,
    required this.plan,
    required this.onChangePlan,
    required this.onStartMission,
    required this.focusMinutes,
    required this.user,
    required this.onToggle,
    required this.onOpenSchedule,
    required this.onEditProfile,
    required this.onLogout,
  });
  final List<StudyTask> tasks;
  final StudyPlan plan;
  final VoidCallback onChangePlan;
  final ValueChanged<StudyTask> onStartMission;
  final int focusMinutes;
  final StudyUser user;
  final Future<void> Function(StudyTask) onToggle;
  final VoidCallback onOpenSchedule;
  final VoidCallback onEditProfile;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    bool isToday(StudyTask task) =>
        task.scheduledAt.year == now.year &&
        task.scheduledAt.month == now.month &&
        task.scheduledAt.day == now.day;
    final completed = tasks.where((task) => task.done).length;
    final progress = tasks.isEmpty ? 0.0 : completed / tasks.length;
    final todayTasks = tasks.where(isToday).toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    final todayDone = todayTasks.where((task) => task.done).length;
    final upcoming =
        tasks
            .where(
              (task) =>
                  !task.done && task.scheduledAt.isAfter(now) && !isToday(task),
            )
            .toList()
          ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: teal,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(Icons.auto_stories_rounded, color: lemon),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'StudyFlow',
                      style: TextStyle(
                        color: navy,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Hai, ${user.name.split(' ').first}! ✨',
                      style: const TextStyle(
                        color: muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onOpenSchedule,
                icon: const Icon(Icons.add_circle_outline),
                color: teal,
                tooltip: 'Tambah jadwal',
              ),
              PopupMenuButton<String>(
                tooltip: 'Akun pengguna',
                onSelected: (value) {
                  if (value == 'logout') onLogout();
                  if (value == 'profile') onEditProfile();
                  if (value == 'plan') onChangePlan();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'profile', child: Text('Profil')),
                  PopupMenuItem(
                    value: 'plan',
                    child: Text('Ubah target belajar'),
                  ),
                  PopupMenuItem(value: 'logout', child: Text('Keluar akun')),
                ],
                child: CircleAvatar(
                  radius: 20,
                  backgroundColor: bubblePink,
                  child: Text(
                    user.name.isEmpty ? 'U' : user.name[0].toUpperCase(),
                    style: const TextStyle(
                      color: navy,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: teal,
              borderRadius: BorderRadius.circular(30),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x243547B8),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .16),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: const Text(
                              '✨ FOKUS HARI INI',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                letterSpacing: 1,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Siap tembus\nUTBK! 🎯',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 25,
                              height: 1.08,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            '$todayDone dari ${todayTasks.length} sesi hari ini selesai',
                            style: const TextStyle(color: Color(0xFFE5E8FF)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 72,
                      height: 72,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: lemon,
                        borderRadius: BorderRadius.circular(25),
                      ),
                      child: const Text('🌱', style: TextStyle(fontSize: 40)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    color: lemon,
                    backgroundColor: Colors.white24,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${(progress * 100).round()}% progres rencana UTBK',
                  style: const TextStyle(
                    color: Color(0xFFE5E8FF),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _SummaryCard(
                  icon: Icons.check_circle_outline,
                  value: '$completed/${tasks.length}',
                  caption: 'Sesi selesai',
                  tint: lemon,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _SummaryCard(
                  icon: Icons.timer_outlined,
                  value: _formatMinutes(focusMinutes),
                  caption: 'Fokus hari ini',
                  tint: bubblePink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PlanSummaryCard(plan: plan, onChange: onChangePlan),
          const SizedBox(height: 24),
          const Text(
            'Misi hari ini',
            style: TextStyle(
              color: navy,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          if (todayTasks.isEmpty)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: mint,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Row(
                children: [
                  Text('😴', style: TextStyle(fontSize: 34)),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Tidak ada sesi hari ini. Istirahat yang cukup ya!',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            )
          else
            ...todayTasks.map(
              (task) => SessionTile(
                task: task,
                onToggle: () => onToggle(task),
                onTap: () => _openDetail(context, task),
              ),
            ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Sesi berikutnya',
                style: TextStyle(
                  color: navy,
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton(
                onPressed: onOpenSchedule,
                child: const Text('Lihat semua'),
              ),
            ],
          ),
          if (upcoming.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: lilac,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Row(
                children: [
                  const Text('🪴', style: TextStyle(fontSize: 38)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: const Text(
                      'Belum ada sesi lain yang menunggu. Mantap!',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    onPressed: onOpenSchedule,
                    tooltip: 'Tambah misi',
                    icon: const Icon(Icons.add_circle, color: navy, size: 28),
                  ),
                ],
              ),
            )
          else
            ...upcoming
                .take(3)
                .map(
                  (task) => SessionTile(
                    task: task,
                    onTap: () => _openDetail(context, task),
                  ),
                ),
        ],
      ),
    );
  }

  void _openDetail(BuildContext context, StudyTask task) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => TaskDetailPage(
        task: task,
        onToggle: task.auto
            ? null
            : () async {
                await onToggle(task);
                if (context.mounted) Navigator.pop(context);
              },
        onStart: () => onStartMission(task),
      ),
    ),
  );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.icon,
    required this.value,
    required this.caption,
    required this.tint,
  });
  final IconData icon;
  final String value;
  final String caption;
  final Color tint;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: const Color(0xFFF0EBD9)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: teal, size: 20),
        ),
        const SizedBox(height: 11),
        Text(
          value,
          style: const TextStyle(
            color: navy,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          caption,
          style: const TextStyle(color: Colors.black54, fontSize: 12),
        ),
      ],
    ),
  );
}

class SchedulePage extends StatefulWidget {
  const SchedulePage({
    super.key,
    required this.tasks,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onToggle,
    required this.onStartMission,
  });
  final List<StudyTask> tasks;
  final VoidCallback onAdd;
  final ValueChanged<StudyTask> onEdit;
  final ValueChanged<StudyTask> onDelete;
  final Future<void> Function(StudyTask) onToggle;
  final ValueChanged<StudyTask> onStartMission;

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final onStartMission = widget.onStartMission;
    final tasks = widget.tasks;
    final onAdd = widget.onAdd;
    final onEdit = widget.onEdit;
    final onDelete = widget.onDelete;
    final onToggle = widget.onToggle;
    final all = [...tasks]
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final windowEnd = DateTime(today.year, today.month, today.day + 8);
    // Default: 7 hari ke depan + sesi terlewat yang belum selesai.
    final sorted = _showAll
        ? all
        : all
              .where(
                (task) =>
                    task.scheduledAt.isBefore(windowEnd) &&
                    (!task.scheduledAt.isBefore(today) || !task.done),
              )
              .toList();
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 4),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Jadwalku 🎨',
                      style: TextStyle(
                        color: navy,
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: onAdd,
                    icon: const Icon(Icons.add),
                    label: const Text('Tambah'),
                    style: FilledButton.styleFrom(
                      backgroundColor: navy,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 16),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Jadwal UTBK otomatis + sesi tambahan buatanmu.',
                style: TextStyle(color: Colors.black54),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            sliver: SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 15,
                ),
                decoration: BoxDecoration(
                  color: lemon,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Row(
                  children: [
                    Text('🎯', style: TextStyle(fontSize: 28)),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Rencana kecil hari ini = kamu yang lebih siap besok!',
                        style: TextStyle(
                          color: navy,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            sliver: SliverToBoxAdapter(
              child: Wrap(
                spacing: 9,
                children: [
                  ChoiceChip(
                    label: const Text('7 hari ke depan'),
                    selected: !_showAll,
                    onSelected: (_) => setState(() => _showAll = false),
                    selectedColor: lemon,
                    shape: const StadiumBorder(),
                  ),
                  ChoiceChip(
                    label: Text('Semua (${all.length})'),
                    selected: _showAll,
                    onSelected: (_) => setState(() => _showAll = true),
                    selectedColor: lemon,
                    shape: const StadiumBorder(),
                  ),
                ],
              ),
            ),
          ),
          if (sorted.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('🪴', style: TextStyle(fontSize: 64)),
                      const SizedBox(height: 12),
                      const Text(
                        'Halamanmu masih kosong!',
                        style: TextStyle(
                          color: navy,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text('Tidak ada sesi pada rentang ini.'),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: onAdd,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Tambah sesi'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverList.builder(
                itemCount: sorted.length,
                itemBuilder: (context, index) {
                  final task = sorted[index];
                  return SessionTile(
                    task: task,
                    onToggle: () => onToggle(task),
                    onEdit: () => onEdit(task),
                    onDelete: () => onDelete(task),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TaskDetailPage(
                          task: task,
                          onToggle: task.auto
                              ? null
                              : () async {
                                  await onToggle(task);
                                  if (context.mounted) Navigator.pop(context);
                                },
                          onStart: () => onStartMission(task),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class SessionTile extends StatelessWidget {
  const SessionTile({
    super.key,
    required this.task,
    this.onTap,
    this.onToggle,
    this.onEdit,
    this.onDelete,
  });
  final StudyTask task;
  final VoidCallback? onTap;
  final VoidCallback? onToggle;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => Card(
    color: task.tint,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 10),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
      side: BorderSide(color: task.color.withValues(alpha: .12)),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 56,
              decoration: BoxDecoration(
                color: task.tint,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(task.icon, color: task.color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${task.day} · ${task.time}',
                    style: const TextStyle(
                      color: navy,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    task.title,
                    style: TextStyle(
                      color: navy,
                      fontWeight: FontWeight.w800,
                      decoration: task.done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  Text(
                    '${task.course} · ${task.duration}',
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                  if (!task.done && task.abandons.isNotEmpty)
                    const Text(
                      'Pernah ditinggalkan',
                      style: TextStyle(
                        color: Color(0xFFB3261E),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  if (task.reminderEnabled)
                    const Text(
                      'Pengingat aktif',
                      style: TextStyle(
                        color: teal,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
            if (onToggle != null)
              task.auto
                  // Misi UTBK dicentang otomatis oleh timer, bukan manual.
                  ? Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Icon(
                        task.done
                            ? Icons.check_circle
                            : Icons.play_circle_outline,
                        color: task.done ? teal : task.color,
                        size: 28,
                      ),
                    )
                  : Checkbox(
                      value: task.done,
                      activeColor: teal,
                      onChanged: (_) => onToggle!(),
                    ),
            if (onEdit != null)
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') onEdit!();
                  if (value == 'delete') onDelete!();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Ubah')),
                  PopupMenuItem(value: 'delete', child: Text('Hapus')),
                ],
              ),
            if (onEdit == null && onToggle == null)
              const Icon(Icons.chevron_right, color: Colors.black38),
          ],
        ),
      ),
    ),
  );
}

class TaskFormPage extends StatefulWidget {
  const TaskFormPage({super.key, this.existing});
  final StudyTask? existing;
  @override
  State<TaskFormPage> createState() => _TaskFormPageState();
}

class _TaskFormPageState extends State<TaskFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _course;
  late final TextEditingController _notes;
  late DateTime _scheduledAt;
  late int _duration;
  late String _priority;
  late bool _reminder;

  @override
  void initState() {
    super.initState();
    final task = widget.existing;
    _title = TextEditingController(text: task?.title ?? '');
    _course = TextEditingController(text: task?.course ?? '');
    _notes = TextEditingController(text: task?.notes ?? '');
    final now = DateTime.now();
    _scheduledAt =
        task?.scheduledAt ?? DateTime(now.year, now.month, now.day + 1, 9);
    _duration = task?.durationMinutes ?? 45;
    _priority = task?.priority ?? 'Sedang';
    _reminder = task?.reminderEnabled ?? false;
  }

  @override
  void dispose() {
    _title.dispose();
    _course.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _scheduledAt.isBefore(DateTime.now())
          ? DateTime.now()
          : _scheduledAt,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(
        () => _scheduledAt = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _scheduledAt.hour,
          _scheduledAt.minute,
        ),
      );
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt),
    );
    if (picked != null) {
      setState(
        () => _scheduledAt = DateTime(
          _scheduledAt.year,
          _scheduledAt.month,
          _scheduledAt.day,
          picked.hour,
          picked.minute,
        ),
      );
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    if (!_scheduledAt.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih waktu yang masih akan datang.')),
      );
      return;
    }
    final old = widget.existing;
    Navigator.pop(
      context,
      StudyTask(
        id:
            old?.id ??
            DateTime.now().microsecondsSinceEpoch.remainder(2147483647),
        remoteId: old?.remoteId,
        title: _title.text.trim(),
        course: _course.text.trim(),
        scheduledAt: _scheduledAt,
        durationMinutes: _duration,
        priority: _priority,
        notes: _notes.text.trim(),
        done: old?.done ?? false,
        reminderEnabled: _reminder,
        auto: old?.auto ?? false,
        abandons: old?.abandons ?? const [],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.existing == null ? 'Misi baru ✨' : 'Edit misi ✏️'),
    ),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: lilac,
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Row(
              children: [
                Text('🖍️', style: TextStyle(fontSize: 34)),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Bikin rencana yang terasa ringan dan seru.',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: _title,
            decoration: const InputDecoration(
              labelText: 'Nama sesi',
              border: OutlineInputBorder(),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Nama sesi perlu diisi.'
                : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _course,
            decoration: const InputDecoration(
              labelText: 'Mata pelajaran',
              border: OutlineInputBorder(),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Mata pelajaran perlu diisi.'
                : null,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_month),
                  label: Text(_dateLabel(_scheduledAt)),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: _pickTime,
                icon: const Icon(Icons.schedule),
                label: Text(_timeLabel(_scheduledAt)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<int>(
            initialValue: _duration,
            decoration: const InputDecoration(
              labelText: 'Durasi',
              border: OutlineInputBorder(),
            ),
            items: const [20, 25, 40, 45, 50, 60, 90]
                .map(
                  (value) => DropdownMenuItem(
                    value: value,
                    child: Text('$value menit'),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => _duration = value);
            },
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _priority,
            decoration: const InputDecoration(
              labelText: 'Prioritas',
              border: OutlineInputBorder(),
            ),
            items: const ['Tinggi', 'Sedang', 'Rendah']
                .map(
                  (value) => DropdownMenuItem(value: value, child: Text(value)),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => _priority = value);
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _notes,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Catatan belajar',
              border: OutlineInputBorder(),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ingatkan 10 menit sebelumnya'),
            subtitle: const Text('Notifikasi lokal di perangkat ini'),
            value: _reminder,
            activeThumbColor: teal,
            onChanged: (value) => setState(() => _reminder = value),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _save,
            style: FilledButton.styleFrom(
              backgroundColor: navy,
              padding: const EdgeInsets.all(15),
            ),
            child: const Text('Simpan misi 🚀'),
          ),
        ],
      ),
    ),
  );
}

class TaskDetailPage extends StatelessWidget {
  const TaskDetailPage({
    super.key,
    required this.task,
    this.onToggle,
    this.onStart,
  });
  final StudyTask task;
  final VoidCallback? onToggle;
  final VoidCallback? onStart;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detail misi ✨')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          height: 165,
          decoration: BoxDecoration(
            color: task.tint,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                right: 20,
                top: 10,
                child: Text(
                  '✦',
                  style: TextStyle(color: task.color, fontSize: 30),
                ),
              ),
              Icon(task.icon, color: task.color, size: 68),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          task.course.toUpperCase(),
          style: const TextStyle(
            color: teal,
            fontSize: 11,
            letterSpacing: 1.2,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          task.title,
          style: const TextStyle(
            color: navy,
            fontSize: 25,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 16),
        _detailRow(
          Icons.schedule,
          'Waktu',
          '${_dateLabel(task.scheduledAt)}, ${task.time}',
        ),
        _detailRow(Icons.timer_outlined, 'Durasi', task.duration),
        _detailRow(Icons.flag_outlined, 'Prioritas', task.priority),
        _detailRow(
          Icons.notifications_outlined,
          'Pengingat',
          task.reminderEnabled ? 'Aktif' : 'Nonaktif',
        ),
        if (task.abandons.isNotEmpty)
          _detailRow(
            Icons.history,
            'Riwayat',
            'Ditinggalkan ${task.abandons.length}×',
          ),
        const SizedBox(height: 18),
        const Text(
          'Catatan belajar',
          style: TextStyle(
            color: navy,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          task.notes.isEmpty ? 'Belum ada catatan.' : task.notes,
          style: const TextStyle(color: Colors.black54, height: 1.6),
        ),
        const SizedBox(height: 22),
        if (task.auto && onStart != null)
          task.done
              ? Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: lemon,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle, color: navy),
                      SizedBox(width: 8),
                      Text(
                        'Misi selesai',
                        style: TextStyle(
                          color: navy,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                )
              : FilledButton.icon(
                  onPressed: onStart,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    task.abandons.isEmpty ? 'Mulai misi' : 'Ulangi misi',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: navy,
                    padding: const EdgeInsets.all(16),
                  ),
                ),
        if (onToggle != null)
          FilledButton.icon(
            onPressed: onToggle,
            icon: Icon(task.done ? Icons.undo : Icons.check),
            label: Text(task.done ? 'Tandai belum selesai' : 'Tandai selesai'),
            style: FilledButton.styleFrom(
              backgroundColor: navy,
              padding: const EdgeInsets.all(15),
            ),
          ),
      ],
    ),
  );
}

Widget _detailRow(IconData icon, String title, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 8),
  child: Row(
    children: [
      Icon(icon, size: 19, color: teal),
      const SizedBox(width: 10),
      SizedBox(
        width: 85,
        child: Text(title, style: const TextStyle(color: Colors.black54)),
      ),
      Expanded(
        child: Text(
          value,
          style: const TextStyle(color: navy, fontWeight: FontWeight.w600),
        ),
      ),
    ],
  ),
);

class FocusPage extends StatefulWidget {
  const FocusPage({
    super.key,
    required this.onSessionComplete,
    this.initialMinutes = 25,
  });
  final ValueChanged<int> onSessionComplete;
  final int initialMinutes;
  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> {
  Timer? _timer;
  late int _minutes = widget.initialMinutes;
  late int _remainingSeconds = widget.initialMinutes * 60;
  bool _running = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    if (_running || _remainingSeconds == 0) return;
    await ReminderService.requestPermission();
    try {
      await ReminderService.scheduleFocusComplete(_remainingSeconds);
    } catch (_) {
      // The in-app timer still works when notification permission is unavailable.
    }
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() {
          _remainingSeconds = 0;
          _running = false;
        });
        widget.onSessionComplete(_minutes);
        ReminderService.showFocusComplete();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Sesi fokus selesai. Waktunya istirahat sejenak!'),
            ),
          );
        }
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  void _pause() {
    _timer?.cancel();
    ReminderService.cancelFocusComplete();
    setState(() => _running = false);
  }

  void _reset([int? duration]) {
    _timer?.cancel();
    ReminderService.cancelFocusComplete();
    setState(() {
      _running = false;
      if (duration != null) _minutes = duration;
      _remainingSeconds = _minutes * 60;
    });
  }

  @override
  Widget build(BuildContext context) {
    final progress = 1 - (_remainingSeconds / (_minutes * 60));
    final mm = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final ss = (_remainingSeconds % 60).toString().padLeft(2, '0');
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          const Text(
            'Fokus club ⏰',
            style: TextStyle(
              color: navy,
              fontSize: 25,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Ambil napas, pilih misi, lalu mulai pelan-pelan.',
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 20),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: lemon,
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Text(
                '✨ WAKTU UNTUK DIRIMU ✨',
                style: TextStyle(
                  color: navy,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: .7,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: Container(
              width: 285,
              height: 285,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: lilac,
                borderRadius: BorderRadius.circular(38),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 235,
                    height: 235,
                    child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 13,
                      backgroundColor: bubblePink,
                      color: navy,
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('🧠', style: TextStyle(fontSize: 34)),
                      const SizedBox(height: 8),
                      Text(
                        '$mm:$ss',
                        style: const TextStyle(
                          color: navy,
                          fontSize: 44,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        _running ? 'Sedang fokus' : 'Siap memulai',
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),
          const Center(
            child: Text(
              'Durasi sesi',
              style: TextStyle(color: navy, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 9,
            children: const [20, 25, 45, 60]
                .map(
                  (value) => ChoiceChip(
                    label: Text('$value menit'),
                    selected: _minutes == value,
                    onSelected: _running ? null : (_) => _reset(value),
                    selectedColor: lemon,
                    shape: const StadiumBorder(),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: _remainingSeconds == 0
                    ? () => _reset()
                    : _running
                    ? _pause
                    : _start,
                icon: Icon(
                  _remainingSeconds == 0
                      ? Icons.refresh
                      : _running
                      ? Icons.pause
                      : Icons.play_arrow,
                ),
                label: Text(
                  _remainingSeconds == 0
                      ? 'Mulai lagi'
                      : _running
                      ? 'Jeda'
                      : 'Mulai',
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: navy,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 25,
                    vertical: 14,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: _reset,
                icon: const Icon(Icons.refresh),
                label: const Text('Ulangi'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _dateLabel(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
String _timeLabel(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}.${date.minute.toString().padLeft(2, '0')}';
String _formatMinutes(int minutes) => minutes >= 60
    ? '${minutes ~/ 60} jam ${minutes % 60 == 0 ? '' : '${minutes % 60} mnt'}'
          .trim()
    : '$minutes mnt';
