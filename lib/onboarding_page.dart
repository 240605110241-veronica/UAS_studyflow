import 'package:flutter/material.dart';

import 'data/study_firebase_service.dart';
import 'data/utbk_planner.dart';

const _navy = Color(0xFF20213B);
const _teal = Color(0xFF3547B8);
const _muted = Color(0xFF77748C);
const _lilac = Color(0xFFE4E5FF);

/// Layar pilih durasi target belajar UTBK. Tampil saat pertama kali masuk
/// (belum punya rencana) dan saat pengguna memilih "Ubah target belajar".
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({
    super.key,
    required this.userName,
    required this.onSubmit,
    this.initialMode,
    this.initialTime,
    this.canCancel = false,
  });

  final String userName;
  final Future<void> Function(StudyPlanMode mode, TimeOfDay startTime)
  onSubmit;
  final StudyPlanMode? initialMode;
  final TimeOfDay? initialTime;
  final bool canCancel;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  late StudyPlanMode _mode = widget.initialMode ?? StudyPlanMode.threeMonths;
  late TimeOfDay _time =
      widget.initialTime ?? const TimeOfDay(hour: 19, minute: 0);
  bool _busy = false;
  String? _error;

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(_mode, _time);
    } catch (error) {
      if (mounted) setState(() => _error = firebaseAuthMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: widget.canCancel
        ? AppBar(title: const Text('Ubah target belajar'))
        : null,
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
            children: [
              const Text('🎯', style: TextStyle(fontSize: 40)),
              const SizedBox(height: 10),
              const Text(
                'Target UTBK-mu?',
                style: TextStyle(
                  color: _navy,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 22),
              for (final mode in StudyPlanMode.values)
                _ModeCard(
                  mode: mode,
                  selected: mode == _mode,
                  onTap: _busy ? null : () => setState(() => _mode = mode),
                ),
              const SizedBox(height: 4),
              OutlinedButton.icon(
                onPressed: _busy ? null : _pickTime,
                icon: const Icon(Icons.schedule),
                label: Text('Mulai tiap hari ${_format(_time)}'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.all(15),
                  foregroundColor: _navy,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy ? null : _submit,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.auto_awesome),
                label: Text(_busy ? 'Menyusun jadwal...' : 'Mulai'),
                style: FilledButton.styleFrom(
                  backgroundColor: _navy,
                  padding: const EdgeInsets.all(16),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final StudyPlanMode mode;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        decoration: BoxDecoration(
          color: selected ? _lilac : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? _teal : const Color(0xFFF0EBD9),
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.check_circle : Icons.circle_outlined,
              color: selected ? _teal : Colors.black26,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                mode.label,
                style: const TextStyle(
                  color: _navy,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(
              '${mode.subjectsPerDay} mapel · ${mode.minutesPerSubject} mnt',
              style: const TextStyle(
                color: _muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Kartu ringkasan rencana untuk dashboard.
class PlanSummaryCard extends StatelessWidget {
  const PlanSummaryCard({
    super.key,
    required this.plan,
    required this.onChange,
  });

  final StudyPlan plan;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final day = plan.dayNumber(now);
    final total = plan.mode.totalDays;
    final started = day > 0;
    final mode = plan.mode;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFF0EBD9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Target UTBK · ${mode.label}',
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TextButton(onPressed: onChange, child: const Text('Ubah')),
            ],
          ),
          Text(
            started
                ? 'Hari ke-$day dari $total · sisa ${plan.daysLeft(now)} hari'
                : 'Dimulai besok, ${plan.startDate.day.toString().padLeft(2, '0')}/'
                      '${plan.startDate.month.toString().padLeft(2, '0')}',
            style: const TextStyle(color: _muted),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: started ? day / total : 0,
              minHeight: 8,
              color: _teal,
              backgroundColor: _lilac,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${mode.subjectsPerDay} mapel/hari × ${mode.minutesPerSubject} menit '
            '= ${mode.dailyMinutes} menit/hari',
            style: const TextStyle(color: Colors.black54, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

String _format(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}.${time.minute.toString().padLeft(2, '0')}';
