# 🏗️ Architecture Documentation - SmileHairHack

## System Overview

SmileHairHack is built on an **MVVM (Model-View-ViewModel)** architecture with UIKit integration for hardware access. The app separates concerns into distinct layers for maintainability and testability.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────┐
│                      SwiftUI Layer                          │
│                                                             │
│  ┌─────────────┐      ┌──────────────────┐                │
│  │ ContentView │◄────►│ GalleryView      │                │
│  └──────┬──────┘      └──────────────────┘                │
│         │                                                   │
│         ▼                                                   │
│  ┌─────────────────────────────────────────┐              │
│  │      CaptureViewModel                   │              │
│  │      (@ObservableObject)                │              │
│  │  • currentAngle                          │              │
│  │  • capturedImages                        │              │
│  │  • isAngleCorrect                        │              │
│  │  • isPositionCorrect                     │              │
│  │  • countdownValue                        │              │
│  └──────────┬─────────────────┬────────────┘              │
│             │                 │                            │
│             ▼                 ▼                            │
│  ┌──────────────────┐  ┌─────────────────────┐           │
│  │   CameraView     │  │ GuidanceOverlayView │           │
│  │ (Representable)  │  │                     │           │
│  └────────┬─────────┘  └─────────────────────┘           │
└───────────┼─────────────────────────────────────────────────┘
            │
            ▼
