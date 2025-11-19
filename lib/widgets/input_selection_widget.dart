import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/audio_sample.dart';
import '../services/audio_input_controller.dart';
import '../services/file_picker_service.dart';
import '../services/permission_service.dart';
import '../utils/logger.dart';

/// Playback button widget that directly listens to ValueNotifier
class _PlaybackButton extends StatefulWidget {
  final ValueListenable<bool> isPlayingListenable;
  final VoidCallback onStart;
  final VoidCallback onStop;

  const _PlaybackButton({
    super.key,
    required this.isPlayingListenable,
    required this.onStart,
    required this.onStop,
  });

  @override
  State<_PlaybackButton> createState() => _PlaybackButtonState();
}

class _PlaybackButtonState extends State<_PlaybackButton> {
  int _rebuildCounter = 0;

  @override
  void initState() {
    super.initState();
    // Listen directly to the ValueNotifier
    widget.isPlayingListenable.addListener(_onStateChanged);
    if (kDebugMode) {
      debugPrint('🎨 _PlaybackButtonState.initState() - initial isPlaying=${widget.isPlayingListenable.value}');
    }
  }

  @override
  void dispose() {
    widget.isPlayingListenable.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    final isPlaying = widget.isPlayingListenable.value;
    if (kDebugMode) {
      debugPrint('🎨 _PlaybackButtonState._onStateChanged() - isPlaying=$isPlaying');
    }
    if (mounted) {
      // Increment counter to force complete widget recreation on Flutter web
      _rebuildCounter++;
      // Call setState directly - Flutter web needs immediate updates
      setState(() {});
      // Also schedule a post-frame callback as backup for Flutter web
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {});
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPlaying = widget.isPlayingListenable.value;
    if (kDebugMode) {
      debugPrint('🎨 _PlaybackButtonState.build() - isPlaying=$isPlaying');
    }
    
    // Create a completely new button widget each time to force recreation
    // This fixes Flutter web rendering issues where widgets don't update visually
    // Using a counter in the key forces Flutter web to treat it as a completely new widget
    final buttonKey = ValueKey('playback-btn-$isPlaying-$_rebuildCounter');
    
    // Wrap in RepaintBoundary to force repaint on Flutter web
    return RepaintBoundary(
      key: ValueKey('playback-button-$isPlaying-$_rebuildCounter'),
      child: Column(
        children: [
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: buttonKey,
              onPressed: isPlaying ? widget.onStop : widget.onStart,
              icon: Icon(isPlaying ? Icons.stop : Icons.play_arrow),
              label: Text(isPlaying ? 'Stop' : 'Start'),
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  return isPlaying ? Colors.red : Colors.green;
                }),
                foregroundColor: WidgetStateProperty.all(Colors.white),
                padding: WidgetStateProperty.all(
                  const EdgeInsets.symmetric(vertical: 16.0),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Encapsulated input selection widget
/// Manages UI only, delegates business logic to AudioInputController
class InputSelectionWidget extends StatefulWidget {
  final ValueChanged<Stream<AudioSample>>? onStreamChanged;

  const InputSelectionWidget({
    super.key,
    this.onStreamChanged,
  });

  @override
  State<InputSelectionWidget> createState() => _InputSelectionWidgetState();
}

class _InputSelectionWidgetState extends State<InputSelectionWidget> {
  late final AudioInputController _controller;
  late final FilePickerService _filePicker;
  late final PermissionService _permissionService;

  @override
  void initState() {
    super.initState();
    _controller = AudioInputController();
    _filePicker = FilePickerService();
    _permissionService = PermissionService();
    
    // Listen directly to ValueNotifiers to ensure we catch all state changes
    _controller.isPlayingListenable.addListener(_onPlayingStateChanged);
    _controller.selectedChannelListenable.addListener(_onChannelStateChanged);
    
    // Schedule callback after build to avoid setState during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onStreamChanged?.call(_controller.audioStream);
    });
  }

  void _onPlayingStateChanged() {
    if (kDebugMode) {
      debugPrint('🔔 _onPlayingStateChanged: isPlaying=${_controller.isPlayingListenable.value}');
    }
    if (mounted) {
      setState(() {});
    }
  }

  void _onChannelStateChanged() {
    if (kDebugMode) {
      debugPrint('🔔 _onChannelStateChanged: selectedChannel=${_controller.selectedChannelListenable.value}');
    }
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _controller.isPlayingListenable.removeListener(_onPlayingStateChanged);
    _controller.selectedChannelListenable.removeListener(_onChannelStateChanged);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _selectFile() async {
    try {
      final result = await _filePicker.pickAudioFile();
      
      if (result != null && mounted) {
        final file = result.files.single;
        bool success = false;
        
        if (file.bytes != null) {
          success = await _controller.loadBytes(file.bytes!, file.name);
        } else if (file.path != null && file.path!.isNotEmpty) {
          success = await _controller.loadFile(file.path!);
        }
        
        if (success) {
          // State change will trigger rebuild via stateStream listener
          // Notify parent that stream is available
          widget.onStreamChanged?.call(_controller.audioStream);
        } else {
          _showError('Failed to load audio file');
        }
      }
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: '_selectFile');
      if (mounted) {
        _showError('Error: $e');
      }
    }
  }

  Future<void> _selectMicrophone() async {
    if (!mounted) return;
    
    try {
      final granted = await _permissionService.requestMicrophonePermission();
      
      if (!granted) {
        _showError('Microphone permission denied');
        return;
      }
      
      final success = await _controller.selectMicrophoneChannel();
      if (success) {
        // State change will trigger rebuild via stateStream listener
      } else {
        _showError('Failed to select microphone');
      }
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: '_selectMicrophone');
      if (mounted) {
        _showError('Microphone error: $e');
      }
    }
  }

  Future<void> _startInput() async {
    if (kDebugMode) {
      debugPrint('🎬 InputSelectionWidget._startInput() called');
      debugPrint('🎬 Current state: isPlaying=${_controller.isPlaying}, selectedChannel=${_controller.selectedChannel}');
    }
    try {
      final success = await _controller.start();
      
      if (kDebugMode) {
        debugPrint('🎬 _controller.start() returned: $success');
        debugPrint('🎬 After start: isPlaying=${_controller.isPlaying}, isPlayingListenable.value=${_controller.isPlayingListenable.value}');
      }
      
      if (success) {
        // State change listeners will trigger setState automatically
        // Also notify parent that stream is now active
        widget.onStreamChanged?.call(_controller.audioStream);
      } else {
        _showError('Error starting input');
      }
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('❌ InputSelectionWidget._startInput() error: $e');
      }
      Logger.logCatch(e, stackTrace, context: '_startInput');
      if (mounted) {
        _showError('Error starting input: $e');
      }
    }
  }

