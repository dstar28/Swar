import 'package:flutter_test/flutter_test.dart';
import 'package:swar/services/practice_progress_store.dart';

void main() {
  group('PracticeProgress', () {
    final today = DateTime.now();
    final todayNoon = DateTime(today.year, today.month, today.day, 12);
    final yesterday = todayNoon.subtract(const Duration(days: 1));

    test('derives totals and average accuracy from recorded attempts', () {
      final progress = PracticeProgress([
        PracticeAttempt(
          referenceId: 'alphabet:ट',
          createdAt: todayNoon,
          durationSeconds: 30,
          score: 80,
        ),
        PracticeAttempt(
          referenceId: 'alphabet:ट',
          createdAt: todayNoon,
          durationSeconds: 45,
          score: 100,
        ),
        PracticeAttempt(
          referenceId: 'word:agni.wav',
          createdAt: yesterday,
          durationSeconds: 60,
          score: null,
        ),
      ]);

      expect(progress.attemptCount, 3);
      expect(progress.completedExercises, 2);
      expect(progress.wordsPracticed, 1);
      expect(progress.averageAccuracy, 90);
      expect(progress.currentStreak, 2);
      expect(progress.completedExercisesOn(todayNoon), 1);
      expect(progress.totalPracticeMinutes, 2);
    });

    test('ranks alphabet sounds by their measured average', () {
      final progress = PracticeProgress([
        PracticeAttempt(
          referenceId: 'alphabet:ट',
          createdAt: todayNoon,
          durationSeconds: 10,
          score: 40,
        ),
        PracticeAttempt(
          referenceId: 'alphabet:ट',
          createdAt: todayNoon,
          durationSeconds: 10,
          score: 60,
        ),
        PracticeAttempt(
          referenceId: 'alphabet:अ',
          createdAt: todayNoon,
          durationSeconds: 10,
          score: 90,
        ),
      ]);

      expect(progress.weakestSounds.first.sound, 'ट');
      expect(progress.weakestSounds.first.score, 50);
    });

    test(
      'returns zero streak after the latest activity is more than a day old',
      () {
        final progress = PracticeProgress([
          PracticeAttempt(
            referenceId: 'alphabet:अ',
            createdAt: todayNoon.subtract(const Duration(days: 3)),
            durationSeconds: 10,
            score: 75,
          ),
        ]);

        expect(progress.currentStreak, 0);
      },
    );
  });
}
