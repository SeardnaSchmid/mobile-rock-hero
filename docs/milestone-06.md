# Milestone 6: Core Gameplay Loop

**Goal**: Connect pitch detection to tab challenges for gameplay

## Tasks

### 1. Gameplay State Machine
- Implement game states: Menu → Challenge Select → Playing → Results
- Create state transitions and management
- Add pause/resume functionality

### 2. Note Matching System
- Match detected pitches to expected tab notes
- Implement timing window for note hits (early/on-time/late)
- Calculate accuracy scores per note

### 3. Real-time Feedback
- Provide immediate visual/audio feedback for note hits/misses
- Show current expected note vs detected note
- Display accuracy metrics during gameplay

## Files to Create

- `lib/services/gameplay_service.dart`
- `lib/services/note_matcher.dart`
- `lib/models/gameplay_state.dart`
- `lib/models/note_match_result.dart`

## Success Criteria

- Gameplay state machine transitions correctly
- Notes are matched with timing windows
- Accuracy scores are calculated
- Real-time feedback is provided during gameplay

