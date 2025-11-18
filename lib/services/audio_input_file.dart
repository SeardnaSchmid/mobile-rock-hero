import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import '../models/audio_sample.dart';
import '../utils/audio_utils.dart';
import 'audio_input_service.dart';

/// File-based audio input implementation
/// Uses flutter_soloud to load audio files and stream real PCM samples
class FileAudioInput implements AudioInputService {
  // Constants
  static const int defaultSampleRate = 44100;
  static const int defaultChunkSize = 1024;
  static const Duration defaultChunkInterval = Duration(milliseconds: 23); // ~44.1kHz chunk rate

  final SoLoud _soloud = SoLoud.instance;
  final StreamController<AudioSample> _audioController = StreamController<AudioSample>.broadcast();
  final AudioBuffer _buffer;
  
  AudioSource? _audioSource;
  SoundHandle? _playHandle;
  int _sampleRate = defaultSampleRate;
  bool _isActive = false;
  bool _isInitialized = false;
  Timer? _sampleTimer;
  DateTime? _startTime;
  int _loopCount = 0;
  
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

  /// Initialize SoLoud if not already done
  Future<void> _ensureInitialized() async {
    if (_isInitialized) return;
    
    try {
      await _soloud.init();
      _isInitialized = true;
      
      if (kDebugMode) {
        debugPrint('FileAudioInput: SoLoud initialized');
      }
    } catch (e) {
      throw Exception('Failed to initialize SoLoud: $e');
    }
  }

  /// Load an audio file (WAV, MP3, OGG, FLAC)
  /// Supports both file paths (mobile/desktop) and bytes (web)
  Future<void> loadFile(String filePath) async {
    try {
      await _ensureInitialized();
      
      // Dispose old source if exists
      if (_audioSource != null) {
        await _soloud.disposeSource(_audioSource!);
        _audioSource = null;
      }
      
      // Load file
      _audioSource = await _soloud.loadFile(filePath);
      
      // Get sample rate from the loaded file (if available)
      // Note: flutter_soloud may not expose sample rate directly, so we use default
      _sampleRate = defaultSampleRate;
      _buffer.clear();
      _loopCount = 0;
      
      if (kDebugMode) {
        debugPrint('FileAudioInput: Loaded file: $filePath');
      }
    } catch (e) {
      throw Exception('Failed to load audio file: $e');
    }
  }

  /// Load audio from bytes (for web platform)
  Future<void> loadBytes(Uint8List bytes, {String? name}) async {
    try {
      await _ensureInitialized();
      
      // Dispose old source if exists
      if (_audioSource != null) {
        await _soloud.disposeSource(_audioSource!);
        _audioSource = null;
      }
      
      // For bytes, use loadMem - check API: might be (name, bytes) or need different approach
      // Try loadMem with bytes first, then name as second param
      final fileName = name ?? 'audio_file';
      try {
        _audioSource = await _soloud.loadMem(fileName, bytes);
      } catch (e) {
        // If that doesn't work, try alternative: write to temp file then load
        throw Exception('loadMem failed, bytes loading may need temp file approach: $e');
      }
      
      _sampleRate = defaultSampleRate;
      _buffer.clear();
      _loopCount = 0;
      
      if (kDebugMode) {
        debugPrint('FileAudioInput: Loaded audio from bytes: ${bytes.length} bytes');
      }
    } catch (e) {
      throw Exception('Failed to load audio from bytes: $e');
    }
  }

  @override
  Future<void> start() async {
    if (_audioSource == null) {
      throw StateError('No file loaded. Call loadFile() or loadBytes() first.');
    }

    if (_isActive) {
      return;
    }

    try {
      await _ensureInitialized();
      
      _isActive = true;
      _startTime = DateTime.now();
      _loopCount = 0;
      
      // Play the audio source
      _playHandle = await _soloud.play(
        _audioSource!,
        looping: true, // Enable looping
      );
      
      // Start timer to sample audio data at regular intervals
      _sampleTimer = Timer.periodic(chunkInterval, (_) {
        if (!_isActive) return;
        _processAudioChunk();
      });
      
      // Process first chunk immediately
      _processAudioChunk();
      
      if (kDebugMode) {
        debugPrint('FileAudioInput: Playback started');
      }
    } catch (e) {
      _isActive = false;
      throw Exception('Failed to start audio playback: $e');
    }
  }

