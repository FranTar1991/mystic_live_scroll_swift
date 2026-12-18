import AppKit
import MysticCore
import MysticPlatform
import SceneKit
import SwiftUI

public struct PlotterSceneState {
    public var currentPageImage: CGImage?
    public var previousPageImage: CGImage?
    public var gantryNormalizedX: Double = 0.5
    public var gantryNormalizedY: Double = 0.18
    public var laserActive: Bool = false
    public var laserColor: NSColor = .systemCyan
    public var stampNormalizedX: Double = 0.5
    public var stampNormalizedY: Double = 0.5
    public var stampDescending: Bool = false
    public var stampColor: NSColor = .systemPink

    public init() {}
}

struct PlotterSceneKitView: NSViewRepresentable {
    var sceneState: PlotterSceneState

    final class Coordinator {
        let scene = SCNScene()
        let paperNode = SCNNode()
        let prevPageNode = SCNNode()
        let gantryBarNode = SCNNode()
        let laserHeadNode = SCNNode()
        let laserBeamNode = SCNNode()
        let stampNode = SCNNode()
        let spotLightNode = SCNNode()
        let pageW: CGFloat = 5.4
        let pageH: CGFloat = 7.2
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> SCNView {
        let scnView = SCNView()
        scnView.allowsCameraControl = false
        scnView.autoenablesDefaultLighting = false
        scnView.antialiasingMode = .multisampling4X
        scnView.backgroundColor = NSColor(red: 0.028, green: 0.024, blue: 0.04, alpha: 1)

        buildScene(coord: context.coordinator)
        scnView.scene = context.coordinator.scene
        return scnView
    }

    func updateNSView(_ nsView: SCNView, context: Context) {
        let c = context.coordinator
        if let cur = sceneState.currentPageImage {
            let nsImg = NSImage(cgImage: cur, size: NSSize(width: cur.width, height: cur.height))
            c.paperNode.geometry?.firstMaterial?.diffuse.contents = nsImg
        }
        if let prev = sceneState.previousPageImage {
            c.prevPageNode.isHidden = false
            let nsPrev = NSImage(cgImage: prev, size: NSSize(width: prev.width, height: prev.height))
            c.prevPageNode.geometry?.firstMaterial?.diffuse.contents = nsPrev
        } else {
            c.prevPageNode.isHidden = true
        }

        let px = (CGFloat(sceneState.gantryNormalizedX) - 0.5) * c.pageW
        let pz = (CGFloat(sceneState.gantryNormalizedY) - 0.5) * c.pageH

        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.075
        c.gantryBarNode.position = SCNVector3(0, 0.34, pz)
        let headY: CGFloat = sceneState.laserActive ? 0.24 : 0.44
        c.laserHeadNode.position = SCNVector3(px, headY, pz)
        c.laserBeamNode.isHidden = !sceneState.laserActive
        c.laserBeamNode.position = SCNVector3(px, 0.12, pz)
        c.laserBeamNode.geometry?.firstMaterial?.emission.contents = sceneState.laserColor
        c.laserBeamNode.geometry?.firstMaterial?.diffuse.contents = sceneState.laserColor
        c.spotLightNode.position = SCNVector3(px, 3.8, pz)

        let sx = (CGFloat(sceneState.stampNormalizedX) - 0.5) * c.pageW
        let sz = (CGFloat(sceneState.stampNormalizedY) - 0.5) * c.pageH
        c.stampNode.isHidden = !sceneState.stampDescending
        c.stampNode.position = SCNVector3(sx, sceneState.stampDescending ? 0.18 : 2.5, sz)
        c.stampNode.geometry?.firstMaterial?.diffuse.contents = sceneState.stampColor
        SCNTransaction.commit()
    }

