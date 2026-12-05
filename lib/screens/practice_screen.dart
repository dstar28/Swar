import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import '../data/swar_reference_audio.dart';
import '../platform/recording_platform.dart';
import '../services/pronunciation_evaluation_client.dart';
import '../services/practice_progress_store.dart';
import '../widgets/bottom_nav.dart';

class PracticeScreen extends StatefulWidget {
  final String target;
  final String transliteration;
  final String? referenceAudioAsset;
  final String? referenceId;

  const PracticeScreen({
    super.key,
    this.target = 'ट',
    this.transliteration = 'ṭa',
    this.referenceAudioAsset,
    this.referenceId,
  });

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  static const background = Color(0xFFFAF7EF);
  static const card = Color(0xFFFFFDF8);
  static const brown = Color(0xFF4D4033);
  static const blue = Color(0xFF203B91);
  static const gold = Color(0xFFC79B45);
  static const border = Color(0xFFE7DECD);

  Timer? timer;
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  Duration elapsed = Duration.zero;
  bool isRecording = false;
  bool hasSubmitted = false;
  bool isPlayingRecording = false;
  bool _isPlayingReference = false;
  bool _isEvaluating = false;
  String? _recordingPath;
  String? _evaluationError;
  PronunciationEvaluation? _evaluation;

