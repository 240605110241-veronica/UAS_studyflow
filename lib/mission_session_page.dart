import 'dart:async';

import 'package:flutter/material.dart';

import 'data/learning_data.dart';
import 'data/reminder_service.dart';

const _navy = Color(0xFF20213B);
const _teal = Color(0xFF3547B8);
const _muted = Color(0xFF77748C);
const _lemon = Color(0xFFDDF36D);
const _lilac = Color(0xFFE4E5FF);
const _pink = Color(0xFFFFD8EC);

/// Batas satu kali istirahat. Lewat dari ini, misi dianggap ditinggalkan.
const maxMissionBreakSeconds = 10 * 60;

enum _Phase { running, onBreak, completed, abandoned }

/// Timer satu misi: mulai -> (istirahat -> lanjut)* -> selesai otomatis.
/// Misi hanya tercentang bila timer habis. Berhenti, keluar, atau istirahat
/// terlalu lama dicatat sebagai "ditinggalkan".
class MissionSessionPage extends StatefulWidget {
  const MissionSessionPage({
    super.key,
    required this.task,
    required this.onStarted,
    required this.onCompleted,
    required this.onAbandoned,
  });

  final StudyTask task;
  final Future<void> Function() onStarted;
  final Future<void> Function(int studiedSeconds) onCompleted;
  final Future<void> Function(int studiedSeconds, String reason) onAbandoned;

  @override
  State<MissionSessionPage> createState() => _MissionSessionPageState();
}

class _MissionSessionPageState extends State<MissionSessionPage> {
  Timer? _ticker;
  _Phase _phase = _Phase.running;
  late final int _totalSeconds = widget.task.durationMinutes * 60;
  late int _remaining = _totalSeconds;
  DateTime? _endAt;
  DateTime? _breakEndAt;
  int _breakRemaining = maxMissionBreakSeconds;
  int _studiedAtEnd = 0;
  bool _reported = false;

  bool get _active => _phase == _Phase.running || _phase == _Phase.onBreak;

  @override
  void initState() {
    super.initState();
    unawaited(_safe(widget.onStarted));
    _startRunning();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _safe(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      // Notifikasi/penyimpanan gagal tidak boleh menghentikan timer.
    }
  }

  int _secondsUntil(DateTime time) =>
      (time.difference(DateTime.now()).inMilliseconds / 1000).ceil();

