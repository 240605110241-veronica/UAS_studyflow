import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/data/learning_data.dart';

void main() {
  StudyTask sample() => StudyTask(
    id: 1,
    title: 'PU · Penalaran induktif',
    course: 'Penalaran Umum (PU)',
    scheduledAt: DateTime(2026, 12, 18, 19),
    durationMinutes: 45,
    priority: 'Sedang',
    notes: '',
    auto: true,
  );

  test('riwayat ditinggalkan tersimpan dan terbaca kembali', () {
    final task = sample().copyWith(
      abandons: [
        AbandonRecord(
          at: DateTime(2026, 12, 18, 19, 20),
          studiedSeconds: 600,
          reason: 'Berhenti sebelum selesai',
        ),
      ],
    );
    final back = StudyTask.fromJson(task.toJson());
    expect(back.abandons.length, 1);
    expect(back.lastAbandon!.studiedSeconds, 600);
    expect(back.lastAbandon!.reason, 'Berhenti sebelum selesai');
    expect(back.done, isFalse);
  });

  test('copyWith(done) mempertahankan auto dan riwayat', () {
    final task = sample().copyWith(
      abandons: [
        AbandonRecord(at: DateTime(2026, 12, 18), studiedSeconds: 0, reason: 'x'),
      ],
    );
    final done = task.copyWith(done: true);
    expect(done.done, isTrue);
    expect(done.auto, isTrue);
    expect(done.abandons.length, 1);
  });

  test('tugas lama tanpa field abandons tetap terbaca', () {
    final json = sample().toJson()..remove('abandons');
    expect(StudyTask.fromJson(json).abandons, isEmpty);
  });
}
