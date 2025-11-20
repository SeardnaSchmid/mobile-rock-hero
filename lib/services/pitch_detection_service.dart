import 'dart:async';
import 'dart:typed_data';
import 'package:pitch_detector_dart/pitch_detector.dart';
import '../models/audio_sample.dart';
import '../utils/logger.dart';

/// Result of pitch detection
class PitchDetectionResult {
  final double? pitch; // Frequency in Hz
  final double? probability; // Confidence (0.0 to 1.0)
  final bool pitched; // Whether a pitch was detected

  PitchDetectionResult({
    this.pitch,
    this.probability,
    required this.pitched,
  });
}

/// Service for detecting pitch from audio samples
/// Buffers audio data and processes it using the YIN algorithm
class PitchDetectionService {
  static const int defaultSampleRate = 44100;
  static const int defaultBufferSize = 2048; // Samples needed for detection
  static const int bytesPerSample = 2; // PCM16 = 2 bytes per sample
  static const int requiredBytes = defaultBufferSize * bytesPerSample; // 4096 bytes

  late   final PitchDetector _pitchDetector;
  final List<int> _bytesBuffer = []; // Buffer raw bytes instead of samples
  final StreamController<PitchDetectionResult> _resultController =
      StreamController<PitchDetectionResult>.broadcast();

  PitchDetectionService({
    int sampleRate = defaultSampleRate,
    int bufferSize = defaultBufferSize,
  }) : _pitchDetector = PitchDetector(
          audioSampleRate: sampleRate.toDouble(),
          bufferSize: bufferSize,
        );

  /// Stream of pitch detection results
  Stream<PitchDetectionResult> get pitchStream => _resultController.stream;

  /// Process an audio sample and detect pitch if enough data is buffered
  Future<void> processAudioSample(AudioSample sample) async {
    try {
      // Add raw bytes to buffer (no conversion needed!)
      _bytesBuffer.addAll(sample.rawBytes);

      // Process chunks when we have enough data
      // requiredBytes = 2048 samples * 2 bytes = 4096 bytes
      while (_bytesBuffer.length >= requiredBytes) {
        // Extract chunk for processing
        final chunk = _bytesBuffer.sublist(0, requiredBytes);
        _bytesBuffer.removeRange(0, requiredBytes);

        // Use raw bytes directly - no conversion!
        final uint8List = Uint8List.fromList(chunk);

        // Detect pitch
        final result = await _pitchDetector.getPitchFromIntBuffer(uint8List);

        // Emit result
        if (!_resultController.isClosed) {
          _resultController.add(PitchDetectionResult(
            pitch: result.pitch,
            probability: result.probability,
            pitched: result.pitched,
          ));
        }
      }
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'PitchDetectionService.processAudioSample');
      // Silently handle errors to avoid spam
    }
  }

  /// Clear the audio buffer
  void clearBuffer() {
    _bytesBuffer.clear();
  }

  /// Dispose resources
  Future<void> dispose() async {
    await _resultController.close();
    _bytesBuffer.clear();
  }
}

