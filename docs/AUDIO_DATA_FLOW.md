# Audio Data Flow Diagram

## Complete Audio Pipeline

```
┌─────────────────────────────────────────────────────────────────────────┐
│                          HARDWARE LAYER                                 │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
                            ┌───────────────┐
                            │  Microphone  │
                            │  (Hardware)  │
                            └───────────────┘
                                    │
                                    │ Raw Audio Signal
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                      FLUTTER_RECORDER PACKAGE                            │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
                    ┌───────────────────────────────┐
                    │  Recorder.instance            │
                    │  (flutter_recorder)           │
                    │  - PCM s16le format            │
                    │  - 44100 Hz sample rate        │
                    │  - Mono channel                │
                    └───────────────────────────────┘
                                    │
                                    │ Uint8List (PCM bytes)
                                    │ AudioDataContainer
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                      AUDIO INPUT SERVICE LAYER                            │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
                ┌───────────────────────────────────────┐
                │  MicrophoneAudioInput                  │
                │  - Converts Uint8List → List<int>      │
                │  - Creates AudioSample DTO             │
                │  - Adds metadata (timestamp, etc.)     │
                └───────────────────────────────────────┘
                                    │
                                    │ Stream<AudioSample>
                                    │ (samples: List<int>,
                                    │  sampleRate: 44100,
                                    │  timestamp: DateTime)
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                      CONTROLLER LAYER                                    │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
                ┌───────────────────────────────────────┐
                │  AudioInputController                 │
                │  - Routes audio stream                │
                │  - Manages input lifecycle            │
                │  - Broadcasts to consumers            │
                └───────────────────────────────────────┘
                                    │
                                    │ Stream<AudioSample>
                                    │ (broadcast stream)
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                      UI LAYER (Main App)                                 │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                    ┌───────────────┴───────────────┐
                    │                               │
                    ▼                               ▼
        ┌───────────────────────┐       ┌───────────────────────┐
        │  InputSelectionWidget │       │  AudioVisualizerPage  │
        │  (manages controller) │       │  (receives stream)     │
        └───────────────────────┘       └───────────────────────┘
                                                    │
                        ┌───────────────────────────┼───────────────────────────┐
                        │                           │                           │
                        ▼                           ▼                           ▼
            ┌───────────────────────┐   ┌───────────────────────┐   ┌───────────────────────┐
            │ AmplitudeVisualizer   │   │  DebugDataWidget      │   │ PitchDisplayWidget   │
            │                       │   │                       │   │                      │
            │ - Displays waveform   │   │ - Shows raw DTOs      │   │ - Subscribes to      │
            │ - Real-time amplitude │   │ - Debug information   │   │   audio stream       │
            └───────────────────────┘   └───────────────────────┘   └───────────────────────┘
                                                                                │
                                                                                │ AudioSample
                                                                                ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                      PITCH DETECTION LAYER                               │
└─────────────────────────────────────────────────────────────────────────┘
                                                                                │
                                                                                ▼
                                                    ┌───────────────────────────────────────┐
                                                    │  PitchDetectionService                │
                                                    │  - Buffers AudioSample objects        │
                                                    │  - Accumulates 2048 samples           │
                                                    │  - Converts List<int> → Uint8List      │
                                                    └───────────────────────────────────────┘
                                                                                │
                                                                                │ Uint8List
                                                                                │ (PCM16 bytes)
                                                                                ▼
                                                    ┌───────────────────────────────────────┐
                                                    │  PitchDetector                        │
                                                    │  (pitch_detector_dart)                │
                                                    │  - YIN algorithm                      │
                                                    │  - getPitchFromIntBuffer()            │
                                                    └───────────────────────────────────────┘
                                                                                │
                                                                                │ PitchResult
                                                                                │ (pitch: double,
                                                                                │  probability: double,
                                                                                │  pitched: bool)
                                                                                ▼
                                                    ┌───────────────────────────────────────┐
                                                    │  PitchDetectionResult                 │
                                                    │  (wrapped result)                      │
                                                    └───────────────────────────────────────┘
                                                                                │
                                                                                │ Stream<PitchDetectionResult>
                                                                                ▼
                                                    ┌───────────────────────────────────────┐
                                                    │  PitchDisplayWidget                   │
                                                    │  - Receives pitch results              │
                                                    │  - Converts frequency → note name      │
                                                    │  - Updates UI                         │
                                                    └───────────────────────────────────────┘
                                                                                │
                                                                                │ UI Update
                                                                                ▼
                                                    ┌───────────────────────────────────────┐
                                                    │  Display:                             │
                                                    │  - Frequency (Hz)                     │
                                                    │  - Note Name (A4, C#5, etc.)          │
                                                    │  - Confidence (%)                     │
                                                    └───────────────────────────────────────┘
```

## Data Format Transformations

```
Microphone Signal
    │
    │ (analog audio)
    ▼
Recorder.instance
    │
    │ Uint8List (PCM s16le bytes)
    │ [0x12, 0x34, 0x56, 0x78, ...]
    ▼
MicrophoneAudioInput._convertToInt16List()
    │
    │ List<int> (16-bit signed integers)
    │ [-32768, 12345, -5000, ...]
    ▼
AudioSample DTO
    │
    │ {
    │   samples: List<int>,
    │   sampleRate: 44100,
    │   timestamp: DateTime,
    │   channelCount: 1
    │ }
    ▼
PitchDetectionService._convertToUint8List()
    │
    │ Uint8List (PCM16 bytes for pitch detector)
    │ [0x12, 0x34, 0x56, 0x78, ...]
    ▼
PitchDetector.getPitchFromIntBuffer()
    │
    │ PitchResult
    │ {
    │   pitch: 440.0 (Hz),
    │   probability: 0.95,
    │   pitched: true
    │ }
    ▼
PitchDetectionResult
    │
    │ (wrapped for UI)
    ▼
UI Display
    │
    │ "440.00 Hz"
    │ "A4"
    │ "Confidence: 95.0%"
```

## Stream Flow Summary

```
1. Hardware Microphone
   └─> Raw audio signal

2. flutter_recorder (Recorder.instance)
   └─> Uint8List stream (PCM bytes)

3. MicrophoneAudioInput
   └─> Stream<AudioSample> (converted to DTO)

4. AudioInputController
   └─> Stream<AudioSample> (broadcast to multiple consumers)

5. Multiple UI Widgets (parallel consumers):
   ├─> AmplitudeVisualizer (visualization)
   ├─> DebugDataWidget (debug info)
   └─> PitchDisplayWidget (pitch detection)
       └─> PitchDetectionService
           └─> PitchDetector (YIN algorithm)
               └─> Stream<PitchDetectionResult>
                   └─> PitchDisplayWidget (UI update)
```

## Key Points

- **Single Source**: Audio originates from one microphone input
- **Broadcast Stream**: AudioInputController uses a broadcast stream to feed multiple consumers
- **Parallel Processing**: Multiple widgets consume the same audio stream simultaneously
- **Buffering**: PitchDetectionService buffers samples until it has enough data (2048 samples) for analysis
- **Format Conversion**: Data is converted between formats at each layer:
  - Uint8List (bytes) ↔ List<int> (samples) ↔ AudioSample (DTO) ↔ Uint8List (for pitch detection)
- **Async Processing**: Pitch detection runs asynchronously and doesn't block the audio stream