    private func buildScene(coord: Coordinator) {
        let scene = coord.scene

        // Studio vertical camera framing matching plotter-scene.js portrait aspect
        let cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.camera?.fieldOfView = 50
        cameraNode.position = SCNVector3(0, 10.6, 7.6)
        cameraNode.look(at: SCNVector3(0, -0.4, 0.85))
        scene.rootNode.addChildNode(cameraNode)

        let keyLight = SCNNode()
        keyLight.light = SCNLight()
        keyLight.light?.type = .directional
        keyLight.light?.intensity = 650
        keyLight.light?.color = NSColor(red: 1.0, green: 0.90, blue: 0.78, alpha: 1)
        keyLight.position = SCNVector3(4.0, 11.5, 5.5)
        keyLight.look(at: SCNVector3(0, 0, 0))
        scene.rootNode.addChildNode(keyLight)

        let amb = SCNNode()
        amb.light = SCNLight()
        amb.light?.type = .ambient
        amb.light?.intensity = 320
        amb.light?.color = NSColor(red: 0.65, green: 0.72, blue: 0.88, alpha: 1)
        scene.rootNode.addChildNode(amb)

        coord.spotLightNode.light = SCNLight()
        coord.spotLightNode.light?.type = .omni
        coord.spotLightNode.light?.intensity = 420
        coord.spotLightNode.light?.color = NSColor(red: 1.0, green: 0.98, blue: 0.94, alpha: 1)
        coord.spotLightNode.position = SCNVector3(0, 3.8, 0)
        scene.rootNode.addChildNode(coord.spotLightNode)

        // Studio concrete floor underneath the walnut desk
        let floorGeo = SCNPlane(width: 24, height: 14)
        let floorMat = SCNMaterial()
        floorMat.diffuse.contents = NSColor(red: 0.09, green: 0.09, blue: 0.11, alpha: 1)
        floorMat.roughness.contents = 0.92
        floorGeo.materials = [floorMat]
        let floorNode = SCNNode(geometry: floorGeo)
        floorNode.eulerAngles = SCNVector3(-Float.pi / 2, 0, 0)
        floorNode.position = SCNVector3(0, -3.9, 3.8)
        scene.rootNode.addChildNode(floorNode)

        // Walnut drafting desk + rounded front edge trim
        let deskGeo = SCNBox(width: 11.5, height: 0.56, length: 9.8, chamferRadius: 0.08)
        let deskMat = SCNMaterial()
        if let woodUrl = AudioEngineManager.resolveAssetUrl(named: "plotter-floor-wood.png"),
           let woodImg = NSImage(contentsOf: woodUrl) {
            deskMat.diffuse.contents = woodImg
        } else {
            deskMat.diffuse.contents = NSColor(red: 0.25, green: 0.16, blue: 0.10, alpha: 1)
        }
        deskMat.roughness.contents = 0.72
        deskGeo.materials = [deskMat]
        let deskNode = SCNNode(geometry: deskGeo)
        deskNode.position = SCNVector3(0, -0.32, -0.4)
        scene.rootNode.addChildNode(deskNode)

        // 3 Glowing Neon Studio Tubes around desk perimeter (Magenta Left, Cyan Right, Violet Back)
        addNeonTube(to: scene, length: 7.4, color: NSColor(red: 1.0, green: 0.17, blue: 0.84, alpha: 1), x: -4.4, y: 0.24, z: -0.6, alongZ: true)
        addNeonTube(to: scene, length: 7.4, color: NSColor(red: 0.13, green: 0.90, blue: 1.0, alpha: 1), x: 4.4, y: 0.24, z: -0.6, alongZ: true)
        addNeonTube(to: scene, length: 8.6, color: NSColor(red: 0.55, green: 0.36, blue: 0.96, alpha: 1), x: 0, y: 0.24, z: -4.4, alongZ: false)

        // Upper Paper Supply Roll Cylinder
        let rollGeo = SCNCylinder(radius: 0.38, height: coord.pageW + 0.1)
        let rollMat = SCNMaterial()
        rollMat.diffuse.contents = NSColor(red: 0.93, green: 0.89, blue: 0.79, alpha: 1)
        rollMat.roughness.contents = 0.82
        rollGeo.materials = [rollMat]
        let rollNode = SCNNode(geometry: rollGeo)
        rollNode.eulerAngles = SCNVector3(0, 0, Float.pi / 2)
        rollNode.position = SCNVector3(0, 0.34, -coord.pageH * 0.5 - 0.35)
        scene.rootNode.addChildNode(rollNode)

        // Dual Aluminum Side Rails for CNC Gantry
        let railMat = SCNMaterial()
        railMat.diffuse.contents = NSColor(red: 0.78, green: 0.83, blue: 0.88, alpha: 1)
        railMat.metalness.contents = 0.85
        railMat.roughness.contents = 0.25
        for sideX in [-coord.pageW * 0.5 - 0.45, coord.pageW * 0.5 + 0.45] {
            let rail = SCNNode(geometry: SCNBox(width: 0.14, height: 0.14, length: coord.pageH + 0.7, chamferRadius: 0.02))
            rail.geometry?.materials = [railMat]
            rail.position = SCNVector3(sideX, 0.18, 0)
            scene.rootNode.addChildNode(rail)
        }

        // Main Paper Sheet on Table
        let paperGeo = SCNPlane(width: coord.pageW, height: coord.pageH)
        let paperMat = SCNMaterial()
        paperMat.diffuse.contents = NSColor(red: 0.975, green: 0.955, blue: 0.905, alpha: 1)
        paperMat.roughness.contents = 0.85
        paperGeo.materials = [paperMat]
        coord.paperNode.geometry = paperGeo
        coord.paperNode.eulerAngles = SCNVector3(-Float.pi / 2, 0, 0)
        coord.paperNode.position = SCNVector3(0, 0.01, 0)
        scene.rootNode.addChildNode(coord.paperNode)

        // Previous Sheet Draping Down Off Front Desk Edge
        let prevGeo = SCNPlane(width: coord.pageW, height: 2.8)
        let prevMat = SCNMaterial()
        prevMat.diffuse.contents = NSColor(red: 0.95, green: 0.92, blue: 0.86, alpha: 1)
        prevMat.isDoubleSided = true
        prevGeo.materials = [prevMat]
        coord.prevPageNode.geometry = prevGeo
        coord.prevPageNode.eulerAngles = SCNVector3(-0.22, 0, 0)
        coord.prevPageNode.position = SCNVector3(0, -1.2, coord.pageH * 0.5 + 0.85)
        coord.prevPageNode.isHidden = true
        scene.rootNode.addChildNode(coord.prevPageNode)

        // Silver Aluminum CNC Gantry Bridge
        let barGeo = SCNBox(width: coord.pageW + 1.0, height: 0.12, length: 0.18, chamferRadius: 0.02)
        barGeo.materials = [railMat]
        coord.gantryBarNode.geometry = barGeo
        coord.gantryBarNode.position = SCNVector3(0, 0.34, -1.8)
        scene.rootNode.addChildNode(coord.gantryBarNode)

        // Laser Head Carriage
        let headGeo = SCNBox(width: 0.36, height: 0.28, length: 0.30, chamferRadius: 0.04)
        let headMat = SCNMaterial()
        headMat.diffuse.contents = NSColor(red: 0.08, green: 0.11, blue: 0.19, alpha: 1)
        headMat.metalness.contents = 0.72
        headGeo.materials = [headMat]
        coord.laserHeadNode.geometry = headGeo
        coord.laserHeadNode.position = SCNVector3(0, 0.44, -1.8)
        scene.rootNode.addChildNode(coord.laserHeadNode)

        // Glowing Laser Beam Cone
        let beamGeo = SCNCone(topRadius: 0.015, bottomRadius: 0.075, height: 0.28)
        let beamMat = SCNMaterial()
        beamMat.emission.contents = NSColor.systemCyan
        beamMat.diffuse.contents = NSColor.systemCyan
        beamMat.transparency = 0.82
        beamGeo.materials = [beamMat]
        coord.laserBeamNode.geometry = beamGeo
        coord.laserBeamNode.isHidden = true
        scene.rootNode.addChildNode(coord.laserBeamNode)

        // Descending 3D Stamp Block ("SELLO")
        let stampGeo = SCNBox(width: 1.05, height: 0.24, length: 0.46, chamferRadius: 0.04)
        let stampMat = SCNMaterial()
        stampMat.diffuse.contents = NSColor.systemPink
        stampGeo.materials = [stampMat]
        coord.stampNode.geometry = stampGeo
        coord.stampNode.isHidden = true
        scene.rootNode.addChildNode(coord.stampNode)
    }