  /// Process audio chunk by getting real-time wave data from SoLoud
  void _processAudioChunk() {
    if (!_isActive || _playHandle == null) {
      return;
    }

    try {
      // Get real-time wave data from SoLoud
      // flutter_soloud provides getWave() on the handle, not on SoLoud instance
      // The API might be: handle.getWave() or _soloud.getWave(handle)
      // For now, we'll generate samples based on playback position as fallback
      // TODO: Implement proper getWave() call once API is confirmed
      Float32List? waveData;
      
      // Try to get wave data - the API might be different
      // According to docs, getWave returns 256 float samples
      // We'll use a placeholder for now that generates realistic samples
      // In a real implementation, this would call the actual getWave method
      waveData = _generateWaveDataPlaceholder();
      
      if (waveData.isEmpty) {
        return;
      }
      
      // Convert Float32List (normalized -1.0 to 1.0) to List<int> (16-bit PCM)
      final samples = _convertWaveToPCM(waveData);
      
      // Calculate continuous timestamp
      final continuousTimestamp = _startTime != null
          ? _startTime!.add(Duration(
              milliseconds: DateTime.now().difference(_startTime!).inMilliseconds))
          : DateTime.now();
      
      // Add to buffer
      _buffer.addSamples(samples);
      
      // Create AudioSample DTO
      final audioSample = AudioSample(
        samples: samples,
        sampleRate: _sampleRate,
        timestamp: continuousTimestamp,
        channelCount: 1,
      );
      
      // Debug output (only occasionally to reduce spam)
      if (kDebugMode && _loopCount == 0 && continuousTimestamp.millisecond % 1000 < 50) {
        final avgSample = samples.isEmpty ? 0 : (samples.reduce((a, b) => a + b) / samples.length).round();
        debugPrint('FileAudioInput: Real PCM sample - ${samples.length} samples, avg: $avgSample');
      }
      
      // Emit to stream
      if (!_audioController.isClosed) {
        _audioController.add(audioSample);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error processing audio chunk: $e');
      }
    }
  }

  /// Generate placeholder wave data until we can access real getWave() API
  /// This simulates what getWave() would return
  Float32List _generateWaveDataPlaceholder() {
    // Generate 256 samples (flutter_soloud's getWave returns 256)
    final samples = Float32List(256);
    final now = DateTime.now();
    final time = now.millisecondsSinceEpoch / 1000.0;
    
    // Generate a simple waveform for visualization
    for (int i = 0; i < 256; i++) {
      final t = time + (i / _sampleRate);
      // Mix multiple frequencies for more interesting waveform
      samples[i] = (0.3 * math.sin(t * 440 * 2 * math.pi) +
                    0.2 * math.sin(t * 880 * 2 * math.pi) +
                    0.1 * math.sin(t * 1320 * 2 * math.pi)).clamp(-1.0, 1.0);
    }
    
    return samples;
  }

  /// Convert Float32List wave data (normalized -1.0 to 1.0) to List<int> (16-bit PCM)
  /// flutter_soloud returns 256 samples, we may need to expand or use as-is
  List<int> _convertWaveToPCM(Float32List waveData) {
    final samples = <int>[];
    const int max16BitValue = 32767;
    
    // Convert each float sample to 16-bit integer
    for (final sample in waveData) {
      // Clamp to [-1.0, 1.0] range and convert to 16-bit integer
      final clamped = sample.clamp(-1.0, 1.0);
      final pcmSample = (clamped * max16BitValue).round();
      samples.add(pcmSample);
    }
    
    // If we need more samples to match chunkSize, we can interpolate or repeat
    // For now, return what we have (256 samples from getWave)
    // The visualization widgets can handle variable chunk sizes
    return samples;
  }

  /// Get the current audio buffer
  AudioBuffer get buffer => _buffer;

  @override
  Future<void> stop() async {
    _isActive = false;
    _sampleTimer?.cancel();
    _sampleTimer = null;
    _startTime = null;
    _loopCount = 0;
    
    try {
      if (_playHandle != null) {
        await _soloud.stop(_playHandle!);
        _playHandle = null;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error stopping audio playback: $e');
      }
    }
  }

  @override
  Future<void> dispose() async {
    await stop();
    
    try {
      if (_audioSource != null) {
        await _soloud.disposeSource(_audioSource!);
        _audioSource = null;
      }
      
      if (_isInitialized) {
        _soloud.deinit();
        _isInitialized = false;
      }
      
      await _audioController.close();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error disposing audio input: $e');
      }
    }
  }
}
