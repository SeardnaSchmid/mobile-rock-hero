import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'models/audio_sample.dart';
import 'widgets/input_selection_widget.dart';
import 'widgets/wavelet_visualizer.dart';
import 'widgets/debug_data_widget.dart';

void main() {
  // Enable better error reporting
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    if (kDebugMode) {
      debugPrint('═══════════════════════════════════════════════════════════');
      debugPrint('ERROR: ${details.exception}');
      debugPrint('STACK TRACE: ${details.stack}');
      debugPrint('═══════════════════════════════════════════════════════════');
    }
  };
  
  // Handle async errors
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('═══════════════════════════════════════════════════════════');
    debugPrint('ASYNC ERROR: $error');
    debugPrint('STACK TRACE: $stack');
    debugPrint('═══════════════════════════════════════════════════════════');
    return true;
  };
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mobile Rock Hero',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const AudioVisualizerPage(),
    );
  }
}

class AudioVisualizerPage extends StatefulWidget {
  const AudioVisualizerPage({super.key});

  @override
  State<AudioVisualizerPage> createState() => _AudioVisualizerPageState();
}

class _AudioVisualizerPageState extends State<AudioVisualizerPage> {
  Stream<AudioSample>? _audioStream;

  void _onStreamChanged(Stream<AudioSample> stream) {
    setState(() {
      _audioStream = stream;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text('Mobile Rock Hero'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Input selection widget (encapsulated, manages its own state)
            InputSelectionWidget(
              onStreamChanged: _onStreamChanged,
            ),
            const SizedBox(height: 16),
            // Wavelet visualization
            Expanded(
              flex: 2,
              child: _audioStream != null
                  ? WaveletVisualizer(
                      audioStream: _audioStream!,
                      height: 200,
                    )
                  : const Center(
                      child: Text('Select an input source to start'),
                    ),
            ),
            const SizedBox(height: 16),
            // Live debug data
            Expanded(
              flex: 1,
              child: _audioStream != null
                  ? DebugDataWidget(
                      audioStream: _audioStream!,
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
