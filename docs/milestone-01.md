# Milestone 1: File Input + Raw Amplitude Visualization

**Goal**: Working end-to-end pipeline with file input and raw amplitude visualization

## Pipeline Flow

```
File Input
   |
Audio Capture
   |
Buffer
   |
Visualization (Flutter)
   |-- Raw amplitude over time
```

## Tasks

### 1. Project Structure Setup
- Create modular folder structure: `lib/models/`, `lib/services/`, `lib/widgets/`, `lib/utils/`
- Set up dependency injection (provider/riverpod)
- Configure build targets for web and Android

### 2. Modular Audio Input (File Only)
- Create abstract `AudioInputService` interface with stream-based API
- Implement `FileAudioInput` for file playback:
  - Load audio file (WAV, MP3 support)
  - Stream audio chunks at configurable sample rate
  - Simulate real-time playback for pipeline testing
- Create audio buffer management (circular buffer)

### 3. Raw Amplitude Visualization
- Implement Flutter widget for amplitude visualization
- Display raw audio samples over time (waveform)
- Real-time updates as audio streams

### 4. Dependencies Setup
- Add audio file playback (`audioplayers` or `just_audio`)
- Add state management (`provider` or `riverpod`)

## Files to Create

- `lib/models/audio_sample.dart`
- `lib/services/audio_input_service.dart` (abstract interface)
- `lib/services/audio_input_file.dart` (file implementation)
- `lib/widgets/amplitude_visualizer.dart` (Flutter widget)
- `lib/utils/audio_utils.dart`

## Success Criteria

- File audio can be loaded and streamed
- Audio samples are buffered correctly
- Raw amplitude is visualized in real-time
- Pipeline processes audio end-to-end

