//
//  CameraView.swift
//  SmileHairHack
//
//  Created on 2025-11-10.
//

import SwiftUI
import UIKit

/// SwiftUI wrapper for the CameraViewController
struct CameraView: UIViewControllerRepresentable {
    
    @ObservedObject var viewModel: CaptureViewModel
    
    func makeUIViewController(context: Context) -> CameraViewController {
        let controller = CameraViewController()
        controller.viewModel = viewModel
        return controller
    }
    
    func updateUIViewController(_ uiViewController: CameraViewController, context: Context) {
        // Update the view controller if needed when view model changes
        // For our use case, the view controller observes the view model directly
    }
}

