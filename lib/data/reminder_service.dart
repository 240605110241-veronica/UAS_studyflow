import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'learning_data.dart';

class ReminderService {
  ReminderService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// Diisi id misi saat notifikasi pengingat diketuk (juga saat aplikasi
  /// dibuka dari notifikasi). MainPage membacanya lalu membuka halaman misi.
  static final ValueNotifier<String?> tappedPayload = ValueNotifier<String?>(
    null,
  );

  static void _onNotificationResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload != null && payload.isNotEmpty) tappedPayload.value = payload;
  }

  static Future<void> initialize() async {
    tz_data.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    }

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: _onNotificationResponse,
    );

    try {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        final payload = launch?.notificationResponse?.payload;
        if (payload != null && payload.isNotEmpty) {
          tappedPayload.value = payload;
        }
      }
    } catch (_) {
      // Tidak ada data peluncuran: abaikan.
    }
  }

  static Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        ) ??
        false;
  }

  static Future<void> updateForTask(StudyTask task) async {
    await _plugin.cancel(id: task.id);
    if (!task.reminderEnabled || task.done) return;
    final remindAt = task.scheduledAt.subtract(const Duration(minutes: 10));
    if (!remindAt.isAfter(DateTime.now())) return;

    await _plugin.zonedSchedule(
      id: task.id,
      title: 'Sesi belajar sebentar lagi',
      body: '${task.title} · ${task.course}',
      payload: task.id.toString(),
      scheduledDate: tz.TZDateTime.from(remindAt, tz.local),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'studyflow_schedule',
          'Pengingat belajar',
          channelDescription: 'Pengingat sepuluh menit sebelum sesi belajar.',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  /// Jadwalkan notifikasi hanya untuk sesi dalam [days] hari ke depan.
  /// Rencana UTBK berisi puluhan sesi, sedangkan iOS membatasi ±64 notifikasi
  /// terjadwal; jendela ini diperbarui setiap aplikasi dibuka.
  static Future<void> syncUpcoming(
    List<StudyTask> tasks, {
    int days = 7,
  }) async {
    final limit = DateTime.now().add(Duration(days: days));
    for (final task in tasks) {
      if (task.scheduledAt.isAfter(limit)) continue;
      try {
        await updateForTask(task);
      } catch (_) {
        // Izin notifikasi tidak boleh menghalangi data Firebase.
      }
    }
  }

  static Future<void> cancelForTask(StudyTask task) =>
      _plugin.cancel(id: task.id);

  static Future<void> scheduleFocusComplete(int seconds) =>
      _plugin.zonedSchedule(
        id: 999999,
        title: 'Sesi fokus selesai',
        body: 'Bagus! Istirahat sebentar sebelum lanjut belajar.',
        scheduledDate: tz.TZDateTime.from(
          DateTime.now().add(Duration(seconds: seconds)),
          tz.local,
        ),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'studyflow_focus',
            'Sesi fokus',
            channelDescription: 'Pemberitahuan saat timer fokus selesai.',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );

  static Future<void> cancelFocusComplete() => _plugin.cancel(id: 999999);

  static Future<void> showFocusComplete() => _plugin.show(
    id: 999999,
    title: 'Sesi fokus selesai',
    body: 'Bagus! Istirahat sebentar sebelum lanjut belajar.',
    notificationDetails: const NotificationDetails(
      android: AndroidNotificationDetails(
        'studyflow_focus',
        'Sesi fokus',
        channelDescription: 'Pemberitahuan saat timer fokus selesai.',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    ),
  );
}
