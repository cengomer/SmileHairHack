//  ARPreviewBox.swift
//  SmileHairHack
//
//  Created 2025-11-10

import SwiftUI
import ARKit

struct ARPreviewBox: UIViewRepresentable {
    var overlay: ((CGRect) -> UIView)? = nil
    
    func makeUIView(context: Context) -> UIView {
        let container = UIView(frame: CGRect(x: 0, y: 0, width: 240, height: 240))
        let sceneView = ARSCNView(frame: container.bounds)
        sceneView.backgroundColor = .clear
        sceneView.layer.cornerRadius = 24
        sceneView.layer.masksToBounds = true
        sceneView.automaticallyUpdatesLighting = true
        sceneView.isUserInteractionEnabled = false
        sceneView.session = ARSession()
        sceneView.tag = 1001
        container.addSubview(sceneView)
        
        // Optional overlay
        if let overlay = overlay {
            let overlayView = overlay(container.bounds)
            overlayView.isUserInteractionEnabled = false
            overlayView.frame = container.bounds
            container.addSubview(overlayView)
        }
        
        return container
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        // Nothing, ARKit will update automatically
    }
    
    // For coordinator, ARSession, etc. can be extended if needed for deeper control
}
