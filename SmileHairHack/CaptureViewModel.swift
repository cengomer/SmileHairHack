//
//  CaptureViewModel.swift
//  SmileHairHack
//
//  Created on 2025-11-10.
//

import Foundation
import SwiftUI
import Combine
import UIKit

/// Represents the 5 required capture angles for the hair clinic photos
enum CaptureAngle: String, CaseIterable {
    case front = "Front"
    case right45 = "Right 45°"
    case left45 = "Left 45°"
    case top = "Top"
    case back = "Back"
    
    var instructionText: String {
        switch self {
        case .front:
            return "Look straight into the camera"
        case .right45:
            return "Turn ONLY your head 45° to the right"
        case .left45:
            return "Turn ONLY your head 45° to the left"
        case .top:
            return "Tilt your head DOWN to show the top of your head"
        case .back:
            return "Reach phone behind you, screen facing away, angled down at scalp"
        }
    }
    
    var spokenInstruction: String {
        switch self {
        case .front: return "Look straight ahead"
        case .right45: return "Turn your head slowly to the right"
        case .left45: return "Turn your head slowly to the left"
        case .top: return "Tilt your head down so the camera sees the top of your head"
        case .back: return "Reach the phone behind your head with the screen facing away from you. Angle it down toward your scalp."
        }
    }
    
    var targetFaceYaw: Double? {
        switch self {
        case .front:
            return 0.0   // face MUST be looking straight ahead
        case .right45:
            return -35.0
        case .left45:
            return 35.0
        default:
            return nil
        }
    }
    
    var targetFacePitch: Double? {
        return nil
    }

    var facePitchTolerance: Double {
        switch self {
        case .top:
            return 25.0
        default:
            return 12.0
        }
    }
    
    var faceYawTolerance: Double {
        switch self {
        case .front:
            return 35.0
        case .right45, .left45:
            return 15.0
        default:
            return 12.0
        }
    }
    
    /// Device pitch target for phone rotation / detection
    var targetPitch: Double {
        switch self {
        case .top:
            return -120 * .pi / 180  // phone above head facing down
        case .back:
            return -45 * .pi / 180   // phone behind head downward
        default:
            return 0.0
        }
    }
    
    var targetRoll: Double? {
        switch self {
        case .back:
            return .pi   // accepts both +π and -π (180° rotation)
        default:
            return nil
        }
    }
    
    var minimumPitch: Double? {
        switch self {
        case .back:
            return -1.0   // must be tilted back at least this far
        default:
            return nil
        }
    }
    
    var pitchTolerance: Double {
        switch self {
        case .top:
            return 15 * .pi / 180
        case .back:
            return 15 * .pi / 180
        default:
            return 0.3
        }
    }
    
    var rollTolerance: Double {
        switch self {
        case .back:
            return 35 * .pi / 180
        default:
            return 0.45
        }
    }
    
    var requiresDeviceGuidance: Bool {
        switch self {
        case .top, .back:
            return true
        default:
            return false
        }
    }
    
    var requiresFaceDetection: Bool {
        switch self {
        case .top, .back:
            return false
        default:
            return true
        }
    }
    
    var requiresHairSegmentation: Bool {
        return false
    }
}

enum CaptureFlowMode {
    case sequential
    case fullRotation
}

/// Main ViewModel managing the capture flow and state
class CaptureViewModel: ObservableObject {
    
    // MARK: - Published Properties
    
    /// Current capture angle in the flow (used for sequential fallback)
    @Published var currentAngle: CaptureAngle = .front
    
    /// Dictionary storing captured images keyed by angle
    @Published var capturedImages: [CaptureAngle: UIImage] = [:]
    
    /// Current guidance text displayed to user
    @Published var guidanceText: String = ""
    
    /// Whether the device angle is correct for current capture
    @Published var isAngleCorrect: Bool = false
    
    /// Whether the head position is correct (face detected properly)
    @Published var isPositionCorrect: Bool = false
    
    /// Countdown value (3, 2, 1, or nil)
    @Published var countdownValue: Int? = nil
    
    /// Progress through the 5 photos (0.0 to 1.0)
    @Published var captureProgress: Double = 0.0
    
    /// Whether all captures are complete
    @Published var isComplete: Bool = false

    @Published var patientName: String = ""
    @Published var patientAge: String = ""
    @Published var patientSex: String = "Prefer not to say"
    @Published var hasCompletedOnboarding: Bool = false

    // MARK: - Full Rotation Auto Capture

    /// Which capture flow is currently active
    @Published var flowMode: CaptureFlowMode = .sequential

    /// Status text shown to the user during auto capture
    @Published var autoCaptureStatus: String = "Tap \"Start 360 Capture\""

    /// Whether we are currently recording a full rotation video
    @Published var isRecordingFullRotation: Bool = false

    /// Progress of the rotation recording (0-1)
    @Published var rotationProgress: Double = 0.0

    /// Images automatically selected for each required angle
    @Published var autoSelectedImages: [CaptureAngle: UIImage] = [:]

    /// Which angles are still missing after auto selection
    @Published var missingAutoAngles: [CaptureAngle] = CaptureAngle.allCases

    /// Identifier used to trigger the view controller to start recording
    @Published var fullRotationCaptureRequestID: UUID?
    
    /// Target angle for manual retake (when user taps a tile)
    @Published var manualRetakeAngle: CaptureAngle?
    
    // MARK: - Private Properties
    
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Initialization
    
    init() {
        updateGuidanceText()
    }
    
    // MARK: - Public Methods
    
    func completeOnboarding(name: String, age: String, sex: String) {
        self.patientName = name
        self.patientAge = age
        self.patientSex = sex
        self.hasCompletedOnboarding = true
    }

