# Milestone 3: File Input + Pitch Detection (Time-Domain) + Visualization

**Goal**: Add pitch detection using time-domain method (autocorrelation) and visualize results

## Pipeline Flow

```
File Input
   |
Audio Capture
   |
Buffer
   |
Pitch Detection
   |-- Autocorrelation (time-domain)
   |
Visualization (Flutter)
   |-- Detected pitch over time
```

## Tasks

### 1. Modular Pitch Detection
- Create abstract `PitchDetectionService` interface
- Implement autocorrelation-based pitch detection:
  - Works directly on raw audio buffer (time-domain)
  - Most common time-domain method
  - Calculate fundamental frequency from autocorrelation peaks
- Add pitch tracking with temporal smoothing

### 2. Pitch Analysis
- Convert detected frequencies to note names (A4 = 440Hz)
- Calculate confidence scores
- Handle note transitions smoothly

### 3. Pitch Visualization
- Implement Flutter widget showing detected pitch over time
- Display note names and frequencies
- Show confidence indicators

## Files to Create

- `lib/services/pitch_detection_service.dart` (abstract interface)
- `lib/services/autocorrelation_pitch_detector.dart` (implementation)
- `lib/models/pitch_result.dart`
- `lib/utils/music_utils.dart` (note conversion, frequency calculations)
- `lib/widgets/pitch_visualizer.dart` (Flutter widget)

## Success Criteria

- Pitch detection works on time-domain audio
- Detected frequencies are converted to note names
- Pitch visualization shows notes and frequencies in real-time
- Confidence scores are calculated and displayed
- Pitch detection service is modular and extensible

