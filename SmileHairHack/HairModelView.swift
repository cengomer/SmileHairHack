//  HairModelView.swift
//  SmileHairHack
//
//  Created on 2025-11-10.

import SwiftUI
import SceneKit

struct HairModelView: UIViewRepresentable {
    
    @ObservedObject var viewModel: CaptureViewModel
    
    func makeUIView(context: Context) -> SCNView {
        let scnView = SCNView()
        scnView.backgroundColor = UIColor.clear
        scnView.scene = makeScene()
        scnView.autoenablesDefaultLighting = true
        scnView.allowsCameraControl = true
        scnView.defaultCameraController.interactionMode = .orbitTurntable
        scnView.defaultCameraController.inertiaEnabled = true
        updateTextures(in: scnView)
        return scnView
    }
    
    func updateUIView(_ scnView: SCNView, context: Context) {
        updateTextures(in: scnView)
    }
    
    private func makeScene() -> SCNScene {
        let scene = SCNScene()
        
        let sphere = SCNSphere(radius: 0.6)
        sphere.firstMaterial?.diffuse.contents = UIColor.darkGray
        sphere.firstMaterial?.transparency = 0.35
        let headNode = SCNNode(geometry: sphere)
        scene.rootNode.addChildNode(headNode)
        
        let cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.position = SCNVector3(0, 0, 2.2)
        scene.rootNode.addChildNode(cameraNode)
        
        let lightNode = SCNNode()
        lightNode.light = SCNLight()
        lightNode.light?.type = .omni
        lightNode.position = SCNVector3(0, 2, 2)
        scene.rootNode.addChildNode(lightNode)
        
        let planes: [(CaptureAngle, SCNVector3, SCNVector3)] = [
            (.front, SCNVector3(0, 0, 0.65), SCNVector3Zero),
            (.right45, SCNVector3(0.55, 0, 0), SCNVector3(0, Float.pi / 2, 0)),
            (.left45, SCNVector3(-0.55, 0, 0), SCNVector3(0, -Float.pi / 2, 0)),
            (.back, SCNVector3(0, 0, -0.65), SCNVector3(0, Float.pi, 0)),
            (.top, SCNVector3(0, 0.65, 0), SCNVector3(-Float.pi / 2, 0, 0))
        ]
        
        for (angle, position, rotation) in planes {
            let plane = SCNPlane(width: 0.9, height: 1.0)
            plane.firstMaterial?.diffuse.contents = UIColor(white: 0.2, alpha: 0.4)
            plane.firstMaterial?.isDoubleSided = true
            let node = SCNNode(geometry: plane)
            node.position = position
            node.eulerAngles = rotation
            node.name = angle.rawValue
            scene.rootNode.addChildNode(node)
        }
        
        return scene
    }
    
    private func updateTextures(in scnView: SCNView) {
        guard let root = scnView.scene?.rootNode else { return }
        
        for angle in CaptureAngle.allCases {
            let node = root.childNode(withName: angle.rawValue, recursively: true)
            let material = node?.geometry?.firstMaterial
            if let image = viewModel.capturedImages[angle] {
                material?.diffuse.contents = image
                material?.transparency = 1.0
            } else {
                material?.diffuse.contents = UIColor(white: 0.2, alpha: 0.4)
                material?.transparency = 0.4
            }
        }
    }
}
