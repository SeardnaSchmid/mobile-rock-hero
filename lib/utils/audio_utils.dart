/// Circular buffer for managing real-time audio processing
class AudioBuffer {
  final int capacity;        // Maximum samples
  final List<int> samples;   // Current samples
  final int sampleRate;

  AudioBuffer({
    required this.capacity,
    required this.sampleRate,
  }) : samples = [];

  /// Add new samples to the buffer (removes oldest if at capacity)
  void addSamples(List<int> newSamples) {
    samples.addAll(newSamples);
    
    // Remove oldest samples if over capacity
    if (samples.length > capacity) {
      final excess = samples.length - capacity;
      samples.removeRange(0, excess);
    }
  }

  /// Get a sliding window of the most recent samples
  List<int> getWindow(int size) {
    if (samples.isEmpty) return [];
    
    final start = samples.length > size ? samples.length - size : 0;
    return samples.sublist(start);
  }

  /// Clear all samples from the buffer
  void clear() {
    samples.clear();
  }

  /// Get current number of samples
  int get length => samples.length;

  /// Get duration of current buffer in seconds
  double get duration => samples.length / sampleRate;
}


