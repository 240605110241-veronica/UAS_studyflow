import 'package:flutter/material.dart';

/// Satu subtes UTBK-SNBT beserta tampilan dan daftar topik latihannya.
class UtbkSubject {
  const UtbkSubject({
    required this.code,
    required this.name,
    required this.icon,
    required this.color,
    required this.tint,
    required this.topics,
  });

  final String code;
  final String name;
  final IconData icon;
  final Color color;
  final Color tint;
  final List<String> topics;

  /// Nilai yang disimpan di field `course` pada StudyTask.
  String get courseLabel => '$name ($code)';

  /// Mencari subtes dari teks `course`. Null untuk jadwal manual lama.
  static UtbkSubject? fromCourse(String course) {
    for (final subject in utbkSubjects) {
      if (course.contains('(${subject.code})')) return subject;
    }
    return null;
  }
}

/// Urutan rotasi: selang-seling kuantitatif dan verbal supaya tidak jenuh.
const utbkSubjects = <UtbkSubject>[
  UtbkSubject(
    code: 'PU',
    name: 'Penalaran Umum',
    icon: Icons.psychology_outlined,
    color: Color(0xFF3547B8),
    tint: Color(0xFFE4E5FF),
    topics: [
      'Penalaran induktif',
      'Penalaran deduktif & silogisme',
      'Penalaran kuantitatif',
      'Analisis argumen & pernyataan',
      'Pola & logika analitis',
    ],
  ),
  UtbkSubject(
    code: 'PK',
    name: 'Pengetahuan Kuantitatif',
    icon: Icons.calculate_outlined,
    color: Color(0xFFB64F99),
    tint: Color(0xFFFFD8EC),
    topics: [
      'Aritmetika & persentase',
      'Aljabar & persamaan',
      'Geometri',
      'Statistika & peluang',
      'Perbandingan kuantitas',
    ],
  ),
  UtbkSubject(
    code: 'LBI',
    name: 'Literasi Bahasa Indonesia',
    icon: Icons.menu_book_rounded,
    color: Color(0xFFC2662D),
    tint: Color(0xFFFFE9D6),
    topics: [
      'Ide pokok & gagasan utama',
      'Menyimpulkan isi teks',
      'Mengevaluasi & mengkritik teks',
      'Hubungan antarparagraf',
      'Teks sastra & nonsastra',
    ],
  ),
  UtbkSubject(
    code: 'PM',
    name: 'Penalaran Matematika',
    icon: Icons.functions,
    color: Color(0xFF2E7D5B),
    tint: Color(0xFFDDF4E7),
    topics: [
      'Fungsi & grafik',
      'Barisan & deret',
      'Geometri bidang & ruang',
      'Peluang & statistika',
      'Soal cerita & pemodelan',
    ],
  ),
  UtbkSubject(
    code: 'LBE',
    name: 'Literasi Bahasa Inggris',
    icon: Icons.translate,
    color: Color(0xFF38669D),
    tint: Color(0xFFDCEBFF),
    topics: [
      'Main idea & purpose',
      'Vocabulary in context',
      'Inference',
      'Reference & detail questions',
      'Tone & author attitude',
    ],
  ),
  UtbkSubject(
    code: 'PPU',
    name: 'Pengetahuan & Pemahaman Umum',
    icon: Icons.public,
    color: Color(0xFF7A5BB5),
    tint: Color(0xFFEDE4FF),
    topics: [
      'Wawasan & isu terkini',
      'Pemahaman teks ilmiah',
      'Makna kata & ungkapan',
      'Hubungan antargagasan',
    ],
  ),
  UtbkSubject(
    code: 'PBM',
    name: 'Pemahaman Bacaan & Menulis',
    icon: Icons.edit_note,
    color: Color(0xFF8A7A00),
    tint: Color(0xFFF6F3C8),
    topics: [
      'Ejaan & tanda baca',
      'Kalimat efektif',
      'Struktur & kepaduan paragraf',
      'Penyuntingan kalimat',
      'Diksi & kata baku',
    ],
  ),
];