  void _startRunning() {
    _endAt = DateTime.now().add(Duration(seconds: _remaining));
    final seconds = _remaining;
    unawaited(_safe(() => ReminderService.scheduleFocusComplete(seconds)));
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!mounted || _reported) return;
    if (_phase == _Phase.running) {
      final left = _secondsUntil(_endAt!);
      if (left <= 0) {
        _complete();
      } else {
        setState(() => _remaining = left);
      }
    } else if (_phase == _Phase.onBreak) {
      final left = _secondsUntil(_breakEndAt!);
      if (left <= 0) {
        _abandon('Istirahat terlalu lama');
      } else {
        setState(() => _breakRemaining = left);
      }
    }
  }

  void _pause() {
    if (_phase != _Phase.running) return;
    final left = _secondsUntil(_endAt!).clamp(0, _totalSeconds).toInt();
    unawaited(_safe(ReminderService.cancelFocusComplete));
    setState(() {
      _remaining = left;
      _endAt = null;
      _breakEndAt = DateTime.now().add(
        const Duration(seconds: maxMissionBreakSeconds),
      );
      _breakRemaining = maxMissionBreakSeconds;
      _phase = _Phase.onBreak;
    });
  }

  void _resume() {
    if (_phase != _Phase.onBreak) return;
    setState(() {
      _breakEndAt = null;
      _phase = _Phase.running;
    });
    _startRunning();
  }

  int _studiedNow() {
    var remaining = _remaining;
    if (_phase == _Phase.running && _endAt != null) {
      remaining = _secondsUntil(_endAt!);
    }
    return (_totalSeconds - remaining).clamp(0, _totalSeconds).toInt();
  }

  Future<void> _complete() async {
    if (_reported) return;
    _reported = true;
    _ticker?.cancel();
    setState(() {
      _remaining = 0;
      _studiedAtEnd = _totalSeconds;
      _phase = _Phase.completed;
    });
    unawaited(_safe(ReminderService.showFocusComplete));
    await _safe(() => widget.onCompleted(_totalSeconds));
  }

  Future<void> _abandon(String reason) async {
    if (_reported) return;
    _reported = true;
    _ticker?.cancel();
    final studied = _studiedNow();
    unawaited(_safe(ReminderService.cancelFocusComplete));
    if (mounted) {
      setState(() {
        _studiedAtEnd = studied;
        _phase = _Phase.abandoned;
      });
    }
    await _safe(() => widget.onAbandoned(studied, reason));
  }

  Future<bool> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tinggalkan misi?'),
        content: const Text(
          'Misi tidak akan tercentang dan masuk ke Rekap.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Lanjut belajar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Tinggalkan'),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  Future<void> _stop() async {
    if (await _confirmLeave()) await _abandon('Berhenti sebelum selesai');
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_active,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      if (await _confirmLeave()) {
        unawaited(_abandon('Keluar dari sesi'));
        if (context.mounted) Navigator.of(context).pop();
      }
    },
    child: Scaffold(
      appBar: AppBar(title: const Text('Misi')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: _active ? _timerView() : _resultView(),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _timerView() {
    final task = widget.task;
    final onBreak = _phase == _Phase.onBreak;
    final progress = 1 - (_remaining / _totalSeconds);
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: task.tint,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Text(
            task.subject?.code ?? task.course,
            style: TextStyle(color: task.color, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          task.title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _navy,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 24),
        Container(
          width: 280,
          height: 280,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: onBreak ? _pink : _lilac,
            borderRadius: BorderRadius.circular(38),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 230,
                height: 230,
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 13,
                  backgroundColor: Colors.white,
                  color: _navy,
                  strokeCap: StrokeCap.round,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    onBreak ? '☕' : '🧠',
                    style: const TextStyle(fontSize: 32),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _mmss(_remaining),
                    style: const TextStyle(
                      color: _navy,
                      fontSize: 44,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    onBreak ? 'Istirahat' : 'Sedang fokus',
                    style: const TextStyle(color: Colors.black54),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (onBreak)
          Text(
            'Lanjut dalam ${_mmss(_breakRemaining)} atau misi ditinggalkan',
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, fontWeight: FontWeight.w600),
          ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: onBreak ? _resume : _pause,
              icon: Icon(onBreak ? Icons.play_arrow : Icons.coffee_outlined),
              label: Text(onBreak ? 'Lanjut' : 'Istirahat'),
              style: FilledButton.styleFrom(
                backgroundColor: _navy,
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 14,
                ),
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: _stop,
              icon: const Icon(Icons.stop_rounded),
              label: const Text('Berhenti'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _resultView() {
    final done = _phase == _Phase.completed;
    final studiedMinutes = _studiedAtEnd ~/ 60;
    return Column(
      children: [
        const SizedBox(height: 24),
        Text(done ? '🎉' : '🌧️', style: const TextStyle(fontSize: 72)),
        const SizedBox(height: 14),
        Text(
          done ? 'Misi selesai!' : 'Misi ditinggalkan',
          style: const TextStyle(
            color: _navy,
            fontSize: 26,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          done
              ? '${widget.task.durationMinutes} menit fokus tercatat.'
              : 'Belajar $studiedMinutes dari ${widget.task.durationMinutes} menit. '
                    'Ulangi dari tab Rekap.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.black54, height: 1.4),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: done ? _lemon : _pink,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                done ? Icons.check_circle : Icons.history,
                color: _navy,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                done ? 'Tercentang otomatis' : 'Belum tercentang',
                style: const TextStyle(
                  color: _navy,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          style: FilledButton.styleFrom(
            backgroundColor: _teal,
            padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 15),
          ),
          child: const Text('Kembali'),
        ),
      ],
    );
  }
}

String _mmss(int seconds) =>
    '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
