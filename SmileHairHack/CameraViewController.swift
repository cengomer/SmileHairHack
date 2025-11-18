//
//  CameraViewController.swift
//  SmileHairHack
//
//  Created on 2025-11-10.
//

import UIKit
import AVFoundation
import CoreMotion
import Vision
import AVKit
import ARKit
import SceneKit
import Combine

class CameraViewController: UIViewController {
    
    // MARK: - Properties
    
    /// Reference to the view model for state management
    weak var viewModel: CaptureViewModel? {
        didSet {
            bindViewModel()
        }
    }
    
    // ARKit (for EVERYTHING - camera, face tracking, and photo capture!)
    private var arSession: ARSession!
    private var arSceneView: ARSCNView!
    
    // Core Motion (for device angle - top/back photos)
    private let motionManager = CMMotionManager()
    
    // Guidance helpers
    private let audioGuidance = AudioGuidanceManager()
    
    // Face tracking data
    private var currentFaceYaw: Double = 0.0
    private var currentFacePitch: Double = 0.0
    private var isFaceDetected: Bool = false

    private struct HairMaskStats {
        let coverage: Double
        let boundingBox: CGRect
    }
    private let hairSegmentationQueue = DispatchQueue(label: "com.smilehair.hairSegmentation", qos: .userInitiated)
    private var hairRequestInFlight = false
    private var hairMaskStableSince: Date?
    private let orientationNode = SCNNode()
    
    // Audio Feedback
    private var beepTimer: Timer?
    private var lastBeepInterval: TimeInterval?
    
    // Auto-shutter logic
    private var isInCorrectPose = false
    private var poseTimer: Timer?
    private var countdownTimer: Timer?
    private var countdownSeconds = 3
    private var angleStableSince: Date?
    private var facePoseStableSince: Date?
    
    private var cancellables = Set<AnyCancellable>()
    
    // Full rotation auto capture
    private struct PoseSample {
        let timestamp: TimeInterval
        let faceYaw: Double?
        let facePitch: Double?
        let deviceYaw: Double
        let devicePitch: Double
        let faceVisible: Bool
        let image: UIImage
    }
    
    private let topFacePitchTarget = 55.0
    private let topFacePitchTolerance = 38.0
    private let topDevicePitchTarget = 95.0
    private let topDevicePitchTolerance = 35.0
    private let backRequiredYawTolerance = 25.0
    private let backRequiredPitchDegrees = -15.0
    private let backFaceYawAbsMinimum = 120.0
    
    private var poseSamples: [PoseSample] = []
    private var fullRotationTimer: Timer?
    private var rotationStartTime: Date?
    private let rotationCaptureDuration: TimeInterval = 18.0
    private let sampleInterval: TimeInterval = 0.35
    private var isPerformingFullRotationCapture = false
    private var initialDeviceYaw: Double?
    private var latestDeviceYaw: Double = 0.0
    private var latestDevicePitch: Double = 0.0
    private var latestDeviceRoll: Double = 0.0
    private let rotationProcessingQueue = DispatchQueue(label: "com.smilehair.fullrotation.processing", qos: .userInitiated)
    private let ciContext = CIContext()
    private var backReferenceYaw: Double?
    
    // MARK: - Lifecycle
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        view.backgroundColor = .clear
        setupARKit()
        setupMotionManager()
        setupAudio()
        bindViewModel()
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        
        // Start ARKit face tracking (handles camera + face detection)
        let configuration = ARFaceTrackingConfiguration()
        configuration.isLightEstimationEnabled = true
        arSession.run(configuration, options: [.resetTracking, .removeExistingAnchors])
        
        startSensorUpdates()
        if let angle = viewModel?.currentAngle {
            handleAngleChange(angle)
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        
        arSession.pause()
        stopSensorUpdates()
        stopBeepTimer()
        audioGuidance.stop()
        stopFullRotationCapture()
        stopHairSegmentation()
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        arSceneView?.frame = view.bounds
    }
    
