# Mobile Rock Hero - Development Documentation

## Overview

Build a Flutter-based web and Android app that mimics Rocksmith's core gameplay loop. The app will use guitar tabs as challenges, analyze mic input for pitch detection, and provide visual feedback. The highest priority is establishing a solid data processing pipeline.

## Development Approach

**Vertical Slice POC**: Build working end-to-end features incrementally, starting with file input and visualization, then adding transformations and pitch detection.

## Architecture

### Complete Modular Pipeline Architecture

```
Audio Input
   |-- microphone
   |-- file
   |
Audio Capture
   |
Buffer
   |
   ├─> Transform (modular, reusable)
   |      |-- FFT
   |      |-- STFT
   |      |
   |      ├─> Visualization (spectrum)
   |      |
   |      └─> Pitch Detection (FFT Peak - future)
   |
   ├─> Pitch Detection (modular)
   |      |-- Autocorrelation (time-domain, MS3)
   |      |-- YIN (future)
   |      |
   |      └─> Visualization (pitch)
   |
   └─> Visualization (modular)
          |-- Raw amplitude (MS1)
          |-- Spectrum (MS2)
          |-- Pitch (MS3)
```

## Documentation Structure

- **[interfaces.md](./interfaces.md)** - Critical interfaces and DTOs/models definitions
- **[milestone-01.md](./milestone-01.md)** - File Input + Raw Amplitude Visualization
- **[milestone-02.md](./milestone-02.md)** - File Input + FFT Transformation + Visualization
- **[milestone-03.md](./milestone-03.md)** - File Input + Pitch Detection + Visualization
- **[milestone-04.md](./milestone-04.md)** - Microphone Input Support
- **[milestone-05.md](./milestone-05.md)** - Tab Parsing & Challenge System
- **[milestone-06.md](./milestone-06.md)** - Core Gameplay Loop
- **[milestone-07.md](./milestone-07.md)** - Visualization System
- **[milestone-08.md](./milestone-08.md)** - Polish & Optimization

## Key Dependencies

- `audioplayers` or `just_audio` - Audio file playback (MS1)
- `record` or `flutter_sound` - Audio recording (MS4)
- `fftea` or `fft` - Fast Fourier Transform (MS2)
- `provider` or `riverpod` - State management
- `json_annotation` - Data serialization

## Platform-Specific Notes

- **Android**: Requires `RECORD_AUDIO` permission (MS4), may need native audio processing for low latency
- **Web**: Uses Web Audio API, may have browser compatibility considerations
- Both platforms need audio calibration for accurate pitch detection

## Success Criteria

- Working vertical slice POC for each milestone
- Modular, reusable components
- Real-time pitch detection with <50ms latency (MS3+)
- Smooth visualization at 60fps
- Solid, testable data pipeline architecture
- Working on both web and Android platforms

