/// Global configuration for visualization and normalization
class VisualizationConfig {
  /// Duration for visualization data retention and normalization window
  static const Duration dataDuration = Duration(seconds: 4);
  
  /// Get the duration in seconds
  static double get durationSeconds => dataDuration.inSeconds.toDouble();
}

