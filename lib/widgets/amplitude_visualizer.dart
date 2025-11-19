import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/audio_sample.dart';

/// Widget that visualizes raw audio amplitude over time
/// Displays a waveform showing audio samples
class AmplitudeVisualizer extends StatefulWidget {
  final Stream<AudioSample> audioStream;
  final double height;
  final Color color;
  final int maxSamples; // Maximum number of samples to display
  final double gain; // Amplitude gain multiplier (1.0 = normal, >1.0 = amplify)

  const AmplitudeVisualizer({
    super.key,
    required this.audioStream,
    this.height = 200,
    this.color = Colors.blue,
    this.maxSamples = 1000,
    this.gain = 1.0,
  });

  @override
  State<AmplitudeVisualizer> createState() => _AmplitudeVisualizerState();
}

class _AmplitudeVisualizerState extends State<AmplitudeVisualizer> {
  static const int max16BitSampleValue = 32767;
  static const Duration maxDataDuration = Duration(seconds: 5);
  
  final List<_TimestampedValue> _amplitudes = [];
  StreamSubscription<AudioSample>? _subscription;

  void _subscribeToStream() {
    // Cancel existing subscription if any
    _subscription?.cancel();
    
    // Clear amplitudes when switching streams
    _amplitudes.clear();
    
    if (kDebugMode) {
      debugPrint('AmplitudeVisualizer: Subscribing to stream...');
    }
    
    // Subscribe to the new stream
    _subscription = widget.audioStream.listen(
      (sample) {
        if (kDebugMode) {
          if (_amplitudes.length < 5) {
            debugPrint('═══════════════════════════════════════════════════════════');
            debugPrint('AmplitudeVisualizer: Received sample #${_amplitudes.length + 1}');
            debugPrint('  Sample count: ${sample.samples.length}');
            debugPrint('  Timestamp: ${sample.timestamp.toIso8601String()}');
            debugPrint('  Widget mounted: $mounted');
            debugPrint('═══════════════════════════════════════════════════════════');
          }
        }
        
        if (mounted) {
          setState(() {
            // Calculate average amplitude for this chunk
            if (sample.samples.isNotEmpty) {
              final avgAmplitude = sample.samples
                  .map((s) => s.abs())
                  .reduce((a, b) => a + b) /
                  sample.samples.length;
              
              // Normalize to 0-1 range (assuming 16-bit samples: -32768 to 32767)
              // Apply gain multiplier to make visualization more visible
              final normalized = ((avgAmplitude / max16BitSampleValue) * widget.gain).clamp(0.0, 1.0);
              
              // Add timestamped value
              _amplitudes.add(_TimestampedValue(
                value: normalized,
                timestamp: sample.timestamp,
              ));
              
              // Remove data older than 5 seconds
              final cutoffTime = sample.timestamp.subtract(maxDataDuration);
              _amplitudes.removeWhere((item) => item.timestamp.isBefore(cutoffTime));
              
              // Also enforce maxSamples limit as a fallback
              if (_amplitudes.length > widget.maxSamples) {
                _amplitudes.removeAt(0);
              }
              
              // Debug output: Log visualization data (only every 10th sample to reduce spam)
              if (kDebugMode && _amplitudes.length % 10 == 0) {
                debugPrint('AmplitudeVisualizer: ${_amplitudes.length} amplitudes, latest: ${normalized.toStringAsFixed(3)}');
              }
            } else {
              if (kDebugMode) {
                debugPrint('⚠️ AmplitudeVisualizer: Received empty sample!');
              }
            }
          });
        } else {
          if (kDebugMode) {
            debugPrint('⚠️ AmplitudeVisualizer: Received sample but widget not mounted!');
          }
        }
      },
      onError: (error) {
        // Handle stream errors gracefully
        debugPrint('═══════════════════════════════════════════════════════════');
        debugPrint('Amplitude visualizer stream error: $error');
        debugPrint('═══════════════════════════════════════════════════════════');
      },
      onDone: () {
        if (kDebugMode) {
          debugPrint('AmplitudeVisualizer: Stream closed');
        }
      },
      cancelOnError: false,
    );
  }

