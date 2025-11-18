//
//  GalleryView.swift
//  SmileHairHack
//
//  Created on 2025-11-10.
//

import SwiftUI

struct GalleryView: View {
    
    @ObservedObject var viewModel: CaptureViewModel
    let onRequestAIAnalysis: () -> Void
    @State private var selectedImage: (angle: CaptureAngle, image: UIImage)? = nil
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()
                
                if viewModel.capturedImages.count == CaptureAngle.allCases.count {
                    completedGallery
                } else {
                    emptyStateView
                }
            }
            .navigationTitle("Your Photos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    shareButton
                }
            }
        }
        .sheet(item: Binding(
            get: { selectedImage.map { ImageWrapper(angle: $0.angle, image: $0.image) } },
            set: { selectedImage = $0.map { ($0.angle, $0.image) } }
        )) { wrapper in
            fullScreenImageView(angle: wrapper.angle, image: wrapper.image)
        }
    }
    
    // MARK: - Completed Gallery
    
    private var completedGallery: some View {
        ScrollView {
            VStack(spacing: 20) {
                successBanner
                
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150))], spacing: 16) {
                    ForEach(CaptureAngle.allCases, id: \.self) { angle in
                        if let image = viewModel.capturedImages[angle] {
                            photoCard(angle: angle, image: image)
                        }
                    }
                }
                .padding(.horizontal)
                
                actionButtons
            }
            .padding(.bottom, 24)
        }
    }
    
    // MARK: - Success Banner
    
    private var successBanner: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 60))
                .foregroundColor(.green)
            
            Text("All Photos Captured!")
                .font(.title)
                .fontWeight(.bold)
                .foregroundColor(.white)
            
            Text("Your hair analysis photos are ready")
                .font(.subheadline)
                .foregroundColor(.gray)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.1))
        .cornerRadius(16)
        .padding()
    }
    
    // MARK: - Photo Card
    
    private func photoCard(angle: CaptureAngle, image: UIImage) -> some View {
        VStack(spacing: 8) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 150, height: 200)
                .clipped()
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.green, lineWidth: 2)
                )
            
            Text(angle.rawValue)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.white)
        }
        .onTapGesture {
            selectedImage = (angle, image)
        }
    }
    
    // MARK: - Full Screen Image View
    
    private func fullScreenImageView(angle: CaptureAngle, image: UIImage) -> some View {
        ZStack {
            Color.black.edgesIgnoringSafeArea(.all)
            
            VStack {
                HStack {
                    Spacer()
                    Button(action: {
                        selectedImage = nil
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title)
                            .foregroundColor(.white)
                            .padding()
                    }
                }
                
                Spacer()
                
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .cornerRadius(12)
                    .padding()
                
                Text(angle.rawValue)
                    .font(.title2)
                    .foregroundColor(.white)
                    .padding()
                
                Spacer()
            }
        }
    }
    
    // MARK: - Action Buttons
    
    private var actionButtons: some View {
        VStack(spacing: 12) {
            Button(action: saveAllPhotos) {
                HStack {
                    Image(systemName: "square.and.arrow.down")
                    Text("Save All to Photos")
                }
                .font(.headline)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.blue)
                .cornerRadius(12)
            }
            
            Button(action: retakePhotos) {
                HStack {
                    Image(systemName: "arrow.clockwise")
                    Text("Retake All Photos")
                }
                .font(.headline)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.red)
                .cornerRadius(12)
            }
            Button(action: onRequestAIAnalysis) {
                HStack {
                    Image(systemName: "brain.head.profile")
                    Text("Get a professional AI analyze for your hair")
                }
                .font(.headline)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.purple)
                .cornerRadius(12)
            }
        }
        .padding()
    }
    
    // MARK: - Share Button
    
    private var shareButton: some View {
        Button(action: sharePhotos) {
            Image(systemName: "square.and.arrow.up")
                .font(.title3)
                .foregroundColor(.white)
        }
    }
    
    // MARK: - Empty State
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 80))
                .foregroundColor(.gray)
            
            Text("No photos yet")
                .font(.title)
                .foregroundColor(.white)
            
            Text("Complete the capture process to see your photos here")
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
    }
    
    // MARK: - Actions
    
    private func saveAllPhotos() {
        for (_, image) in viewModel.capturedImages {
            UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
        }
        print("✅ All photos saved to Photos app")
    }
    
    private func sharePhotos() {
        let images = CaptureAngle.allCases.compactMap { viewModel.capturedImages[$0] }
        guard !images.isEmpty else { return }
        let activityVC = UIActivityViewController(activityItems: images, applicationActivities: nil)
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootVC = windowScene.windows.first?.rootViewController {
            rootVC.present(activityVC, animated: true)
        }
    }
    
    private func retakePhotos() {
        viewModel.reset()
    }
}

// MARK: - Helper Wrapper for Sheet Binding

private struct ImageWrapper: Identifiable {
    let id = UUID()
    let angle: CaptureAngle
    let image: UIImage
}

struct GalleryView_Previews: PreviewProvider {
    static var previews: some View {
        GalleryView(viewModel: CaptureViewModel(), onRequestAIAnalysis: {})
    }
}