┌───────────────────────────────────────────────────────────────┐
│                      UIKit Layer                              │
│                                                               │
│  ┌────────────────────────────────────────────────────────┐  │
│  │         CameraViewController                           │  │
│  │                                                        │  │
│  │  ┌──────────────┐  ┌──────────────┐  ┌─────────────┐ │  │
│  │  │ AVFoundation │  │ Core Motion  │  │   Vision    │ │  │
│  │  │              │  │              │  │             │ │  │
│  │  │ • Session    │  │ • Motion Mgr │  │ • Face Det  │ │  │
│  │  │ • Camera     │  │ • Pitch/Roll │  │ • Bounding  │ │  │
│  │  │ • Photo Out  │  │ • Yaw        │  │   Box       │ │  │
│  │  └──────────────┘  └──────────────┘  └─────────────┘ │  │
│  │                                                        │  │
│  │  ┌──────────────┐  ┌──────────────┐                  │  │
│  │  │ Audio Player │  │ Auto-Shutter │                  │  │
│  │  │              │  │              │                  │  │
│  │  │ • Beep Timer │  │ • Countdown  │                  │  │
│  │  │ • Frequency  │  │ • Capture    │                  │  │
│  │  └──────────────┘  └──────────────┘                  │  │
│  └────────────────────────────────────────────────────────┘  │
└───────────────────────────────────────────────────────────────┘
```

## Component Responsibilities

### 1. **CaptureViewModel** (SwiftUI Layer)
**Type**: `ObservableObject`  
**Purpose**: Single source of truth for capture state

**Properties**:
```swift
@Published var currentAngle: CaptureAngle          // Current capture step
@Published var capturedImages: [CaptureAngle: UIImage]  // Stored photos
@Published var isAngleCorrect: Bool                // Device angle validation
@Published var isPositionCorrect: Bool             // Face position validation
@Published var countdownValue: Int?                // 3-2-1 countdown
@Published var captureProgress: Double             // 0.0 to 1.0
@Published var guidanceText: String                // User instructions
```

**Responsibilities**:
- Manage capture flow (which angle is active)
- Store captured photos
- Provide guidance text
- Track progress
- Coordinate countdown
- Determine when capture is complete

**Key Methods**:
```swift
func updateGuidanceText()        // Updates instruction text
func saveImage(_ image: UIImage) // Stores photo and advances
func startCountdown()            // Begins 3-second timer
func resetCountdown()            // Cancels countdown
func reset()                     // Starts over
```

### 2. **ContentView** (SwiftUI Layer)
**Type**: `View`  
**Purpose**: Main coordinator and router

**Responsibilities**:
- Observe `CaptureViewModel`
- Route between capture mode and gallery
- Compose camera and guidance views in ZStack
- Manage transitions

**Structure**:
```swift
ZStack {
    if viewModel.isComplete {
        GalleryView(capturedImages: viewModel.capturedImages)
    } else {
        ZStack {
            CameraView(viewModel: viewModel)        // Bottom layer
            GuidanceOverlayView(viewModel: viewModel) // Top layer
        }
    }
}
```

### 3. **CameraViewController** (UIKit Layer)
**Type**: `UIViewController`  
**Purpose**: Hardware interface and processing engine

**Components**:

#### 3.1 AVFoundation Subsystem
```swift
private let captureSession = AVCaptureSession()
private let photoOutput = AVCapturePhotoOutput()
private var videoOutput: AVCaptureVideoDataOutput?
private var previewLayer: AVCaptureVideoPreviewLayer?
```

**Setup Process**:
1. Configure session preset to `.photo`
2. Get front camera device
3. Add camera input
4. Add photo output (for captures)
5. Add video output (for face detection)
6. Create preview layer
7. Start session

#### 3.2 Core Motion Subsystem
```swift
private let motionManager = CMMotionManager()
```

**Update Loop** (10 Hz):
1. Read device attitude (pitch, roll, yaw)
2. Compare to target angle for current capture step
3. Calculate pitch difference
4. Update `viewModel.isAngleCorrect`
5. Trigger beep frequency update
6. Check auto-shutter conditions

**Angle Targets**:
```swift
Front:    pitch = 0.0 rad  (device upright)
Right45:  pitch = 0.0 rad  (device upright)
Left45:   pitch = 0.0 rad  (device upright)
Top:      pitch = -1.57 rad (device tilted down 90°)
Back:     pitch = 0.0 rad  (device upright)
```

#### 3.3 Vision Subsystem
```swift
private var faceDetectionRequest: VNDetectFaceRectanglesRequest?
```

**Processing Pipeline**:
1. Video output provides `CMSampleBuffer`
2. Extract `CVPixelBuffer`
3. Create `VNImageRequestHandler`
4. Execute `VNDetectFaceRectanglesRequest`
5. Analyze bounding box:
   - Horizontal center: 0.3 - 0.7
   - Vertical center: 0.3 - 0.7
   - Size: 0.2 - 0.6
6. Update `viewModel.isPositionCorrect`

**Note**: Only runs for `front`, `right45`, `left45` angles

#### 3.4 Audio Feedback Subsystem
```swift
private var beepTimer: Timer?
private var lastBeepInterval: TimeInterval = 1.0
```

**Beep Algorithm**:
```swift
func updateBeepFrequency(based pitchDiff: Double, tolerance: Double) {
    let normalizedDiff = min(pitchDiff / tolerance, 1.0)
    let beepInterval = 0.1 + (normalizedDiff * 0.9)
    
    // Update timer with new interval
    beepTimer = Timer.scheduledTimer(withTimeInterval: beepInterval, repeats: true) {
        AudioServicesPlaySystemSound(1057)  // System beep
    }
}
```

**Beep Frequency Map**:
- Perfect (0° off): 10 beeps/sec (0.1s interval)
- 5° off: 7 beeps/sec
- 10° off: 4 beeps/sec
- 15° off: 2 beeps/sec
- 17°+ off: 1 beep/sec (1.0s interval)

#### 3.5 Auto-Shutter Subsystem
```swift
private var isInCorrectPose = false
private var countdownTimer: Timer?
private var countdownSeconds = 3
```

**State Machine**:
```
[Waiting] ──► [Angle + Position Correct] ──► [Start Countdown]
    ▲                                              │
    │                                              ▼
    │                                      [Count: 3, 2, 1]
    │                                              │
    └──────── [Lost Position] ◄───────────────────┤
                                                   │
                                                   ▼
                                            [Count: 0]
                                                   │
                                                   ▼
                                            [Capture Photo]
                                                   │
                                                   ▼
                                            [Save to ViewModel]
                                                   │
                                                   ▼
                                            [Advance Angle]
```

**Logic Flow**:
```swift
func checkAutoShutterConditions() {
    let isReady = (currentAngle.requiresFaceDetection) 
        ? (isAngleCorrect && isPositionCorrect)
        : (isAngleCorrect)
    
    if isReady && !isInCorrectPose {
        startCountdown()  // Enter pose
    } else if !isReady && isInCorrectPose {
        cancelCountdown()  // Lost pose
    }
}
```

### 4. **CameraView** (Bridge Layer)
**Type**: `UIViewControllerRepresentable`  
**Purpose**: SwiftUI ↔ UIKit bridge

**Responsibilities**:
- Wrap `CameraViewController` for SwiftUI
- Pass `CaptureViewModel` reference
- Handle lifecycle updates

### 5. **GuidanceOverlayView** (SwiftUI Layer)
**Type**: `View`  
**Purpose**: Visual feedback and instructions

**Components**:

#### 5.1 Progress Bar
```swift
HStack {
    Text("Photo \(viewModel.capturedImages.count + 1) of 5")
    Text(viewModel.currentAngle.rawValue)
}
ProgressView(value: viewModel.captureProgress)
```

#### 5.2 Silhouette Guide
```swift
ZStack {
    RoundedRectangle(cornerRadius: 20)
        .strokeBorder(outlineColor, lineWidth: 4)
    silhouetteIcon  // Dynamic SF Symbol
}
```

**Color Logic**:
- Red: Incorrect pose
- Green: Correct pose (both angle and position)
- Yellow: Countdown active

#### 5.3 Instructions Text
```swift
Text(viewModel.guidanceText)
    .font(.title2)
    .foregroundColor(.white)