    // MARK: - ARKit Setup
    
    private func setupARKit() {
        // Check if device supports face tracking
        guard ARFaceTrackingConfiguration.isSupported else {
            print("❌ ARKit Face Tracking not supported on this device")
            // Fallback: Device doesn't support TrueDepth (iPhone X and newer required)
            return
        }
        
        // Setup AR Scene View - this will show the camera AND track face
        arSceneView = ARSCNView(frame: view.bounds)
        arSceneView.automaticallyUpdatesLighting = true
        arSceneView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.insertSubview(arSceneView, at: 0)  // Add at bottom layer
        
        // Setup AR Session
        arSession = arSceneView.session
        arSession.delegate = self
        
        print("✅ ARKit Face Tracking initialized (TrueDepth Camera)")
    }
    
    
    // MARK: - Motion Manager Setup
    
    private func setupMotionManager() {
        guard motionManager.isDeviceMotionAvailable else {
            print("❌ Device motion not available")
            return
        }
        
        motionManager.deviceMotionUpdateInterval = 0.08  // ~12 Hz for smoother guidance
    }
    
    private func startSensorUpdates() {
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, error in
            guard let self = self, let motion = motion else { return }
            self.handleMotionUpdate(motion)
        }
    }
    
    private func stopSensorUpdates() {
        motionManager.stopDeviceMotionUpdates()
        stopBeepTimer()
        audioGuidance.stop()
    }
    
    
    // MARK: - Audio Setup
    
    private func setupAudio() {
        // Generate a simple beep sound programmatically
        // For MVP, we'll use system sounds. In production, you'd include a beep audio file
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("❌ Error setting up audio session: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Motion Update Handler
    
    private func handleMotionUpdate(_ motion: CMDeviceMotion) {
        guard let viewModel = viewModel else { return }
        
        let currentAngle = viewModel.currentAngle
        
        latestDeviceYaw = motion.attitude.yaw
        latestDevicePitch = motion.attitude.pitch
        latestDeviceRoll = motion.attitude.roll
        
        guard viewModel.flowMode == .sequential else {
            return
        }
        
        if !currentAngle.requiresDeviceGuidance {
            // Front/Right/Left handled by face tracking only
            DispatchQueue.main.async {
                viewModel.isAngleCorrect = true
            }
            checkAutoShutterConditions()
            return
        }
        
        let pitch = latestDevicePitch
        let roll = latestDeviceRoll
        let pitchDegrees = pitch * 180.0 / .pi
        let rollDegrees = roll * 180.0 / .pi
        var isAngleCorrect = false
        var debugMessage = ""
        
        if currentAngle == .top {
            // Require phone tilt between 17° and 28° with minimal roll
            let pitchOK = pitchDegrees >= 17.0 && pitchDegrees <= 28.0
            let rollDiff = min(abs(rollDegrees), abs(abs(rollDegrees) - 180.0))
            let rollOK = rollDiff <= 40.0
            isAngleCorrect = pitchOK && rollOK
            debugMessage = String(format: "📐 TOP - Device pitch %.1f° (target 17°-28°) | roll diff %.1f° | ✓Pitch %@ ✓Roll %@", pitchDegrees, rollDiff, pitchOK ? "true" : "false", rollOK ? "true" : "false")
        } else {
            // Back shot (trust user): pitch between 0° and -20° regardless of roll/yaw
            let pitchOK = pitchDegrees <= 0.0 && pitchDegrees >= -20.0
            isAngleCorrect = pitchOK
            debugMessage = String(format: "📐 BACK - pitch %.1f° | ✓Pitch %@", pitchDegrees, pitchOK ? "true" : "false")
        }
        
        print(debugMessage)
        stopBeepTimer()
        audioGuidance.stop()
        
        if isAngleCorrect {
            if angleStableSince == nil {
                angleStableSince = Date()
            }
        } else {
            angleStableSince = nil
        }
        
        DispatchQueue.main.async {
            viewModel.isAngleCorrect = isAngleCorrect
            viewModel.updateGuidanceText()
        }
        // Check if we should trigger auto-shutter
        checkAutoShutterConditions()
    }
    
    // MARK: - Beep Audio Feedback
    
    private func updateBeepFrequency(with interval: TimeInterval?) {
        guard let interval = interval else {
            stopBeepTimer()
            return
        }
        
        if let last = lastBeepInterval, abs(last - interval) <= 0.05 {
            return
        }
        
        lastBeepInterval = interval
        stopBeepTimer()
        beepTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            AudioServicesPlaySystemSound(1057)
        }
    }
    
    private func stopBeepTimer() {
        beepTimer?.invalidate()
        beepTimer = nil
        lastBeepInterval = nil
    }
    
    // MARK: - Face Tracking Validation
    
    private func validateFaceOrientation() {
        guard let viewModel = viewModel else { return }
        guard viewModel.flowMode == .sequential else { return }
        
        guard viewModel.currentAngle.requiresFaceDetection else {
            DispatchQueue.main.async {
                viewModel.isPositionCorrect = viewModel.isAngleCorrect
            }
            return
        }
        
        guard isFaceDetected else {
            DispatchQueue.main.async {
                viewModel.isPositionCorrect = false
                viewModel.updateGuidanceText()
            }
            facePoseStableSince = nil
            return
        }
        
        let currentAngle = viewModel.currentAngle
        var isPoseCorrect = false
        
        // Check ONLY the relevant metric for each angle
        if let targetYaw = currentAngle.targetFaceYaw {
            // Front/Right/Left: check face yaw (head turn)
            let yawDifference = abs(currentFaceYaw - targetYaw)
            isPoseCorrect = yawDifference < currentAngle.faceYawTolerance
            print("📐 [\(currentAngle.rawValue)] ARKit Face Yaw: \(String(format: "%.1f", currentFaceYaw))° | Target: \(targetYaw)° | Diff: \(String(format: "%.1f", yawDifference))° | ✓: \(isPoseCorrect)")
        } else if let targetPitch = currentAngle.targetFacePitch {
            // Top: check face pitch (chin down)
            let pitchDifference = abs(currentFacePitch - targetPitch)
            isPoseCorrect = pitchDifference < currentAngle.facePitchTolerance
            print("📐 [\(currentAngle.rawValue)] ARKit Face Pitch: \(String(format: "%.1f", currentFacePitch))° | Target: \(targetPitch)° | Diff: \(String(format: "%.1f", pitchDifference))° | ✓: \(isPoseCorrect)")
        }
        
        if isPoseCorrect {
            if facePoseStableSince == nil {
                facePoseStableSince = Date()
            }
        } else {
            facePoseStableSince = nil
        }
        
        DispatchQueue.main.async {
            viewModel.isPositionCorrect = isPoseCorrect
            // For TOP view: position correctness is separate from angle correctness
            // (angle is checked via device motion in handleMotionUpdate)
            viewModel.updateGuidanceText()
        }
    }
    
        // MARK: - Hair Segmentation Guidance

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard let viewModel = viewModel, viewModel.flowMode == .sequential else { return }
        guard viewModel.currentAngle.requiresHairSegmentation else { return }
        if hairRequestInFlight { return }
        hairRequestInFlight = true

        let pixelBuffer = frame.capturedImage
        hairSegmentationQueue.async { [weak self] in
            guard let self = self else { return }
            let request = VNGeneratePersonSegmentationRequest()
            request.qualityLevel = .balanced
            request.outputPixelFormat = kCVPixelFormatType_OneComponent8
            let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
            var stats: HairMaskStats?
            do {
                try handler.perform([request])
                if let observation = request.results?.first as? VNPixelBufferObservation {
                    stats = self.analyzeHairMask(from: observation.pixelBuffer)
                }
            } catch {
                print("❌ Hair segmentation error: \(error.localizedDescription)")
            }
            DispatchQueue.main.async { [weak self] in
                self?.handleHairMaskResult(stats)
            }
            self.hairRequestInFlight = false
        }
    }

    private func handleHairMaskResult(_ stats: HairMaskStats?) {
        guard let viewModel = viewModel, viewModel.flowMode == .sequential else { return }
        guard viewModel.currentAngle.requiresHairSegmentation else { return }

        let isValid = stats.map { self.evaluateHairMask($0, for: viewModel.currentAngle) } ?? false

        if isValid {
            if hairMaskStableSince == nil {
                hairMaskStableSince = Date()
            }
        } else {
            hairMaskStableSince = nil
        }

        viewModel.isPositionCorrect = isValid
        viewModel.isAngleCorrect = isValid
        viewModel.updateGuidanceText()
    }

    private func analyzeHairMask(from pixelBuffer: CVPixelBuffer) -> HairMaskStats? {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return nil }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)

        var minX = width
        var minY = height
        var maxX = -1
        var maxY = -1
        var hairPixels = 0

        for y in 0..<height {
            let row = base.advanced(by: y * bytesPerRow)
            for x in 0..<width {
                let value = row.load(fromByteOffset: x, as: UInt8.self)
                if value > 25 {
                    hairPixels += 1
                    if x < minX { minX = x }
                    if x > maxX { maxX = x }
                    if y < minY { minY = y }
                    if y > maxY { maxY = y }
                }
            }
        }

        guard hairPixels > 0, maxX >= minX, maxY >= minY else { return nil }

        let coverage = Double(hairPixels) / Double(width * height)
        let bbox = CGRect(x: Double(minX) / Double(width),
                          y: Double(minY) / Double(height),
                          width: Double(maxX - minX + 1) / Double(width),
                          height: Double(maxY - minY + 1) / Double(height))
        return HairMaskStats(coverage: coverage, boundingBox: bbox)
    }

    private func evaluateHairMask(_ stats: HairMaskStats, for angle: CaptureAngle) -> Bool {
        let center = CGPoint(x: stats.boundingBox.midX, y: stats.boundingBox.midY)
        switch angle {
        case .top:
            return stats.coverage > 0.22 &&
                   stats.boundingBox.height > 0.45 &&
                   stats.boundingBox.width > 0.35 &&
                   abs(center.x - 0.5) < 0.18 &&
                   center.y < 0.65
        case .back:
            return stats.coverage > 0.18 &&
                   stats.boundingBox.height > 0.38 &&
                   stats.boundingBox.width > 0.30 &&
                   abs(center.x - 0.5) < 0.2 &&
                   center.y > 0.35
        default:
            return false
        }
    }

    private func stopHairSegmentation() {
        hairRequestInFlight = false
        hairMaskStableSince = nil
    }

