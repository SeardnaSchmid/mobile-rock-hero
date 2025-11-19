import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/audio_sample.dart';
import '../services/audio_input_microphone.dart';
import '../services/audio_input_service.dart';
import '../utils/logger.dart';

/// Controller for managing audio input sources
/// Encapsulates all audio input logic and state management
enum InputChannel { microphone }

class AudioInputController {
  final StreamController<AudioSample> _streamController = 
      StreamController<AudioSample>.broadcast();
  
  AudioInputService? _audioInput;
  StreamSubscription<AudioSample>? _sourceSubscription;
  InputChannel? _selectedChannel;
  bool _isPlaying = false;

  // State notifier for UI updates
  final ValueNotifier<bool> _isPlayingNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<InputChannel?> _selectedChannelNotifier = ValueNotifier<InputChannel?>(null);
  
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
      if (_selectedChannel == InputChannel.microphone) {
        await _disposeCurrentInput();
        _audioInput = MicrophoneAudioInput();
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
