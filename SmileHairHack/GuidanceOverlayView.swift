//
//  GuidanceOverlayView.swift
//  SmileHairHack
//
//  Created on 2025-11-10.
//

import SwiftUI

struct GuidanceOverlayView: View {
    
    @ObservedObject var viewModel: CaptureViewModel
    
    var body: some View {
        ZStack {
            // Semi-transparent background for better text visibility
            Color.black.opacity(0.3)
            
            VStack(spacing: 20) {
                // Top section: Progress indicator
                progressBar
                
                Spacer()
                
                // Center section: Silhouette guide
                silhouetteView
                
                Spacer()
                
                // Bottom section: Instructions and countdown
                instructionsView
            }
            .padding()
            
            // Large countdown overlay (when counting down)
            if let countdown = viewModel.countdownValue {
                countdownOverlay(value: countdown)
            }
        }
    }
    
    // MARK: - Progress Bar
    
    private var progressBar: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Photo \(viewModel.capturedImages.count + 1) of 5")
                    .font(.headline)
                    .foregroundColor(.white)
                
                Spacer()
                
                Text(viewModel.currentAngle.rawValue)
                    .font(.headline)
                    .foregroundColor(.white)
            }
            
            ProgressView(value: viewModel.captureProgress)
                .progressViewStyle(LinearProgressViewStyle(tint: .green))
                .scaleEffect(x: 1, y: 2, anchor: .center)
        }
        .padding()
        .background(Color.black.opacity(0.5))
        .cornerRadius(12)
    }
    
    // MARK: - Silhouette View
    
    private var silhouetteView: some View {
        ZStack {
            // Silhouette outline
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(outlineColor, lineWidth: 4)
                .frame(width: 200, height: 250)
            
            // Silhouette icon/shape based on angle
            silhouetteIcon
                .font(.system(size: 80))
                .foregroundColor(outlineColor.opacity(0.6))
        }
    }
    
    /// Returns the appropriate silhouette icon for the current angle
    private var silhouetteIcon: some View {
        Group {
            switch viewModel.currentAngle {
            case .front:
                Image(systemName: "face.smiling")
            case .right45:
                Image(systemName: "arrow.turn.up.right")
            case .left45:
                Image(systemName: "arrow.turn.up.left")
            case .top:
                VStack(spacing: 8) {
                    Image(systemName: "iphone")
                        .rotationEffect(.degrees(90))
                    Image(systemName: "arrow.down")
                    Text("Screen Down")
                        .font(.caption)
                        .foregroundColor(outlineColor.opacity(0.8))
                }
            case .back:
                VStack(spacing: 8) {
                    Image(systemName: "iphone")
                        .rotationEffect(.degrees(180))
                    Text("Screen Away")
                        .font(.caption)
                        .foregroundColor(outlineColor.opacity(0.8))
                }
            }
        }
    }
    
    /// Dynamic outline color based on pose correctness
    private var outlineColor: Color {
        if viewModel.countdownValue != nil {
            return .yellow
        } else if viewModel.isAngleCorrect && (viewModel.isPositionCorrect || !viewModel.currentAngle.requiresFaceDetection) {
            return .green
        } else {
            return .red
        }
    }
    
    // MARK: - Instructions View
    
    private var instructionsView: some View {
        VStack(spacing: 12) {
            Text(viewModel.guidanceText)
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .padding()
                .background(Color.black.opacity(0.7))
                .cornerRadius(12)
            
            // Status indicators
            HStack(spacing: 20) {
                statusIndicator(
                    label: "Angle",
                    isCorrect: viewModel.isAngleCorrect
                )
                
                if viewModel.currentAngle.requiresFaceDetection {
                    statusIndicator(
                        label: "Position",
                        isCorrect: viewModel.isPositionCorrect
                    )
                }
            }
            .padding()
            .background(Color.black.opacity(0.5))
            .cornerRadius(12)
        }
    }
    
    /// Small status indicator showing check/cross
    private func statusIndicator(label: String, isCorrect: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundColor(isCorrect ? .green : .red)
            
            Text(label)
                .font(.caption)
                .foregroundColor(.white)
        }
    }
    
    // MARK: - Countdown Overlay
    
    private func countdownOverlay(value: Int) -> some View {
        ZStack {
            Color.black.opacity(0.5)
            
            VStack(spacing: 20) {
                Text("\(value)")
                    .font(.system(size: 120, weight: .bold))
                    .foregroundColor(.white)
                
                Text("Hold steady...")
                    .font(.title)
                    .foregroundColor(.white)
            }
        }
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.3), value: value)
    }
}

struct GuidanceOverlayView_Previews: PreviewProvider {
    static var previews: some View {
        GuidanceOverlayView(viewModel: CaptureViewModel())
            .background(Color.gray)
    }
}