    private func addNeonTube(to scene: SCNScene, length: CGFloat, color: NSColor, x: CGFloat, y: CGFloat, z: CGFloat, alongZ: Bool) {
        let tubeGeo = SCNCylinder(radius: 0.055, height: length)
        let mat = SCNMaterial()
        mat.diffuse.contents = color
        mat.emission.contents = color
        tubeGeo.materials = [mat]
        let tubeNode = SCNNode(geometry: tubeGeo)
        tubeNode.eulerAngles = alongZ ? SCNVector3(Float.pi / 2, 0, 0) : SCNVector3(0, 0, Float.pi / 2)
        tubeNode.position = SCNVector3(x, y, z)
        scene.rootNode.addChildNode(tubeNode)

        let lightNode = SCNNode()
        lightNode.light = SCNLight()
        lightNode.light?.type = .omni
        lightNode.light?.color = color
        lightNode.light?.intensity = 280
        lightNode.light?.attenuationEndDistance = 6.5
        lightNode.position = SCNVector3(x, y + 0.35, z)
        scene.rootNode.addChildNode(lightNode)
    }
}

struct PlotterWindowView: View {
    var store: MysticAppStore
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        ZStack {
            PlotterSceneKitView(sceneState: store.plotterSceneState)
                .ignoresSafeArea()

            VStack {
                // Subtle Top Queue Pill
                HStack {
                    Spacer()
                    Text("Queue: \(store.plotterQueueCount)")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(hex: 0xFEF08A))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.62), in: Capsule())
                        .overlay(Capsule().stroke(Color(hex: 0xFACC15).opacity(0.45), lineWidth: 1))
                }
                .padding(.top, 12)
                .padding(.trailing, 14)

