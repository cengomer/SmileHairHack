# TOP and BACK Photo Capture Guide

## Overview
This document explains the optimized capture logic for the two most challenging photos in the hair assessment flow: **TOP** and **BACK** views.

---

## 🔝 TOP View Capture

### User Instructions
**"Hold the phone directly above your head, parallel to the ground, with the screen facing down. Drop your chin to look at the ground."**

### Technical Implementation

#### Dual-Validation System
The TOP view requires **BOTH** conditions to be met:

1. **Device Angle Detection (CoreMotion)**
   - Target: Phone parallel to ground (pitch ≈ 90°, or π/2 radians)
   - Minimum pitch: 1.2 radians (~70°) - ensures phone is above head
   - Tolerance: ±0.25 radians (±14°)
   - Roll tolerance: 0.35 radians (~20°) - forgiving for hand wobble

2. **Face Pose Detection (ARKit Face Tracking)**
   - Target: Chin dropped forward (face pitch ≈ 60°)
   - Tolerance: ±15° - forgiving for natural head movement
   - Ensures the crown of the head is visible to the camera

#### User Guidance Flow

**Phase 1: Position the phone**
- Audio: "Hold the phone directly above your head, screen facing down. Drop your chin to look at the ground."
- Visual: Border RED, guidance shows phone icon at 90° with "Screen Down" label
- Beeps: Varying frequency guides user to correct angle (faster beeps = closer to target)

**Phase 2: Angle getting close**
- Text: "Hold phone flat above your head, screen facing down toward ground."
- Beeps slow down as angle approaches target

**Phase 3: Phone angle correct, waiting for head pose**
- Text: "Phone angle good! Now drop your chin to look at the ground."
- Border turns GREEN when device angle is correct
- Face tracking validates chin position

**Phase 4: Both conditions met**
- Text: "Perfect! Phone parallel to ground, chin down. Stay there."
- Border GREEN, both "Angle" and "Position" indicators show ✓
- 1.5-second stability period required
- Countdown begins: 3... 2... 1... *snap*

### Why This Works

**Trust the User**: We trust users can hold the phone above their head. The CoreMotion sensors provide precise angle detection.

**Clear Visual Cues**: The phone icon rotated 90° with "Screen Down" text immediately communicates the target position.

**Separate Validations**: Breaking down into device angle + head pose makes it easier for users to adjust one thing at a time.

**Smooth Progression**: The border color and audio feedback provide continuous guidance without being overwhelming.

---

## 🔙 BACK View Capture

### User Instructions
**"Reach the phone behind your head with the screen facing away from you. Angle it down toward your scalp."**

### Technical Implementation

#### Device-Only Validation (No Face Tracking)
The BACK view uses **CoreMotion sensors only**:

1. **Pitch Detection** (How far back)
   - Target: -0.65 radians - phone behind head, tilted toward scalp
   - Minimum: -1.0 radians - must be tilted back far enough
   - Tolerance: ±0.25 radians
   - Users need to reach the phone well behind their head

2. **Roll Detection** (Screen orientation)
   - Target: π radians (180°) - screen must face away
   - Tolerance: 0.2 radians (±11°)
   - Ensures camera is pointing at back of head, not ceiling

#### User Guidance Flow

**Phase 1: Initial positioning**
- Audio: "Reach the phone behind your head with the screen facing away from you. Angle it down toward your scalp."
- Visual: Border RED, phone icon rotated 180° with "Screen Away" label
- Beeps: Slow (1.2s intervals) - far from target

**Phase 2: Getting closer**
- Text: "Reach phone behind you. Screen away from you, tilted down at your scalp."
- Audio cues:
  - "Reach the phone much further behind your head" (if not back enough)
  - "Rotate the phone until the screen faces completely away" (if roll wrong)
  - "Tilt the phone much more downward" (if angle not down enough)
- Beeps speed up as angles get closer

**Phase 3: Fine-tuning**
- More specific audio:
  - "Reach a little further back"
  - "Angle down a bit more"
  - "Rotate the phone further around"
- Beeps: Medium frequency (0.8-0.9s)

**Phase 4: Locked in**
- Text: "Perfect! Screen facing away, angled at your scalp. Hold it."
- Border GREEN
- Audio: "Perfect. Hold steady"
- Beeps: Fast (0.3s intervals) - confidence signal
- 1.5-second stability period required
- Countdown begins: 3... 2... 1... *snap*

