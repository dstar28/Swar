import 'dart:typed_data';
import 'dart:js_interop';

import 'package:audioplayers/audioplayers.dart';
import 'package:record/record.dart';
import 'package:web/web.dart' as web;

String recordingTempPath(String prefix) =>
    '${prefix}_${DateTime.now().millisecondsSinceEpoch}.wav';

AudioEncoder recordingEncoder() => AudioEncoder.wav;

Source recordingSource(String path) => UrlSource(path);

void deleteRecording(String path) {
  if (path.startsWith('blob:')) web.URL.revokeObjectURL(path);
}

Future<Uint8List> recordingBytes(String path) async {
  final response = await web.window.fetch(path.toJS).toDart;
  if (!response.ok) {
    throw StateError('Could not read the browser recording.');
  }
  final buffer = await response.arrayBuffer().toDart;
  return buffer.toDart.asUint8List();
}

String recordingFileName(String path) => 'swar_recording.wav';
