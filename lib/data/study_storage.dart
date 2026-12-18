import 'package:shared_preferences/shared_preferences.dart';

class StudyStorage {
  static final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  static Future<int> loadTodayFocusMinutes(String userId) async {
    final today = _todayKey(DateTime.now());
    if (await _preferences.getString(_focusDayKey(userId)) != today) return 0;
    return await _preferences.getInt(_focusMinutesKey(userId)) ?? 0;
  }

  static Future<int> addFocusMinutes(String userId, int minutes) async {
    final today = _todayKey(DateTime.now());
    final oldDay = await _preferences.getString(_focusDayKey(userId));
    final current = oldDay == today
        ? (await _preferences.getInt(_focusMinutesKey(userId)) ?? 0)
        : 0;
    final updated = current + minutes;
    await _preferences.setString(_focusDayKey(userId), today);
    await _preferences.setInt(_focusMinutesKey(userId), updated);
    return updated;
  }

  /// Sesi misi yang sedang berjalan. Bila aplikasi tertutup di tengah sesi,
  /// saat dibuka lagi misi itu dicatat sebagai ditinggalkan.
  static Future<void> saveActiveSession(String userId, int taskId) =>
      _preferences.setInt(_activeKey(userId), taskId);

  static Future<int?> loadActiveSession(String userId) =>
      _preferences.getInt(_activeKey(userId));

  static Future<void> clearActiveSession(String userId) =>
      _preferences.remove(_activeKey(userId));

  static String _activeKey(String userId) => 'studyflow_active_${userId}_task';

  static String _focusMinutesKey(String userId) =>
      'studyflow_focus_${userId}_minutes';
  static String _focusDayKey(String userId) => 'studyflow_focus_${userId}_day';

  static String _todayKey(DateTime date) =>
      '${date.year}-${date.month}-${date.day}';
}
