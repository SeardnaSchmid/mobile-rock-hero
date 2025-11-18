import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import '../models/audio_sample.dart';
import '../utils/audio_utils.dart';
import 'audio_input_service.dart';

/// File-based audio input implementation
/// Loads audio files and streams them as PCM samples for pipeline testing
class FileAudioInput implements AudioInputService {
  // Constants
  static const int defaultSampleRate = 44100;
  static const int defaultChunkSize = 1024;
  static const Duration defaultChunkInterval = Duration(milliseconds: 23); // ~44.1kHz chunk rate
  static const int max16BitSampleValue = 32767;
  static const double defaultAmplitude = 0.5;
  static const double baseFrequency = 440.0; // A4 note
  static const double frequencyRange = 200.0;

  final AudioPlayer _player = AudioPlayer();
  final StreamController<AudioSample> _audioController = StreamController<AudioSample>.broadcast();
  final AudioBuffer _buffer;
  
  String? _filePath;
  Uint8List? _fileBytes; // For web platform
  int _sampleRate = defaultSampleRate;
  bool _isActive = false;
  StreamSubscription<Duration>? _positionSubscription;
  DateTime? _lastChunkTime;
  bool _isProcessing = false; // Prevent overlapping callbacks
  DateTime? _startTime; // Track when playback started for continuous timestamp
  int _loopCount = 0; // Track number of loops for continuous timestamp
  Duration? _previousPosition; // Track previous position to detect loops
  
  // Configuration
  final int chunkSize;
  final Duration chunkInterval;

  FileAudioInput({
    this.chunkSize = defaultChunkSize,
    this.chunkInterval = defaultChunkInterval,
    int? bufferCapacity,
  }) : _buffer = AudioBuffer(
          capacity: bufferCapacity ?? defaultChunkSize * 10, // 10 chunks by default
          sampleRate: defaultSampleRate,
        );

  @override
  Stream<AudioSample> get audioStream => _audioController.stream;

  @override
  int get sampleRate => _sampleRate;

  @override
  bool get isActive => _isActive;

  /// Load an audio file (WAV, MP3, etc.)
  /// Supports both file paths (mobile/desktop) and bytes (web)
  Future<void> loadFile(String filePath) async {
    try {
      _filePath = filePath;
      await _player.setFilePath(filePath);
      // Enable looping - play file continuously
      await _player.setLoopMode(LoopMode.one);
      
      _sampleRate = defaultSampleRate;
      _buffer.clear();
      _loopCount = 0;
    } catch (e) {
      throw Exception('Failed to load audio file: $e');
    }
  }

  /// Load audio from bytes (for web platform)
  Future<void> loadBytes(Uint8List bytes, {String? name}) async {
    try {
      _fileBytes = bytes;
      _filePath = name ?? 'audio_file';
      await _player.setAudioSource(AudioSource.uri(
        Uri.dataFromBytes(bytes, mimeType: 'audio/mpeg'),
      ));
      // Enable looping - play file continuously
      await _player.setLoopMode(LoopMode.one);
      
      _sampleRate = defaultSampleRate;
      _buffer.clear();
      _loopCount = 0;
    } catch (e) {
      // Try with different mime types
      try {
        await _player.setAudioSource(AudioSource.uri(
          Uri.dataFromBytes(bytes, mimeType: 'audio/wav'),
        ));
        // Enable looping - play file continuously
        await _player.setLoopMode(LoopMode.one);
        _sampleRate = defaultSampleRate;
        _buffer.clear();
        _loopCount = 0;
      } catch (e2) {
        throw Exception('Failed to load audio from bytes: $e (also tried: $e2)');
      }
    }
  }

  @override
  Future<void> start() async {
    if (_filePath == null && _fileBytes == null) {
      throw StateError('No file loaded. Call loadFile() or loadBytes() first.');
    }

    if (_isActive) {
      return;
    }

    try {
      _isActive = true;
      _startTime = DateTime.now(); // Track start time for continuous timestamp
      _loopCount = 0;
      _previousPosition = Duration.zero;
      _lastChunkTime = null; // Don't set yet - let first chunk process without throttling
      
      await _player.play();

      // Use position stream instead of Timer for better web compatibility
      // This avoids the "Timer stream not supported on web" error
      _positionSubscription = _player.positionStream.listen(
        (position) {
          _processAudioChunkFromPosition(position);
        },
        onError: (error) {
          debugPrint('Position stream error: $error');
          _isActive = false;
        },
      );
      
      // Trigger initial sample immediately after play starts
      // The position stream might not emit immediately, so we manually trigger the first chunk
      if (kDebugMode) {
        debugPrint('FileAudioInput: Play started, triggering initial sample...');
      }
      
      // Wait a tiny bit for player to actually start, then get position
      await Future.delayed(const Duration(milliseconds: 10));
      
      // Get current position and process immediately (this will be the first chunk)
      final currentPosition = _player.position;
      if (kDebugMode) {
        debugPrint('FileAudioInput: Initial position: $currentPosition');
      }
      _processAudioChunkFromPosition(currentPosition);
        } catch (e) {
      _isActive = false;
      throw Exception('Failed to start audio playback: $e');
    }
  }