```

#### 5.4 Status Indicators
```swift
HStack {
    statusIndicator(label: "Angle", isCorrect: viewModel.isAngleCorrect)
    statusIndicator(label: "Position", isCorrect: viewModel.isPositionCorrect)
}
```

#### 5.5 Countdown Overlay
```swift
if let countdown = viewModel.countdownValue {
    ZStack {
        Color.black.opacity(0.5)
        Text("\(countdown)")
            .font(.system(size: 120, weight: .bold))
    }
}
```

### 6. **GalleryView** (SwiftUI Layer)
**Type**: `View`  
**Purpose**: Results display and actions

**Features**:
- Grid display of all 5 photos
- Full-screen preview on tap
- Save all to Photos app
- Share via system sheet
- Retake all option

**Structure**:
```swift
ScrollView {
    VStack {
        successBanner            // ✅ Completion message
        LazyVGrid {              // Photo grid
            ForEach(CaptureAngle.allCases) { angle in
                photoCard(angle: angle, image: capturedImages[angle])
            }
        }
        actionButtons            // Save/Share/Retake
    }
}
```

## Data Flow

### Capture Flow (Happy Path)

```
1. App Launch
   └─► ContentView initializes CaptureViewModel
       └─► currentAngle = .front
       └─► Shows CameraView + GuidanceOverlayView

2. Camera Setup
   └─► CameraViewController.viewDidLoad()
       ├─► Setup AVCaptureSession (front camera)
       ├─► Setup CMMotionManager
       ├─► Setup VNDetectFaceRectanglesRequest
       └─► Setup Audio

3. User Positioning (Continuous Loop)
   └─► CMMotionManager updates (10 Hz)
       ├─► Calculate pitch difference
       ├─► Update viewModel.isAngleCorrect
       └─► Check auto-shutter conditions
   
   └─► Video output (30 Hz)
       ├─► Extract pixel buffer
       ├─► Run face detection (Vision)
       ├─► Validate bounding box
       └─► Update viewModel.isPositionCorrect

4. Correct Pose Detected
   └─► isAngleCorrect && isPositionCorrect == true
       └─► Start countdown (3 seconds)
           ├─► Update viewModel.countdownValue (3, 2, 1)
           └─► GuidanceOverlayView shows countdown

5. Countdown Complete
   └─► countdownSeconds == 0
       └─► capturePhoto()
           ├─► AVCapturePhotoOutput.capturePhoto()
           ├─► Receive UIImage in delegate
           └─► viewModel.saveImage(image)

6. Save & Advance
   └─► viewModel.saveImage(image)
       ├─► capturedImages[currentAngle] = image
       ├─► Advance currentAngle to next
       └─► Reset guidance state

7. Repeat 2-6 for remaining angles

8. All Complete
   └─► capturedImages.count == 5
       └─► viewModel.isComplete = true
           └─► ContentView shows GalleryView
```

### Cancel Flow (User Moves)

```
1. In Countdown
   └─► countdownValue = 2 (for example)

2. User Moves Out of Position
   └─► isAngleCorrect or isPositionCorrect becomes false
       └─► checkAutoShutterConditions() detects change
           └─► cancelCountdown()
               ├─► Invalidate timer
               ├─► Reset countdownValue to nil
               └─► Update guidanceText to "Adjust position"

3. User Repositions
   └─► Both conditions become true again
       └─► Countdown restarts from 3
```

## Thread Safety

### Main Thread Operations
- All SwiftUI views and @Published updates
- ViewModel property updates
- UI feedback (countdown, guidance text)
- Timer creation/invalidation

### Background Threads
- AVCaptureSession running (global queue)
- Video output processing (videoQueue)
- Face detection (Vision processes on background)
- Motion updates (CMMotionManager queue)

### Synchronization Points
```swift
// Camera controller updates view model
DispatchQueue.main.async {
    viewModel.isAngleCorrect = isAngleCorrect
    viewModel.updateGuidanceText()
}

