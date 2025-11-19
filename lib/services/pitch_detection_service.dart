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

  late final PitchDetector _pitchDetector;
  final List<int> _audioBuffer = [];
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
      // Add samples to buffer
      _audioBuffer.addAll(sample.samples);

      // Process chunks when we have enough data
      while (_audioBuffer.length >= defaultBufferSize) {
        // Extract chunk for processing
        final chunk = _audioBuffer.sublist(0, defaultBufferSize);
        _audioBuffer.removeRange(0, defaultBufferSize);

        // Convert List<int> to Uint8List (PCM16 format)
        final uint8List = _convertToUint8List(chunk);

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

  /// Convert List of ints (16-bit PCM samples) to Uint8List (bytes)
  /// Each int is converted to 2 bytes (little-endian)
  Uint8List _convertToUint8List(List<int> samples) {
    final bytes = Uint8List(samples.length * bytesPerSample);
    final byteData = ByteData.view(bytes.buffer);

    for (int i = 0; i < samples.length; i++) {
      // Write as signed 16-bit little-endian
      byteData.setInt16(i * bytesPerSample, samples[i], Endian.little);
    }

    return bytes;
  }

  /// Clear the audio buffer
  void clearBuffer() {
    _audioBuffer.clear();
  }

  /// Dispose resources
  Future<void> dispose() async {
    await _resultController.close();
    _audioBuffer.clear();
  }
}

