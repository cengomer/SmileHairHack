//  InstructionVideoView.swift
//  SmileHairHack
//
//  Created 2025-11-10

import SwiftUI
import AVKit
import AVFoundation

struct InstructionVideoView: View {
    var angleIdentifier: String
    
    @State private var player: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?
    
    var body: some View {
        ZStack {
            if let url = Bundle.main.url(forResource: "instruction_\(angleIdentifier)", withExtension: "mp4") {
                VideoPlayer(player: player)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(alignment: .bottomLeading) {
                        LinearGradient(colors: [Color.black.opacity(0.6), .clear], startPoint: .bottom, endPoint: .top)
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Watch & follow")
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.8))
                            Text(instructionText)
                                .font(.footnote)
                                .foregroundColor(.white)
                                .bold()
                        }
                        .padding()
                    }
                    .onAppear { configurePlayer(with: url) }
                    .onDisappear { tearDownPlayer() }
            } else {
                fallbackCard
            }
        }
    }
    
    private var fallbackCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.systemGray5))
            VStack(spacing: 12) {
                symbol
                    .font(.system(size: 56))
                    .foregroundColor(.accentColor)
                Text(instructionText)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.primary)
            }
            .padding()
        }
    }
    
    private func configurePlayer(with url: URL) {
        let playerItem = AVPlayerItem(url: url)
        let queuePlayer = AVQueuePlayer(playerItem: playerItem)
        queuePlayer.volume = 0.0
        queuePlayer.play()
        self.player = queuePlayer
        self.looper = AVPlayerLooper(player: queuePlayer, templateItem: playerItem)
    }
    
    private func tearDownPlayer() {
        player?.pause()
        player = nil
        looper = nil
    }
    
    private var symbol: Image {
        switch angleIdentifier {
        case "front":
            return Image(systemName: "face.smiling")
        case "right45":
            return Image(systemName: "arrow.turn.up.right")
        case "left45":
            return Image(systemName: "arrow.turn.up.left")
        case "top":
            return Image(systemName: "arrow.down.circle")
        case "back":
            return Image(systemName: "camera.rotate")
        default:
            return Image(systemName: "questionmark")
        }
    }
    
    private var instructionText: String {
        switch angleIdentifier {
        case "front": return "Keep your face centered"
        case "right45": return "Turn your head to the right"
        case "left45": return "Turn your head to the left"
        case "top": return "Lift phone above your crown"
        case "back": return "Angle phone toward back of head"
        default: return "Follow guidance"
        }
    }
}

