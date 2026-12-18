import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/data/utbk_planner.dart';
import 'package:studyflow/data/utbk_subject.dart';

void main() {
  // Rabu 2 Des 2026 08.00, jam belajar 19.00 -> mulai hari ini.
  final now = DateTime(2026, 12, 2, 8);

  StudyPlan planFor(StudyPlanMode mode) => StudyPlan.create(
    mode: mode,
    startHour: 19,
    startMinute: 0,
    now: now,
  );

  test('3 bulan: 1 mapel/hari, 45 menit', () {
    final tasks = UtbkPlanner.generate(
      plan: planFor(StudyPlanMode.threeMonths),
      now: now,
    );
    expect(tasks.length, 90);
    expect(tasks.every((t) => t.durationMinutes == 45), isTrue);
  });

  test('2 bulan: 2 mapel/hari, 25 menit', () {
    final tasks = UtbkPlanner.generate(
      plan: planFor(StudyPlanMode.twoMonths),
      now: now,
    );
    expect(tasks.length, 120);
    expect(tasks.every((t) => t.durationMinutes == 25), isTrue);
  });

  test('1 bulan: 3 mapel/hari, 20 menit', () {
    final tasks = UtbkPlanner.generate(
      plan: planFor(StudyPlanMode.oneMonth),
      now: now,
    );
    expect(tasks.length, 90);
    expect(tasks.every((t) => t.durationMinutes == 20), isTrue);
  });

  test('mapel dalam satu hari tidak duplikat dan tidak bertabrakan', () {
    final tasks = UtbkPlanner.generate(
      plan: planFor(StudyPlanMode.oneMonth),
      now: now,
    );
    for (var i = 0; i < tasks.length; i += 3) {
      final day = tasks.sublist(i, i + 3);
      expect(day.map((t) => t.course).toSet().length, 3);
      for (var j = 1; j < 3; j++) {
        final prevEnd = day[j - 1].scheduledAt.add(
          Duration(minutes: day[j - 1].durationMinutes),
        );
        expect(day[j].scheduledAt.isAfter(prevEnd), isTrue);
      }
    }
  });

  test('semua 7 subtes mendapat porsi merata', () {
    for (final mode in StudyPlanMode.values) {
      final tasks = UtbkPlanner.generate(plan: planFor(mode), now: now);
      final counts = <String, int>{};
      for (final t in tasks) {
        counts.update(t.course, (v) => v + 1, ifAbsent: () => 1);
      }
      expect(counts.length, utbkSubjects.length);
      final values = counts.values.toList()..sort();
      expect(values.last - values.first <= 1, isTrue);
    }
  });

  test('id unik, sesi bertanda auto, mulai besok bila jam sudah lewat', () {
    final evening = DateTime(2026, 12, 2, 20);
    final plan = StudyPlan.create(
      mode: StudyPlanMode.twoMonths,
      startHour: 19,
      startMinute: 0,
      now: evening,
    );
    expect(plan.startDate, DateTime(2026, 12, 3));
    final tasks = UtbkPlanner.generate(plan: plan, now: evening);
    expect(tasks.map((t) => t.id).toSet().length, tasks.length);
    expect(tasks.every((t) => t.auto && t.reminderEnabled), isTrue);
    expect(tasks.first.scheduledAt.isAfter(evening), isTrue);
  });

  test('StudyPlan round-trip JSON', () {
    final plan = planFor(StudyPlanMode.twoMonths);
    final back = StudyPlan.fromJson(plan.toJson());
    expect(back.mode, StudyPlanMode.twoMonths);
    expect(back.startDate, plan.startDate);
    expect(back.startHour, 19);
  });
}
