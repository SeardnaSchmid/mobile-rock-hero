import 'dart:typed_data';

/// Represents a chunk of audio samples with metadata
class AudioSample {
  final Uint8List rawBytes;        // Raw PCM bytes (PCM s16le format)
  final List<int> samples;         // PCM samples (16-bit integers) - lazy computed
  final int sampleRate;            // Samples per second
  final DateTime timestamp;        // When sample was captured
  final int channelCount;          // Mono=1, Stereo=2

  AudioSample({
    required this.rawBytes,
    required this.sampleRate,
    required this.timestamp,
    this.channelCount = 1,
  }) : samples = _convertBytesToSamples(rawBytes);

  /// Convert Uint8List to List of ints (lazy computation)
  static List<int> _convertBytesToSamples(Uint8List bytes) {
    final samples = <int>[];
    final byteData = ByteData.view(bytes.buffer);
    
    // Process 2 bytes at a time (16-bit samples)
    for (int i = 0; i < bytes.length - 1; i += 2) {
      // Read as signed 16-bit little-endian
      final sample = byteData.getInt16(i, Endian.little);
      samples.add(sample);
    }
    
    return samples;
  }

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

