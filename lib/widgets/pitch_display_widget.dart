import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/audio_sample.dart';
import '../services/pitch_detection_service.dart';

/// Widget that displays pitch detection results
class PitchDisplayWidget extends StatefulWidget {
  final Stream<AudioSample> audioStream;

  const PitchDisplayWidget({
    super.key,
    required this.audioStream,
  });

  @override
  State<PitchDisplayWidget> createState() => _PitchDisplayWidgetState();
}

class _PitchDisplayWidgetState extends State<PitchDisplayWidget> {
  late final PitchDetectionService _pitchService;
  StreamSubscription<AudioSample>? _audioSubscription;
  StreamSubscription<PitchDetectionResult>? _pitchSubscription;

  double? _currentPitch;
  double? _probability;
  bool _hasPitch = false;
  String? _currentNote;

  @override
  void initState() {
    super.initState();
    _pitchService = PitchDetectionService();
    _subscribeToStreams();
  }

  void _subscribeToStreams() {
    // Subscribe to audio stream and process samples
    _audioSubscription?.cancel();
    _audioSubscription = widget.audioStream.listen(
      (sample) {
        _pitchService.processAudioSample(sample);
      },
      onError: (error) {
        // Silently handle errors
      },
      cancelOnError: false,
    );

    // Subscribe to pitch detection results
    _pitchSubscription?.cancel();
    _pitchSubscription = _pitchService.pitchStream.listen(
      (result) {
        if (mounted) {
          setState(() {
            _currentPitch = result.pitch;
            _probability = result.probability;
            _hasPitch = result.pitched;
            _currentNote = _hasPitch && _currentPitch != null && _currentPitch! > 0
                ? _getNoteFromFrequency(_currentPitch!)
                : null;
          });
        }
      },
      onError: (error) {
        // Silently handle errors
      },
      cancelOnError: false,
    );
  }

  @override
  void didUpdateWidget(PitchDisplayWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audioStream != widget.audioStream) {
      _pitchService.clearBuffer();
      _subscribeToStreams();
    }
  }

  @override
  void dispose() {
    _audioSubscription?.cancel();
    _pitchSubscription?.cancel();
    _pitchService.dispose();
    super.dispose();
  }

  /// Convert frequency to musical note
  /// Returns note name like "A4", "C#5", etc.
  String? _getNoteFromFrequency(double frequency) {
    // A4 = 440 Hz
    const a4 = 440.0;
    const semitonesFromA4 = [
      'A', 'A#', 'B', 'C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#'
    ];

    if (frequency < 80 || frequency > 2000) {
      return null;
    }

    final semitones = 12 * math.log(frequency / a4) / math.log(2);
    final roundedSemitones = semitones.round();
    final octave = 4 + (roundedSemitones / 12).floor();
    final noteIndex = roundedSemitones % 12;
    final note = semitonesFromA4[noteIndex < 0 ? noteIndex + 12 : noteIndex];

    return '$note$octave';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text(
              'Pitch Detection',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),
            // Pitch display
            if (_hasPitch && _currentPitch != null && _currentPitch! > 0) ...[
              // Frequency
              Text(
                '${_currentPitch!.toStringAsFixed(2)} Hz',
                style: const TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue,
                ),
              ),
              const SizedBox(height: 16),
              // Note
              if (_currentNote != null)
                Text(
                  _currentNote!,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange,
                  ),
                ),
              const SizedBox(height: 16),
              // Probability
              Text(
                'Confidence: ${(_probability! * 100).toStringAsFixed(1)}%',
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.grey,
                ),
              ),
            ] else ...[
              const Text(
                'Listening...',
                style: TextStyle(
                  fontSize: 24,
                  color: Colors.grey,
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Play a note or sing',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

