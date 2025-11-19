import 'dart:async';
import 'package:flutter/material.dart';
import '../models/audio_sample.dart';
import '../config/visualization_config.dart';

/// Live debug data widget showing raw DTOs streaming in
class DebugDataWidget extends StatefulWidget {
  final Stream<AudioSample> audioStream;

  const DebugDataWidget({
    super.key,
    required this.audioStream,
  });

  @override
  State<DebugDataWidget> createState() => _DebugDataWidgetState();
}

class _DebugDataWidgetState extends State<DebugDataWidget> {
  final List<_TimestampedLogEntry> _logEntries = [];
  StreamSubscription<AudioSample>? _subscription;
  static const int maxEntries = 50;

  void _subscribeToStream() {
    _subscription?.cancel();
    _logEntries.clear();
    
    _subscription = widget.audioStream.listen(
      (sample) {
        if (mounted) {
          setState(() {
            // Add timestamped log entry
            _logEntries.insert(0, _TimestampedLogEntry(
              message: sample.toString(),
              timestamp: sample.timestamp,
            ));
            
            // Remove data older than configured duration
            final cutoffTime = sample.timestamp.subtract(VisualizationConfig.dataDuration);
            _logEntries.removeWhere((item) => item.timestamp.isBefore(cutoffTime));
            
            // Also enforce max limit as a fallback
            if (_logEntries.length > maxEntries) {
              _logEntries.removeLast();
            }
          });
        }
      },
      onError: (error) {
        if (mounted) {
          setState(() {
            // Add timestamped error entry
            _logEntries.insert(0, _TimestampedLogEntry(
              message: 'ERROR: $error',
              timestamp: DateTime.now(),
            ));
            
            // Remove data older than configured duration
            final cutoffTime = DateTime.now().subtract(VisualizationConfig.dataDuration);
            _logEntries.removeWhere((item) => item.timestamp.isBefore(cutoffTime));
            
            // Also enforce max limit as a fallback
            if (_logEntries.length > maxEntries) {
              _logEntries.removeLast();
            }
          });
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
  void didUpdateWidget(DebugDataWidget oldWidget) {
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
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.all(8.0),
            child: Text(
              'Live Debug Data (Raw DTOs)',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.grey[900],
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(12),
                  bottomRight: Radius.circular(12),
                ),
              ),
              child: _logEntries.isEmpty
                  ? const Center(
                      child: Text(
                        'No data yet...',
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  : ListView.builder(
                      reverse: false,
                      itemCount: _logEntries.length,
                      itemBuilder: (context, index) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8.0,
                            vertical: 2.0,
                          ),
                          child: Text(
                            _logEntries[index].message,
                            style: const TextStyle(
                              color: Colors.lightGreen,
                              fontSize: 11,
                              fontFamily: 'monospace',
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Helper class to store timestamped log entries
class _TimestampedLogEntry {
  final String message;
  final DateTime timestamp;

  _TimestampedLogEntry({
    required this.message,
    required this.timestamp,
  });
}

