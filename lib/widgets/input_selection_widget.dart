import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/audio_sample.dart';
import '../services/audio_input_controller.dart';
import '../services/permission_service.dart';
import '../utils/logger.dart';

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
  late final PermissionService _permissionService;
  
  // Local UI state - updated immediately when buttons are pressed
  // This avoids Flutter web rendering issues with controller state
  bool _isPlaying = false;
  InputChannel? _selectedChannel;

  @override
  void initState() {
    super.initState();
    _controller = AudioInputController();
    _permissionService = PermissionService();
    
    // Schedule callback after build to avoid setState during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onStreamChanged?.call(_controller.audioStream);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
        // Update local UI state immediately
        setState(() {
          _selectedChannel = InputChannel.microphone;
          _isPlaying = false;
        });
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
    // Update UI state FIRST - before any async operations
    setState(() {
      _isPlaying = true;
    });
    
    if (kDebugMode) {
      debugPrint('🎬 InputSelectionWidget._startInput() called - UI updated to playing');
    }
    
    try {
      final success = await _controller.start();
      
      if (!success) {
        // If start failed, revert UI state
        setState(() {
          _isPlaying = false;
        });
        _showError('Error starting input');
      } else {
        // Also notify parent that stream is now active
        widget.onStreamChanged?.call(_controller.audioStream);
      }
    } catch (e, stackTrace) {
      // If error, revert UI state
      setState(() {
        _isPlaying = false;
      });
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
    // Update UI state FIRST - before any async operations
    setState(() {
      _isPlaying = false;
    });
    
    try {
      await _controller.stop();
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
    if (kDebugMode) {
      debugPrint('🏗️ BUILD - _selectedChannel=$_selectedChannel, _isPlaying=$_isPlaying');
    }
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Microphone button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _selectMicrophone,
                icon: const Icon(Icons.mic),
                label: const Text('Select Microphone'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _selectedChannel == InputChannel.microphone
                      ? Theme.of(context).colorScheme.primary
                      : null,
                  foregroundColor: _selectedChannel == InputChannel.microphone
                      ? Colors.white
                      : null,
                  padding: const EdgeInsets.symmetric(vertical: 16.0),
                ),
              ),
            ),
            // Start/Stop controls
            if (_selectedChannel == InputChannel.microphone) ...[
              const SizedBox(height: 16),
              if (_isPlaying)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    key: const ValueKey('mic-stop-button'),
                    onPressed: _stopInput,
                    icon: const Icon(Icons.stop),
                    label: const Text('Stop'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16.0),
                    ),
                  ),
                )
              else
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    key: const ValueKey('mic-start-button'),
                    onPressed: _startInput,
                    icon: const Icon(Icons.mic),
                    label: const Text('Start Mic'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16.0),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
