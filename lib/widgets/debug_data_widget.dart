import 'dart:async';
import 'package:flutter/material.dart';
import '../models/audio_sample.dart';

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
  final List<String> _logEntries = [];
  StreamSubscription<AudioSample>? _subscription;
  static const int maxEntries = 50;

  void _subscribeToStream() {
    _subscription?.cancel();
    _logEntries.clear();
    
    _subscription = widget.audioStream.listen(
      (sample) {
        if (mounted) {
          setState(() {
            _logEntries.insert(0, sample.toString());
            if (_logEntries.length > maxEntries) {
              _logEntries.removeLast();
            }
          });
        }
      },
      onError: (error) {
        if (mounted) {
          setState(() {
            _logEntries.insert(0, 'ERROR: $error');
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
                            _logEntries[index],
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

