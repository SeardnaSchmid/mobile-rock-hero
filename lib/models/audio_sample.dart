/// Represents a chunk of audio samples with metadata
class AudioSample {
  final List<int> samples;      // Raw PCM samples (16-bit integers)
  final int sampleRate;         // Samples per second
  final DateTime timestamp;    // When sample was captured
  final int channelCount;      // Mono=1, Stereo=2

  AudioSample({
    required this.samples,
    required this.sampleRate,
    required this.timestamp,
    this.channelCount = 1,
  });

  /// Get the duration of this sample chunk in seconds
  double get duration => samples.length / channelCount / sampleRate;

  @override
  String toString() {
    final min = samples.isEmpty ? 0 : samples.reduce((a, b) => a < b ? a : b);
    final max = samples.isEmpty ? 0 : samples.reduce((a, b) => a > b ? a : b);
    final avg = samples.isEmpty ? 0 : (samples.reduce((a, b) => a + b) / samples.length).round();
    return 'AudioSample('
        'samples: ${samples.length}, '
        'sampleRate: $sampleRate Hz, '
        'timestamp: ${timestamp.toIso8601String()}, '
        'channels: $channelCount, '
        'min: $min, max: $max, avg: $avg'
        ')';
  }
}