// Face detection results
DispatchQueue.main.async {
    viewModel.isPositionCorrect = isPositionCorrect
}
```

## State Management

### CaptureAngle Enum
```swift
enum CaptureAngle: String, CaseIterable {
    case front, right45, left45, top, back
    
    var targetPitch: Double { ... }
    var requiresFaceDetection: Bool { ... }
    var instructionText: String { ... }
}
```

**Design Rationale**:
- Type-safe angle representation
- Associated data with each angle
- Easily iterate through sequence
- Extensible for future angles

### Published Properties Pattern
```swift
@Published var currentAngle: CaptureAngle
@Published var isAngleCorrect: Bool
@Published var isPositionCorrect: Bool
```

**Design Rationale**:
- Automatic UI updates via Combine
- Single source of truth
- Testable state changes
- Observable from SwiftUI

## Performance Considerations

### Camera Feed
- Resolution: `.photo` preset (high quality)
- Frame rate: 30 fps (video output)
- Face detection: Runs on every frame (optimized by Vision)

### Motion Updates
- Frequency: 10 Hz (sufficient for angle detection)
- Impact: Minimal battery drain
- Precision: ±0.3 radians (~17°)

### Memory Usage
- 5 high-res photos stored in memory
- Preview layer uses video memory
- Face detection uses minimal processing memory

### Battery Impact
- Camera: High (expected for photo app)
- Motion sensors: Low
- Face detection: Medium (GPU accelerated)
- Audio: Negligible

## Testing Strategy

### Unit Tests (Recommended)
```swift
// CaptureViewModel tests
func testAdvanceToNextAngle()
func testCountdownLogic()
func testImageStorage()
func testProgressCalculation()

// Angle detection tests
func testPitchCalculation()
func testAngleToleranceValidation()
```

### Integration Tests (Recommended)
```swift
// Camera + ViewModel integration
func testPhotoCapture()
func testMotionUpdatesViewModel()

// Face detection + ViewModel
func testFaceDetectionUpdatesPosition()
```

### UI Tests (Critical Path)
```swift
func testCompleteCapturFlow()
func testCountdownCancellation()
func testGalleryDisplay()
```

## Security & Privacy

### Permissions
- Camera: Required, requested on first use
- Motion: Required, requested on first use
- Photo Library: Optional, requested on save

### Data Storage
- Photos: In-memory only until saved by user
- No cloud upload (MVP)
- No persistent storage
- User controls all data

### Privacy Strings (Info.plist)
```xml
<key>NSCameraUsageDescription</key>
<string>We need access to your camera to capture photos...</string>
```

## Extension Points

### Add New Angle
```swift
// 1. Add to enum
enum CaptureAngle {
    case front, right45, left45, top, back, newAngle
}

// 2. Define properties
var targetPitch: Double {
    case .newAngle: return 0.5  // Your angle
}

// 3. Add silhouette icon
case .newAngle:
    Image(systemName: "your.icon")
```

### Custom Face Validation
```swift
// Extend CameraViewController
private func customFaceValidation(_ face: VNFaceObservation) -> Bool {
    // Your custom logic
    // E.g., check for smile, eyes open, etc.
}
```

### Cloud Upload Integration
```swift
// In CaptureViewModel
func uploadImages() async throws {
    for (angle, image) in capturedImages {
        try await uploadService.upload(image, for: angle)
    }
}
```

## Deployment Checklist

- [ ] Test on physical device (all 5 angles)
- [ ] Verify permissions work correctly
- [ ] Test in various lighting conditions
- [ ] Test audio feedback (silent mode off)
- [ ] Test save to Photos
- [ ] Test share functionality
- [ ] Configure proper signing
- [ ] Add app icons
- [ ] Test on multiple device sizes
- [ ] Performance profiling (Instruments)
- [ ] Memory leak detection
- [ ] Battery impact testing

## Known Technical Debt

1. **Error Handling**: Minimal error alerts (add user-facing messages)
2. **Haptics**: No haptic feedback yet
3. **Accessibility**: No VoiceOver support
4. **Localization**: English only
5. **Image Compression**: Full resolution stored (consider optimization)
6. **Retake Individual**: Can only retake all photos
7. **Audio Assets**: Using system sounds (consider custom audio)

## Future Architectural Improvements

1. **Dependency Injection**: For testability
2. **Repository Pattern**: For photo storage
3. **Coordinator Pattern**: For navigation
4. **Reactive Streams**: More sophisticated Combine usage
5. **Module Separation**: Feature modules
6. **Protocol-Oriented**: More abstraction for hardware

---

This architecture balances **simplicity** (KISS principle) with **robustness** for an MVP while remaining **extensible** for future enhancements.

