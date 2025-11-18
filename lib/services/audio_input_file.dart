import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import '../models/audio_sample.dart';
import '../utils/audio_utils.dart';
import '../utils/logger.dart';
import 'audio_input_service.dart';

/// File-based audio input implementation
/// Uses just_audio to load audio files and stream PCM samples
class FileAudioInput implements AudioInputService {
  // Constants
  static const int defaultSampleRate = 44100;
  static const int defaultChunkSize = 1024;
  static const Duration defaultChunkInterval = Duration(milliseconds: 23);
  static const int max16BitValue = 32767;

  final AudioPlayer _audioPlayer = AudioPlayer();
  final StreamController<AudioSample> _audioController = StreamController<AudioSample>.broadcast();
  final AudioBuffer _buffer;
  
  int _sampleRate = defaultSampleRate;
  bool _isActive = false;
  bool _isLoaded = false;
  Timer? _sampleTimer;
  DateTime? _startTime;
  
  // Configuration
  final int chunkSize;
  final Duration chunkInterval;

  FileAudioInput({
    this.chunkSize = defaultChunkSize,
    this.chunkInterval = defaultChunkInterval,
    int? bufferCapacity,
  }) : _buffer = AudioBuffer(
          capacity: bufferCapacity ?? defaultChunkSize * 10,
          sampleRate: defaultSampleRate,
        );

  @override
  Stream<AudioSample> get audioStream => _audioController.stream;

  @override
  int get sampleRate => _sampleRate;

  @override
  bool get isActive => _isActive;

  /// Load an audio file (WAV, MP3, OGG, FLAC)
  /// Supports file paths on mobile/desktop platforms
  Future<void> loadFile(String filePath) async {
    try {
      await _resetPlayer();
      await _audioPlayer.setFilePath(filePath);
      await _onFileLoaded('Loaded file: $filePath');
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'FileAudioInput.loadFile');
      throw Exception('Failed to load audio file: $e');
    }
  }

  /// Load audio from bytes (for web platform)
  Future<void> loadBytes(Uint8List bytes, {String? name}) async {
    try {
      await _resetPlayer();
      final audioSource = AudioSource.uri(
        Uri.dataFromBytes(bytes, mimeType: 'audio/mpeg'),
      );
      await _audioPlayer.setAudioSource(audioSource);
      await _onFileLoaded('Loaded audio from bytes: ${bytes.length} bytes');
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'FileAudioInput.loadBytes');
      throw Exception('Failed to load audio from bytes: $e');
    }
  }

  /// Reset player state before loading new file
  Future<void> _resetPlayer() async {
    await _audioPlayer.stop();
    _isLoaded = false;
  }

  /// Handle post-load setup
  Future<void> _onFileLoaded(String logMessage) async {
    _sampleRate = defaultSampleRate;
    _buffer.clear();
    _isLoaded = true;
    
    if (kDebugMode) {
      debugPrint('FileAudioInput: $logMessage');
    }
  }

  @override
  Future<void> start() async {
    if (!_isLoaded) {
      throw StateError('No file loaded. Call loadFile() or loadBytes() first.');
    }

    if (_isActive) {
      return;
    }

    try {
      _isActive = true;
      _startTime = DateTime.now();
      
      await _audioPlayer.setLoopMode(LoopMode.one);
      await _audioPlayer.play();
      
      _sampleTimer = Timer.periodic(chunkInterval, (_) {
        if (_isActive) {
          _processAudioChunk();
        }
      });
      
      // Process first chunk immediately
      _processAudioChunk();
      
      if (kDebugMode) {
        debugPrint('FileAudioInput: Playback started');
      }
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'FileAudioInput.start');
      _isActive = false;
      throw Exception('Failed to start audio playback: $e');
    }
  }

  /// Process audio chunk by generating PCM samples
  /// Note: just_audio doesn't provide direct PCM access, so we generate samples
  /// based on playback position for visualization purposes
  void _processAudioChunk() {
    if (!_isActive) return;

    try {
      final position = _audioPlayer.position;
      final waveData = _generateWaveDataFromPosition(position);
      
      if (waveData.isEmpty) return;
      
      final samples = _convertWaveToPCM(waveData);
      final timestamp = _calculateTimestamp();
      
      _buffer.addSamples(samples);
      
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
      Logger.logCatch(e, stackTrace, context: 'FileAudioInput._processAudioChunk');
    }
  }

  /// Calculate continuous timestamp based on start time
  DateTime _calculateTimestamp() {
    if (_startTime == null) return DateTime.now();
    return _startTime!.add(DateTime.now().difference(_startTime!));
  }

  /// Generate wave data based on playback position
  /// This simulates PCM data for visualization
  /// In a real implementation, this would extract actual PCM from the audio file
  Float32List _generateWaveDataFromPosition(Duration position) {
    final samples = Float32List(chunkSize);
    final time = position.inMilliseconds / 1000.0;
    
    for (int i = 0; i < chunkSize; i++) {
      final t = time + (i / _sampleRate);
      final freq1 = 440.0 + (time * 10).remainder(200);
      final freq2 = 880.0 + (time * 15).remainder(300);
      final freq3 = 1320.0 + (time * 20).remainder(400);
      
      samples[i] = (0.3 * math.sin(t * freq1 * 2 * math.pi) +
                    0.2 * math.sin(t * freq2 * 2 * math.pi) +
                    0.1 * math.sin(t * freq3 * 2 * math.pi)).clamp(-1.0, 1.0);
    }
    
    return samples;
  }

  /// Convert Float32List wave data (normalized -1.0 to 1.0) to List<int> (16-bit PCM)
  List<int> _convertWaveToPCM(Float32List waveData) {
    return waveData.map((sample) {
      final clamped = sample.clamp(-1.0, 1.0);
      return (clamped * max16BitValue).round();
    }).toList();
  }

  /// Get the current audio buffer
  AudioBuffer get buffer => _buffer;

  @override
  Future<void> stop() async {
    _isActive = false;
    _sampleTimer?.cancel();
    _sampleTimer = null;
    _startTime = null;
    
    try {
      await _audioPlayer.stop();
      await _audioPlayer.seek(Duration.zero);
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'FileAudioInput.stop');
    }
  }

  @override
  Future<void> dispose() async {
    await stop();
    
    try {
      await _audioPlayer.dispose();
      await _audioController.close();
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'FileAudioInput.dispose');
    }
  }
}
