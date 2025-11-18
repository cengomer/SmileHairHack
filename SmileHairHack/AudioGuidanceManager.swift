//  AudioGuidanceManager.swift
//  SmileHairHack
//
//  Created on 2025-11-10.

import Foundation
import AVFoundation

/// Handles spoken guidance and tone scheduling for sensor-driven captures
final class AudioGuidanceManager {
    
    struct Feedback {
        /// Optional beep interval suggestion (nil = pause beeps)
        let beepInterval: TimeInterval?
    }
    
    private let synthesizer = AVSpeechSynthesizer()
    private var lastMessage: String?
    private var lastSpokenAt: Date = .distantPast
    
    func reset(for angle: CaptureAngle) {
        lastMessage = nil
        lastSpokenAt = .distantPast
        synthesizer.stopSpeaking(at: .immediate)
        speakIfNeeded(angle.spokenInstruction, force: true)
    }
    
    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        lastMessage = nil
    }
    
    @discardableResult
    func updateGuidance(angle: CaptureAngle,
                        currentPitch: Double?,
                        pitchDiff: Double?,
                        pitchDelta: Double?,
                        rollDiff: Double?,
                        tolerances: (pitch: Double, roll: Double?),
                        minimumPitch: Double?,
                        isAngleCorrect: Bool) -> Feedback {
        guard angle.requiresDeviceGuidance else {
            return Feedback(beepInterval: nil)
        }
        
        let now = Date()
        var message: String?
        var beepInterval: TimeInterval?
        let pitch = currentPitch ?? 0
        
        if angle == .top {
            let pitchDegrees = (currentPitch ?? 0) * 180.0 / .pi
            if pitchDegrees < 17.0 {
                message = "Raise the phone higher and tilt down"
                beepInterval = 1.0
            } else if pitchDegrees > 28.0 {
                message = "Tilt the phone less — bring it slightly forward"
                beepInterval = 0.9
            } else if isAngleCorrect {
                message = "Perfect angle. Hold steady"
                beepInterval = 0.3
            } else {
                message = "Almost there — adjust slowly"
                beepInterval = 0.5
            }
        } else if angle == .back {
            if isAngleCorrect {
                message = "Perfect. Hold steady"
                beepInterval = 0.3
            } else {
                message = "Rotate the phone fully behind your head and point it down"
                beepInterval = 0.8
            }
        }
        
        speakIfNeeded(message, throttle: 1.8, now: now)
        return Feedback(beepInterval: beepInterval)
    }
    
    private func speakIfNeeded(_ message: String?, throttle: TimeInterval = 1.5, now: Date = Date(), force: Bool = false) {
        guard let message = message else { return }
        
        if force || message != lastMessage || now.timeIntervalSince(lastSpokenAt) > throttle {
            lastMessage = message
            lastSpokenAt = now
            let utterance = AVSpeechUtterance(string: message)
            utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
            utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9
            synthesizer.speak(utterance)
        }
    }
}
