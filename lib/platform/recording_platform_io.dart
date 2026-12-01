import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:record/record.dart';

String recordingTempPath(String prefix) =>
    '${Directory.systemTemp.path}/${prefix}_${DateTime.now().millisecondsSinceEpoch}.wav';

AudioEncoder recordingEncoder() => AudioEncoder.wav;

Source recordingSource(String path) => DeviceFileSource(path);

void deleteRecording(String path) {
  final file = File(path);
  if (file.existsSync()) file.deleteSync();
}

Future<Uint8List> recordingBytes(String path) => File(path).readAsBytes();

String recordingFileName(String path) {
  final name = Uri.file(path).pathSegments.last;
  return name.contains('.') ? name : '$name.wav';
}
