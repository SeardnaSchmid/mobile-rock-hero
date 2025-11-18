import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'models/audio_sample.dart';
import 'services/audio_input_file.dart';
import 'services/audio_input_microphone.dart';
import 'services/audio_input_service.dart';
import 'widgets/input_selection_widget.dart';
import 'widgets/wavelet_visualizer.dart';
import 'widgets/debug_data_widget.dart';
import 'utils/logger.dart';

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
    return ChangeNotifierProvider(
      create: (_) => AudioPlayerProvider(),
      child: MaterialApp(
        title: 'Mobile Rock Hero',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
          useMaterial3: true,
        ),
        home: const AudioVisualizerPage(),
      ),
    );
  }
}

class AudioPlayerProvider extends ChangeNotifier {
  AudioInputService? _audioInput;
  String? _currentFilePath;
  bool _isPlaying = false;
  String? _errorMessage;
  
  // Central pipeline stream - always exists, standing pipeline
  final StreamController<AudioSample> _pipelineStream = 
      StreamController<AudioSample>.broadcast();
  
  StreamSubscription<AudioSample>? _sourceSubscription;

  // Public getter for the central pipeline stream
  Stream<AudioSample> get audioStream => _pipelineStream.stream;
  
  AudioInputService? get audioInput => _audioInput;
  String? get currentFilePath => _currentFilePath;
  bool get isPlaying => _isPlaying;
  String? get errorMessage => _errorMessage;
  
  // Get sample rate from current audio input (if any)
  int get sampleRate => _audioInput?.sampleRate ?? 44100;
  
  // Get active status from current audio input (if any)
  bool get isActive => _audioInput?.isActive ?? false;

