@preconcurrency import AVFoundation
import CoreMedia
import Foundation
import MysticCore

/// Native AVFoundation adapter for macOS camera discovery, Continuity Camera detection,
/// TCC authorization handling, and background-configured AVCaptureSession for live Metal preview.
@MainActor
public final class CameraCaptureService: CameraCaptureManaging {
    public private(set) var availableDevices: [CameraDeviceInfo] = []
    public var selectedDeviceId: String = ""
    public var cameraMirrored: Bool = true
    public var cameraFocusLocked: Bool = false {
        didSet {
            guard cameraFocusLocked != oldValue else { return }
            let locked = cameraFocusLocked
            let session = captureSession
            Self.applyFocusLockOnQueue(sessionQueue, session: session, locked: locked)
        }
    }
    public private(set) var videoAspectRatio: Double = 16.0 / 9.0
    public private(set) var cameraActive: Bool = false
    public private(set) var statusMessage: String = "Cámara en espera."
    public var onStateChange: (() -> Void)?

    public let captureSession = AVCaptureSession()
    public let frameBufferBox = CameraFrameBufferBox()
    private let sessionQueue = DispatchQueue(label: "com.mystic.livescroll.camera.session")
    private let videoDataQueue = DispatchQueue(label: "com.mystic.livescroll.camera.frames", qos: .userInitiated)
    private lazy var sampleProcessor: CameraFrameSampleProcessor = makeSampleProcessor()
    nonisolated(unsafe) private var connectObserver: NSObjectProtocol?
    nonisolated(unsafe) private var disconnectObserver: NSObjectProtocol?
    private var isRequestingPermission = false
    private var sessionRequested = false

    public init() {
        installDeviceObservers()
        refreshDevices()
    }

    deinit {
        if let connectObserver {
            NotificationCenter.default.removeObserver(connectObserver)
        }
        if let disconnectObserver {
            NotificationCenter.default.removeObserver(disconnectObserver)
        }
        let session = captureSession
        sessionQueue.async {
            if session.isRunning {
                session.stopRunning()
            }
        }
    }

