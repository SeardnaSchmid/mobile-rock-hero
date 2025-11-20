import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Widget that displays the current FPS (Frames Per Second)
/// Tracks frame rendering performance
class FpsCounterWidget extends StatefulWidget {
  const FpsCounterWidget({super.key});

  @override
  State<FpsCounterWidget> createState() => _FpsCounterWidgetState();
}

class _FpsCounterWidgetState extends State<FpsCounterWidget>
    with SingleTickerProviderStateMixin {
  int _frameCount = 0;
  double _currentFps = 0.0;
  DateTime _lastUpdate = DateTime.now();
  Timer? _updateTimer;
  
  // FPS history for averaging (stores FPS values over last 2 seconds)
  final List<double> _fpsHistory = [];
  static const int _averagingWindowSeconds = 2;
  static const int _updateIntervalMs = 200; // Update display every 200ms for smoothness

  @override
  void initState() {
    super.initState();
    _startTracking();
  }

  void _startTracking() {
    // Track frame timings
    SchedulerBinding.instance.addTimingsCallback(_onFrameTiming);

    // Calculate FPS every 200ms and add to history
    _updateTimer = Timer.periodic(const Duration(milliseconds: _updateIntervalMs), (_) {
      if (mounted) {
        final now = DateTime.now();
        final elapsed = now.difference(_lastUpdate).inMilliseconds;
        if (elapsed > 0) {
          final instantFps = (_frameCount * 1000.0) / elapsed;
          
          // Add to history
          _fpsHistory.add(instantFps);
          
          // Keep only last 2 seconds worth of data
          // (2 seconds / 0.2 seconds = 10 entries)
          final maxEntries = (_averagingWindowSeconds * 1000) ~/ _updateIntervalMs;
          if (_fpsHistory.length > maxEntries) {
            _fpsHistory.removeAt(0);
          }
          
          // Calculate average
          if (_fpsHistory.isNotEmpty) {
            final sum = _fpsHistory.reduce((a, b) => a + b);
            _currentFps = sum / _fpsHistory.length;
          }
          
          _frameCount = 0;
          _lastUpdate = now;
          
          setState(() {});
        }
      }
    });

    _lastUpdate = DateTime.now();
  }

  void _onFrameTiming(List<FrameTiming> timings) {
    _frameCount += timings.length;
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onFrameTiming);
    _updateTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.speed,
            color: Colors.green,
            size: 16,
          ),
          const SizedBox(width: 6),
          Text(
            'FPS: ${_currentFps.toStringAsFixed(1)}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontFamily: 'monospace',
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

