import 'package:flutter/material.dart';

import 'data/learning_data.dart';

const _navy = Color(0xFF20213B);
const _muted = Color(0xFF77748C);
const _lemon = Color(0xFFDDF36D);

/// Tab Rekap: misi yang pernah ditinggalkan dan belum diselesaikan.
/// Begitu misinya diulang sampai selesai, ia hilang dari daftar ini.
class RecapPage extends StatelessWidget {
  const RecapPage({super.key, required this.tasks, required this.onRetry});

  final List<StudyTask> tasks;
  final ValueChanged<StudyTask> onRetry;

  @override
  Widget build(BuildContext context) {
    final left =
        tasks.where((task) => !task.done && task.abandons.isNotEmpty).toList()
          ..sort((a, b) => b.lastAbandon!.at.compareTo(a.lastAbandon!.at));
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
        children: [
          const Text(
            'Rekap misi 🧾',
            style: TextStyle(
              color: _navy,
              fontSize: 25,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          if (left.isEmpty)
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: _lemon,
                borderRadius: BorderRadius.circular(26),
              ),
              child: const Row(
                children: [
                  Text('🎉', style: TextStyle(fontSize: 38)),
                  SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Tidak ada misi yang ditinggalkan.',
                      style: TextStyle(
                        color: _navy,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            Text(
              '${left.length} misi menunggu diulang',
              style: const TextStyle(
                color: _muted,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            for (final task in left)
              _RecapTile(task: task, onRetry: () => onRetry(task)),
          ],
        ],
      ),
    );
  }
}

class _RecapTile extends StatelessWidget {
  const _RecapTile({required this.task, required this.onRetry});

  final StudyTask task;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final last = task.lastAbandon!;
    final studied = last.studiedSeconds ~/ 60;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: task.tint,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: task.color.withValues(alpha: .12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(task.icon, color: task.color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  task.title,
                  style: const TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (task.abandons.length > 1)
                Text(
                  '${task.abandons.length}×',
                  style: TextStyle(
                    color: task.color,
                    fontWeight: FontWeight.w900,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Belajar $studied dari ${task.durationMinutes} mnt · '
            '${_when(last.at)}',
            style: const TextStyle(color: _muted, fontSize: 12),
          ),
          Text(
            last.reason,
            style: const TextStyle(color: _muted, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.replay, size: 18),
              label: const Text('Ulangi'),
              style: FilledButton.styleFrom(
                backgroundColor: _navy,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _when(DateTime time) {
  const days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  return '${days[time.weekday - 1]} '
      '${time.hour.toString().padLeft(2, '0')}.${time.minute.toString().padLeft(2, '0')}';
}
