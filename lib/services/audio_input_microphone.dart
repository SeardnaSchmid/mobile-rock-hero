import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter_recorder/flutter_recorder.dart';
import '../models/audio_sample.dart';
import 'audio_input_service.dart';

/// Microphone-based audio input implementation
/// Uses flutter_recorder to capture live microphone audio
class MicrophoneAudioInput implements AudioInputService {
  static const int defaultSampleRate = 44100;
  static const int defaultChunkSize = 1024;

  final StreamController<AudioSample> _audioController = 
      StreamController<AudioSample>.broadcast();
  
  StreamSubscription<AudioDataContainer>? _dataSubscription;
  bool _isActive = false;
  bool _isInitialized = false;
  int _sampleRate = defaultSampleRate;

  MicrophoneAudioInput({
    int? sampleRate,
  }) : _sampleRate = sampleRate ?? defaultSampleRate;

  @override
  Stream<AudioSample> get audioStream => _audioController.stream;

  @override
  int get sampleRate => _sampleRate;

  @override
  bool get isActive => _isActive;

  /// Initialize the recorder
  Future<void> _initialize() async {
    if (_isInitialized) return;

    try {
      // Initialize recorder with configuration
      await Recorder.instance.init(
        sampleRate: _sampleRate,
        channels: RecorderChannels.mono,
        format: PCMFormat.s16le, // 16-bit signed little-endian
      );
      _isInitialized = true;
      
      if (kDebugMode) {
        debugPrint('MicrophoneAudioInput: Initialized with sample rate $_sampleRate Hz');
      }
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('MicrophoneAudioInput: Initialization error: $e');
        debugPrint('Stack trace: $stackTrace');
      }
      _isInitialized = false;
      rethrow;
    }
  }

  @override
  Future<void> start() async {
    if (_isActive) return;

    try {
      // Initialize if not already done
      if (!_isInitialized) {
        await _initialize();
      }

      // Start the recorder
      Recorder.instance.start();
      
      // Start streaming data
      Recorder.instance.startStreamingData();
      
      // Subscribe to audio data stream
      _dataSubscription = Recorder.instance.uint8ListStream.listen(
        (AudioDataContainer data) {
          if (!_isActive) return;
          
          // Convert Uint8List to List<int> (16-bit signed integers)
          // PCM s16le format: 2 bytes per sample, little-endian
          final samples = _convertToInt16List(data.rawData);
          
          // Create AudioSample DTO
          final audioSample = AudioSample(
            samples: samples,
            sampleRate: _sampleRate,
            timestamp: DateTime.now(),
            channelCount: 1,
          );
          
          // Emit to stream
          if (!_audioController.isClosed) {
            _audioController.add(audioSample);
          }
        },
        onError: (error) {
          if (kDebugMode) {
            debugPrint('MicrophoneAudioInput: Stream error: $error');
          }
          if (!_audioController.isClosed) {
            _audioController.addError(error);
          }
        },
        cancelOnError: false,
      );
      
      _isActive = true;
      
      if (kDebugMode) {
        debugPrint('MicrophoneAudioInput: Started streaming');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('MicrophoneAudioInput: Start error: $e');
      }
      _isActive = false;
      rethrow;
    }
  }

  @override
  Future<void> stop() async {
    if (!_isActive) return;

    try {
      // Cancel subscription
      await _dataSubscription?.cancel();
      _dataSubscription = null;
      
      // Stop streaming
      Recorder.instance.stopStreamingData();
      
      // Stop the recorder
      Recorder.instance.stop();
      
      _isActive = false;
      
      if (kDebugMode) {
        debugPrint('MicrophoneAudioInput: Stopped');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('MicrophoneAudioInput: Stop error: $e');
      }
      _isActive = false;
    }
  }

  @override
  Future<void> dispose() async {
    await stop();
    
    // Dispose recorder if initialized
    if (_isInitialized) {
      try {
        // Note: flutter_recorder doesn't have explicit dispose, but we can reset
        _isInitialized = false;
      } catch (e) {
        if (kDebugMode) {
          debugPrint('MicrophoneAudioInput: Dispose error: $e');
        }
      }
    }
    
    await _audioController.close();
    
    if (kDebugMode) {
      debugPrint('MicrophoneAudioInput: Disposed');
    }
  }

  /// Convert Uint8List (PCM s16le bytes) to List<int> (16-bit signed integers)
  /// PCM s16le: 2 bytes per sample, little-endian, signed 16-bit
  List<int> _convertToInt16List(Uint8List bytes) {
    final samples = <int>[];
    final byteData = ByteData.view(bytes.buffer);
    
    // Process 2 bytes at a time (16-bit samples)
    for (int i = 0; i < bytes.length - 1; i += 2) {
      // Read as signed 16-bit little-endian
      final sample = byteData.getInt16(i, Endian.little);
      samples.add(sample);
    }
    
    return samples;
  }
}

