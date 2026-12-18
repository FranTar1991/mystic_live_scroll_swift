import AppKit
@preconcurrency import AVFoundation
import CoreImage
import MetalKit
import MysticCore
import MysticPlatform
import SwiftUI

/// Shared Metal device, command queue, and CoreImage context reused across all camera viewports.
@MainActor
private final class SharedMetalCameraPipeline {
    static let shared = SharedMetalCameraPipeline()

    let device: MTLDevice?
    let commandQueue: MTLCommandQueue?
    let ciContext: CIContext?
    let srgbColorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    private init() {
        guard let dev = MTLCreateSystemDefaultDevice(),
              let queue = dev.makeCommandQueue() else {
            self.device = nil
            self.commandQueue = nil
            self.ciContext = nil
            return
        }
        self.device = dev
        self.commandQueue = queue
        self.ciContext = CIContext(mtlDevice: dev, options: [
            .workingColorSpace: srgbColorSpace,
            .cacheIntermediates: false
        ])
    }
}

/// Hardware-accelerated Metal + CoreImage camera viewport with live gaming color-grading, mirror & zoom.
struct CameraPreviewView: NSViewRepresentable {
    let session: AVCaptureSession
    let frameBufferBox: CameraFrameBufferBox
    var filterPreset: CameraFilterPreset = .proGaming
    var filterIntensity: Double = 1.0
    var zoom: Double = 1.0
    var mirrored: Bool = true
    var preferredFPS: Int = 24

    func makeNSView(context: Context) -> CameraViewportHostView {
        let view = CameraViewportHostView(session: session, frameBufferBox: frameBufferBox, preferredFPS: preferredFPS)
        view.updatePresentation(
            filterPreset: filterPreset,
            filterIntensity: filterIntensity,
            zoom: zoom,
            mirrored: mirrored,
            preferredFPS: preferredFPS
        )
        return view
    }

    func updateNSView(_ nsView: CameraViewportHostView, context: Context) {
        nsView.updateSessionIfNeeded(session)
        nsView.updatePresentation(
            filterPreset: filterPreset,
            filterIntensity: filterIntensity,
            zoom: zoom,
            mirrored: mirrored,
            preferredFPS: preferredFPS
        )
    }

    static func dismantleNSView(_ nsView: CameraViewportHostView, coordinator: ()) {
        nsView.teardown()
    }

    final class CameraViewportHostView: NSView, MTKViewDelegate {
        private let frameBufferBox: CameraFrameBufferBox
        private var mtkView: MTKView?
        private var commandQueue: MTLCommandQueue?
        private var ciContext: CIContext?
        private var fallbackPreviewLayer: AVCaptureVideoPreviewLayer?
        private let srgbColorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

        private var currentPreset: CameraFilterPreset = .proGaming
        private var currentIntensity: Double = 1.0
        private var currentZoom: CGFloat = 1.0
        private var currentMirrored: Bool = true

        private var lastRenderedSeq: UInt64 = 0
        private var lastPreset: CameraFilterPreset?
        private var lastIntensity: Double = -1
        private var lastZoom: CGFloat = -1
        private var lastMirrored: Bool?
        private var lastDrawableSize: CGSize = .zero

