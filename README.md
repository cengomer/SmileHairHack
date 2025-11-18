# SmileHairHack - Self-Capture Tool for Hair Clinics

## Overview

SmileHairHack is an iOS app designed to guide users through capturing 5 specific, high-quality photos of their head without assistance. The app uses AVFoundation for camera control, Core Motion for device orientation detection, and Vision framework for face detection to create an intuitive, automated capture experience.

## Features

### 🎯 **5 Required Photo Angles**
1. **Front** - Full face to camera
2. **Right 45°** - Head turned 45° right
3. **Left 45°** - Head turned 45° left
4. **Top** - Phone held above head pointing down
5. **Back** - Camera pointing at back of head

### 🎥 **Smart Camera System**
- Uses **front camera** so users can see guidance on screen
- High-resolution photo capture with AVFoundation
- Real-time video feed for face detection

### 📐 **Intelligent Guidance**
- **Core Motion**: Detects device pitch/roll/yaw for angle guidance
- **Vision Framework**: Detects face position for front, right, and left angles
- **Audio Feedback**: Beeping system for top/back angles (when screen isn't visible)
  - Beeps faster as user gets closer to correct angle
  - Like a parking sensor for phone positioning

### ⏱️ **Auto-Shutter**
- Monitors pose correctness continuously
- 3-second countdown when correct pose is held
- Automatic photo capture when countdown completes
- Cancels countdown if user moves out of position

### 🎨 **Intuitive UI/UX**
- Progress bar showing photo X of 5
- Dynamic silhouette guidance with color feedback:
  - 🔴 Red: Incorrect position
  - 🟢 Green: Perfect position
  - 🟡 Yellow: Counting down
- Large countdown display (3... 2... 1...)
- Real-time status indicators for angle and position

### 📸 **Gallery View**
- Displays all 5 captured photos
- Full-screen preview on tap
- Save all photos to Photos app
- Share photos via system share sheet
- Option to retake all photos

## Project Structure

```
SmileHairHack/
├── SmileHairHackApp.swift          # App entry point
├── ContentView.swift                # Main coordinator view
├── CaptureViewModel.swift           # State management & business logic
├── CameraViewController.swift       # AVFoundation + Core Motion + Vision
├── CameraView.swift                 # SwiftUI wrapper for CameraViewController
├── GuidanceOverlayView.swift        # Visual guidance overlay
├── GalleryView.swift                # Photo gallery and results
├── Info.plist                       # Privacy permissions
└── Assets.xcassets/                 # App icons and assets
```

## Technical Architecture

### **CaptureViewModel** (`@ObservableObject`)
- Manages capture flow state
- Tracks current angle and captured images
- Publishes guidance state (text, angle correctness, position correctness)
- Controls countdown logic

### **CameraViewController** (UIKit)
- **AVCaptureSession**: Manages camera feed and photo capture
- **CMMotionManager**: Reads device motion (pitch, roll, yaw)
- **Vision Framework**: Detects and validates face position
- **Auto-Shutter Logic**: Monitors conditions and triggers capture
- **Audio Feedback**: Plays beeps based on angle proximity

### **Key Algorithms**

#### 1. Angle Detection
```swift
let pitchDiff = abs(currentPitch - targetPitch)
let isAngleCorrect = pitchDiff < tolerance  // ~17 degrees tolerance
```

#### 2. Face Position Validation
- Uses `VNDetectFaceRectanglesRequest`
- Checks if face bounding box is:
  - Horizontally centered (0.3 - 0.7)
  - Vertically centered (0.3 - 0.7)
  - Appropriate size (0.2 - 0.6 width/height)

#### 3. Audio Beep Frequency
```swift
let normalizedDiff = min(pitchDiff / tolerance, 1.0)
let beepInterval = 0.1 + (normalizedDiff * 0.9)  // 0.1s (fast) to 1.0s (slow)
```

#### 4. Auto-Shutter Trigger
```swift
if isAngleCorrect && isPositionCorrect {
    startCountdown(3 seconds)
    if countdown reaches 0 && still in pose {
        capturePhoto()
    }
}
```

## Requirements

- **iOS**: 15.0+
- **Xcode**: 15.0+
- **Swift**: 5.9+
- **Device**: iPhone with front camera (not supported on simulator for full functionality)

## Privacy Permissions

The app requires the following permissions (already configured in `Info.plist`):

- **Camera**: `NSCameraUsageDescription` - For capturing photos
- **Photo Library**: `NSPhotoLibraryAddUsageDescription` - For saving photos
- **Motion**: `NSMotionUsageDescription` - For angle guidance

## Setup & Installation

1. **Open Project**
   ```bash
   cd SmileHairHack
   open SmileHairHack.xcodeproj
   ```

2. **Configure Signing**
   - Select the project in Xcode
   - Go to "Signing & Capabilities"
   - Select your development team

3. **Build & Run**
   - Connect a physical iPhone device (required for camera and motion sensors)
   - Select your device from the target menu
   - Click Run (⌘R)

## Usage Flow

1. **Launch App** → Shows camera with guidance overlay
2. **Follow Instructions** → Position yourself according to on-screen guidance
3. **Hold Pose** → Wait for 3-second countdown when guidance turns green
4. **Auto Capture** → Photo taken automatically
5. **Repeat** → Process repeats for all 5 angles
6. **Gallery** → View, save, or share all captured photos

## Architecture Decisions

### Why Front Camera?
- Users can see real-time guidance on screen
- More intuitive for self-capture
- Reduces trial and error

### Why Audio Feedback for Top/Back?
- User cannot see screen for these angles
- Beeping frequency acts as proximity sensor
- Simple, universal feedback mechanism

### Why Auto-Shutter?
- Eliminates need to press button while posing
- Ensures user is stable before capture
- Better photo quality (no camera shake)

### KISS Principle Applied
- **No complex UI**: Just silhouettes and color feedback
- **No manual controls**: Fully automated capture
- **No confusing options**: Single linear flow
- **No face detection for top/back**: Rely on sensors only (simpler, works reliably)

## Known Limitations & Future Enhancements

### Current Limitations
1. **Simulator**: Camera and motion sensors not available
2. **Lighting**: No automatic lighting validation
3. **Hair Detection**: Only face detection, not hair-specific
4. **Retake Individual**: Can only retake all photos, not individual ones

### Future Enhancements
1. **Individual Photo Retake**: Allow retaking specific photos
2. **Image Quality Check**: Validate sharpness and lighting
3. **ML Hair Analysis**: Integrate hair loss detection
4. **Cloud Upload**: Direct upload to clinic portal
5. **Haptic Feedback**: Additional tactile guidance
6. **Accessibility**: VoiceOver support for visually impaired

## Testing Checklist

- [ ] All 5 photos capture successfully
- [ ] Countdown displays correctly
- [ ] Audio beeps work for top/back angles
- [ ] Gallery displays all photos
- [ ] Save to Photos works
- [ ] Share sheet works
- [ ] Angle detection is accurate
- [ ] Face detection works for front/right/left
- [ ] App doesn't crash on permission denial

## Troubleshooting

**Camera not working?**
- Check camera permission in Settings → Privacy → Camera
- Restart app after granting permission

**Motion sensors not responding?**
- Check motion permission in Settings → Privacy → Motion & Fitness
- Ensure device is not in a case that blocks sensors

**Photos not saving?**
- Check photo library permission in Settings → Privacy → Photos
- Grant "Add Photos Only" access minimum

**Beeps not playing?**
- Ensure device is not on silent mode
- Check volume settings

## License

MIT License - Feel free to use for your hair clinic or modify as needed.

## Credits

Built with ❤️ using Swift, SwiftUI, AVFoundation, Core Motion, and Vision.

---

**Note**: This is an MVP (Minimum Viable Product). The core functionality is complete and production-ready, but additional features and polish can be added based on user feedback.