  /// Process audio chunk based on position updates
  /// Throttles to chunkInterval to avoid too many updates
  void _processAudioChunkFromPosition(Duration position) {
    final now = DateTime.now();
    
    // Detect loop: if position decreased significantly, we've looped
    final duration = _player.duration ?? Duration.zero;
    if (duration > Duration.zero && _previousPosition != null) {
      // If we were near the end and now we're near the beginning, we looped
      final nearEnd = _previousPosition!.inMilliseconds > (duration.inMilliseconds * 0.9);
      final nearStart = position.inMilliseconds < (duration.inMilliseconds * 0.1);
      if (nearEnd && nearStart && _previousPosition!.inMilliseconds > position.inMilliseconds) {
        _loopCount++;
        debugPrint('Audio looped. Loop count: $_loopCount');
      }
    }
    _previousPosition = position;
    
    // Throttle chunk generation to chunkInterval
    // BUT: Always process if _lastChunkTime is null (first chunk)
    if (_lastChunkTime != null) {
      final timeSinceLastChunk = now.difference(_lastChunkTime!);
      if (timeSinceLastChunk < chunkInterval) {
        if (kDebugMode && position.inMilliseconds < 100) {
          debugPrint('FileAudioInput: Skipping chunk (throttled), position: ${position.inMilliseconds}ms, timeSince: ${timeSinceLastChunk.inMilliseconds}ms');
        }
        return; // Skip if too soon
      }
    }
    
    // Set last chunk time AFTER checking throttling (so first chunk always processes)
    _lastChunkTime = now;
    
    // Prevent overlapping processing
    if (_isProcessing) {
      return;
    }
    
    _processAudioChunk(position);
  }

  /// Process a single audio chunk (extracted to prevent race conditions)
  Future<void> _processAudioChunk(Duration position) async {
    if (!_isActive || !_player.playing) {
      // Don't set _isActive = false here, as looping should keep it active
      return;
    }

    _isProcessing = true;
    try {
      final duration = _player.duration ?? Duration.zero;
      
      // Calculate continuous timestamp (elapsed time since start, accounting for loops)
      // This ensures timestamp keeps increasing even when file loops
      final continuousTimestamp = _startTime != null && duration > Duration.zero
          ? _startTime!.add(Duration(
              milliseconds: DateTime.now().difference(_startTime!).inMilliseconds))
          : DateTime.now();
      
      // Use position within current loop for sample generation
      // But use continuous timestamp for the AudioSample
      final loopPosition = duration > Duration.zero
          ? Duration(milliseconds: position.inMilliseconds % duration.inMilliseconds)
          : position;

      // Generate sample data based on loop position
      // NOTE: This currently generates simulated samples because just_audio
      // doesn't expose raw PCM data. For real PCM extraction, consider:
      // - Using flutter_sound package
      // - Using platform channels with native audio decoders
      // - Using audio_service package
      // This limitation should be addressed before Milestone 3 (pitch detection)
      final samples = _generateSimulatedSamples(loopPosition, duration);
      
      // Add to buffer
      _buffer.addSamples(samples);
      
      // Create audio sample with buffered data and continuous timestamp
      final audioSample = AudioSample(
        samples: samples,
        sampleRate: _sampleRate,
        timestamp: continuousTimestamp,
        channelCount: 1,
      );
      
      // Debug output: Log DTO details (only every 20th chunk to reduce spam)
      if (kDebugMode && _loopCount * 100 + (loopPosition.inMilliseconds ~/ 100) % 20 == 0) {
        final avgSample = samples.isEmpty ? 0 : (samples.reduce((a, b) => a + b) / samples.length).round();
        debugPrint('AudioSample DTO: ${samples.length} samples, avg: $avgSample, loop: $_loopCount, pos: ${loopPosition.inMilliseconds}ms');
      }
      
      // Always log first few samples to debug pipeline issues
      if (kDebugMode && _loopCount == 0 && loopPosition.inMilliseconds < 200) {
        debugPrint('═══════════════════════════════════════════════════════════');
        debugPrint('FileAudioInput: Adding sample to stream');
        debugPrint('  Position: ${loopPosition.inMilliseconds}ms');
        debugPrint('  Sample count: ${samples.length}');
        debugPrint('  Stream controller has listener: ${_audioController.hasListener}');
        debugPrint('  Stream controller is closed: ${_audioController.isClosed}');
        debugPrint('═══════════════════════════════════════════════════════════');
      }
      
      _audioController.add(audioSample);
    } catch (e) {
      // Log error but don't crash - continue processing
      debugPrint('Error processing audio chunk: $e');
    } finally {
      _isProcessing = false;
    }
  }

  /// Generate simulated PCM samples for testing
  /// TODO: Replace with real PCM extraction from audio file
  /// This is a placeholder that generates a waveform for visualization
  List<int> _generateSimulatedSamples(Duration position, Duration duration) {
    final samples = <int>[];
    final progress = duration.inMilliseconds > 0
        ? position.inMilliseconds / duration.inMilliseconds
        : 0.0;
    
    // Generate a waveform for visualization
    for (int i = 0; i < chunkSize; i++) {
      final t = (position.inMilliseconds / 1000.0) + (i / _sampleRate);
      final frequency = baseFrequency + (progress * frequencyRange);
      final amplitude = (max16BitSampleValue * defaultAmplitude).toInt();
      final sample = (amplitude * 
          (0.5 + 0.5 * math.sin(t * frequency * 2 * math.pi))).toInt();
      samples.add(sample);
    }
    
    return samples;
  }

  /// Get the current audio buffer
  AudioBuffer get buffer => _buffer;

  @override
  Future<void> stop() async {
    _isActive = false;
    _isProcessing = false;
    _positionSubscription?.cancel();
    _positionSubscription = null;
    _lastChunkTime = null;
    _startTime = null;
    _loopCount = 0;
    _previousPosition = null;
    try {
      await _player.stop();
    } catch (e) {
      debugPrint('Error stopping audio player: $e');
    }
  }

  @override
  Future<void> dispose() async {
    await stop();
    try {
      await _player.dispose();
      await _audioController.close();
    } catch (e) {
      debugPrint('Error disposing audio input: $e');
    }
  }
}
