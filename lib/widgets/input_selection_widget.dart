import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';
import '../main.dart';

/// Minimal input selection widget
/// Supports: file selection, play/stop, microphone
class InputSelectionWidget extends StatelessWidget {
  const InputSelectionWidget({super.key});

  Future<void> _pickAudioFile(BuildContext context) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mp3', 'wav', 'm4a', 'aac'],
      );

      if (result != null) {
        final provider = context.read<AudioPlayerProvider>();
        final file = result.files.single;
        
        if (file.bytes != null) {
          await provider.loadBytes(file.bytes!, file.name);
        } else if (file.path != null && file.path!.isNotEmpty) {
          await provider.loadFile(file.path!);
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _startMicrophone(BuildContext context) async {
    // TODO: Implement microphone input (MS4)
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Microphone input coming soon (MS4)')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioPlayerProvider>(
      builder: (context, provider, _) {
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // File selection
                ElevatedButton.icon(
                  onPressed: () => _pickAudioFile(context),
                  icon: const Icon(Icons.audio_file),
                  label: const Text('Select File'),
                ),
                // Play/Stop
                if (provider.audioInput != null)
                  ElevatedButton.icon(
                    onPressed: provider.isPlaying
                        ? () => provider.stop()
                        : () => provider.start(),
                    icon: Icon(provider.isPlaying ? Icons.stop : Icons.play_arrow),
                    label: Text(provider.isPlaying ? 'Stop' : 'Play'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: provider.isPlaying ? Colors.red : Colors.green,
                      foregroundColor: Colors.white,
                    ),
                  ),
                // Microphone
                ElevatedButton.icon(
                  onPressed: () => _startMicrophone(context),
                  icon: const Icon(Icons.mic),
                  label: const Text('Mic'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

