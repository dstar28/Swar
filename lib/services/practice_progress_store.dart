import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PracticeAttempt {
  const PracticeAttempt({
    required this.referenceId,
    required this.createdAt,
    required this.durationSeconds,
    this.score,
  });

  final String referenceId;
  final DateTime createdAt;
  final int durationSeconds;
  final double? score;

  Map<String, Object?> toJson() => {
    'reference_id': referenceId,
    'created_at': createdAt.toUtc().toIso8601String(),
    'duration_seconds': durationSeconds,
    'score': score,
  };

  factory PracticeAttempt.fromJson(Map<String, dynamic> json) {
    final referenceId = json['reference_id'];
    final createdAtValue = json['created_at'];
    final durationSeconds = json['duration_seconds'];
    final score = json['score'];
    final createdAt = createdAtValue is String
        ? DateTime.tryParse(createdAtValue)
        : null;

    if (referenceId is! String ||
        referenceId.isEmpty ||
        createdAt == null ||
        durationSeconds is! int ||
        durationSeconds < 0 ||
        (score != null && score is! num)) {
      throw const FormatException('Stored practice progress is invalid.');
    }

    return PracticeAttempt(
      referenceId: referenceId,
      createdAt: createdAt,
      durationSeconds: durationSeconds,
      score: score?.toDouble(),
    );
  }
}

class SoundScore {
  const SoundScore({required this.referenceId, required this.score});

  final String referenceId;
  final double score;

  String get sound => referenceId.substring('alphabet:'.length);
}

class PracticeProgress {
  const PracticeProgress(this.attempts);

  final List<PracticeAttempt> attempts;

  int get attemptCount => attempts.length;

  int get completedExercises =>
      attempts.map((attempt) => attempt.referenceId).toSet().length;

  int get wordsPracticed => attempts
      .where((attempt) => attempt.referenceId.startsWith('word:'))
      .map((attempt) => attempt.referenceId)
      .toSet()
      .length;

  double? get averageAccuracy =>
      _average(attempts.map((attempt) => attempt.score).whereType<double>());

  int get currentStreak {
    final activeDays = attempts
        .map((attempt) => _day(attempt.createdAt))
        .toSet();
    var cursor = _day(DateTime.now());
    if (!activeDays.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }

    var streak = 0;
    while (activeDays.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  int get activeDaysThisWeek =>
      lastSevenDays.where((day) => attemptsOn(day) > 0).length;

  List<DateTime> get lastSevenDays {
    final today = _day(DateTime.now());
    return List.generate(
      7,
      (index) => today.subtract(Duration(days: 6 - index)),
    );
  }

  int attemptsOn(DateTime day) =>
      attempts.where((attempt) => _isSameDay(attempt.createdAt, day)).length;

  int completedExercisesOn(DateTime day) => attempts
      .where((attempt) => _isSameDay(attempt.createdAt, day))
      .map((attempt) => attempt.referenceId)
      .toSet()
      .length;

  int practiceMinutesOn(DateTime day) {
    final seconds = attempts
        .where((attempt) => _isSameDay(attempt.createdAt, day))
        .fold<int>(0, (total, attempt) => total + attempt.durationSeconds);
    return (seconds / 60).round();
  }

  double? averageAccuracyOn(DateTime day) => _average(
    attempts
        .where((attempt) => _isSameDay(attempt.createdAt, day))
        .map((attempt) => attempt.score)
        .whereType<double>(),
  );

  List<SoundScore> get weakestSounds {
    final scoresBySound = <String, List<double>>{};
    for (final attempt in attempts) {
      if (attempt.referenceId.startsWith('alphabet:') &&
          attempt.score != null) {
        scoresBySound
            .putIfAbsent(attempt.referenceId, () => [])
            .add(attempt.score!);
      }
    }

    return scoresBySound.entries
        .map(
          (entry) =>
              SoundScore(referenceId: entry.key, score: _average(entry.value)!),
        )
        .toList()
      ..sort((first, second) => first.score.compareTo(second.score));
  }

  int get totalPracticeMinutes =>
      (attempts.fold<int>(
                0,
                (total, attempt) => total + attempt.durationSeconds,
              ) /
              60)
          .round();

  static double? _average(Iterable<double> values) {
    final scores = values.toList();
    if (scores.isEmpty) return null;
    return scores.reduce((first, second) => first + second) / scores.length;
  }

  static DateTime _day(DateTime value) => DateTime(
    value.toLocal().year,
    value.toLocal().month,
    value.toLocal().day,
  );

  static bool _isSameDay(DateTime first, DateTime second) =>
      _day(first) == _day(second);
}

class PracticeProgressStore extends ChangeNotifier {
  PracticeProgressStore._();

  static final instance = PracticeProgressStore._();

  PracticeProgress _progress = const PracticeProgress([]);
  String? _loadedUserId;
  bool _isLoaded = false;
  Future<void> _writeQueue = Future<void>.value();

  PracticeProgress get progress => _progress;

  Future<void> load() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (_isLoaded && userId == _loadedUserId) return;

    final preferences = await SharedPreferences.getInstance();
    final saved = userId == null
        ? null
        : preferences.getString(_storageKey(userId));
    final attempts = <PracticeAttempt>[];
    if (saved != null) {
      final decoded = jsonDecode(saved);
      if (decoded is! List) {
        throw const FormatException('Stored practice progress is invalid.');
      }
      for (final item in decoded) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Stored practice progress is invalid.');
        }
        attempts.add(PracticeAttempt.fromJson(item));
      }
    }

    _progress = PracticeProgress(List.unmodifiable(attempts));
    _loadedUserId = userId;
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> recordAttempt({
    required String referenceId,
    required double? score,
    required int durationSeconds,
  }) {
    final previousWrite = _writeQueue;
    final completion = Completer<void>();
    _writeQueue = completion.future;
    return _appendAttempt(
      previousWrite: previousWrite,
      referenceId: referenceId,
      score: score,
      durationSeconds: durationSeconds,
    ).whenComplete(() => completion.complete());
  }

  Future<void> _appendAttempt({
    required Future<void> previousWrite,
    required String referenceId,
    required double? score,
    required int durationSeconds,
  }) async {
    await previousWrite;
    await load();
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Sign in before saving practice progress.');
    }
    if (userId != _loadedUserId) await load();

    final nextAttempts = [
      ..._progress.attempts,
      PracticeAttempt(
        referenceId: referenceId,
        createdAt: DateTime.now(),
        durationSeconds: durationSeconds,
        score: score,
      ),
    ];
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _storageKey(userId),
      jsonEncode(nextAttempts.map((attempt) => attempt.toJson()).toList()),
    );
    if (!saved) {
      throw StateError('Could not save practice progress on this device.');
    }

    _progress = PracticeProgress(List.unmodifiable(nextAttempts));
    _loadedUserId = userId;
    _isLoaded = true;
    notifyListeners();
  }

  String _storageKey(String userId) => 'swar.practice.attempts.$userId';
}
