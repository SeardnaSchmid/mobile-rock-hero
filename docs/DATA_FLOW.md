# Data Flow Diagram - Mobile Rock Hero

## Current Application Data Flow (ASCII)

```
┌─────────────────────────────────────────────────────────────────────────┐
│                           USER INTERACTION                                │
└─────────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────────┐
│  AudioVisualizerPage (main.dart)                                        │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │  _pickAudioFile()                                                 │  │
│  │    │                                                              │  │
│  │    ├─► FilePicker.platform.pickFiles()                           │  │
│  │    │                                                              │  │
│  │    └─► provider.loadFile(path) OR provider.loadBytes(bytes)     │  │
│  └───────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────────┐
│  AudioPlayerProvider (main.dart) - STANDING PIPELINE                    │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │  Central Pipeline Stream (ALWAYS EXISTS)                          │  │
│  │    StreamController<AudioSample>.broadcast()                      │  │
│  │    └─► audioStream getter  // Public access to pipeline            │  │
│  └───────────────────────────────────────────────────────────────────┘  │
│                                                                          │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │  loadFile(filePath) / loadBytes(bytes, fileName)                  │  │
│  │    │                                                              │  │
│  │    ├─► await _sourceSubscription?.cancel()  // Disconnect old    │  │
│  │    ├─► await _audioInput?.dispose()  // Cleanup old instance    │  │
│  │    │                                                              │  │
│  │    ├─► _audioInput = FileAudioInput()  // Create new source     │  │
│  │    ├─► fileAudioInput.loadFile(path) OR loadBytes(bytes)         │  │
│  │    │                                                              │  │
│  │    └─► _connectSourceToPipeline()  // Forward source → pipeline  │  │
│  │          │                                                        │  │
│  │          └─► _sourceSubscription = source.audioStream.listen()  │  │
│  │                └─► _pipelineStream.add(sample)  // Forward!     │  │
│  └───────────────────────────────────────────────────────────────────┘  │
│                                                                          │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │  start()                                                            │  │
│  │    │                                                               │  │
│  │    └─► _audioInput!.start()  // Start audio source                 │  │
│  │          └─► Source starts emitting → pipeline forwards → UI     │  │
│  └───────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────────┐
│  Central Pipeline Stream (STANDING - Always Available)                  │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │  Stream<AudioSample> audioStream                                   │  │
│  │    │                                                               │  │
│  │    ├─► Multiple listeners can subscribe (broadcast stream)        │  │
│  │    │                                                               │  │
│  │    └─► Sources feed into this stream:                              │  │
│  │          - FileAudioInput (current)                                │  │
│  │          - MicrophoneAudioInput (future)                           │  │
│  │          - Other sources (future)                                 │  │
│  └───────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────────┐
│  FileAudioInput (audio_input_file.dart)                                 │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │  loadFile(filePath) / loadBytes(bytes)                            │  │
│  │    │                                                              │  │
│  │    ├─► _player.setFilePath(path) OR setAudioSource(uri)         │  │
│  │    │                                                              │  │
│  │    ├─► _player.setLoopMode(LoopMode.one)  // Enable looping     │  │
│  │    │                                                              │  │
│  │    └─► _buffer.clear()  // Reset buffer                           │  │
│  └───────────────────────────────────────────────────────────────────┘  │
│                                                                          │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │  start()                                                            │  │
│  │    │                                                               │  │
│  │    ├─► _isActive = true                                            │  │
│  │    ├─► _startTime = DateTime.now()  // Track start for timestamp │  │
│  │    ├─► _loopCount = 0                                               │  │
│  │    ├─► _previousPosition = Duration.zero                          │  │
│  │    │                                                               │  │
│  │    ├─► await _player.play()  // Start playback                     │  │
│  │    │                                                               │  │
│  │    └─► _positionSubscription = _player.positionStream.listen()   │  │
│  │          │                                                         │  │
│  │          └─► _processAudioChunkFromPosition(position)             │  │
│  └───────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────────┐
│  Audio Processing Pipeline (FileAudioInput)                              │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │  _processAudioChunkFromPosition(Duration position)                │  │
│  │    │                                                              │  │
│  │    ├─► Detect loop: Check if position wrapped around              │  │
│  │    │     (nearEnd && nearStart && position decreased)             │  │
│  │    │     └─► _loopCount++                                         │  │
│  │    │                                                              │  │
│  │    ├─► Throttle: Check timeSinceLastChunk < chunkInterval         │  │
│  │    │     └─► return if too soon (skip)                           │  │
│  │    │                                                              │  │
│  │    ├─► Check _isProcessing flag (prevent race conditions)        │  │
│  │    │     └─► return if already processing                         │  │
│  │    │                                                              │  │
│  │    └─► _processAudioChunk(position)                              │  │
│  └───────────────────────────────────────────────────────────────────┘  │
│                                                                          │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │  _processAudioChunk(Duration position)                              │  │
│  │    │                                                               │  │
│  │    ├─► Calculate continuousTimestamp:                              │  │
│  │    │     _startTime + (now - _startTime)  // Always increasing   │  │
│  │    │                                                               │  │
│  │    ├─► Calculate loopPosition:                                    │  │
│  │    │     position % duration  // Position within current loop     │  │
│  │    │                                                               │  │
│  │    ├─► _generateSimulatedSamples(loopPosition, duration)         │  │
│  │    │     └─► Returns List<int> (1024 simulated PCM samples)        │  │
│  │    │                                                               │  │
│  │    ├─► _buffer.addSamples(samples)  // Add to circular buffer     │  │
│  │    │                                                               │  │
│  │    ├─► Create AudioSample DTO:                                    │  │
│  │    │     AudioSample(                                              │  │
│  │    │       samples: samples,        // List<int> PCM data          │  │
│  │    │       sampleRate: 44100,       // Hz                          │  │
│  │    │       timestamp: continuousTimestamp,  // Always increasing   │  │
│  │    │       channelCount: 1          // Mono                        │  │
│  │    │     )                                                         │  │
│  │    │                                                               │  │
│  │    └─► _audioController.add(audioSample)  // Emit to stream       │  │
│  │          │                                                         │  │
│  │          └─► StreamController<AudioSample>.broadcast()           │  │
│  └───────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────────┐
│  AmplitudeVisualizer (amplitude_visualizer.dart)                        │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │  ALWAYS RENDERED - Never destroyed/recreated!                     │  │
│  │                                                                    │  │
│  │  initState()                                                        │  │
│  │    │                                                               │  │
│  │    └─► _subscribeToStream()                                       │  │
│  │          │                                                         │  │
│  │          ├─► _subscription?.cancel()  // Cancel old if exists     │  │
│  │          ├─► _amplitudes.clear()  // Clear old data               │  │
│  │          │                                                         │  │
│  │          └─► provider.audioStream.listen((sample) { ... })       │  │
│  │                // Listens to CENTRAL PIPELINE (always exists)    │  │
│  └───────────────────────────────────────────────────────────────────┘  │
│                                                                          │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │  didUpdateWidget()  // Only called if stream reference changes     │  │
│  │    │                                                               │  │
│  │    └─► If stream changed, resubscribe                              │  │
│  └───────────────────────────────────────────────────────────────────┘  │
│                                                                          │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │  Stream Listener Callback                                          │  │
│  │    │                                                               │  │
│  │    ├─► Calculate avgAmplitude:                                    │  │
│  │    │     sample.samples.map(|s| => s.abs()).reduce(sum) / length   │  │
│  │    │                                                               │  │
│  │    ├─► Normalize to 0-1:                                          │  │
│  │    │     (avgAmplitude / 32767).clamp(0.0, 1.0)                   │  │
│  │    │                                                               │  │
│  │    ├─► _amplitudes.add(normalized)  // Add to list                │  │
│  │    │                                                               │  │
│  │    ├─► Trim if > maxSamples:                                       │  │
│  │    │     if (_amplitudes.length > 1000)                             │  │
│  │    │       _amplitudes.removeAt(0)  // Remove oldest               │  │
│  │    │                                                               │  │
│  │    └─► setState(() { ... })  // Trigger rebuild                    │  │
│  └───────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────────┐
│  Widget Rebuild (AmplitudeVisualizer.build())                           │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │  build(BuildContext context)                                       │  │
│  │    │                                                               │  │
│  │    ├─► amplitudesCopy = List.from(_amplitudes)  // Copy list     │  │
│  │    │                                                               │  │
│  │    └─► CustomPaint(                                                │  │
│  │          painter: _WaveformPainter(                                │  │
│  │            amplitudes: amplitudesCopy,                             │  │
│  │            color: Colors.blue                                     │  │
│  │          )                                                         │  │
│  │        )                                                           │  │
│  └───────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────────┐
│  _WaveformPainter (CustomPainter)                                      │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │  paint(Canvas canvas, Size size)                                   │  │
│  │    │                                                               │  │
│  │    ├─► Calculate samplesToShow:                                  │  │
│  │    │     (size.width / 2.0).round()  // 2 pixels per sample       │  │
│  │    │                                                               │  │
│  │    ├─► Get most recent samples:                                   │  │
│  │    │     displayAmplitudes = amplitudes.sublist(startIndex)      │  │
│  │    │     // Shows scrolling effect (newest on right)               │  │
│  │    │                                                               │  │
│  │    ├─► Calculate stepX:                                           │  │
│  │    │     size.width / (displayAmplitudes.length - 1)              │  │
│  │    │                                                               │  │
│  │    ├─► Draw upper waveform path:                                  │  │
│  │    │     For each amplitude:                                      │  │
│  │    │       x = i * stepX                                           │  │
│  │    │       y = centerY - (amplitude * centerY)                   │  │
│  │    │                                                               │  │
│  │    ├─► Draw mirrored waveform path (below center):                │  │
│  │    │     For each amplitude:                                      │  │
│  │    │       x = i * stepX                                           │  │
│  │    │       y = centerY + (amplitude * centerY)                   │  │
│  │    │                                                               │  │
│  │    └─► canvas.drawPath(path, paint)  // Render to screen          │  │
│  └───────────────────────────────────────────────────────────────────┘  │
│                                                                          │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │  shouldRepaint(_WaveformPainter oldDelegate)                       │  │
│  │    │                                                               │  │
│  │    ├─► Check if length changed:                                  │  │
│  │    │     oldDelegate.amplitudes.length != amplitudes.length      │  │
│  │    │     └─► return true  // New data arrived                      │  │
│  │    │                                                               │  │
│  │    ├─► Check if values changed:                                   │  │
│  │    │     Compare last 5 values with oldDelegate                    │  │
│  │    │     └─► return true if any changed > 0.001                   │  │
│  │    │                                                               │  │
│  │    └─► return oldDelegate.color != color  // Color changed?       │  │
│  └───────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                           SCREEN DISPLAY                                  │
│                    (Waveform Visualization)                              │
└─────────────────────────────────────────────────────────────────────────┘


═══════════════════════════════════════════════════════════════════════════
                          KEY DATA STRUCTURES
═══════════════════════════════════════════════════════════════════════════

AudioSample (DTO):
  ├─ samples: List<int>          // Raw PCM samples (16-bit integers)
  ├─ sampleRate: int             // 44100 Hz
  ├─ timestamp: DateTime         // Continuous timestamp (always increasing)
  └─ channelCount: int           // 1 (mono)

_amplitudes: List<double>         // Normalized amplitudes (0.0 to 1.0)
  └─ Used for visualization (one value per AudioSample chunk)


═══════════════════════════════════════════════════════════════════════════
                          TIMING & THROTTLING
═══════════════════════════════════════════════════════════════════════════

chunkInterval: Duration(milliseconds: 23)  // ~44.1kHz chunk rate
  └─ Throttles position updates to prevent excessive processing

chunkSize: 1024 samples per AudioSample chunk

maxSamples: 1000  // Maximum amplitudes to keep in visualization


═══════════════════════════════════════════════════════════════════════════
                          ARCHITECTURE BENEFITS
═══════════════════════════════════════════════════════════════════════════

1. Standing Pipeline:
   ✅ Central stream always exists - no conditional rendering
   ✅ Visualization widget never destroyed/recreated
   ✅ Stable stream subscription throughout app lifecycle

2. Multiple Sources:
   ✅ Easy to add new sources (microphone, network, etc.)
   ✅ Sources just forward to central pipeline
   ✅ Visualization doesn't need to know about source changes

3. Clean Separation:
   ✅ Sources produce audio data
   ✅ Pipeline transports data
   ✅ Visualization consumes data
   ✅ Each component has single responsibility

4. Future Extensibility:
   ✅ Add microphone: create MicrophoneAudioInput, connect to pipeline
   ✅ Add network stream: create NetworkAudioInput, connect to pipeline
   ✅ Add multiple visualizations: all listen to same pipeline
   ✅ Add processing stages: insert between source and pipeline

═══════════════════════════════════════════════════════════════════════════
                          POTENTIAL ISSUES (RESOLVED)
═══════════════════════════════════════════════════════════════════════════

1. Stream Subscription:
   ✅ Widget always exists, subscription stable
   ✅ Central pipeline always available
   ✅ No widget recreation issues

2. Timestamp Continuity:
   ✅ Uses continuousTimestamp = _startTime + elapsed
   ✅ Always increases even when audio loops
   ✅ Ensures downstream processing sees continuous timeline

3. Loop Detection:
   ✅ Detects when position wraps from end to start
   ✅ Increments _loopCount for tracking
   ✅ Used for debugging, not for timestamp calculation

4. Visualization Updates:
   ✅ setState() triggers rebuild
   ✅ shouldRepaint() determines if CustomPainter repaints
   ✅ Widget stability ensures consistent updates

