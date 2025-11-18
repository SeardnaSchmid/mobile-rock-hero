# Critical Interfaces & DTOs/Models

## Core Interfaces (Foundation)

### 1. AudioInputService (MS1 - Critical Foundation)

```dart
abstract class AudioInputService {
  Stream<AudioSample> get audioStream;  // Audio samples with metadata
  int get sampleRate;                    // Samples per second (e.g., 44100)
  bool get isActive;                     // Whether currently streaming
  
  Future<void> start();
  Future<void> stop();
  Future<void> dispose();
}
```

**Purpose**: Enables modular audio input (file/microphone) - entire pipeline depends on this

**Implementations**: 
- `FileAudioInput` (MS1)
- `MicrophoneAudioInput` (MS4)

---

### 2. TransformService (MS2 - Critical Foundation)

```dart
abstract class TransformService {
  TransformResult transform(List<int> samples);
  int get windowSize;
  int get hopSize;
  void configure({int? windowSize, int? hopSize});
}
```

**Purpose**: Modular transformation to frequency domain - reusable by visualization and pitch detection

**Implementations**: 
- `FFTTransform` (MS2)
- `STFTTransform` (future)

---

### 3. PitchDetectionService (MS3 - Critical Foundation)

```dart
abstract class PitchDetectionService {
  PitchResult? detect(List<int> samples);
  PitchResult? detectFromTransform(TransformResult transformResult);
  void configure({Map<String, dynamic>? params});
}
```

**Purpose**: Modular pitch detection - supports multiple algorithms (autocorrelation, FFT peak, YIN)

**Implementations**: 
- `AutocorrelationPitchDetector` (MS3)
- `FFTPeakPitchDetector` (future)
- `YINPitchDetector` (future)

---

## Core DTOs/Models

### 1. AudioSample (MS1 - Critical)

```dart
class AudioSample {
  final List<int> samples;      // Raw PCM samples (16-bit integers)
  final int sampleRate;         // Samples per second
  final DateTime timestamp;      // When sample was captured
  final int channelCount;        // Mono=1, Stereo=2
  
  AudioSample({
    required this.samples,
    required this.sampleRate,
    required this.timestamp,
    this.channelCount = 1,
  });
}
```

**Purpose**: Standardized audio data structure - used throughout pipeline

**Used by**: All pipeline stages

---

### 2. TransformResult (MS2 - Critical)

```dart
class TransformResult {
  final List<double> frequencies;  // Frequency bins (Hz)
  final List<double> magnitudes;  // Magnitude for each frequency bin
  final int windowSize;           // Size of analysis window
  final DateTime timestamp;       // When transform was performed
  
  TransformResult({
    required this.frequencies,
    required this.magnitudes,
    required this.windowSize,
    required this.timestamp,
  });
  
  // Helper: Get peak frequency
  double? get peakFrequency;
  double? get peakMagnitude;
}
```

**Purpose**: Standardized frequency domain data - used by visualization and pitch detection

**Used by**: Spectrum visualization, FFT-based pitch detection

---

### 3. PitchResult (MS3 - Critical)

```dart
class PitchResult {
  final double frequency;        // Detected frequency in Hz
  final String noteName;        // Musical note (e.g., "A4", "B4")
  final double confidence;       // Confidence score (0.0-1.0)
  final DateTime timestamp;      // When pitch was detected
  final int? octave;            // Octave number (optional)
  final double? centsDeviation; // Deviation from perfect pitch in cents
  
  PitchResult({
    required this.frequency,
    required this.noteName,
    required this.confidence,
    required this.timestamp,
    this.octave,
    this.centsDeviation,
  });
}
```

**Purpose**: Standardized pitch detection output - connects detection to gameplay

**Used by**: Pitch visualization, note matching, gameplay scoring

---

### 4. TabNote (MS5 - Critical)

```dart
class TabNote {
  final int string;        // Guitar string (1-6, 1=E, 6=E)
  final int fret;          // Fret number (0-24)
  final double startTime;  // Start time in seconds
  final double duration;   // Note duration in seconds
  final String noteName;   // Expected note name (e.g., "A4")
  final double frequency;  // Expected frequency in Hz
  
  TabNote({
    required this.string,
    required this.fret,
    required this.startTime,
    required this.duration,
    required this.noteName,
    required this.frequency,
  });
}
```

**Purpose**: Core challenge data structure - represents expected notes in tabs

**Used by**: Tab parser, note matching, gameplay

---

### 5. TabChallenge (MS5 - Critical)

```dart
class TabChallenge {
  final String id;
  final String title;
  final String? artist;
  final double tempo;           // BPM
  final int timeSignature;      // Beats per measure
  final List<TabNote> notes;     // Sequence of notes
  final String difficulty;      // "easy", "medium", "hard"
  
  TabChallenge({
    required this.id,
    required this.title,
    this.artist,
    required this.tempo,
    this.timeSignature = 4,
    required this.notes,
    this.difficulty = "medium",
  });
}
```

**Purpose**: Complete challenge structure - groups notes into playable challenges

**Used by**: Challenge manager, gameplay service

---

### 6. NoteMatchResult (MS6 - Critical)

```dart
class NoteMatchResult {
  final TabNote expectedNote;
  final PitchResult? detectedPitch;
  final bool isMatch;           // Whether note was hit
  final double accuracy;         // Accuracy score (0.0-1.0)
  final double timingOffset;     // Timing difference in seconds
  final MatchTiming timing;       // early/on-time/late
  
  NoteMatchResult({
    required this.expectedNote,
    this.detectedPitch,
    required this.isMatch,
    required this.accuracy,
    required this.timingOffset,
    required this.timing,
  });
}

enum MatchTiming {
  early,
  onTime,
  late,
}
```

**Purpose**: Result of matching detected pitch to expected note - core gameplay metric

**Used by**: Gameplay service, scoring, visualization

---

## Supporting Models

### 7. GameplayState (MS6)

```dart
enum GameplayState {
  menu,
  challengeSelect,
  playing,
  paused,
  results,
}
```

---

### 8. AudioBuffer (MS1 - Internal)

```dart
class AudioBuffer {
  final int capacity;        // Maximum samples
  final List<int> samples;  // Current samples
  final int sampleRate;
  
  void addSamples(List<int> newSamples);
  List<int> getWindow(int size);  // Get sliding window
  void clear();
}
```

**Purpose**: Manages circular buffer for real-time audio processing

**Used by**: Pipeline for buffering audio chunks