  Future<void> loadFile(String filePath) async {
    try {
      _errorMessage = null;
      
      // Disconnect old source from pipeline
      await _sourceSubscription?.cancel();
      await _audioInput?.dispose();
      
      // Create new audio source
      _audioInput = FileAudioInput();
      await (_audioInput as FileAudioInput).loadFile(filePath);
      
      // Connect source stream to central pipeline
      _connectSourceToPipeline();
      
      _currentFilePath = filePath;
      notifyListeners();
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'AudioPlayerProvider.loadFile');
      _errorMessage = 'Failed to load audio file: $e';
      _audioInput = null;
      _currentFilePath = null;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> loadBytes(List<int> bytes, String fileName) async {
    try {
      _errorMessage = null;
      
      // Disconnect old source from pipeline
      await _sourceSubscription?.cancel();
      await _audioInput?.dispose();
      
      // Create new audio source
      _audioInput = FileAudioInput();
      await (_audioInput as FileAudioInput).loadBytes(
        Uint8List.fromList(bytes),
        name: fileName,
      );
      
      // Connect source stream to central pipeline
      _connectSourceToPipeline();
      
      _currentFilePath = fileName;
      notifyListeners();
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'AudioPlayerProvider.loadBytes');
      _errorMessage = 'Failed to load audio file: $e';
      _audioInput = null;
      _currentFilePath = null;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> loadMicrophone() async {
    try {
      _errorMessage = null;
      
      // Disconnect old source from pipeline
      await _sourceSubscription?.cancel();
      await _audioInput?.dispose();
      
      // Create new microphone audio source
      _audioInput = MicrophoneAudioInput();
      
      // Connect source stream to central pipeline
      _connectSourceToPipeline();
      
      // Start microphone immediately
      await _audioInput!.start();
      _isPlaying = true;
      
      _currentFilePath = 'Microphone';
      notifyListeners();
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'AudioPlayerProvider.loadMicrophone');
      _errorMessage = 'Failed to start microphone: $e';
      _audioInput = null;
      _currentFilePath = null;
      _isPlaying = false;
      notifyListeners();
      rethrow;
    }
  }
  
  /// Connect the current audio input source to the central pipeline stream
  /// This forwards all AudioSample events from the source to the pipeline
  void _connectSourceToPipeline() {
    if (_audioInput == null) return;
    
    // Cancel any existing subscription
    _sourceSubscription?.cancel();
    
    if (kDebugMode) {
      debugPrint('═══════════════════════════════════════════════════════════');
      debugPrint('Connecting source to pipeline...');
      debugPrint('Source active: ${_audioInput!.isActive}');
      debugPrint('Pipeline closed: ${_pipelineStream.isClosed}');
      debugPrint('═══════════════════════════════════════════════════════════');
    }
    
    // Subscribe to source stream and forward to pipeline
    _sourceSubscription = _audioInput!.audioStream.listen(
      (sample) {
        if (kDebugMode && sample.timestamp.millisecond % 1000 < 50) {
          debugPrint('Pipeline: Received sample, forwarding to pipeline (${sample.samples.length} samples)');
        }
        
        // Forward sample to central pipeline
        if (!_pipelineStream.isClosed) {
          _pipelineStream.add(sample);
          if (kDebugMode && sample.timestamp.millisecond % 1000 < 50) {
            debugPrint('Pipeline: Sample forwarded successfully');
          }
        } else {
          if (kDebugMode) {
            debugPrint('⚠️ Pipeline: Stream is closed, cannot forward sample');
          }
        }
      },
      onError: (error, stackTrace) {
        _errorMessage = 'Audio stream error: $error';
        Logger.logCatch(error, stackTrace, context: 'AudioPlayerProvider._connectSourceToPipeline.onError');
        notifyListeners();
      },
      onDone: () {
        if (kDebugMode) {
          debugPrint('Audio source stream closed');
        }
      },
      cancelOnError: false,
    );
    
    if (kDebugMode) {
      debugPrint('Source connected to pipeline. Subscription active: ${_sourceSubscription != null}');
    }
  }

  Future<void> start() async {
    if (_audioInput == null) return;
    
    try {
      _errorMessage = null;
      
      // Ensure source is connected to pipeline before starting
      // This is a safety check in case connection wasn't established during load
      if (_sourceSubscription == null || _sourceSubscription!.isPaused) {
        if (kDebugMode) {
          debugPrint('Reconnecting source to pipeline before start...');
        }
        _connectSourceToPipeline();
      }
      
      await _audioInput!.start();
      _isPlaying = true;
      notifyListeners();
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'AudioPlayerProvider.start');
      _errorMessage = 'Failed to start playback: $e';
      _isPlaying = false;
      notifyListeners();
    }
  }

  Future<void> stop() async {
    if (_audioInput == null) return;
    
    try {
      await _audioInput!.stop();
      _isPlaying = false;
      notifyListeners();
    } catch (e, stackTrace) {
      Logger.logCatch(e, stackTrace, context: 'AudioPlayerProvider.stop');
      _errorMessage = 'Error stopping playback: $e';
      notifyListeners();
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _sourceSubscription?.cancel();
    _audioInput?.dispose();
    _pipelineStream.close();
    super.dispose();
  }
}

class AudioVisualizerPage extends StatefulWidget {
  const AudioVisualizerPage({super.key});

  @override
  State<AudioVisualizerPage> createState() => _AudioVisualizerPageState();
}

class _AudioVisualizerPageState extends State<AudioVisualizerPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text('Mobile Rock Hero'),
      ),
      body: Consumer<AudioPlayerProvider>(
        builder: (context, provider, _) {
          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                // Input selection widget
                const InputSelectionWidget(),
                const SizedBox(height: 16),
                // Wavelet visualization
                Expanded(
                  flex: 2,
                  child: WaveletVisualizer(
                    audioStream: provider.audioStream,
                    height: 200,
                  ),
                ),
                const SizedBox(height: 16),
                // Live debug data
                Expanded(
                  flex: 1,
                  child: DebugDataWidget(
                    audioStream: provider.audioStream,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
