import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/audio_sample.dart';

/// Minimal wavelet visualization widget
/// Shows frequency domain representation of audio
class WaveletVisualizer extends StatefulWidget {
  final Stream<AudioSample> audioStream;
  final double height;

  const WaveletVisualizer({
    super.key,
    required this.audioStream,
    this.height = 200,
  });

  @override
  State<WaveletVisualizer> createState() => _WaveletVisualizerState();
}

class _WaveletVisualizerState extends State<WaveletVisualizer> {
  static const Duration maxDataDuration = Duration(seconds: 5);
  
  final List<_TimestampedValue> _frequencies = [];
  StreamSubscription<AudioSample>? _subscription;

  void _subscribeToStream() {
    _subscription?.cancel();
    _frequencies.clear();
    
    _subscription = widget.audioStream.listen(
      (sample) {
        if (mounted && sample.samples.isNotEmpty) {
          setState(() {
            // Simple frequency domain visualization
            // Calculate RMS for frequency bands
            final rms = math.sqrt(
              sample.samples.map((s) => s * s).reduce((a, b) => a + b) /
              sample.samples.length
            );
            
            // Normalize to 0-1 range
            final normalized = (rms / 32767.0).clamp(0.0, 1.0);
            
            // Add timestamped value
            _frequencies.add(_TimestampedValue(
              value: normalized,
              timestamp: sample.timestamp,
            ));
            
            // Remove data older than 5 seconds
            final cutoffTime = sample.timestamp.subtract(maxDataDuration);
            _frequencies.removeWhere((item) => item.timestamp.isBefore(cutoffTime));
            
            // Also enforce max limit as a fallback
            if (_frequencies.length > 500) {
              _frequencies.removeAt(0);
            }
          });
        }
      },
      onError: (error) => debugPrint('Wavelet visualizer error: $error'),
      cancelOnError: false,
    );
  }

  @override
  void initState() {
    super.initState();
    _subscribeToStream();
  }

  @override
  void didUpdateWidget(WaveletVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audioStream != widget.audioStream) {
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
    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(8),
      ),
      child: CustomPaint(
        painter: _WaveletPainter(frequencies: _frequencies.map((item) => item.value).toList()),
        child: Container(),
      ),
    );
  }
}

class _WaveletPainter extends CustomPainter {
  final List<double> frequencies;

  _WaveletPainter({required this.frequencies});

  @override
  void paint(Canvas canvas, Size size) {
    if (frequencies.isEmpty) {
      final paint = Paint()
        ..color = Colors.blue.withValues(alpha: 0.3)
        ..strokeWidth = 1;
      canvas.drawLine(
        Offset(0, size.height / 2),
        Offset(size.width, size.height / 2),
        paint,
      );
      return;
    }

    final paint = Paint()
      ..color = Colors.blue
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final path = Path();
    final stepX = frequencies.length > 1 ? size.width / (frequencies.length - 1) : 0.0;

    for (int i = 0; i < frequencies.length; i++) {
      final x = i * stepX;
      final y = size.height - (frequencies[i] * size.height);

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_WaveletPainter oldDelegate) {
    return oldDelegate.frequencies.length != frequencies.length;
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

