import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../utils/logger.dart';

/// Input selection widget with channel selection and start button
/// First row: File (left) and Mic (right) buttons for channel selection
/// Second row: Start button (appears when channel is selected)
enum InputChannel { file, microphone }

class InputSelectionWidget extends StatefulWidget {
  const InputSelectionWidget({super.key});

  @override
  State<InputSelectionWidget> createState() => _InputSelectionWidgetState();
}

class _InputSelectionWidgetState extends State<InputSelectionWidget> {
  InputChannel? _selectedChannel;

  Future<void> _selectFile(BuildContext context) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mp3', 'wav', 'm4a', 'aac'],
      );

      if (result != null) {
        if (!context.mounted) return;
        final provider = context.read<AudioPlayerProvider>();
        final file = result.files.single;
        
        String? filePath;
        if (file.bytes != null) {
          await provider.loadBytes(file.bytes!, file.name);
          filePath = file.name;
        } else if (file.path != null && file.path!.isNotEmpty) {
          await provider.loadFile(file.path!);
          filePath = file.path;
        }
        
        if (filePath != null) {
          setState(() {
            _selectedChannel = InputChannel.file;
          });
        }
      }
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: '_selectFile');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _selectMicrophone(BuildContext context) async {
    if (!context.mounted) return;
    
    try {
      // Request microphone permission
      if (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS) {
        final status = await Permission.microphone.request();
        if (!status.isGranted) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Microphone permission denied'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }
      }
      
      // Just select microphone, don't start yet
      setState(() {
        _selectedChannel = InputChannel.microphone;
      });
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: '_selectMicrophone');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Microphone error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _startInput(BuildContext context) async {
    if (!context.mounted || _selectedChannel == null) return;
    
    final provider = context.read<AudioPlayerProvider>();
    
    try {
      if (_selectedChannel == InputChannel.file) {
        // File should already be loaded, just start it
        if (provider.audioInput != null) {
          await provider.start();
        }
      } else if (_selectedChannel == InputChannel.microphone) {
        // Load and start microphone
        await provider.loadMicrophone();
      }
      
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_selectedChannel == InputChannel.file 
                ? 'File playback started' 
                : 'Microphone started'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: '_startInput');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error starting input: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _stopInput(BuildContext context) async {
    if (!context.mounted) return;
    
    try {
      final provider = context.read<AudioPlayerProvider>();
      await provider.stop();
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: '_stopInput');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error stopping input: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioPlayerProvider>(
      builder: (context, provider, _) {
        final isPlaying = provider.isPlaying;
        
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
                      child: ElevatedButton.icon(
                        onPressed: () => _selectFile(context),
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
                    const SizedBox(width: 16),
                    // Mic button (right)
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _selectMicrophone(context),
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
                  ],
                ),
                // Second row: Start/Stop button (appears when channel is selected)
                if (_selectedChannel != null) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: isPlaying
                          ? () => _stopInput(context)
                          : () => _startInput(context),
                      icon: Icon(isPlaying ? Icons.stop : Icons.play_arrow),
                      label: Text(isPlaying ? 'Stop' : 'Start'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isPlaying ? Colors.red : Colors.green,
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
      },
    );
  }
}