    public func refreshDevices() {
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .continuityCamera, .external],
            mediaType: .video,
            position: .unspecified
        )
        let mapped = discovery.devices.map { dev in
            let isIPhone = dev.deviceType == .continuityCamera || dev.localizedName.localizedCaseInsensitiveContains("iphone")
            return CameraDeviceInfo(
                id: dev.uniqueID,
                name: dev.localizedName,
                isContinuityCamera: isIPhone
            )
        }
        availableDevices = mapped
        if mapped.isEmpty {
            if AVCaptureDevice.authorizationStatus(for: .video) == .denied {
                statusMessage = "Permiso de cámara denegado en Ajustes del Sistema."
            } else {
                statusMessage = "No se detectaron cámaras conectadas."
            }
        } else if selectedDeviceId.isEmpty {
            statusMessage = "Cámara predeterminada lista (\(mapped.count) disponible\(mapped.count == 1 ? "" : "s"))."
        } else if let found = mapped.first(where: { $0.id == selectedDeviceId }) {
            statusMessage = "Seleccionada: \(found.displayLabel)"
        } else {
            statusMessage = "La cámara seleccionada no está conectada; usando predeterminada."
        }
        onStateChange?()
    }

    public func startSession() {
        sessionRequested = true
        let auth = AVCaptureDevice.authorizationStatus(for: .video)
        switch auth {
        case .authorized:
            configureAndRun(deviceId: selectedDeviceId)
        case .notDetermined:
            guard !isRequestingPermission else { return }
            isRequestingPermission = true
            statusMessage = "Solicitando permiso de cámara…"
            onStateChange?()
            Task { @MainActor [weak self] in
                let granted = await Self.requestVideoPermission()
                guard let self else { return }
                self.isRequestingPermission = false
                self.refreshDevices()
                guard self.sessionRequested else {
                    self.cameraActive = false
                    self.statusMessage = "Cámara en espera."
                    self.onStateChange?()
                    return
                }
                if granted {
                    self.configureAndRun(deviceId: self.selectedDeviceId)
                } else {
                    self.cameraActive = false
                    self.statusMessage = "Permiso de cámara denegado en Ajustes del Sistema."
                    self.onStateChange?()
                }
            }
        case .denied, .restricted:
            cameraActive = false
            statusMessage = "Permiso de cámara denegado. Habilítalo en Ajustes del Sistema."
            onStateChange?()
        @unknown default:
            cameraActive = false
            onStateChange?()
        }
    }

    public func stopSession() {
        sessionRequested = false
        cameraActive = false
        let session = captureSession
        frameBufferBox.clear()
        Self.stopRunningOnQueue(sessionQueue, session: session)
        statusMessage = "Cámara en espera."
        onStateChange?()
    }

    public func shutdown() {
        sessionRequested = false
        if let connectObserver {
            NotificationCenter.default.removeObserver(connectObserver)
            self.connectObserver = nil
        }
        if let disconnectObserver {
            NotificationCenter.default.removeObserver(disconnectObserver)
            self.disconnectObserver = nil
        }
        cameraActive = false
        frameBufferBox.clear()
        onStateChange = nil
        let session = captureSession
        Self.shutdownSyncOnQueue(sessionQueue, session: session)
    }

    private func configureAndRun(deviceId: String) {
        let session = captureSession
        let processor = sampleProcessor
        let vQueue = videoDataQueue
        let focusLocked = cameraFocusLocked
        let bufferBox = frameBufferBox

        Task { @MainActor [weak self] in
            let result = await Self.configureAndStartOnQueue(
                self?.sessionQueue ?? DispatchQueue.global(),
                session: session,
                deviceId: deviceId,
                focusLocked: focusLocked,
                frameBufferBox: bufferBox,
                sampleProcessor: processor,
                videoDataQueue: vQueue
            )
            guard let self else { return }
            switch result {
            case let .started(name):
                self.cameraActive = true
                self.statusMessage = "Cámara activa: \(name)"
            case let .failed(message):
                self.cameraActive = false
                self.statusMessage = message
            }
            self.onStateChange?()
        }
    }

    private func makeSampleProcessor() -> CameraFrameSampleProcessor {
        CameraFrameSampleProcessor(
            frameBufferBox: frameBufferBox,
            onAspect: { [weak self] aspect in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if abs(self.videoAspectRatio - aspect) > 0.02 {
                        self.videoAspectRatio = aspect
                        self.onStateChange?()
                    }
                }
            }
        )
    }

    private enum StartResult: Sendable {
        case started(String)
        case failed(String)
    }

    // Explicitly nonisolated so TCC XPC callbacks run without @MainActor executor assertions.
    private nonisolated static func requestVideoPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .video) { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    // Explicitly nonisolated so AVCaptureSession configuration runs safely on sessionQueue.
    private nonisolated static func stopRunningOnQueue(_ queue: DispatchQueue, session: AVCaptureSession) {
        queue.async {
            if session.isRunning {
                session.stopRunning()
            }
        }
    }

    private nonisolated static func shutdownSyncOnQueue(_ queue: DispatchQueue, session: AVCaptureSession) {
        queue.sync {
            for output in session.outputs {
                if let videoOut = output as? AVCaptureVideoDataOutput {
                    videoOut.setSampleBufferDelegate(nil, queue: nil)
                }
            }
            if session.isRunning {
                session.stopRunning()
            }
        }
    }

    private nonisolated static func applyFocusLockOnQueue(
        _ queue: DispatchQueue,
        session: AVCaptureSession,
        locked: Bool
    ) {
        queue.async {
            for input in session.inputs {
                if let deviceInput = input as? AVCaptureDeviceInput {
                    applyFocusMode(to: deviceInput.device, locked: locked)
                }
            }
        }
    }

    private nonisolated static func applyFocusMode(to device: AVCaptureDevice, locked: Bool) {
        let desiredMode: AVCaptureDevice.FocusMode = locked ? .locked : .continuousAutoFocus
        let targetMode: AVCaptureDevice.FocusMode?
        if device.isFocusModeSupported(desiredMode) {
            targetMode = desiredMode
        } else if !locked && device.isFocusModeSupported(.autoFocus) {
            targetMode = .autoFocus
        } else {
            targetMode = nil
        }
        guard let mode = targetMode, device.focusMode != mode else { return }
        do {
            try device.lockForConfiguration()
            device.focusMode = mode
            device.unlockForConfiguration()
        } catch {
            // Device refused configuration lock; ignore safely.
        }
    }

    private nonisolated static func configureAndStartOnQueue(
        _ queue: DispatchQueue,
        session: AVCaptureSession,
        deviceId: String,
        focusLocked: Bool,
        frameBufferBox: CameraFrameBufferBox,
        sampleProcessor: CameraFrameSampleProcessor,
        videoDataQueue: DispatchQueue
    ) async -> StartResult {
        await withCheckedContinuation { continuation in
            queue.async {
                let discovered = AVCaptureDevice.DiscoverySession(
                    deviceTypes: [.builtInWideAngleCamera, .continuityCamera, .external],
                    mediaType: .video,
                    position: .unspecified
                ).devices

                let device: AVCaptureDevice?
                if !deviceId.isEmpty {
                    device = AVCaptureDevice(uniqueID: deviceId)
                        ?? discovered.first(where: { $0.uniqueID == deviceId })
                } else {
                    device = AVCaptureDevice.default(for: .video) ?? discovered.first
                }

                guard let captureDevice = device else {
                    continuation.resume(returning: .failed("No hay ninguna cámara disponible."))
                    return
                }

                let currentInputDevice = session.inputs
                    .compactMap { ($0 as? AVCaptureDeviceInput)?.device }
                    .first
                let isSwitchingDevice = currentInputDevice != nil && currentInputDevice?.uniqueID != captureDevice.uniqueID
                let isContinuityCamera = captureDevice.deviceType == .continuityCamera
                    || captureDevice.localizedName.localizedCaseInsensitiveContains("iphone")

                do {
                    if isSwitchingDevice && session.isRunning {
                        session.stopRunning()
                        frameBufferBox.clear()
                    }

                    let input = try AVCaptureDeviceInput(device: captureDevice)
                    session.beginConfiguration()

                    // Always start from .high before swapping inputs so Continuity Camera (iPhone)
                    // negotiates cleanly with its active CMIOExtension stream.
                    if session.canSetSessionPreset(.high) {
                        session.sessionPreset = .high
                    }

                    for existing in session.inputs {
                        session.removeInput(existing)
                    }
                    for existingOut in session.outputs {
                        if let oldVideoOut = existingOut as? AVCaptureVideoDataOutput {
                            oldVideoOut.setSampleBufferDelegate(nil, queue: nil)
                        }
                        session.removeOutput(existingOut)
                    }

                    guard session.canAddInput(input) else {
                        session.commitConfiguration()
                        continuation.resume(returning: .failed("No se pudo conectar la entrada de \(captureDevice.localizedName)."))
                        return
                    }
                    session.addInput(input)

                    let videoOutput = AVCaptureVideoDataOutput()
                    videoOutput.alwaysDiscardsLateVideoFrames = true
                    // Leave videoSettings empty so Continuity Camera delivers native 420v IOSurface
                    // frames straight to CoreImage on the GPU (avoiding CMIOBaseUnits CPU YUV->BGRA conversion).
                    videoOutput.setSampleBufferDelegate(sampleProcessor, queue: videoDataQueue)
                    guard session.canAddOutput(videoOutput) else {
                        session.commitConfiguration()
                        continuation.resume(returning: .failed("No se pudo iniciar la salida de video de \(captureDevice.localizedName)."))
                        return
                    }
                    session.addOutput(videoOutput)
                    if let conn = videoOutput.connection(with: .video) {
                        conn.isEnabled = true
                    }

                    // Keep .high on iPhone Continuity Camera (forcing .hd1280x720 can stall CMIOExtension
                    // when ContinuityCaptureAgent is streaming 1080p); cap non-Continuity webcams to 720p.
                    if !isContinuityCamera, session.canSetSessionPreset(.hd1280x720) {
                        session.sessionPreset = .hd1280x720
                    }

                    session.commitConfiguration()

                    if !session.isRunning {
                        session.startRunning()
                    }
                    if focusLocked {
                        applyFocusMode(to: captureDevice, locked: true)
                    }
                    continuation.resume(returning: .started(captureDevice.localizedName))
                } catch {
                    if session.isRunning {
                        session.stopRunning()
                    }
                    continuation.resume(returning: .failed("No se pudo abrir la cámara: \(error.localizedDescription)"))
                }
            }
        }
    }

    private func installDeviceObservers() {
        connectObserver = NotificationCenter.default.addObserver(
            forName: AVCaptureDevice.wasConnectedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshDevices()
            }
        }
        disconnectObserver = NotificationCenter.default.addObserver(
            forName: AVCaptureDevice.wasDisconnectedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshDevices()
            }
        }
    }
}

/// Non-isolated AVCaptureVideoDataOutput delegate that forwards pixel buffers to Metal preview.
private final class CameraFrameSampleProcessor: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private var lastAspect: Double = 0
    private let frameBufferBox: CameraFrameBufferBox
    private let onAspect: @Sendable (Double) -> Void

    init(
        frameBufferBox: CameraFrameBufferBox,
        onAspect: @escaping @Sendable (Double) -> Void
    ) {
        self.frameBufferBox = frameBufferBox
        self.onAspect = onAspect
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        if let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) {
            frameBufferBox.update(pixelBuffer: pixelBuffer)
        }

        if let formatDesc = CMSampleBufferGetFormatDescription(sampleBuffer) {
            let dims = CMVideoFormatDescriptionGetDimensions(formatDesc)
            if dims.height > 0 {
                let aspect = Double(dims.width) / Double(dims.height)
                if abs(aspect - lastAspect) > 0.02 {
                    lastAspect = aspect
                    onAspect(aspect)
                }
            }
        }
    }
}
