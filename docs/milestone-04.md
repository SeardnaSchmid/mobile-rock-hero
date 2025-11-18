# Milestone 4: Microphone Input Support

**Goal**: Add live microphone input as alternative to file input

## Pipeline Flow

```
Audio Input
   |-- microphone (new)
   |-- file (existing)
   |
Audio Capture
   |
Buffer
   |
[Previous pipeline stages from MS1-3]
```

## Tasks

### 1. Microphone Audio Input
- Implement `MicrophoneAudioInput` extending `AudioInputService`
- Handle microphone permissions (Android + Web)
- Real-time audio capture with configurable sample rate (44.1kHz)
- Stream audio chunks to pipeline

### 2. Platform-Specific Implementation
- Android: Native audio capture via plugin or platform channel
- Web: Web Audio API integration via JS interop

## Files to Create

- `lib/services/audio_input_microphone.dart` (live mic implementation)
- Platform-specific code as needed

## Success Criteria

- Microphone input works on Android and Web
- Permissions are handled correctly
- Real-time audio streams match file input interface
- Pipeline works identically with microphone or file input