### Why This Works

**Best Solution for Back Photos**: 
- Can't see the screen (it's facing away)
- Can't use face tracking (camera sees back of head)
- **Audio feedback is CRUCIAL** - users rely entirely on voice and beeps

**Two-Axis Validation**:
- Pitch ensures phone is behind head at proper angle
- Roll ensures screen faces away (camera points at scalp)

**Progressive Audio Guidance**: 
- Starts broad ("reach further back")
- Gets specific ("rotate around", "angle down")
- Confirms success ("perfect, hold steady")

**Beep Frequency as Proximity Sensor**:
- Slow beeps = far from target, keep adjusting
- Medium beeps = getting warmer
- Fast beeps = locked in, hold position

**Forgiving Tolerances**: 
- Slightly relaxed (0.2 rad for roll vs 0.15 original)
- Reaching behind your head is physically awkward
- Users can't see the screen for visual confirmation

---

## Key Improvements Made

### 1. **TOP View Now Uses Device Motion**
- **Before**: Only relied on face pitch detection
- **After**: Combines device angle (phone position) + face pitch (head position)
- **Benefit**: More reliable, users get clear feedback on both phone and head position

### 2. **Better Tolerance Values**
- TOP pitch tolerance: 0.25 rad (±14°) - forgiving for overhead holding
- TOP face tolerance: 15° - natural head movement range
- BACK roll tolerance: 0.2 rad (up from 0.15) - easier to achieve while reaching back
- BACK pitch: deeper minimum (-1.0 rad) ensures phone is truly behind head

### 3. **Enhanced Audio Guidance**
- Separate guidance trees for TOP vs BACK
- More specific instructions based on which axis needs adjustment
- Natural language that matches the physical action needed

### 4. **Visual Improvements**
- Phone icon graphics for TOP (90° rotation) and BACK (180° rotation)
- Text labels: "Screen Down" and "Screen Away"
- Clear status indicators showing Angle ✓ and Position ✓ separately

### 5. **Smooth Countdown System**
- 1.5-second stability period before countdown starts
- Prevents premature captures if user wobbles
- Countdown cancels if pose is lost
- Users have time to steady themselves

---

## Testing Tips

### For TOP View:
1. Start with phone in normal position
2. Raise phone above head
3. Rotate until screen faces down
4. Drop chin until border turns green
5. Hold steady for countdown

### For BACK View:
1. Start with phone in normal position
2. Reach arm behind head
3. Rotate phone so screen faces away from you
4. Tilt down toward your scalp
5. Listen to audio guidance and beep frequency
6. Hold steady when border turns green

---

## Technical Parameters Summary

| Angle | Device Pitch Target | Min Pitch | Pitch Tolerance | Roll Target | Roll Tolerance | Face Tracking |
|-------|---------------------|-----------|-----------------|-------------|----------------|---------------|
| TOP   | π/2 (90°)          | 1.2 rad   | 0.25 rad (±14°) | -           | 0.35 rad       | Yes (face pitch ~60°) |
| BACK  | -0.65 rad          | -1.0 rad  | 0.25 rad (±14°) | π (180°)    | 0.2 rad (±11°) | No |

---

## Hackathon Success Factors

✅ **User Trust**: We trust users to follow instructions (hold phone above head)

✅ **Multi-Modal Feedback**: Visual (border color) + Audio (voice) + Haptic (beeps)

✅ **Progressive Guidance**: Moves from broad → specific → confirmation

✅ **Forgiveness**: Tolerances account for physical difficulty of poses

✅ **Stability**: Prevents accidental captures with stability periods

✅ **Clear Mental Model**: Users understand what they need to do and get immediate feedback

---

## Future Enhancements (Post-Hackathon)

- [ ] Add haptic feedback (vibration) in addition to audio beeps
- [ ] Show live angle values in debug mode
- [ ] Add optional countdown audio ("3, 2, 1")
- [ ] Allow manual capture override button for accessibility
- [ ] Add photo preview with retake option
- [ ] Multi-language support for voice guidance
- [ ] Adaptive tolerances based on user's phone model (gyroscope accuracy)

---

**Last Updated**: November 16, 2025  
**System Version**: iOS 14.0+  
**Required Hardware**: Device with TrueDepth camera (iPhone X or newer) for face tracking

