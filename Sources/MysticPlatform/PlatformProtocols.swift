import AVFoundation
import Foundation
import MysticCore

public struct CameraDeviceInfo: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let isContinuityCamera: Bool

    public init(id: String, name: String, isContinuityCamera: Bool) {
        self.id = id
        self.name = name
        self.isContinuityCamera = isContinuityCamera
    }

    public var displayLabel: String {
        isContinuityCamera ? "iPhone · \(name)" : name
    }
}

/// Narrow abstraction for macOS camera discovery and capture session control.
@MainActor
public protocol CameraCaptureManaging: AnyObject {
    var availableDevices: [CameraDeviceInfo] { get }
    var selectedDeviceId: String { get set }
    var cameraMirrored: Bool { get set }
    var cameraFocusLocked: Bool { get set }
    var videoAspectRatio: Double { get }
    var cameraActive: Bool { get }
    var statusMessage: String { get }
    var captureSession: AVCaptureSession { get }
    var frameBufferBox: CameraFrameBufferBox { get }
    var onStateChange: (() -> Void)? { get set }

    func refreshDevices()
    func startSession()
    func stopSession()
    func shutdown()
}

/// Narrow abstraction for stage ASMR loops, sound effects, callouts, countdown ticks, and TTS.
public protocol StageAudioManaging: AnyObject {
    var soundEnabled: Bool { get set }
    var masterVolume: Float { get set }
    var countdownVolume: Float { get set }

    func playSound(named filename: String, volumeScale: Float)
    func stopSound(named filename: String)
    func playCallout(for category: GiftCategory, volumeScale: Float)
    func startSketchLoop(named filename: String, rate: Float, volumeScale: Float)
    func stopSketchLoop()
    func handleCountdownTick(remainingSec: Int, isPaused: Bool)
    func testCountdownTick()
    func speak(text: String, language: String)
    func playBubblePopSound()
    func stopAll()
}

/// Narrow abstraction for 3D plotter laser, paper feed, stamp thump, and completion bell audio.
public protocol PlotterAudioControlling: AnyObject {
    var volume: Double { get set }
    var laserVolume: Double { get set }
    var laserToneHz: Double { get set }
    var laserStyle: PlotterLaserStyle { get set }

    func setPenActive(_ active: Bool)
    func setPaperActive(_ active: Bool)
    func triggerStampThump()
    func resetDefaults()
    func previewLaser(durationMs: Int)
    func stopAll()
}

/// Narrow abstraction for async avatar and gift image byte fetching/caching.
public protocol AvatarDataLoading: AnyObject, Sendable {
    func loadAvatarData(urlString: String?, uniqueId: String) async -> Data?
}

public extension StageAudioManaging {
    func playSound(named filename: String) {
        playSound(named: filename, volumeScale: 1.0)
    }

    func playCallout(for category: GiftCategory) {
        playCallout(for: category, volumeScale: 0.85)
    }

    func startSketchLoop(named filename: String) {
        startSketchLoop(named: filename, rate: 1.0, volumeScale: 0.72)
    }
}

public extension PlotterAudioControlling {
    func previewLaser() {
        previewLaser(durationMs: 900)
    }
}

extension AudioEngineManager: StageAudioManaging {}
extension PlotterAudioController: PlotterAudioControlling {}
extension AvatarCache: AvatarDataLoading {}