                Spacer()

                // Centered Gold-Bordered Host Message Card (#host-message-card)
                if let banner = store.plotterBannerText, !banner.isEmpty {
                    Text(banner)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color(hex: 0xFEF3C7))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(Color(red: 0.09, green: 0.07, blue: 0.055, opacity: 0.90), in: RoundedRectangle(cornerRadius: 15))
                        .overlay(RoundedRectangle(cornerRadius: 15).stroke(Color(hex: 0xF5C66B).opacity(0.75), lineWidth: 1.5))
                        .shadow(color: Color(hex: 0xF5C66B).opacity(0.25), radius: 16)
                        .padding(.horizontal, 26)
                }

                Spacer()

                // Bottom Gift Tier Strip + Quick Switch Bar matching plotter.html
                VStack(spacing: 6) {
                    if let stripImg = store.rewardStripImage {
                        Image(nsImage: stripImg)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 416, height: 42)
                            .clipped()
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.14), lineWidth: 1))
                    }

                    HStack {
                        Button {
                            openWindow(id: "overlay")
                        } label: {
                            HStack(spacing: 6) {
                                Text("Plotter")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(Color(hex: 0xFEF08A))
                                Circle()
                                    .fill(Color(hex: 0x10B981))
                                    .frame(width: 9, height: 9)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color(hex: 0x0F172A).opacity(0.78), in: Capsule())
                            .overlay(Capsule().stroke(Color(hex: 0xFACC15).opacity(0.55), lineWidth: 1))
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Text(store.plotterStatusText)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.8))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.black.opacity(0.6), in: Capsule())
                    }
                    .padding(.horizontal, 12)
                }
                .padding(.bottom, 10)
            }
        }
        .frame(width: 450, height: 800)
        .preferredColorScheme(.dark)
        .onAppear {
            store.activatePlotterOnOpen()
        }
        .onDisappear {
            store.deactivatePlotterOnClose()
        }
    }
}
