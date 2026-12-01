import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../platform/recording_platform.dart';

const _baseUrl = String.fromEnvironment(
  'SWAR_API_BASE_URL',
  defaultValue: 'http://127.0.0.1:8000',
);

class PronunciationEvaluation {
  final double distance;
  final double? similarityScore;
  final String scoreStatus;
  final String feedback;

  const PronunciationEvaluation({
    required this.distance,
    required this.similarityScore,
    required this.scoreStatus,
    required this.feedback,
  });

  String get scoreDisplay =>
      similarityScore == null ? '—' : similarityScore!.round().toString();

  String get scoreLabel {
    final score = similarityScore;
    if (score == null) {
      return 'Acoustic distance · ${distance.toStringAsFixed(3)}';
    }
    if (scoreStatus == 'expert_calibrated') {
      return 'Expert-rated acoustic estimate · ${score.round()}/100';
    }
    if (scoreStatus == 'heuristic') {
      return 'Heuristic acoustic similarity · ${score.round()}/100';
    }
    return 'Acoustic similarity · ${score.round()}/100';
  }

  factory PronunciationEvaluation.fromJson(Map<String, dynamic> json) {
    final distance = json['distance'];
    final score = json['similarity_score'];
    final scoreStatus = json['score_status'];
    final feedback = json['feedback'];
    if (distance is! num ||
        (score != null && score is! num) ||
        (scoreStatus != null && scoreStatus is! String) ||
        feedback is! String) {
      throw const FormatException('The evaluation response is incomplete.');
    }
    return PronunciationEvaluation(
      distance: distance.toDouble(),
      similarityScore: score?.toDouble(),
      scoreStatus: scoreStatus is String
          ? scoreStatus
          : (score == null ? 'uncalibrated' : 'heuristic'),
      feedback: feedback,
    );
  }
}

class PronunciationEvaluationException implements Exception {
  final String message;

  const PronunciationEvaluationException(this.message);

  @override
  String toString() => message;
}

Future<PronunciationEvaluation> evaluatePronunciation({
  required String referenceId,
  required String recordingPath,
}) async {
  final bytes = await recordingBytes(recordingPath);
  if (bytes.isEmpty) {
    throw const PronunciationEvaluationException('The recording is empty.');
  }

  final filename = recordingFileName(recordingPath);
  final request =
      http.MultipartRequest(
          'POST',
          Uri.parse('${_baseUrl.replaceFirst(RegExp(r'/$'), '')}/evaluate'),
        )
        ..fields['reference_id'] = referenceId
        ..files.add(
          http.MultipartFile.fromBytes('audio', bytes, filename: filename),
        );

  late final http.Response response;
  try {
    response = await http.Response.fromStream(
      await request.send().timeout(const Duration(seconds: 45)),
    ).timeout(const Duration(seconds: 45));
  } on TimeoutException {
    throw const PronunciationEvaluationException(
      'Evaluation timed out. Check the backend connection and retry.',
    );
  } on http.ClientException catch (error) {
    throw PronunciationEvaluationException(
      'Could not reach the evaluation backend: $error',
    );
  }

  Map<String, dynamic> body;
  try {
    body = jsonDecode(response.body) as Map<String, dynamic>;
  } on FormatException {
    throw const PronunciationEvaluationException(
      'The evaluation backend returned an invalid response.',
    );
  } on TypeError {
    throw const PronunciationEvaluationException(
      'The evaluation backend returned an invalid response.',
    );
  }

  if (response.statusCode < 200 || response.statusCode >= 300) {
    final detail = body['detail'];
    throw PronunciationEvaluationException(
      detail is String ? detail : 'Evaluation failed (${response.statusCode}).',
    );
  }

  try {
    return PronunciationEvaluation.fromJson(body);
  } on FormatException catch (error) {
    throw PronunciationEvaluationException(error.message);
  }
}