  @override
  void initState() {
    super.initState();
    _player.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          isPlayingRecording = false;
          _isPlayingReference = false;
        });
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    if (_recordingPath != null) deleteRecording(_recordingPath!);
    _player.dispose();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> toggleRecordingPlayback() async {
    if (_recordingPath == null) return;

    if (isPlayingRecording) {
      await _player.stop();
      if (mounted) setState(() => isPlayingRecording = false);
      return;
    }

    await _player.stop();
    await _player.play(recordingSource(_recordingPath!));
    if (mounted) setState(() => isPlayingRecording = true);
  }

  Future<void> toggleReferencePlayback() async {
    final path =
        widget.referenceAudioAsset ??
        alphabetReferenceAudioAssets[widget.target];
    if (path == null) return;

    if (_isPlayingReference) {
      await _player.stop();
      if (mounted) setState(() => _isPlayingReference = false);
      return;
    }

    await _player.stop();
    await _player.play(AssetSource(path));
    if (mounted) setState(() => _isPlayingReference = true);
  }

  Future<void> toggleRecording() async {
    if (isRecording) {
      timer?.cancel();
      final path = await _recorder.stop();
      if (mounted) {
        setState(() {
          isRecording = false;
          _recordingPath = path;
          _evaluation = null;
          _evaluationError = path == null
              ? 'Recording could not be saved.'
              : null;
        });
      }
      return;
    }

    final allowed = await _recorder.hasPermission();
    if (!allowed) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone permission is required.')),
        );
      }
      return;
    }

    elapsed = Duration.zero;
    await _player.stop();
    if (_recordingPath != null) {
      deleteRecording(_recordingPath!);
    }
    final path = recordingTempPath('swar');
    await _recorder.start(
      RecordConfig(
        encoder: recordingEncoder(),
        sampleRate: 44100,
        numChannels: 1,
      ),
      path: path,
    );

    if (!mounted) return;
    setState(() {
      isRecording = true;
      hasSubmitted = false;
      _recordingPath = null;
      _evaluation = null;
      _evaluationError = null;
    });
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => elapsed += const Duration(seconds: 1));
      }
    });
  }

  Future<void> resetRecording() async {
    timer?.cancel();
    await _player.stop();
    if (isRecording) {
      final path = await _recorder.stop();
      if (path != null) deleteRecording(path);
    }
    if (_recordingPath != null) {
      deleteRecording(_recordingPath!);
    }
    setState(() {
      elapsed = Duration.zero;
      isRecording = false;
      hasSubmitted = false;
      isPlayingRecording = false;
      _isPlayingReference = false;
      _recordingPath = null;
      _evaluation = null;
      _evaluationError = null;
    });
  }

  Future<void> submitEvaluation() async {
    final recordingPath = _recordingPath;
    final referencePath =
        widget.referenceAudioAsset ??
        alphabetReferenceAudioAssets[widget.target];
    if (recordingPath == null || referencePath == null) {
      return;
    }

    setState(() {
      _isEvaluating = true;
      _evaluationError = null;
      _evaluation = null;
    });

    try {
      final result = await evaluatePronunciation(
        referenceId: widget.referenceId ?? 'alphabet:${widget.target}',
        recordingPath: recordingPath,
      );
      await PracticeProgressStore.instance.recordAttempt(
        referenceId: widget.referenceId ?? 'alphabet:${widget.target}',
        score: result.similarityScore,
        durationSeconds: elapsed.inSeconds,
      );
      if (mounted) {
        setState(() {
          _evaluation = result;
          hasSubmitted = true;
        });
      }
    } on PronunciationEvaluationException catch (error) {
      if (mounted) setState(() => _evaluationError = error.message);
    } catch (error) {
      if (mounted) {
        setState(
          () => _evaluationError =
              'Could not complete the evaluation or save progress: $error',
        );
      }
    } finally {
      if (mounted) setState(() => _isEvaluating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final referenceAvailable =
        widget.referenceAudioAsset != null ||
        alphabetReferenceAudioAssets.containsKey(widget.target);
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Column(
          children: [
            _PracticeHeader(
              target: widget.target,
              transliteration: widget.transliteration,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SoundCard(
                      target: widget.target,
                      transliteration: widget.transliteration,
                    ),
                    const SizedBox(height: 26),
                    const _PracticeSectionLabel(
                      title: 'श्रवणम्',
                      subtitle: 'LISTEN CAREFULLY',
                    ),
                    const SizedBox(height: 12),
                    _ListenCard(
                      target: widget.target,
                      canPlay: referenceAvailable,
                      isPlaying: _isPlayingReference,
                      onPlay: toggleReferencePlayback,
                    ),
                    if (!referenceAvailable) ...[
                      const SizedBox(height: 8),
                      Text(
                        'No standalone reference audio is available for ${widget.target}; evaluation is disabled.',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF77716A),
                        ),
                      ),
                    ],
                    const SizedBox(height: 29),
                    const _GoldSeparator(),
                    const SizedBox(height: 27),
                    const _PracticeSectionLabel(
                      title: 'अभ्यासः',
                      subtitle: 'YOUR TURN',
                    ),
                    const SizedBox(height: 12),
                    _RecordingCard(
                      isRecording: isRecording,
                      elapsed: elapsed,
                      hasSubmitted: hasSubmitted,
                      canPlay: _recordingPath != null,
                      isPlayingRecording: isPlayingRecording,
                      isSubmitting: _isEvaluating,
                      canSubmit: _recordingPath != null && referenceAvailable,
                      onRecord: toggleRecording,
                      onPlay: toggleRecordingPlayback,
                      onReset: resetRecording,
                      onSubmit: submitEvaluation,
                    ),
                    if (_isEvaluating) ...[
                      const SizedBox(height: 16),
                      const Center(child: CircularProgressIndicator()),
                    ],
                    if (_evaluationError != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _evaluationError!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFB3261E),
                        ),
                      ),
                    ],
                    if (_evaluation != null) ...[
                      const SizedBox(height: 16),
                      _EvaluationScoreCard(evaluation: _evaluation!),
                    ],
                    const SizedBox(height: 16),
                    const Text(
                      'Your recording is sent to the configured backend for acoustic comparison, not phonetic diagnosis.',
                      style: TextStyle(fontSize: 11, color: Color(0xFF77716A)),
                    ),
                  ],
                ),
              ),
            ),
            const BottomNav(currentIndex: 2),
          ],
        ),
      ),
    );
  }
}

class _PracticeHeader extends StatelessWidget {
  final String target;
  final String transliteration;