// MARK: - Auto-Shutter Logic
    
    private func checkAutoShutterConditions() {
        guard let viewModel = viewModel else { return }
        guard viewModel.flowMode == .sequential else { return }
        
        let isReady: Bool
        
        if viewModel.currentAngle.requiresDeviceGuidance {
            // BACK: require device angle and stability
            if viewModel.isAngleCorrect {
                if let stableSince = angleStableSince {
                    isReady = Date().timeIntervalSince(stableSince) >= 1.5
                } else {
                    isReady = false
                }
            } else {
                isReady = false
            }
        } else {
            if viewModel.currentAngle == .top {
                // require head tilt stable via face tracking
                if let stableSince = facePoseStableSince {
                    isReady = viewModel.isPositionCorrect && Date().timeIntervalSince(stableSince) >= 1.0
                } else {
                    isReady = false
                }
            } else {
                // Front/Right/Left: immediate
                isReady = viewModel.isPositionCorrect
            }
        }
        
        if isReady && !isInCorrectPose {
            // Just entered correct pose - start countdown
            isInCorrectPose = true
            startCountdown()
        } else if !isReady && isInCorrectPose {
            // Lost correct pose - cancel countdown
            isInCorrectPose = false
            cancelCountdown()
        }
    }
    
    private func startCountdown() {
        countdownSeconds = 3
        
        DispatchQueue.main.async { [weak self] in
            self?.viewModel?.startCountdown()
        }
        
        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            guard let self = self else {
                timer.invalidate()
                return
            }
            
            self.countdownSeconds -= 1
            
            DispatchQueue.main.async {
                self.viewModel?.updateCountdown(self.countdownSeconds > 0 ? self.countdownSeconds : nil)
            }
            
            if self.countdownSeconds <= 0 {
                timer.invalidate()
                self.capturePhoto()
            }
        }
    }
    
    private func cancelCountdown() {
        print("⚠️ Countdown cancelled - pose lost")
        countdownTimer?.invalidate()
        countdownTimer = nil
        
        DispatchQueue.main.async { [weak self] in
            self?.viewModel?.resetCountdown()
        }
    }
    
    // MARK: - Photo Capture
    
    private func capturePhoto() {
        // Capture current ARFrame as image
        guard let currentFrame = arSession.currentFrame else {
            print("❌ No AR frame available")
            return
        }
        
        // Get pixel buffer from AR frame
        let pixelBuffer = currentFrame.capturedImage
        
        // Convert to UIImage
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        
        guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent) else {
            print("❌ Could not create image from AR frame")
            return
        }
        
        // Mirror the image (front camera is mirrored)
        let image = UIImage(cgImage: cgImage, scale: 1.0, orientation: .leftMirrored)
        
        print("✅ Photo captured from ARKit frame")
        
        // Save to view model
        DispatchQueue.main.async { [weak self] in
            AudioServicesPlaySystemSound(1108)
            self?.viewModel?.saveImage(image)
            self?.isInCorrectPose = false
            self?.angleStableSince = nil
            self?.facePoseStableSince = nil
        }
    }
    
    private func bindViewModel() {
        guard let viewModel = viewModel else { return }
        
        cancellables.removeAll()
        
        viewModel.$currentAngle
            .receive(on: RunLoop.main)
            .sink { [weak self] angle in
                self?.handleAngleChange(angle)
            }
            .store(in: &cancellables)
        
        viewModel.$fullRotationCaptureRequestID
            .receive(on: RunLoop.main)
            .sink { [weak self] identifier in
                guard identifier != nil else { return }
                self?.startFullRotationCapture()
            }
            .store(in: &cancellables)
    }
    
    private func handleAngleChange(_ angle: CaptureAngle) {
        guard isViewLoaded else { return }
        if angle.requiresDeviceGuidance {
            audioGuidance.reset(for: angle)
            stopBeepTimer()
        } else {
            audioGuidance.stop()
            stopBeepTimer()
        }
        angleStableSince = nil
        facePoseStableSince = nil
        hairMaskStableSince = nil
        backReferenceYaw = angle == .back ? latestDeviceYaw : nil
    }
    
    private func normalizedRollDifference(currentRoll: Double, target: Double) -> Double {
        var diff = currentRoll - target
        while diff > .pi { diff -= 2 * .pi }
        while diff < -.pi { diff += 2 * .pi }
        return abs(diff)
    }
    
    // MARK: - Full Rotation Auto Capture
    
    private func startFullRotationCapture() {
        guard !isPerformingFullRotationCapture else { return }
        guard let viewModel = viewModel, viewModel.flowMode == .fullRotation else { return }
        
        poseSamples.removeAll()
        initialDeviceYaw = latestDeviceYaw
        rotationStartTime = Date()
        isPerformingFullRotationCapture = true
        viewModel.updateRotationProgress(0.0)
        
        fullRotationTimer?.invalidate()
        fullRotationTimer = Timer.scheduledTimer(withTimeInterval: sampleInterval, repeats: true) { [weak self] _ in
            self?.handleFullRotationTick()
        }
        
        if let timer = fullRotationTimer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }
    
    private func stopFullRotationCapture() {
        guard isPerformingFullRotationCapture else { return }
        isPerformingFullRotationCapture = false
        fullRotationTimer?.invalidate()
        fullRotationTimer = nil
        
        guard let viewModel = viewModel else { return }
        viewModel.markFullRotationProcessing()
        viewModel.updateRotationProgress(1.0)
        
        let samples = poseSamples
        poseSamples.removeAll()
        let referenceYaw = initialDeviceYaw
        
        rotationProcessingQueue.async { [weak self] in
            guard let self = self else { return }
            let selected = self.selectBestSamples(from: samples, referenceYaw: referenceYaw)
            let images = selected.mapValues { $0.image }
            
            DispatchQueue.main.async {
                if images.isEmpty {
                    self.viewModel?.failFullRotationCapture(reason: "Could not detect enough poses. Please try again.")
                } else {
                    self.viewModel?.completeFullRotationCapture(images: images)
                }
            }
        }
    }
    
    private func handleFullRotationTick() {
        guard isPerformingFullRotationCapture else { return }
        guard let start = rotationStartTime else { return }
        
        let elapsed = Date().timeIntervalSince(start)
        let progress = min(elapsed / rotationCaptureDuration, 1.0)
        
        DispatchQueue.main.async { [weak self] in
            self?.viewModel?.updateRotationProgress(progress)
        }
        
        if let frame = arSession.currentFrame {
            collectPoseSample(from: frame,
                              faceVisible: isFaceDetected,
                              faceYaw: isFaceDetected ? currentFaceYaw : nil,
                              facePitch: isFaceDetected ? currentFacePitch : nil)
        }
        
        let relativeYaw = relativeYawDegrees(current: latestDeviceYaw, reference: initialDeviceYaw)
        updateRecordingGuidance(relativeYawDegrees: relativeYaw)
        
        if elapsed >= rotationCaptureDuration {
            stopFullRotationCapture()
        }
    }
    
    private func collectPoseSample(from frame: ARFrame, faceVisible: Bool, faceYaw: Double?, facePitch: Double?) {
        guard let image = makeImage(from: frame) else { return }
        let timestamp = rotationStartTime.map { Date().timeIntervalSince($0) } ?? 0.0
        let sample = PoseSample(timestamp: timestamp,
                                faceYaw: faceYaw,
                                facePitch: facePitch,
                                deviceYaw: latestDeviceYaw,
                                devicePitch: latestDevicePitch,
                                faceVisible: faceVisible,
                                image: image)
        poseSamples.append(sample)
    }
    
    private func makeImage(from frame: ARFrame) -> UIImage? {
        let pixelBuffer = frame.capturedImage
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return nil }
        return UIImage(cgImage: cgImage, scale: 1.0, orientation: .leftMirrored)
    }
    
    private func selectBestSamples(from samples: [PoseSample], referenceYaw: Double?) -> [CaptureAngle: PoseSample] {
        guard !samples.isEmpty else { return [:] }
        var best: [CaptureAngle: PoseSample] = [:]
        var bestTopScore = -Double.greatestFiniteMagnitude
        var bestTopSample: PoseSample?
        var bestBackScore = -Double.greatestFiniteMagnitude
        var bestBackSample: PoseSample?
        
        let stableWindows = makeStableWindows(from: samples, duration: 1.0)
        
        for window in stableWindows {
            let sample = window.centerSample
            if let yaw = sample.faceYaw, sample.faceVisible {
                updateBestSample(&best,
                                 angle: .front,
                                 candidate: sample,
                                 difference: angleDifference(yaw, 0),
                                 tolerance: 18,
                                 referenceYaw: referenceYaw)
                
                updateBestSample(&best,
                                 angle: .right45,
                                 candidate: sample,
                                 difference: angleDifference(yaw, -40),
                                 tolerance: 22,
                                 referenceYaw: referenceYaw)
                
                updateBestSample(&best,
                                 angle: .left45,
                                 candidate: sample,
                                 difference: angleDifference(yaw, 40),
                                 tolerance: 22,
                                 referenceYaw: referenceYaw)
            }
            
            if let score = topScore(for: sample), score > bestTopScore {
                bestTopScore = score
                bestTopSample = sample
            }
            
            if let score = backScore(for: sample, referenceYaw: referenceYaw), score > bestBackScore {
                bestBackScore = score
                bestBackSample = sample
            }
        }
        
        if let top = bestTopSample {
            best[.top] = top
        }
        if let back = bestBackSample {
            best[.back] = back
        }
        
        return best
    }

    private struct StableWindow {
        let samples: [PoseSample]
        var centerSample: PoseSample {
            samples[samples.count / 2]
        }
    }
    
    private func makeStableWindows(from samples: [PoseSample], duration: TimeInterval) -> [StableWindow] {
        guard !samples.isEmpty else { return [] }
        var windows: [StableWindow] = []
        var current: [PoseSample] = []
        var startTimestamp: TimeInterval?
        
        for sample in samples {
            if current.isEmpty {
                current.append(sample)
                startTimestamp = sample.timestamp
                continue
            }
            
            if let start = startTimestamp, sample.timestamp - start <= duration {
                current.append(sample)
            } else {
                if current.count >= 2 {
                    windows.append(StableWindow(samples: current))
                }
                current = [sample]
                startTimestamp = sample.timestamp
            }
        }
        
        if current.count >= 2 {
            windows.append(StableWindow(samples: current))
        }
        
        return windows
    }
    
    private func updateBestSample(_ dict: inout [CaptureAngle: PoseSample],
                                  angle: CaptureAngle,
                                  candidate: PoseSample,
                                  difference: Double,
                                  tolerance: Double,
                                  referenceYaw: Double?) {
        guard difference <= tolerance else { return }
        if let existing = dict[angle] {
            if difference < existingDifference(existing: existing, angle: angle, referenceYaw: referenceYaw) {
                dict[angle] = candidate
            }
        } else {
            dict[angle] = candidate
        }
    }
    
    private func topScore(for sample: PoseSample) -> Double? {
        var score: Double?
        if let facePitch = sample.facePitch, sample.faceVisible {
            guard facePitch >= 32 && facePitch <= 90 else { return nil }
            score = 2.0 - abs(facePitch - topFacePitchTarget) / topFacePitchTolerance
            if let yaw = sample.faceYaw, abs(yaw) > 60 {
                score? -= 0.5
            }
        } else {
            let devicePitchDegrees = degrees(fromRadians: sample.devicePitch)
            guard devicePitchDegrees >= 45 && devicePitchDegrees <= 125 else { return nil }
            score = 1.5 - abs(devicePitchDegrees - topDevicePitchTarget) / topDevicePitchTolerance
        }
        
        guard let finalScore = score, finalScore > 0 else { return nil }
        return finalScore
    }
    
    private func backScore(for sample: PoseSample, referenceYaw: Double?) -> Double? {
        let relativeYaw = abs(relativeYawDegrees(current: sample.deviceYaw, reference: referenceYaw))
        let yawDifference = min(angleDifference(relativeYaw, 180), angleDifference(relativeYaw, -180))
        guard yawDifference <= backRequiredYawTolerance else { return nil }
        
        let devicePitchDeg = degrees(fromRadians: sample.devicePitch)
        guard devicePitchDeg <= backRequiredPitchDegrees else { return nil }
        
        if let faceYaw = sample.faceYaw,
           sample.faceVisible,
           abs(faceYaw) < backFaceYawAbsMinimum {
            return nil
        }
        
        var score = 2.0 - (yawDifference / backRequiredYawTolerance)
        score += min(1.0, max(0.0, (-devicePitchDeg - 5) / 20))
        
        if sample.faceVisible {
            if let facePitch = sample.facePitch, facePitch >= 35 {
                score += 0.4
            } else {
                score -= 0.8
            }
        } else {
            score += 1.0
        }
        
        return score > 0 ? score : nil
    }
    
    private func updateRecordingGuidance(relativeYawDegrees yaw: Double) {
        guard let viewModel = viewModel,
              viewModel.flowMode == .fullRotation,
              viewModel.isRecordingFullRotation else { return }
        
        let absYaw = abs(yaw)
        let status: String
        if absYaw < 70 {
            status = "Rotate slowly until we see your right side."
        } else if absYaw < 150 {
            status = "Lift the phone above your head and aim down at the top."
        } else {
            status = "Move the phone behind your head and tilt toward your neck."
        }
        
        DispatchQueue.main.async {
            if viewModel.isRecordingFullRotation {
                viewModel.autoCaptureStatus = status
            }
        }
    }
    
    private func existingDifference(existing: PoseSample, angle: CaptureAngle, referenceYaw: Double?) -> Double {
        switch angle {
        case .top:
            if let pitch = existing.facePitch {
                return abs(pitch - topFacePitchTarget)
            }
            return abs(degrees(fromRadians: existing.devicePitch) - topDevicePitchTarget)
        case .front:
            return existing.faceYaw.map { angleDifference($0, 0) } ?? .greatestFiniteMagnitude
        case .left45:
            return existing.faceYaw.map { angleDifference($0, 40) } ?? .greatestFiniteMagnitude
        case .right45:
            return existing.faceYaw.map { angleDifference($0, -40) } ?? .greatestFiniteMagnitude
        case .back:
            let rel = relativeYawDegrees(current: existing.deviceYaw, reference: referenceYaw)
            return min(angleDifference(rel, 180), angleDifference(rel, -180))
        }
    }
    
    private func angleDifference(_ a: Double, _ b: Double) -> Double {
        var diff = a - b
        while diff > 180 { diff -= 360 }
        while diff < -180 { diff += 360 }
        return abs(diff)
    }
    
    private func relativeYawDegrees(current: Double, reference: Double?) -> Double {
        let base = reference ?? current
        let delta = current - base
        return delta * 180.0 / .pi
    }
    
    private func degrees(fromRadians radians: Double) -> Double {
        return radians * 180.0 / .pi
    }
}

// MARK: - ARSessionDelegate

extension CameraViewController: ARSessionDelegate {
    
    func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        guard let faceAnchor = anchors.first(where: { $0 is ARFaceAnchor }) as? ARFaceAnchor else {
            isFaceDetected = false
            return
        }
        
        isFaceDetected = true
        
        let yawRadians = atan2(faceAnchor.transform.columns.0.z, faceAnchor.transform.columns.0.x)
        currentFaceYaw = Double(yawRadians) * 180.0 / .pi
        orientationNode.simdTransform = faceAnchor.transform
        currentFacePitch = Double(orientationNode.eulerAngles.x) * 180.0 / .pi
        
        validateFaceOrientation()
    }
    
    func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        // Face tracking started
        if anchors.contains(where: { $0 is ARFaceAnchor }) {
            print("✅ ARKit face tracking active")
        }
    }
    
    func session(_ session: ARSession, didRemove anchors: [ARAnchor]) {
        // Face tracking lost
        if anchors.contains(where: { $0 is ARFaceAnchor }) {
            isFaceDetected = false
            print("⚠️ ARKit face tracking lost")
        }
    }
}

