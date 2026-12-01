import 'package:flutter/material.dart';
import '../widgets/bottom_nav.dart';
import '../services/practice_progress_store.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  static const bg = Color(0xFFFAF7EF);
  static const card = Color(0xFFFFFDF8);
  static const blue = Color(0xFF354A82);
  static const brown = Color(0xFF4D4033);
  static const gold = Color(0xFFE7A13B);
  static const border = Color(0xFFE7DECD);
  static const terracotta = Color(0xFFB85C45);

  @override
  Widget build(BuildContext context) {
    final progressStore = PracticeProgressStore.instance;
    return FutureBuilder<void>(
      future: progressStore.load(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            backgroundColor: bg,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load your practice progress: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: bg,
            body: Center(child: CircularProgressIndicator()),
          );
        }

        return AnimatedBuilder(
          animation: progressStore,
          builder: (context, _) {
            final progress = progressStore.progress;
            final days = progress.lastSevenDays;
            final minutes = days.map(progress.practiceMinutesOn).toList();
            final accuracy = days.map(progress.averageAccuracyOn).toList();
            final exercises = days.map(progress.completedExercisesOn).toList();
            final averageAccuracy = progress.averageAccuracy;

            return Scaffold(
              backgroundColor: bg,
              body: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _header(),

                      const SizedBox(height: 20),

                      // STAT CARDS
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.55,
                        children: [
                          _StatCard(
                            value: averageAccuracy == null
                                ? '—'
                                : '${averageAccuracy.round()}%',
                            label: 'Average pronunciation score',
                            dark: true,
                          ),
                          _StatCard(
                            value: '${progress.completedExercises}',
                            label: 'Exercises completed',
                          ),
                          _StatCard(
                            value: '${progress.currentStreak} days',
                            label: 'Practice streak',
                            saffron: true,
                          ),
                          _StatCard(
                            value: '${progress.wordsPracticed}',
                            label: 'Words practiced',
                            deva: 'शब्दाः',
                          ),
                        ],
                      ),

                      const _SectionHeader(
                        deva: 'साप्ताहिक अभ्यासः',
                        english: 'Recording time (minutes)',
                      ),

                      _ChartCard(
                        child: _BarChart(values: minutes, days: days),
                      ),

                      const _SectionHeader(
                        deva: 'उच्चारण शुद्धिः',
                        english: 'Daily pronunciation score',
                      ),

                      _ChartCard(child: _AccuracyChart(values: accuracy)),

                      const _SectionHeader(
                        deva: 'पाठाः पूर्णाः',
                        english: 'Lessons completed',
                      ),

                      _ChartCard(
                        height: 190,
                        child: _LessonsChart(values: exercises),
                      ),

                      const _SectionHeader(
                        deva: 'दुर्बल ध्वनयः',
                        english: 'Weak sounds to revisit',
                      ),

                      _weakSounds(progress),

                      const SizedBox(height: 30),

                      const Divider(color: border),

                      const SizedBox(height: 10),

                      const _SectionHeader(
                        deva: 'उपलब्धयः',
                        english: 'Achievements',
                      ),

                      _achievements(progress),
                    ],
                  ),
                ),
              ),
              bottomNavigationBar: const BottomNav(currentIndex: 3),
            );
          },
        );
      },
    );
  }

  Widget _header() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'प्रगतिः',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w600,
            color: brown,
          ),
        ),
        SizedBox(height: 4),
        Text(
          'Your learning analytics',
          style: TextStyle(fontSize: 13, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _weakSounds(PracticeProgress progress) {
    final sounds = progress.weakestSounds.take(6).toList();
    if (sounds.isEmpty) {
      return const _ChartCard(
        height: 90,
        child: Center(
          child: Text('Evaluate alphabet practice to see sound scores.'),
        ),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: border),
      ),
      child: Column(
        children: sounds.map((sound) {
          final value = sound.score.round();

          return Padding(
            padding: const EdgeInsets.only(bottom: 13),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F0E8),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border),
                  ),
                  child: Text(
                    sound.sound,
                    style: const TextStyle(fontSize: 21, color: blue),
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: (value / 100).clamp(0, 1).toDouble(),
                      minHeight: 8,
                      backgroundColor: border,
                      color: terracotta,
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                SizedBox(
                  width: 35,
                  child: Text(
                    '$value%',
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _achievements(PracticeProgress progress) {
    final accuracy = progress.averageAccuracy;
    final achievements = [
      [
        '🏆',
        'प्रथम अभ्यासः',
        'First evaluated practice',
        progress.attemptCount > 0,
      ],
      ['🔥', 'अभ्यास योगी', '7 day streak', progress.currentStreak >= 7],
      [
        '🎙️',
        'शब्द अभ्यासः',
        '10 exercises completed',
        progress.completedExercises >= 10,
      ],
      [
        '📜',
        'शुद्ध वाणी',
        'Average score at least 90%',
        accuracy != null && accuracy >= 90,
      ],
      [
        '🏅',
        'सप्ताह साधक',
        'Active every day this week',
        progress.activeDaysThisWeek == 7,
      ],
    ];

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.15,
      children: achievements.map((achievement) {
        final unlocked = achievement[3] as bool;

        return Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: unlocked
                ? const Color(0x15E7A13B)
                : card.withValues(alpha: .65),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: unlocked ? const Color(0x66E7A13B) : border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                achievement[0] as String,
                style: const TextStyle(fontSize: 25),
              ),
              const SizedBox(height: 7),
              Text(
                achievement[1] as String,
                style: const TextStyle(fontSize: 15, color: brown),
              ),
              const SizedBox(height: 3),
              Text(
                achievement[2] as String,
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
              const SizedBox(height: 5),
              Text(
                unlocked ? 'Unlocked' : 'Locked',
                style: TextStyle(
                  fontSize: 10,
                  color: unlocked ? gold : Colors.grey,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  final String? deva;
  final bool dark;
  final bool saffron;

  const _StatCard({
    required this.value,
    required this.label,
    this.deva,
    this.dark = false,
    this.saffron = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = dark
        ? const Color(0xFF354A82)
        : saffron
        ? const Color(0x18E7A13B)
        : const Color(0xFFFFFDF8);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: dark
              ? Colors.transparent
              : saffron
              ? const Color(0x66E7A13B)
              : const Color(0xFFE7DECD),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w600,
              color: dark ? Colors.white : const Color(0xFF4D4033),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: dark ? Colors.white70 : Colors.grey,
            ),
          ),
          if (deva != null)
            Text(
              deva!,
              style: const TextStyle(fontSize: 13, color: Color(0xFFE7A13B)),
            ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String deva;
  final String english;

  const _SectionHeader({required this.deva, required this.english});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 10),
      child: Row(
        children: [
          const Text(
            '◇',
            style: TextStyle(color: Color(0xFFE7A13B), fontSize: 17),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                deva,
                style: const TextStyle(fontSize: 17, color: Color(0xFF4D4033)),
              ),
              Text(
                english.toUpperCase(),
                style: const TextStyle(
                  fontSize: 9,
                  letterSpacing: 1.2,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  final Widget child;
  final double height;

  const _ChartCard({required this.child, this.height = 215});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF8),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE7DECD)),
      ),
      child: child,
    );
  }
}

class _BarChart extends StatelessWidget {
  const _BarChart({required this.values, required this.days});

  final List<int> values;
  final List<DateTime> days;

  @override
  Widget build(BuildContext context) {
    const weekdayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final maximum = values.fold<int>(
      1,
      (current, value) => value > current ? value : current,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(values.length, (i) {
        return Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: FractionallySizedBox(
                    heightFactor: values[i] / maximum,
                    child: Container(
                      width: 25,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE7A13B),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                weekdayLabels[days[i].weekday - 1],
                style: const TextStyle(fontSize: 10, color: Colors.grey),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _AccuracyChart extends StatelessWidget {
  const _AccuracyChart({required this.values});

  final List<double?> values;

  @override
  Widget build(BuildContext context) {
    if (values.every((value) => value == null)) {
      return const Center(child: Text('No scored practices yet.'));
    }
    return CustomPaint(
      painter: _LineChartPainter(
        values: values,
        color: const Color(0xFF354A82),
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _LessonsChart extends StatelessWidget {
  const _LessonsChart({required this.values});

  final List<int> values;

  @override
  Widget build(BuildContext context) {
    if (values.every((value) => value == 0)) {
      return const Center(child: Text('No completed exercises yet.'));
    }
    return CustomPaint(
      painter: _LineChartPainter(
        values: values.map((value) => value.toDouble()).toList(),
        color: const Color(0xFFE7A13B),
        maxValue: values
            .fold<int>(1, (current, value) => value > current ? value : current)
            .toDouble(),
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  final List<double?> values;
  final Color color;
  final double? maxValue;

  _LineChartPainter({required this.values, required this.color, this.maxValue});

  @override
  void paint(Canvas canvas, Size size) {
    final max = maxValue ?? 100;

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final dotPaint = Paint()..color = color;
    Offset? previousPoint;
    for (int i = 0; i < values.length; i++) {
      final value = values[i];
      if (value == null) {
        previousPoint = null;
        continue;
      }

      final x = i * size.width / (values.length - 1).clamp(1, values.length);
      final normalized = (value.clamp(0, max) / max).toDouble();
      final point = Offset(x, size.height - normalized * size.height);
      if (previousPoint != null) {
        canvas.drawLine(previousPoint, point, paint);
      }
      canvas.drawCircle(point, 4, dotPaint);
      previousPoint = point;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    if (oldDelegate is! _LineChartPainter ||
        oldDelegate.color != color ||
        oldDelegate.maxValue != maxValue ||
        oldDelegate.values.length != values.length) {
      return true;
    }
    return List.generate(
      values.length,
      (index) => index,
    ).any((index) => oldDelegate.values[index] != values[index]);
  }
}
