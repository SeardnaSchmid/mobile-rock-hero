import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../models/audio_sample.dart';
import '../services/audio_input_file.dart';
import '../services/audio_input_microphone.dart';
import '../services/audio_input_synthetic.dart';
import '../services/audio_input_service.dart';
import '../utils/logger.dart';

/// Controller for managing audio input sources
/// Encapsulates all audio input logic and state management
enum InputChannel { file, microphone, synthetic }

class AudioInputController {
  final StreamController<AudioSample> _streamController = 
      StreamController<AudioSample>.broadcast();
  
  AudioInputService? _audioInput;
  StreamSubscription<AudioSample>? _sourceSubscription;
  InputChannel? _selectedChannel;
  bool _isPlaying = false;

  // Synthetic audio configuration
  List<double> _syntheticFrequencies = [440.0, 880.0, 1320.0];
  List<double> _syntheticAmplitudes = [0.4, 0.3, 0.2];
  double _syntheticNoiseLevel = 0.05;
  bool _syntheticUseNoise = true;

  // State notifier for UI updates
  final ValueNotifier<bool> _isPlayingNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<InputChannel?> _selectedChannelNotifier = ValueNotifier<InputChannel?>(null);
  
  // Getters for synthetic configuration
  List<double> get syntheticFrequencies => List.unmodifiable(_syntheticFrequencies);
  List<double> get syntheticAmplitudes => List.unmodifiable(_syntheticAmplitudes);
  double get syntheticNoiseLevel => _syntheticNoiseLevel;
  bool get syntheticUseNoise => _syntheticUseNoise;
  
  /// Update synthetic audio configuration
  void updateSyntheticConfig({
    List<double>? frequencies,
    List<double>? amplitudes,
    double? noiseLevel,
    bool? useNoise,
  }) {
    if (frequencies != null) {
      _syntheticFrequencies = List.from(frequencies);
    }
    if (amplitudes != null) {
      _syntheticAmplitudes = List.from(amplitudes);
    }
    if (noiseLevel != null) {
      _syntheticNoiseLevel = noiseLevel.clamp(0.0, 1.0);
    }
    if (useNoise != null) {
      _syntheticUseNoise = useNoise;
    }
    
    // If currently playing synthetic audio, restart with new config
    if (_isPlaying && _selectedChannel == InputChannel.synthetic && _audioInput != null) {
      // Restart with new configuration
      stop().then((_) {
        start();
      });
    }
  }

  // Public getters
  Stream<AudioSample> get audioStream => _streamController.stream;
  ValueListenable<bool> get isPlayingListenable => _isPlayingNotifier;
  ValueListenable<InputChannel?> get selectedChannelListenable => _selectedChannelNotifier;
  InputChannel? get selectedChannel => _selectedChannel;
  bool get isPlaying => _isPlaying;
  bool get hasInput => _audioInput != null;

  /// Notify listeners of state changes
  void _notifyStateChange() {
    if (kDebugMode) {
      debugPrint('🔔 AudioInputController._notifyStateChange: isPlaying=$_isPlaying, selectedChannel=$_selectedChannel');
    }
    // Update notifiers synchronously to ensure immediate UI update
    _isPlayingNotifier.value = _isPlaying;
    _selectedChannelNotifier.value = _selectedChannel;
    if (kDebugMode) {
      debugPrint('🔔 AudioInputController._notifyStateChange: Notifier values updated - isPlayingNotifier=${_isPlayingNotifier.value}, selectedChannelNotifier=${_selectedChannelNotifier.value}');
    }
  }

