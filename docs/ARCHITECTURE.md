# Architecture

## Overview

Mobile Rock Hero uses a stream-based, modular architecture with clear separation between input sources, processing pipeline, and visualization.

## High-Level Architecture

```
┌─────────────┐
│   UI Layer  │
│  (Widgets)  │
└──────┬──────┘
       │
       ▼
┌─────────────┐
│  Controller  │ ◄─── Business Logic
│  (Controller)│
└──────┬──────┘
       │
       ▼
┌─────────────┐
│   Pipeline   │ ◄─── Central Stream
│   (Stream)   │
└──────┬──────┘
       │
       ▼
┌─────────────┐
│   Services   │ ◄─── Audio Input Sources
│  (Inputs)    │
└─────────────┘
```

## Data Flow

```
User Action
    │
    ├─► File Selection ──► FilePickerService
    │                      └─► AudioInputController
    │
    └─► Mic Selection ──► PermissionService
                          └─► AudioInputController
                                    │
                                    ▼
                          Audio Input Sources
                          ├─► FileAudioInput
                          └─► MicrophoneAudioInput
                                    │
                                    ▼
                          AudioInputController
                          (Stream Management)
                                    │
                                    ▼
                          Stream<AudioSample>
                                    │
        ┌───────────────────────────┼───────────────────────────┐
        │                           │                           │
        ▼                           ▼                           ▼
   WaveletViz              AmplitudeViz                  DebugWidget
```

## Component Structure

```
lib/
├── main.dart                      # App entry, routing
├── models/
│   └── audio_sample.dart          # Data transfer object
├── services/
│   ├── audio_input_service.dart          # Abstract interface
│   ├── audio_input_file.dart            # File input implementation
│   ├── audio_input_microphone.dart      # Microphone input implementation
│   ├── audio_input_controller.dart      # Business logic controller
│   ├── file_picker_service.dart         # File picking service
│   └── permission_service.dart          # Permission handling service
├── widgets/
│   ├── input_selection_widget.dart       # Input selector (UI only)
│   ├── wavelet_visualizer.dart          # Wavelet visualization
│   ├── amplitude_visualizer.dart       # Amplitude visualization
│   └── debug_data_widget.dart           # Debug output
└── utils/
    ├── audio_utils.dart                  # Audio buffer utilities
    └── logger.dart                       # Error logging
```

## Service Layer

### Audio Input Interface

```
AudioInputService (abstract)
    │
    ├──► FileAudioInput
    │    └──► just_audio (AudioPlayer)
    │
    └──► MicrophoneAudioInput
         └──► flutter_recorder
```

### Service Contract

```dart
abstract class AudioInputService {
  Stream<AudioSample> get audioStream;
  int get sampleRate;
  bool get isActive;
  Future<void> start();
  Future<void> stop();
  Future<void> dispose();
}
```

### Controller Layer

```
AudioInputController
    │
    ├──► Manages audio input lifecycle
    ├──► Central pipeline stream
    ├──► State: selectedChannel, isPlaying
    ├──► Uses: FilePickerService
    ├──► Uses: PermissionService
    └──► Connects sources to pipeline
```

### Supporting Services

```
FilePickerService
    └──► Handles file picking logic

PermissionService
    └──► Handles permission requests
```

### Pipeline Connection

```
Source Stream ──► Controller._connectSourceToPipeline() ──► Controller Stream
                                                                  │
                                                                  └──► Widgets
```

## Data Model

```
AudioSample
    ├── samples: List<int>        # 16-bit PCM data
    ├── sampleRate: int           # e.g., 44100 Hz
    ├── timestamp: DateTime       # Continuous time
    └── channelCount: int         # Mono = 1
```

## Key Design Principles

1. **Separation of Concerns**: 
   - UI (Widgets) - Presentation only
   - Controller - Business logic and state
   - Services - Reusable functionality
   - Models - Data structures

2. **Stream-Based**: All audio data flows through streams

3. **Modular**: Input sources are swappable via interface

4. **Encapsulated**: Widgets manage their own state, expose only streams

5. **Reactive**: Widgets subscribe to streams for updates

6. **Error Handling**: Centralized logging via Logger utility

## Separation of Concerns

```
Widget Layer (UI)
    │
    ├──► Renders UI
    ├──► Handles user interactions
    └──► Delegates to Controller

Controller Layer (Business Logic)
    │
    ├──► Manages state
    ├──► Orchestrates services
    └──► Exposes streams

Service Layer (Functionality)
    │
    ├──► AudioInputService - Audio processing
    ├──► FilePickerService - File operations
    └──► PermissionService - Permission handling
```

## Future Extensions

```
Pipeline Stream
    │
    ├──► Transform Layer (future)
    │    ├── FFT
    │    └── STFT
    │
    └──► Pitch Detection (future)
         ├── Autocorrelation
         └── YIN Algorithm
```