  Future<void> _stopInput() async {
    try {
      await _controller.stop();
      // State change will trigger rebuild via stateStream listener
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: '_stopInput');
      if (mounted) {
        _showError('Error stopping input: $e');
      }
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // First row: Input channel selection (File left, Mic right)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // File button (left)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final selectedChannel = _controller.selectedChannelListenable.value;
                      return ElevatedButton.icon(
                        onPressed: _selectFile,
                        icon: const Icon(Icons.audio_file),
                        label: const Text('File'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: selectedChannel == InputChannel.file
                              ? Theme.of(context).colorScheme.primary
                              : null,
                          foregroundColor: selectedChannel == InputChannel.file
                              ? Colors.white
                              : null,
                          padding: const EdgeInsets.symmetric(vertical: 16.0),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 16),
                // Mic button (right)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final selectedChannel = _controller.selectedChannelListenable.value;
                      return ElevatedButton.icon(
                        onPressed: _selectMicrophone,
                        icon: const Icon(Icons.mic),
                        label: const Text('Mic'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: selectedChannel == InputChannel.microphone
                              ? Theme.of(context).colorScheme.primary
                              : null,
                          foregroundColor: selectedChannel == InputChannel.microphone
                              ? Colors.white
                              : null,
                          padding: const EdgeInsets.symmetric(vertical: 16.0),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            // Second row: Start/Stop button (appears when channel is selected)
            Builder(
              builder: (context) {
                final selectedChannel = _controller.selectedChannelListenable.value;
                
                if (kDebugMode) {
                  debugPrint('🎨 Builder rebuilding - selectedChannel=$selectedChannel');
                }
                
                if (selectedChannel == null) {
                  return const SizedBox.shrink();
                }
                
                return _PlaybackButton(
                  key: const ValueKey('playback-button-widget'),
                  isPlayingListenable: _controller.isPlayingListenable,
                  onStart: _startInput,
                  onStop: _stopInput,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