  /// Select file input channel
  /// Returns true if successful, false otherwise
  Future<bool> selectFileChannel() async {
    try {
      await _disposeCurrentInput();
      _selectedChannel = InputChannel.file;
      _isPlaying = false;
      _notifyStateChange();
      return true;
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'AudioInputController.selectFileChannel');
      return false;
    }
  }

  /// Load audio file from path
  Future<bool> loadFile(String filePath) async {
    try {
      await _disposeCurrentInput();
      
      _audioInput = FileAudioInput();
      await (_audioInput as FileAudioInput).loadFile(filePath);
      
      _connectSourceToPipeline();
      _selectedChannel = InputChannel.file;
      _isPlaying = false;
      _notifyStateChange();
      
      return true;
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'AudioInputController.loadFile');
      await _disposeCurrentInput();
      _notifyStateChange();
      return false;
    }
  }

  /// Load audio file from bytes
  Future<bool> loadBytes(Uint8List bytes, String fileName) async {
    try {
      await _disposeCurrentInput();
      
      _audioInput = FileAudioInput();
      await (_audioInput as FileAudioInput).loadBytes(bytes, name: fileName);
      
      _connectSourceToPipeline();
      _selectedChannel = InputChannel.file;
      _isPlaying = false;
      _notifyStateChange();
      
      return true;
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'AudioInputController.loadBytes');
      await _disposeCurrentInput();
      _notifyStateChange();
      return false;
    }
  }

  /// Select microphone input channel
  /// Returns true if successful, false otherwise
  Future<bool> selectMicrophoneChannel() async {
    try {
      await _disposeCurrentInput();
      _selectedChannel = InputChannel.microphone;
      _isPlaying = false;
      _notifyStateChange();
      return true;
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'AudioInputController.selectMicrophoneChannel');
      return false;
    }
  }

  /// Select synthetic/test input channel
  /// Returns true if successful, false otherwise
  Future<bool> selectSyntheticChannel() async {
    try {
      await _disposeCurrentInput();
      _selectedChannel = InputChannel.synthetic;
      _isPlaying = false;
      _notifyStateChange();
      return true;
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'AudioInputController.selectSyntheticChannel');
      return false;
    }
  }

  /// Start the selected input
  Future<bool> start() async {
    if (kDebugMode) {
      debugPrint('▶️ AudioInputController.start() called - selectedChannel=$_selectedChannel, _audioInput=${_audioInput != null}');
    }
    if (_selectedChannel == null) {
      if (kDebugMode) {
        debugPrint('❌ AudioInputController.start() failed: no channel selected');
      }
      return false;
    }
    
    try {
      if (_selectedChannel == InputChannel.file) {
        if (_audioInput != null) {
          if (kDebugMode) {
            debugPrint('▶️ AudioInputController.start() calling _audioInput.start()');
          }
          await _audioInput!.start();
          if (kDebugMode) {
            debugPrint('✅ AudioInputController.start() _audioInput.start() completed');
          }
        } else {
          if (kDebugMode) {
            debugPrint('❌ AudioInputController.start() failed: _audioInput is null');
          }
          return false;
        }
      } else if (_selectedChannel == InputChannel.microphone) {
        await _disposeCurrentInput();
        _audioInput = MicrophoneAudioInput();
        await _audioInput!.start();
        _connectSourceToPipeline();
      } else if (_selectedChannel == InputChannel.synthetic) {
        await _disposeCurrentInput();
        _audioInput = SyntheticAudioInput(
          frequencies: _syntheticFrequencies,
          amplitudes: _syntheticAmplitudes,
          noiseLevel: _syntheticNoiseLevel,
          useNoise: _syntheticUseNoise,
        );
        await _audioInput!.start();
        _connectSourceToPipeline();
      }
      
      if (kDebugMode) {
        debugPrint('▶️ AudioInputController.start() setting _isPlaying = true (was $_isPlaying)');
      }
      _isPlaying = true;
      if (kDebugMode) {
        debugPrint('▶️ AudioInputController.start() calling _notifyStateChange()');
      }
      _notifyStateChange();
      if (kDebugMode) {
        debugPrint('✅ AudioInputController.start() completed successfully');
      }
      return true;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('❌ AudioInputController.start() error: $e');
      }
      Logger.logCatch(e, stackTrace, context: 'AudioInputController.start');
      _isPlaying = false;
      _notifyStateChange();
      return false;
    }
  }

  /// Stop the current input
  Future<void> stop() async {
    if (kDebugMode) {
      debugPrint('⏹️ AudioInputController.stop() called - _isPlaying=$_isPlaying');
    }
    try {
      await _audioInput?.stop();
      _isPlaying = false;
      if (kDebugMode) {
        debugPrint('⏹️ AudioInputController.stop() setting _isPlaying = false, calling _notifyStateChange()');
      }
      _notifyStateChange();
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('❌ AudioInputController.stop() error: $e');
      }
      Logger.logCatch(e, stackTrace, context: 'AudioInputController.stop');
      _notifyStateChange();
    }
  }

  /// Connect audio input source to output stream
  void _connectSourceToPipeline() {
    if (_audioInput == null) return;

    _sourceSubscription?.cancel();

    _sourceSubscription = _audioInput!.audioStream.listen(
      (sample) {
        if (!_streamController.isClosed) {
          _streamController.add(sample);
        }
      },
      onError: (error, stackTrace) {
        Logger.logCatch(error, stackTrace, context: 'AudioInputController._connectSourceToPipeline');
      },
      cancelOnError: false,
    );
  }

  /// Dispose current input and clean up
  Future<void> _disposeCurrentInput() async {
    await _sourceSubscription?.cancel();
    await _audioInput?.dispose();
    _audioInput = null;
    _sourceSubscription = null;
  }

  /// Dispose all resources
  Future<void> dispose() async {
    await _disposeCurrentInput();
    await _streamController.close();
    _isPlayingNotifier.dispose();
    _selectedChannelNotifier.dispose();
  }
}

