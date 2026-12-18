import 'learning_data.dart';
import 'utbk_subject.dart';

/// Tiga pilihan durasi target belajar. Aturan pemetaannya ada di sini.
enum StudyPlanMode {
  threeMonths(
    months: 3,
    subjectsPerDay: 1,
    minutesPerSubject: 45,
    label: '3 bulan',
    tagline: 'Santai & konsisten',
  ),
  twoMonths(
    months: 2,
    subjectsPerDay: 2,
    minutesPerSubject: 25,
    label: '2 bulan',
    tagline: 'Seimbang',
  ),
  oneMonth(
    months: 1,
    subjectsPerDay: 3,
    minutesPerSubject: 20,
    label: '1 bulan',
    tagline: 'Sprint intensif',
  );

  const StudyPlanMode({
    required this.months,
    required this.subjectsPerDay,
    required this.minutesPerSubject,
    required this.label,
    required this.tagline,
  });

  final int months;
  final int subjectsPerDay;
  final int minutesPerSubject;
  final String label;
  final String tagline;

  int get totalDays => months * 30;
  int get totalSessions => totalDays * subjectsPerDay;
  int get dailyMinutes => subjectsPerDay * minutesPerSubject;

  static StudyPlanMode fromMonths(int months) => values.firstWhere(
    (mode) => mode.months == months,
    orElse: () => StudyPlanMode.threeMonths,
  );
}

/// Rencana belajar milik satu pengguna (disimpan di users/{uid}.studyPlan).
class StudyPlan {
  const StudyPlan({
    required this.mode,
    required this.startDate,
    required this.startHour,
    required this.startMinute,
  });

  final StudyPlanMode mode;

  /// Hari pertama belajar (tanpa jam).
  final DateTime startDate;
  final int startHour;
  final int startMinute;

  /// Hari pertama = hari ini bila jam mulai belum lewat, kalau sudah lewat besok.
  factory StudyPlan.create({
    required StudyPlanMode mode,
    required int startHour,
    required int startMinute,
    required DateTime now,
  }) {
    final firstSession = DateTime(
      now.year,
      now.month,
      now.day,
      startHour,
      startMinute,
    );
    final start = firstSession.isAfter(now)
        ? DateTime(now.year, now.month, now.day)
        : DateTime(now.year, now.month, now.day + 1);
    return StudyPlan(
      mode: mode,
      startDate: start,
      startHour: startHour,
      startMinute: startMinute,
    );
  }

  DateTime get endDate => DateTime(
    startDate.year,
    startDate.month,
    startDate.day + mode.totalDays - 1,
  );

  /// Hari ke-berapa sekarang (1..totalDays). 0 bila belum mulai.
  int dayNumber(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final diff = (today.difference(startDate).inHours / 24).round() + 1;
    if (diff < 1) return 0;
    return diff > mode.totalDays ? mode.totalDays : diff;
  }

  int daysLeft(DateTime now) => mode.totalDays - dayNumber(now);

  Map<String, dynamic> toJson() => {
    'months': mode.months,
    'startDate': startDate.toIso8601String(),
    'startHour': startHour,
    'startMinute': startMinute,
  };

  factory StudyPlan.fromJson(Map<String, dynamic> json) => StudyPlan(
    mode: StudyPlanMode.fromMonths(json['months'] as int? ?? 3),
    startDate: DateTime.parse(json['startDate'] as String),
    startHour: json['startHour'] as int? ?? 19,
    startMinute: json['startMinute'] as int? ?? 0,
  );
}

/// Mesin pemetaan otomatis: durasi target -> jadwal harian mapel UTBK.
class UtbkPlanner {
  UtbkPlanner._();

  /// Jeda antar mapel dalam satu hari.
  static const breakMinutes = 10;

  static List<StudyTask> generate({
    required StudyPlan plan,
    required DateTime now,
  }) {
    final mode = plan.mode;
    // Id dipakai juga sebagai id notifikasi lokal, jadi harus unik dan < 2^31.
    final baseId = (now.millisecondsSinceEpoch % 2000000) * 1000;
    final perSubjectCount = <String, int>{};
    final tasks = <StudyTask>[];
    var index = 0;

    for (var day = 0; day < mode.totalDays; day++) {
      for (var slot = 0; slot < mode.subjectsPerDay; slot++) {
        // Rotasi berkelanjutan lintas hari -> semua subtes mendapat porsi merata.
        final subject =
            utbkSubjects[(day * mode.subjectsPerDay + slot) %
                utbkSubjects.length];
        final nth = perSubjectCount.update(
          subject.code,
          (value) => value + 1,
          ifAbsent: () => 1,
        );
        final topic = subject.topics[(nth - 1) % subject.topics.length];
        final offset = slot * (mode.minutesPerSubject + breakMinutes);
        final start = DateTime(
          plan.startDate.year,
          plan.startDate.month,
          plan.startDate.day + day,
          plan.startHour,
          plan.startMinute + offset,
        );
        tasks.add(
          StudyTask(
            id: baseId + index,
            title: '${subject.code} · $topic',
            course: subject.courseLabel,
            scheduledAt: start,
            durationMinutes: mode.minutesPerSubject,
            priority: 'Sedang',
            notes:
                'Sesi ke-$nth ${subject.name}. Fokus: $topic.\n'
                'Alur: baca ringkasan materi, kerjakan soal latihan, '
                'lalu catat dan bahas soal yang salah.',
            reminderEnabled: true,
            auto: true,
          ),
        );
        index++;
      }
    }
    return tasks;
  }
}
