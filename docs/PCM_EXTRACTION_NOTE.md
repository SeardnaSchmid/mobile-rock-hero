# PCM Data Extraction - Known Limitation

## Current Status

The `FileAudioInput` implementation currently generates **simulated PCM samples** rather than extracting real audio data from files. This is a known limitation that needs to be addressed before Milestone 3 (Pitch Detection).

## Why This Limitation Exists

The `just_audio` package used for audio playback does not expose raw PCM (Pulse Code Modulation) data. It's designed primarily for playback, not audio analysis.

## Impact

- ✅ **Milestone 1 (Visualization)**: Works - simulated waveform is sufficient for amplitude visualization
- ⚠️ **Milestone 2 (FFT)**: May work with simulated data, but won't reflect real audio characteristics
- ❌ **Milestone 3 (Pitch Detection)**: **Will NOT work** - requires real PCM data from actual audio files

## Solutions

### Option 1: Use `flutter_sound` Package (Recommended)

`flutter_sound` provides PCM extraction capabilities:

```dart
import 'package:flutter_sound/flutter_sound.dart';

final flutterSound = FlutterSoundPlayer();
await flutterSound.startPlayerFromStream(
  codec: Codec.pcm16,
  numChannels: 1,
  sampleRate: 44100,
);
```

**Pros**: 
- Direct PCM access
- Cross-platform support
- Well-maintained

**Cons**: 
- Different API than `just_audio`
- Requires refactoring

### Option 2: Use Platform Channels

Extract PCM using native code:
- **Android**: Use `AudioRecord` or `MediaCodec`
- **iOS**: Use `AVAudioEngine` or `AudioUnit`
- **Web**: Use Web Audio API

**Pros**: 
- Full control
- Can keep `just_audio` for playback

**Cons**: 
- More complex
- Platform-specific code
- Higher maintenance

### Option 3: Use `audio_service` Package

`audio_service` provides more low-level audio access:

**Pros**: 
- Better audio metadata access
- Can extract sample rate

**Cons**: 
- Still may not provide direct PCM access
- Less commonly used

### Option 4: Pre-process Audio Files

Convert audio files to raw PCM format offline, then load PCM files directly:

**Pros**: 
- Simple implementation
- Fast loading

**Cons**: 
- Requires preprocessing step
- Larger file sizes
- Not suitable for user-selected files

## Recommended Approach

For Milestone 1-2, the current simulated approach is acceptable. However, **before Milestone 3**, implement Option 1 (flutter_sound) or Option 2 (platform channels) to extract real PCM data.

## Implementation Priority

- **Before MS2**: Document limitation (✅ Done)
- **Before MS3**: Implement real PCM extraction (🔴 Required)

## Code Location

The limitation is documented in:
- `lib/services/audio_input_file.dart` - Lines 117-125
- This document

## Testing Real PCM Extraction

Once implemented, test with:
1. Various audio formats (MP3, WAV, M4A)
2. Different sample rates (44.1kHz, 48kHz, etc.)
3. Mono and stereo files
4. Files with different bit depths