  @override
  void initState() {
    super.initState();
    _subscribeToStream();
  }

  @override
  void didUpdateWidget(AmplitudeVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If the stream changed, resubscribe
    if (oldWidget.audioStream != widget.audioStream) {
      if (kDebugMode) {
        debugPrint('AmplitudeVisualizer: Stream changed, resubscribing...');
      }
      _subscribeToStream();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Extract values from timestamped data for painter
    final amplitudesCopy = _amplitudes.map((item) => item.value).toList();
    
    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(8),
      ),
      child: CustomPaint(
        painter: _WaveformPainter(
          amplitudes: amplitudesCopy,
          color: widget.color,
          gain: widget.gain,
        ),
        child: Container(),
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  final List<double> amplitudes;
  final Color color;
  final double gain;

  _WaveformPainter({
    required this.amplitudes,
    required this.color,
    this.gain = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (amplitudes.isEmpty) {
      // Draw a center line when no data
      final paint = Paint()
        ..color = color.withValues(alpha: 0.3)
        ..strokeWidth = 1;
      canvas.drawLine(
        Offset(0, size.height / 2),
        Offset(size.width, size.height / 2),
        paint,
      );
      return;
    }

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final centerY = size.height / 2;
    
    // Calculate how many samples to show (fit to width)
    // Use a fixed pixel width per sample for smoother scrolling
    const double pixelsPerSample = 2.0; // 2 pixels per amplitude point
    final samplesToShow = (size.width / pixelsPerSample).round();
    
    // Get the most recent samples (for scrolling effect)
    final startIndex = math.max(0, amplitudes.length - samplesToShow);
    final displayAmplitudes = amplitudes.sublist(startIndex);
    
    // Calculate step size based on available width
    final stepX = displayAmplitudes.length > 1 
        ? size.width / (displayAmplitudes.length - 1)
        : 0.0;

    // Draw upper waveform
    final path = Path();
    for (int i = 0; i < displayAmplitudes.length; i++) {
      final x = i * stepX;
      final amplitude = displayAmplitudes[i];
      final y = centerY - (amplitude * centerY);

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);

    // Draw mirrored waveform below center line
    final mirroredPath = Path();
    for (int i = 0; i < displayAmplitudes.length; i++) {
      final x = i * stepX;
      final amplitude = displayAmplitudes[i];
      final y = centerY + (amplitude * centerY);

      if (i == 0) {
        mirroredPath.moveTo(x, y);
      } else {
        mirroredPath.lineTo(x, y);
      }
    }
    canvas.drawPath(mirroredPath, paint);
  }

  @override
  bool shouldRepaint(_WaveformPainter oldDelegate) {
    // Always repaint if length changed (new data arrived)
    if (oldDelegate.amplitudes.length != amplitudes.length) {
      return true;
    }
    
    // If lengths are the same, check if values actually changed
    if (amplitudes.isNotEmpty && oldDelegate.amplitudes.isNotEmpty) {
      // Compare last few values to detect changes
      final compareCount = math.min(5, amplitudes.length);
      for (int i = 0; i < compareCount; i++) {
        final idx = amplitudes.length - 1 - i;
        if (idx >= 0 && idx < oldDelegate.amplitudes.length) {
          if ((amplitudes[idx] - oldDelegate.amplitudes[idx]).abs() > 0.001) {
            return true;
          }
        }
      }
    }
    
    return oldDelegate.color != color || oldDelegate.gain != gain;
  }
}

/// Helper class to store timestamped values
class _TimestampedValue {
  final double value;
  final DateTime timestamp;

  _TimestampedValue({
    required this.value,
    required this.timestamp,
  });
}

