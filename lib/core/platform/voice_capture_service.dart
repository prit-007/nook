import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart' as rec;
import 'package:speech_to_text/speech_to_text.dart';

/// Platform seam for offline/on-device speech-to-text dictation.
abstract class VoiceCaptureService {
  bool get isListening;

  /// Checks whether microphone permission is granted at runtime.
  Future<bool> hasPermission();

  /// Prompts the user for runtime microphone permission.
  Future<bool> requestMicrophonePermission();

  Future<bool> initialize({
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  });

  Future<void> startListening({
    required void Function(String words, bool isFinal) onResult,
  });

  Future<void> stopListening();

  Future<void> cancel();
}

/// Default [VoiceCaptureService] backed by `package:speech_to_text`
/// (uses the platform's built-in speech recognizer; no cloud API keys).
class SpeechToTextVoiceCaptureService implements VoiceCaptureService {
  SpeechToTextVoiceCaptureService([SpeechToText? speech])
      : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;

  @override
  bool get isListening => _speech.isListening;

  @override
  Future<bool> hasPermission() async {
    try {
      return await _speech.hasPermission;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestMicrophonePermission() async {
    try {
      final granted = await _speech.hasPermission;
      if (granted) return true;
      // SpeechToText triggers the OS runtime permission request dialog during initialize()
      return await _speech.initialize();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> initialize({
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  }) async {
    try {
      return await _speech.initialize(
        onStatus: onStatus,
        onError: (err) => onError?.call(err.errorMsg),
      );
    } catch (e) {
      onError?.call(e.toString());
      return false;
    }
  }

  @override
  Future<void> startListening({
    required void Function(String words, bool isFinal) onResult,
  }) async {
    await _speech.listen(
      onResult: (result) {
        onResult(result.recognizedWords, result.finalResult);
      },
      listenOptions: SpeechListenOptions(
        partialResults: true,
        listenMode: ListenMode.dictation,
      ),
    );
  }

  @override
  Future<void> stopListening() => _speech.stop();

  @override
  Future<void> cancel() => _speech.cancel();
}

final voiceCaptureServiceProvider = Provider<VoiceCaptureService>(
  (ref) => SpeechToTextVoiceCaptureService(),
);

/// Manages user-imported offline speech-to-text model files with mandatory
/// SHA-256 checksum verification (zero network downloads).
class OfflineVoiceModelManager {
  OfflineVoiceModelManager({Directory? storageDirectory})
      : _storageDirectory = storageDirectory;

  final Directory? _storageDirectory;

  Future<File> importModel({
    required File sourceFile,
    required String expectedSha256,
  }) async {
    if (!await sourceFile.exists()) {
      throw FileSystemException('Model file not found', sourceFile.path);
    }
    final bytes = await sourceFile.readAsBytes();
    final actualHash = sha256.convert(bytes).toString().toLowerCase();
    if (actualHash != expectedSha256.trim().toLowerCase()) {
      throw FormatException(
        'Model SHA-256 mismatch: expected $expectedSha256, got $actualHash',
      );
    }

    final dir = _storageDirectory ?? await getApplicationDocumentsDirectory();
    final modelsDir = Directory(p.join(dir.path, 'stt_models'));
    if (!await modelsDir.exists()) {
      await modelsDir.create(recursive: true);
    }
    final dest = File(p.join(modelsDir.path, p.basename(sourceFile.path)));
    if (sourceFile.path != dest.path) {
      await dest.writeAsBytes(bytes, flush: true);
    }
    return dest;
  }

  Future<List<File>> listModels() async {
    final dir = _storageDirectory ?? await getApplicationDocumentsDirectory();
    final modelsDir = Directory(p.join(dir.path, 'stt_models'));
    if (!modelsDir.existsSync()) return const [];
    return modelsDir.listSync().whereType<File>().toList();
  }

  Future<void> deleteModel(String fileName) async {
    final dir = _storageDirectory ?? await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'stt_models', p.basename(fileName)));
    if (file.existsSync()) {
      file.deleteSync();
    }
  }
}

final offlineVoiceModelManagerProvider = Provider<OfflineVoiceModelManager>(
  (ref) => OfflineVoiceModelManager(),
);

/// Platform seam for recording raw audio voice memos with live amplitude.
abstract class VoiceMemoRecorder {
  Future<bool> hasPermission();
  Future<void> start(String outputPath);
  Future<String?> stop();
  Stream<double> get amplitudeStream;
  Future<void> dispose();
}

/// Default [VoiceMemoRecorder] backed by `package:record`.
class RecordVoiceMemoRecorder implements VoiceMemoRecorder {
  RecordVoiceMemoRecorder([rec.AudioRecorder? recorder])
      : _recorder = recorder ?? rec.AudioRecorder();

  final rec.AudioRecorder _recorder;

  @override
  Future<bool> hasPermission() async {
    try {
      return await _recorder.hasPermission();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> start(String outputPath) async {
    await _recorder.start(
      const rec.RecordConfig(encoder: rec.AudioEncoder.aacLc),
      path: outputPath,
    );
  }

  @override
  Future<String?> stop() => _recorder.stop();

  @override
  Stream<double> get amplitudeStream => _recorder
          .onAmplitudeChanged(const Duration(milliseconds: 100))
          .map((amp) {
        // Normalize dBFS [-60, 0] to [0.0, 1.0].
        final clamped = amp.current.clamp(-60.0, 0.0);
        return (clamped + 60.0) / 60.0;
      });

  @override
  Future<void> dispose() => _recorder.dispose();
}

final voiceMemoRecorderProvider = Provider<VoiceMemoRecorder>(
  (ref) => RecordVoiceMemoRecorder(),
);

/// Platform seam for playing back recorded voice memo attachments.
abstract class VoiceMemoPlayer {
  Future<void> play(String filePath);
  Future<void> pause();
  Future<void> stop();
  Stream<Duration> get onPositionChanged;
  Stream<Duration> get onDurationChanged;
  Stream<void> get onComplete;
  Future<void> dispose();
}

/// Default [VoiceMemoPlayer] backed by `package:audioplayers`.
class AudioPlayersVoiceMemoPlayer implements VoiceMemoPlayer {
  AudioPlayersVoiceMemoPlayer([ap.AudioPlayer? player])
      : _player = player ?? ap.AudioPlayer();

  final ap.AudioPlayer _player;

  @override
  Future<void> play(String filePath) =>
      _player.play(ap.DeviceFileSource(filePath));

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Stream<Duration> get onPositionChanged => _player.onPositionChanged;

  @override
  Stream<Duration> get onDurationChanged => _player.onDurationChanged;

  @override
  Stream<void> get onComplete => _player.onPlayerComplete;

  @override
  Future<void> dispose() => _player.dispose();
}

final voiceMemoPlayerProvider = Provider<VoiceMemoPlayer>(
  (ref) => AudioPlayersVoiceMemoPlayer(),
);