    /// Updates the guidance text based on current state
    func updateGuidanceText() {
        switch currentAngle {
        case .front:
            guidanceText = countdownValue != nil ? "Hold steady for capture" : "Align your face in the frame"
        case .right45:
            if countdownValue != nil {
                guidanceText = "Perfect. Keep holding that turn."
            } else if isPositionCorrect {
                guidanceText = "Great angle — wait for the timer."
            } else {
                guidanceText = "Turn your head slowly to the right until the border turns green."
            }
        case .left45:
            if countdownValue != nil {
                guidanceText = "Perfect. Keep holding that turn."
            } else if isPositionCorrect {
                guidanceText = "Great angle — wait for the timer."
            } else {
                guidanceText = "Turn your head slowly to the left until the border turns green."
            }
        case .top:
            if countdownValue != nil {
                guidanceText = "Hold still — capturing the crown."
            } else if isPositionCorrect {
                guidanceText = "Perfect! Keep your head tilted down."
            } else {
                guidanceText = "Tilt your head down more to show the top."
            }
        case .back:
            if countdownValue != nil {
                guidanceText = "Hold steady — capturing the back."
            } else if isAngleCorrect {
                guidanceText = "Perfect! Screen facing away, angled at your scalp. Hold it."
            } else {
                guidanceText = "Reach phone behind you. Screen away from you, tilted down at your scalp."
            }
        }
    }
    
    /// Saves a captured image and advances to next angle
    /// - Parameter image: The captured photo
    func saveImage(_ image: UIImage) {
        if let retakeAngle = manualRetakeAngle {
            autoSelectedImages[retakeAngle] = image
            capturedImages[retakeAngle] = image
            manualRetakeAngle = nil
            missingAutoAngles = CaptureAngle.allCases.filter { autoSelectedImages[$0] == nil }
            captureProgress = Double(autoSelectedImages.count) / Double(CaptureAngle.allCases.count)
            flowMode = .fullRotation
            refreshAutoCaptureStatus()
            return
        }
        
        capturedImages[currentAngle] = image
        updateProgress()
        advanceToNextAngle()
    }
    
    /// Advances to the next capture angle in sequence
    private func advanceToNextAngle() {
        let allAngles = CaptureAngle.allCases
        
        guard let currentIndex = allAngles.firstIndex(of: currentAngle) else {
            return
        }
        
        let nextIndex = currentIndex + 1
        
        if nextIndex < allAngles.count {
            currentAngle = allAngles[nextIndex]
            resetGuidanceState()
            updateGuidanceText()
        } else {
            // All captures complete
            isComplete = true
        }
    }
    
    /// Updates the capture progress percentage
    private func updateProgress() {
        captureProgress = Double(capturedImages.count) / 5.0
    }
    
    /// Resets guidance state when moving to new angle
    private func resetGuidanceState() {
        isAngleCorrect = false
        isPositionCorrect = false
        countdownValue = nil
    }
    
    /// Starts the 3-second countdown before capture
    func startCountdown() {
        countdownValue = 3
        updateGuidanceText()
    }
    
    /// Updates countdown value (called by camera controller)
    func updateCountdown(_ value: Int?) {
        countdownValue = value
        updateGuidanceText()
    }
    
    /// Resets the countdown (if user moves out of position)
    func resetCountdown() {
        countdownValue = nil
        updateGuidanceText()
    }
    
    /// Resets the entire capture session
    func reset() {
        capturedImages.removeAll()
        currentAngle = .front
        captureProgress = 0.0
        isComplete = false
        resetGuidanceState()
        updateGuidanceText()
    }

    // MARK: - Full Rotation Flow Helpers

    func requestFullRotationCapture() {
        flowMode = .fullRotation
        autoSelectedImages.removeAll()
        missingAutoAngles = CaptureAngle.allCases
        capturedImages.removeAll()
        captureProgress = 0.0
        isComplete = false
        rotationProgress = 0.0
        isRecordingFullRotation = true
        autoCaptureStatus = "Recording... turn slowly 360° and tilt down when prompted."
        fullRotationCaptureRequestID = UUID()
        manualRetakeAngle = nil
    }

    func updateRotationProgress(_ value: Double) {
        rotationProgress = min(max(value, 0.0), 1.0)
    }

    func markFullRotationProcessing() {
        isRecordingFullRotation = false
        autoCaptureStatus = "Analyzing your video..."
    }

    func completeFullRotationCapture(images: [CaptureAngle: UIImage]) {
        autoSelectedImages = images
        capturedImages = images
        missingAutoAngles = CaptureAngle.allCases.filter { images[$0] == nil }
        captureProgress = Double(images.count) / Double(CaptureAngle.allCases.count)
        refreshAutoCaptureStatus()
    }

    func failFullRotationCapture(reason: String) {
        isRecordingFullRotation = false
        autoCaptureStatus = reason
        rotationProgress = 0.0
    }
    
    func switchToManualRetake(for angle: CaptureAngle) {
        guard flowMode == .fullRotation else { return }
        manualRetakeAngle = angle
        currentAngle = angle
        flowMode = .sequential
        resetGuidanceState()
        updateGuidanceText()
    }
    
    func cancelManualRetake() {
        manualRetakeAngle = nil
        flowMode = .fullRotation
    }
    
    private func refreshAutoCaptureStatus() {
        if missingAutoAngles.isEmpty {
            autoCaptureStatus = "All required angles captured! 🎉"
            isComplete = true
        } else {
            let missingNames = missingAutoAngles.map { $0.rawValue }.joined(separator: ", ")
            autoCaptureStatus = "Need better shots for: \(missingNames)"
            isComplete = false
        }
    }
}

