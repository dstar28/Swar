import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:record/record.dart';

String recordingTempPath(String prefix) =>
    throw UnsupportedError('Platform is not supported');

AudioEncoder recordingEncoder() =>
    throw UnsupportedError('Platform is not supported');

Source recordingSource(String path) =>
    throw UnsupportedError('Platform is not supported');

void deleteRecording(String path) {}

Future<Uint8List> recordingBytes(String path) => throw UnsupportedError(
  'Recording upload is not supported on this platform',
);

String recordingFileName(String path) => throw UnsupportedError(
  'Recording upload is not supported on this platform',
);