  const _PracticeHeader({required this.target, required this.transliteration});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
      decoration: const BoxDecoration(
        color: Color(0xFFFFFCF5),
        border: Border(bottom: BorderSide(color: _PracticeScreenState.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: _PracticeScreenState.blue,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Text(
              'स्वर',
              style: TextStyle(fontSize: 11, color: Colors.white),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Practice: $target',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: _PracticeScreenState.brown,
                  ),
                ),
                Text(
                  transliteration,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF77716A),
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Toggle theme',
            onPressed: null,
            icon: Icon(
              Icons.dark_mode_outlined,
              color: _PracticeScreenState.brown,
            ),
            style: ButtonStyle(
              backgroundColor: const WidgetStatePropertyAll(
                _PracticeScreenState.card,
              ),
              side: const WidgetStatePropertyAll(
                BorderSide(color: _PracticeScreenState.border),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SoundCard extends StatelessWidget {
  final String target;
  final String transliteration;

  const _SoundCard({required this.target, required this.transliteration});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 170,
      decoration: BoxDecoration(
        color: _PracticeScreenState.card,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _PracticeScreenState.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const SizedBox(
            width: 165,
            height: 165,
            child: CustomPaint(painter: _PracticeMandalaPainter()),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 220,
                height: 72,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    target,
                    style: const TextStyle(
                      fontSize: 66,
                      height: 1,
                      color: _PracticeScreenState.brown,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                transliteration,
                style: TextStyle(fontSize: 12, color: Color(0xFF77716A)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PracticeSectionLabel extends StatelessWidget {
  final String title;
  final String subtitle;

  const _PracticeSectionLabel({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              '⌘',
              style: TextStyle(fontSize: 13, color: _PracticeScreenState.gold),
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                color: _PracticeScreenState.brown,
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 21, top: 3),
          child: Text(
            subtitle,
            style: const TextStyle(
              fontSize: 10,
              letterSpacing: 1.8,
              color: Color(0xFF77716A),
            ),
          ),
        ),
      ],
    );
  }
}

class _ListenCard extends StatelessWidget {
  final String target;
  final bool canPlay;
  final bool isPlaying;
  final VoidCallback onPlay;

  const _ListenCard({
    required this.target,
    required this.canPlay,
    required this.isPlaying,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0x0AE7A13B),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _PracticeScreenState.border),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: canPlay ? onPlay : null,
            icon: Icon(
              isPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded,
              color: Colors.white,
              size: 29,
            ),
            style: IconButton.styleFrom(
              backgroundColor: canPlay
                  ? _PracticeScreenState.blue
                  : const Color(0xFFBDB7AC),
              fixedSize: const Size(46, 46),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Play correct pronunciation · $target',
                  style: TextStyle(
                    fontSize: 13,
                    color: _PracticeScreenState.brown,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Existing Sanskrit reference recording',
                  style: TextStyle(fontSize: 11, color: Color(0xFF77716A)),
                ),
                SizedBox(height: 8),
                LinearProgressIndicator(
                  value: 0,
                  minHeight: 5,
                  backgroundColor: Color(0x22A89572),
                  color: _PracticeScreenState.gold,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          const Icon(
            Icons.volume_up_outlined,
            size: 18,
            color: Color(0xFF776B5D),
          ),
        ],
      ),
    );
  }
}

class _EvaluationScoreCard extends StatelessWidget {
  final PronunciationEvaluation evaluation;

  const _EvaluationScoreCard({required this.evaluation});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF8),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE7DECD)),
      ),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: Color(0x1AC79B45),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              evaluation.scoreDisplay,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: Color(0xFF354A82),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  evaluation.scoreLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4D4033),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  evaluation.feedback,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF77716A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordingCard extends StatelessWidget {
  final bool isRecording;
  final Duration elapsed;
  final bool hasSubmitted;
  final bool canPlay;
  final bool isPlayingRecording;
  final bool isSubmitting;
  final bool canSubmit;
  final VoidCallback onRecord;
  final VoidCallback onPlay;
  final VoidCallback onReset;
  final VoidCallback onSubmit;

  const _RecordingCard({
    required this.isRecording,
    required this.elapsed,
    required this.hasSubmitted,
    required this.canPlay,
    required this.isPlayingRecording,
    required this.isSubmitting,
    required this.canSubmit,
    required this.onRecord,
    required this.onPlay,
    required this.onReset,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final seconds = elapsed.inSeconds.toString().padLeft(2, '0');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 22, 14, 14),
      decoration: BoxDecoration(
        color: _PracticeScreenState.card,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _PracticeScreenState.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10000000),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: isSubmitting ? null : onRecord,
            customBorder: const CircleBorder(),
            child: Container(
              width: 106,
              height: 106,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: _PracticeScreenState.border),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x10000000),
                    blurRadius: 12,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: Icon(
                isRecording ? Icons.stop_rounded : Icons.mic_none_rounded,
                size: 44,
                color: _PracticeScreenState.blue,
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            hasSubmitted
                ? 'Recording submitted'
                : isRecording
                ? 'Recording…'
                : 'Tap to Record',
            style: const TextStyle(
              fontSize: 14,
              color: _PracticeScreenState.brown,
            ),
          ),
          const SizedBox(height: 3),
          const Text(
            'उच्चारय कुरु',
            style: TextStyle(fontSize: 12, color: Color(0xFF77716A)),
          ),
          if (canPlay) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onPlay,
              icon: Icon(
                isPlayingRecording
                    ? Icons.stop_circle_outlined
                    : Icons.play_circle_outline_rounded,
                size: 20,
              ),
              label: Text(
                isPlayingRecording ? 'Stop playback' : 'Hear my recording',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: _PracticeScreenState.blue,
                side: const BorderSide(color: _PracticeScreenState.border),
                minimumSize: const Size(190, 42),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              28,
              (_) => Container(
                width: 4,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFE7DECD),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
          const SizedBox(height: 17),
          Text(
            '00:$seconds',
            style: const TextStyle(fontSize: 11, color: Color(0xFF77716A)),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isSubmitting ? null : onReset,
                  icon: const Icon(Icons.replay_rounded, size: 17),
                  label: const Text('Reset'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _PracticeScreenState.brown,
                    side: const BorderSide(color: _PracticeScreenState.border),
                    minimumSize: const Size(0, 46),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: canSubmit && !isSubmitting && !isRecording
                      ? onSubmit
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: hasSubmitted
                        ? const Color(0xFFE7A13B)
                        : const Color(0xFFFFC18F),
                    foregroundColor: _PracticeScreenState.brown,
                    disabledBackgroundColor: const Color(0xFFFFC18F),
                    disabledForegroundColor: const Color(0x88776B5D),
                    elevation: 0,
                    minimumSize: const Size(0, 46),
                  ),
                  child: isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(hasSubmitted ? 'Retry' : 'Evaluate'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GoldSeparator extends StatelessWidget {
  const _GoldSeparator();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: const [
        Expanded(child: Divider(color: Color(0x66C79B45))),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 10),
          child: Text('◇', style: TextStyle(color: _PracticeScreenState.gold)),
        ),
        Expanded(child: Divider(color: Color(0x66C79B45))),
      ],
    );
  }
}

class _PracticeMandalaPainter extends CustomPainter {
  const _PracticeMandalaPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2 - 8;
    final paint = Paint()
      ..color = const Color(0x20C79B45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final ring in [radius * .35, radius * .65, radius * .92]) {
      canvas.drawCircle(center, ring, paint);
    }
    for (var index = 0; index < 12; index++) {
      final angle = index * math.pi / 6;
      final end =
          center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      canvas.drawLine(center, end, paint);
      canvas.drawOval(
        Rect.fromCenter(
          center:
              center +
              Offset(
                math.cos(angle) * radius * .35,
                math.sin(angle) * radius * .35,
              ),
          width: radius * .7,
          height: radius * .22,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
