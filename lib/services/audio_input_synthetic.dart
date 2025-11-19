import 'dart:async';
import 'dart:math' as math;
import '../models/audio_sample.dart';
import '../utils/logger.dart';
import 'audio_input_service.dart';

/// Synthetic/fake audio input generator
/// Generates PCM test data without requiring actual audio playback or microphone
/// Perfect for testing visualization and processing pipelines
class SyntheticAudioInput implements AudioInputService {
  static const int defaultSampleRate = 44100;
  static const int defaultChunkSize = 1024;
  static const Duration defaultChunkInterval = Duration(milliseconds: 23);
  static const int max16BitValue = 32767;

  final StreamController<AudioSample> _audioController = 
      StreamController<AudioSample>.broadcast();
  
  Timer? _sampleTimer;
  DateTime? _startTime;
  bool _isActive = false;
  int _sampleCount = 0;
  
  final int _sampleRate;
  final int chunkSize;
  final Duration chunkInterval;
  
  // Wave generation parameters
  final List<double> frequencies;  // Frequencies in Hz
  final List<double> amplitudes;   // Amplitudes (0.0 to 1.0)
  final double noiseLevel;         // Noise amplitude (0.0 to 1.0)
  final bool useNoise;

  SyntheticAudioInput({
    int sampleRate = defaultSampleRate,
    this.chunkSize = defaultChunkSize,
    this.chunkInterval = defaultChunkInterval,
    this.frequencies = const [440.0, 880.0],  // A4 and A5 notes
    this.amplitudes = const [0.5, 0.3],
    this.noiseLevel = 0.1,
    this.useNoise = false,
  }) : _sampleRate = sampleRate,
       assert(frequencies.length == amplitudes.length, 
         'Frequencies and amplitudes must have same length');

  @override
  Stream<AudioSample> get audioStream => _audioController.stream;

  @override
  int get sampleRate => _sampleRate;

  @override
  bool get isActive => _isActive;

  @override
  Future<void> start() async {
    if (_isActive) return;

    _isActive = true;
    _startTime = DateTime.now();
    _sampleCount = 0;

    // Start periodic timer to generate chunks
    _sampleTimer = Timer.periodic(chunkInterval, (_) {
      if (_isActive) {
        _generateChunk();
      }
    });

    // Generate first chunk immediately
    _generateChunk();
  }

  void _generateChunk() {
    if (!_isActive) return;

    try {
      final samples = _generatePCMChunk();
      final timestamp = _calculateTimestamp();

      final audioSample = AudioSample(
        samples: samples,
        sampleRate: _sampleRate,
        timestamp: timestamp,
        channelCount: 1,
      );

      if (!_audioController.isClosed) {
        _audioController.add(audioSample);
      }
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'SyntheticAudioInput._generateChunk');
    }
  }

  /// Generate a chunk of PCM samples
  List<int> _generatePCMChunk() {
    final samples = <int>[];
    final timeBase = _sampleCount / _sampleRate;
    
    for (int i = 0; i < chunkSize; i++) {
      final t = timeBase + (i / _sampleRate);
      double sample = 0.0;
      
      // Generate sine waves at specified frequencies
      for (int j = 0; j < frequencies.length; j++) {
        final freq = frequencies[j];
        final amp = amplitudes[j];
        sample += amp * math.sin(t * freq * 2 * math.pi);
      }
      
      // Add noise if enabled
      if (useNoise) {
        final random = math.Random();
        sample += noiseLevel * (random.nextDouble() * 2 - 1); // -1 to 1
      }
      
      // Clamp and convert to 16-bit PCM
      sample = sample.clamp(-1.0, 1.0);
      samples.add((sample * max16BitValue).round());
    }
    
    _sampleCount += chunkSize;
    return samples;
  }

  DateTime _calculateTimestamp() {
    if (_startTime == null) return DateTime.now();
    return _startTime!.add(Duration(milliseconds: (_sampleCount * 1000 / _sampleRate).round()));
  }

  @override
  Future<void> stop() async {
    _isActive = false;
    _sampleTimer?.cancel();
    _sampleTimer = null;
    _startTime = null;
    _sampleCount = 0;
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _audioController.close();
  }
}