        init(session: AVCaptureSession, frameBufferBox: CameraFrameBufferBox, preferredFPS: Int = 30) {
            self.frameBufferBox = frameBufferBox
            super.init(frame: .zero)
            wantsLayer = true
            layer?.masksToBounds = true
            layer?.backgroundColor = NSColor(calibratedRed: 0.02, green: 0.02, blue: 0.04, alpha: 1).cgColor

            let shared = SharedMetalCameraPipeline.shared
            if let device = shared.device,
               let queue = shared.commandQueue,
               let ctx = shared.ciContext {
                let mtk = MTKView(frame: .zero, device: device)
                mtk.framebufferOnly = false
                mtk.colorPixelFormat = .bgra8Unorm
                mtk.clearColor = MTLClearColor(red: 0.02, green: 0.02, blue: 0.04, alpha: 1.0)
                mtk.preferredFramesPerSecond = max(10, min(30, preferredFPS))
                mtk.enableSetNeedsDisplay = false
                mtk.isPaused = false
                mtk.autoResizeDrawable = true
                mtk.autoresizingMask = [.width, .height]
                mtk.delegate = self

                self.commandQueue = queue
                self.ciContext = ctx
                self.mtkView = mtk
                addSubview(mtk)
            } else {
                let preview = AVCaptureVideoPreviewLayer(session: session)
                preview.videoGravity = .resizeAspectFill
                preview.anchorPoint = CGPoint(x: 0.5, y: 0.5)
                layer?.addSublayer(preview)
                self.fallbackPreviewLayer = preview
            }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            mtkView?.isPaused = (window == nil)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        func teardown() {
            mtkView?.isPaused = true
            mtkView?.delegate = nil
        }

        override func layout() {
            super.layout()
            mtkView?.frame = bounds
            applyFallbackGeometry()
        }

        func updateSessionIfNeeded(_ session: AVCaptureSession) {
            if let fallback = fallbackPreviewLayer, fallback.session !== session {
                fallback.session = session
            }
        }

        func updatePresentation(
            filterPreset: CameraFilterPreset,
            filterIntensity: Double,
            zoom: Double,
            mirrored: Bool,
            preferredFPS: Int = 30
        ) {
            currentPreset = filterPreset
            currentIntensity = max(0.0, min(1.5, filterIntensity))
            currentZoom = CGFloat(max(0.5, min(1.5, zoom)))
            currentMirrored = mirrored
            let clampedFps = max(10, min(30, preferredFPS))
            if let mtkView, mtkView.preferredFramesPerSecond != clampedFps {
                mtkView.preferredFramesPerSecond = clampedFps
            }
            applyFallbackGeometry()
        }

        private func applyFallbackGeometry() {
            guard let fallbackPreviewLayer else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            fallbackPreviewLayer.bounds = bounds
            fallbackPreviewLayer.position = CGPoint(x: bounds.midX, y: bounds.midY)
            let sx = (currentMirrored ? -1.0 : 1.0) * currentZoom
            fallbackPreviewLayer.setAffineTransform(CGAffineTransform(scaleX: sx, y: currentZoom))
            CATransaction.commit()
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
            lastDrawableSize = .zero
        }

        func draw(in view: MTKView) {
            guard let ciContext,
                  let commandQueue else { return }

            let dstSize = view.drawableSize
            guard dstSize.width > 2, dstSize.height > 2 else { return }

            let snap = frameBufferBox.snapshot()
            let seq = snap?.sequence ?? 0

            let stateUnchanged = (seq == lastRenderedSeq)
                && (lastPreset == currentPreset)
                && (abs(lastIntensity - currentIntensity) < 0.005)
                && (abs(lastZoom - currentZoom) < 0.002)
                && (lastMirrored == currentMirrored)
                && (lastDrawableSize == dstSize)
            if stateUnchanged && seq != 0 {
                return
            }

            guard let drawable = view.currentDrawable,
                  let commandBuffer = commandQueue.makeCommandBuffer() else { return }

            let dstRect = CGRect(origin: .zero, size: dstSize)
            let darkBg = CIImage(color: CIColor(red: 0.02, green: 0.02, blue: 0.04, alpha: 1.0)).cropped(to: dstRect)

            let finalImage: CIImage
            if let snap {
                let raw = CIImage(cvImageBuffer: snap.buffer)
                let srcExtent = raw.extent
                if srcExtent.width > 2, srcExtent.height > 2 {
                    let aspectFillScale = max(dstSize.width / srcExtent.width, dstSize.height / srcExtent.height)
                    let totalScale = aspectFillScale * currentZoom
                    let sx = (currentMirrored ? -1.0 : 1.0) * totalScale
                    let sy = totalScale

                    let transform = CGAffineTransform(translationX: -srcExtent.midX, y: -srcExtent.midY)
                        .concatenating(CGAffineTransform(scaleX: sx, y: sy))
                        .concatenating(CGAffineTransform(translationX: dstSize.width * 0.5, y: dstSize.height * 0.5))

                    // Downscale & crop to the actual viewport size BEFORE running multi-pass CoreImage filters.
                    let fitted = raw.transformed(by: transform).cropped(to: dstRect)
                    let graded = CameraFilterRenderer.apply(
                        to: fitted,
                        preset: currentPreset,
                        intensity: currentIntensity
                    )
                    finalImage = graded.composited(over: darkBg).cropped(to: dstRect)
                } else {
                    finalImage = darkBg
                }
            } else {
                finalImage = darkBg
            }

            ciContext.render(
                finalImage,
                to: drawable.texture,
                commandBuffer: commandBuffer,
                bounds: dstRect,
                colorSpace: srgbColorSpace
            )
            commandBuffer.present(drawable)
            commandBuffer.commit()

            lastRenderedSeq = seq
            lastPreset = currentPreset
            lastIntensity = currentIntensity
            lastZoom = currentZoom
            lastMirrored = currentMirrored
            lastDrawableSize = dstSize
        }
    }
}
