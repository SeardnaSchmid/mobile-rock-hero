import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_recorder/flutter_recorder.dart';
import '../models/audio_sample.dart';
import '../utils/logger.dart';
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
  final int _sampleRate;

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
      Logger.logCatch(e, stackTrace, context: 'MicrophoneAudioInput._initialize');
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
          
          // Create AudioSample DTO with raw bytes (no conversion needed)
          // The samples will be computed lazily if needed
          final audioSample = AudioSample(
            rawBytes: data.rawData,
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
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'MicrophoneAudioInput.start');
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
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'MicrophoneAudioInput.stop');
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
      } catch (e, stackTrace) {
        Logger.logCatch(e, stackTrace, context: 'MicrophoneAudioInput.dispose');
      }
    }
    
    await _audioController.close();
    
    if (kDebugMode) {
      debugPrint('MicrophoneAudioInput: Disposed');
    }
  }
}

