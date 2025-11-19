import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/audio_sample.dart';
import '../services/audio_input_controller.dart';
import '../services/file_picker_service.dart';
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
  late final FilePickerService _filePicker;
  late final PermissionService _permissionService;
  
  // Local UI state - updated immediately when buttons are pressed
  // This avoids Flutter web rendering issues with controller state
  bool _isPlaying = false;
  InputChannel? _selectedChannel;
  
  // Synthetic audio configuration state
  final List<TextEditingController> _frequencyControllers = [];
  final List<TextEditingController> _amplitudeControllers = [];
  double _noiseLevel = 0.05;
  bool _useNoise = true;

  @override
  void initState() {
    super.initState();
    _controller = AudioInputController();
    _filePicker = FilePickerService();
    _permissionService = PermissionService();
    
    // Initialize synthetic config controllers
    _initializeSyntheticConfig();
    
    // Schedule callback after build to avoid setState during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onStreamChanged?.call(_controller.audioStream);
    });
  }
  
  void _initializeSyntheticConfig() {
    // Initialize with default values from controller
    final freqs = _controller.syntheticFrequencies;
    final amps = _controller.syntheticAmplitudes;
    
    _frequencyControllers.clear();
    _amplitudeControllers.clear();
    
    for (int i = 0; i < freqs.length; i++) {
      _frequencyControllers.add(TextEditingController(text: freqs[i].toStringAsFixed(1)));
      _amplitudeControllers.add(TextEditingController(text: amps[i].toStringAsFixed(2)));
    }
    
    _noiseLevel = _controller.syntheticNoiseLevel;
    _useNoise = _controller.syntheticUseNoise;
  }
  
  void _addFrequency() {
    setState(() {
      _frequencyControllers.add(TextEditingController(text: '440.0'));
      _amplitudeControllers.add(TextEditingController(text: '0.3'));
    });
    _updateSyntheticConfig();
  }
  
  void _removeFrequency(int index) {
    if (_frequencyControllers.length > 1) {
      setState(() {
        _frequencyControllers[index].dispose();
        _amplitudeControllers[index].dispose();
        _frequencyControllers.removeAt(index);
        _amplitudeControllers.removeAt(index);
      });
      _updateSyntheticConfig();
    }
  }
  
  void _updateSyntheticConfig() {
    try {
      final frequencies = _frequencyControllers
          .map((c) => double.tryParse(c.text) ?? 440.0)
          .toList();
      final amplitudes = _amplitudeControllers
          .map((c) => double.tryParse(c.text) ?? 0.3)
          .toList();
      
      _controller.updateSyntheticConfig(
        frequencies: frequencies,
        amplitudes: amplitudes,
        noiseLevel: _noiseLevel,
        useNoise: _useNoise,
      );
    } catch (e) {
      // Ignore parse errors
    }
  }

  @override
  void dispose() {
    for (var controller in _frequencyControllers) {
      controller.dispose();
    }
    for (var controller in _amplitudeControllers) {
      controller.dispose();
    }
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
          // Update local UI state immediately
          setState(() {
            _selectedChannel = InputChannel.file;
            _isPlaying = false;
          });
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

  Future<void> _selectSynthetic() async {
    if (!mounted) return;
    
    try {
      // Initialize config from controller
      _initializeSyntheticConfig();
      
      final success = await _controller.selectSyntheticChannel();
      if (success) {
        // Update local UI state immediately
        setState(() {
          _selectedChannel = InputChannel.synthetic;
          _isPlaying = false;
        });
        // Notify parent that stream is available
        widget.onStreamChanged?.call(_controller.audioStream);
      } else {
        _showError('Failed to select synthetic input');
      }
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: '_selectSynthetic');
      if (mounted) {
        _showError('Synthetic input error: $e');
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

  Widget _buildSyntheticConfigPanel() {
    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(8.0),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tune, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Synthetic Audio Configuration',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Frequencies and Amplitudes
          ...List.generate(_frequencyControllers.length, (index) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _frequencyControllers[index],
                      decoration: InputDecoration(
                        labelText: 'Freq ${index + 1} (Hz)',
                        border: const OutlineInputBorder(),
                        isDense: true,
                        contentPadding: const EdgeInsets.all(12.0),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => _updateSyntheticConfig(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _amplitudeControllers[index],
                      decoration: InputDecoration(
                        labelText: 'Amp ${index + 1}',
                        border: const OutlineInputBorder(),
                        isDense: true,
                        contentPadding: const EdgeInsets.all(12.0),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => _updateSyntheticConfig(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_frequencyControllers.length > 1)
                    IconButton(
                      icon: const Icon(Icons.remove_circle, color: Colors.red),
                      onPressed: () => _removeFrequency(index),
                      tooltip: 'Remove frequency',
                    ),
                ],
              ),
            );
          }),
          // Add frequency button
          ElevatedButton.icon(
            onPressed: _addFrequency,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add Frequency'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
          ),
          const SizedBox(height: 12),
          // Noise level slider
          Row(
            children: [
              const Text('Noise Level:'),
              Expanded(
                child: Slider(
                  value: _noiseLevel,
                  min: 0.0,
                  max: 1.0,
                  divisions: 20,
                  label: _noiseLevel.toStringAsFixed(2),
                  onChanged: (value) {
                    setState(() {
                      _noiseLevel = value;
                    });
                    _updateSyntheticConfig();
                  },
                ),
              ),
              SizedBox(
                width: 50,
                child: Text(_noiseLevel.toStringAsFixed(2)),
              ),
            ],
          ),
          // Use noise checkbox
          CheckboxListTile(
            title: const Text('Enable Noise'),
            value: _useNoise,
            onChanged: (value) {
              setState(() {
                _useNoise = value ?? false;
              });
              _updateSyntheticConfig();
            },
            contentPadding: EdgeInsets.zero,
            dense: true,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Use local UI state - updated immediately when buttons are pressed
    final hasFile = _selectedChannel == InputChannel.file && _controller.hasInput;
    
    if (kDebugMode) {
      debugPrint('🏗️ BUILD - _selectedChannel=$_selectedChannel, _isPlaying=$_isPlaying, hasFile=$hasFile');
    }
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // First row: Input channel selection
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // File button
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _selectFile,
                    icon: const Icon(Icons.audio_file),
                    label: const Text('File'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _selectedChannel == InputChannel.file
                          ? Theme.of(context).colorScheme.primary
                          : null,
                      foregroundColor: _selectedChannel == InputChannel.file
                          ? Colors.white
                          : null,
                      padding: const EdgeInsets.symmetric(vertical: 16.0),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Mic button
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _selectMicrophone,
                    icon: const Icon(Icons.mic),
                    label: const Text('Mic'),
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
                const SizedBox(width: 8),
                // Synthetic/Test button
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _selectSynthetic,
                    icon: const Icon(Icons.science),
                    label: const Text('Test'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _selectedChannel == InputChannel.synthetic
                          ? Theme.of(context).colorScheme.primary
                          : null,
                      foregroundColor: _selectedChannel == InputChannel.synthetic
                          ? Colors.white
                          : null,
                      padding: const EdgeInsets.symmetric(vertical: 16.0),
                    ),
                  ),
                ),
              ],
            ),
            // Configuration panel for synthetic audio
            if (_selectedChannel == InputChannel.synthetic) ...[
              const SizedBox(height: 16),
              _buildSyntheticConfigPanel(),
            ],
            // Second row: Playback controls (different buttons for different states)
            if (hasFile || _selectedChannel == InputChannel.synthetic) ...[
              const SizedBox(height: 16),
              // Show different buttons based on playing state - no state changes, just show/hide
              if (_isPlaying)
                // STOP button - only shown when playing
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    key: const ValueKey('stop-button'),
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
                // PLAY button - only shown when not playing
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    key: const ValueKey('play-button'),
                    onPressed: _startInput,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Play'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16.0),
                    ),
                  ),
                ),
            ] else if (_selectedChannel == InputChannel.microphone) ...[
              const SizedBox(height: 16),
              // Microphone start/stop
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
