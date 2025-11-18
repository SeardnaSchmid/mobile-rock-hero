import '../models/audio_sample.dart';

/// Abstract interface for audio input services
/// Enables modular audio input (file/microphone) - entire pipeline depends on this
abstract class AudioInputService {
  /// Stream of raw PCM audio samples
  Stream<AudioSample> get audioStream;

  /// Sample rate in samples per second (e.g., 44100)
  int get sampleRate;

  /// Whether currently streaming audio
  bool get isActive;

  /// Start audio input/playback
  Future<void> start();

  /// Stop audio input/playback
  Future<void> stop();

  /// Dispose resources
  Future<void> dispose();
}


