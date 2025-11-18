# Milestone 2: File Input + FFT Transformation + Visualization

**Goal**: Add FFT transformation and frequency spectrum visualization

## Pipeline Flow

```
File Input
   |
Audio Capture
   |
Buffer
   |
Transform
   |-- FFT
   |
Visualization (Flutter)
   |-- Frequency spectrum over time
```

## Tasks

### 1. Modular Transform Component
- Create abstract `TransformService` interface
- Implement FFT transformation:
  - Convert time-domain audio to frequency domain
  - Configurable window size and overlap
  - Add windowing functions (Hanning, Hamming)
- Make transform reusable by visualization and future pitch detection

### 2. Frequency Spectrum Visualization
- Implement Flutter widget for frequency spectrum display
- Show FFT magnitude over time (spectrogram or frequency bars)
- Real-time updates as audio processes

### 3. Dependencies
- Add FFT library (`fftea` or `fft` package)

## Files to Create

- `lib/services/transform_service.dart` (abstract interface)
- `lib/services/fft_transform.dart` (FFT implementation)
- `lib/widgets/spectrum_visualizer.dart` (Flutter widget)

## Success Criteria

- FFT transformation converts audio to frequency domain
- Frequency spectrum is visualized in real-time
- Transform service is modular and reusable
- Window size and overlap are configurable

