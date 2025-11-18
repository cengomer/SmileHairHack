# 🚀 Quick Start Guide - SmileHairHack

## Get Started in 3 Steps

### 1️⃣ Open in Xcode
```bash
cd /Users/omerelmas/Desktop/SmileHairHack
open SmileHairHack.xcodeproj
```

### 2️⃣ Configure Your Device
- Connect your iPhone via USB
- Select your iPhone from the device menu (top bar)
- Go to Project Settings → Signing & Capabilities
- Select your Apple ID team

### 3️⃣ Build & Run
- Press `⌘R` or click the Play button
- Grant permissions when prompted:
  - ✅ Camera
  - ✅ Motion & Fitness
  - ✅ Photo Library (when saving)

## 📱 How to Use the App

1. **Start Capture** - App opens to camera with guidance
2. **Follow Instructions** - Position yourself as shown
3. **Watch for Green** - Silhouette turns green when correct
4. **Hold Still** - 3-second countdown starts
5. **Auto Capture** - Photo taken automatically
6. **Repeat 5 Times** - One for each angle
7. **View Gallery** - See all your photos

## 🎯 Tips for Best Results

### For Front, Right 45°, Left 45° Angles:
- Stand in good lighting
- Keep face centered in the silhouette outline
- Hold phone at eye level
- Wait for green outline

### For Top Angle:
- Hold phone above your head
- Point camera down at your crown
- Listen for faster beeps = correct angle
- Keep phone parallel to ground

### For Back Angle:
- Point camera at back of your head
- Listen for faster beeps = correct angle
- Hold phone steady at head level

## 🎵 Understanding the Beeps

When capturing **Top** and **Back** photos (where you can't see the screen):

- **Slow beeps** (1 per second) = Wrong angle, adjust more
- **Medium beeps** (2-3 per second) = Getting closer
- **Fast beeps** (5+ per second) = Perfect! Hold steady

When beeps are fastest and consistent = countdown starts!

## 📋 Feature Checklist

What the app does automatically:

- ✅ Detects device angle (pitch/roll/yaw)
- ✅ Detects face position and size
- ✅ Provides visual feedback (red → green)
- ✅ Plays audio guidance beeps
- ✅ Counts down (3-2-1)
- ✅ Captures photo automatically
- ✅ Advances to next angle
- ✅ Shows gallery at end
- ✅ Allows saving to Photos
- ✅ Enables sharing via any app

## 🏗️ Project Architecture

```
Entry Point: SmileHairHackApp.swift
      ↓
Main View: ContentView.swift
      ↓
State Manager: CaptureViewModel.swift
      ↓
Camera Stack:
├─ CameraView.swift (SwiftUI wrapper)
│  └─ CameraViewController.swift (AVFoundation + Core Motion + Vision)
│
└─ GuidanceOverlayView.swift (Visual guidance)

Completion:
└─ GalleryView.swift (Results display)
```

## 🔧 Key Files & Their Purpose

| File | Purpose |
|------|---------|
| `CaptureViewModel.swift` | Manages app state, capture flow, and guidance logic |
| `CameraViewController.swift` | Handles camera, sensors, face detection, auto-shutter |
| `CameraView.swift` | SwiftUI bridge to UIKit camera controller |
| `GuidanceOverlayView.swift` | On-screen guidance (silhouettes, countdown, status) |
| `ContentView.swift` | Main coordinator switching between capture/gallery |
| `GalleryView.swift` | Photo gallery with save/share/retake options |
| `Info.plist` | Privacy permissions for camera/motion/photos |

## 🎨 Customization Ideas

Want to modify the app? Here's where to look:

**Change target angles?**
→ Edit `targetPitch` in `CaptureViewModel.swift` (lines 30-40)

**Adjust tolerance?**
→ Edit `pitchTolerance` in `CaptureViewModel.swift` (line 55)

**Change countdown duration?**
→ Edit `countdownSeconds` in `CameraViewController.swift` (line 250)

**Modify silhouette icons?**
→ Edit `silhouetteIcon` in `GuidanceOverlayView.swift` (lines 70-85)

**Change beep sound?**
→ Edit `playBeep()` in `CameraViewController.swift` (line 230)

## 🐛 Common Issues & Fixes

| Issue | Solution |
|-------|----------|
| "No devices" in Xcode | Connect iPhone, trust computer, unlock device |
| "Signing requires a developer" | Go to Settings → Signing → Add your Apple ID |
| Camera shows black | Grant camera permission, restart app |
| No beeps | Turn off silent mode, increase volume |
| Face not detected | Ensure good lighting, move closer to camera |
| Build fails | Clean build folder (⌘⇧K), rebuild |

## 📱 Device Requirements

**Minimum:**
- iOS 15.0+
- iPhone with front camera
- Motion sensors (all iPhones have these)

**Recommended:**
- iPhone 11 or newer
- iOS 16.0+
- Good lighting conditions

**Not Supported:**
- iOS Simulator (no camera/motion sensors)
- iPad (will work but needs testing)

## 🎓 Learning Resources

Want to understand the code better?

- **AVFoundation**: [Apple Docs - Camera Capture](https://developer.apple.com/documentation/avfoundation/cameras_and_media_capture)
- **Core Motion**: [Apple Docs - Device Motion](https://developer.apple.com/documentation/coremotion)
- **Vision Framework**: [Apple Docs - Face Detection](https://developer.apple.com/documentation/vision)
- **SwiftUI**: [Apple Docs - SwiftUI](https://developer.apple.com/documentation/swiftui)

## 🚀 Next Steps

1. Build and test on your device
2. Try capturing all 5 photos
3. Review the code to understand the flow
4. Customize to your clinic's needs
5. Add your branding/colors
6. Test with real users
7. Deploy to TestFlight for beta testing

## 💡 Pro Tips

1. **Test in different lighting** - App works best in well-lit environments
2. **Use a mirror for back shot** - Helps users see the beeping feedback
3. **Explain beeps before top/back** - Users need to understand the audio guidance
4. **Stand 2-3 feet from camera** - Optimal distance for face detection
5. **Keep phone charged** - Camera and sensors drain battery

## 📞 Support

Questions or issues?

1. Check the README.md for detailed documentation
2. Review the code comments
3. Test on a real device (not simulator)
4. Ensure all permissions are granted

---

**Ready to go!** Open the project in Xcode and press Run. 🎉

