@preconcurrency import CoreImage
import CoreImage.CIFilterBuiltins
import CoreVideo
import Foundation
import MysticCore

/// Thread-safe latest-frame carrier shared between AVFoundation capture and Metal preview views.
public final class CameraFrameBufferBox: @unchecked Sendable {
    private let lock = NSLock()
    private var latestBuffer: CVPixelBuffer?
    private var sequence: UInt64 = 0

    public init() {}

    public func update(pixelBuffer: CVPixelBuffer) {
        lock.lock()
        latestBuffer = pixelBuffer
        sequence &+= 1
        lock.unlock()
    }

    public func snapshot() -> (buffer: CVPixelBuffer, sequence: UInt64)? {
        lock.lock()
        defer { lock.unlock() }
        guard let latestBuffer else { return nil }
        return (latestBuffer, sequence)
    }

    public func clear() {
        lock.lock()
        latestBuffer = nil
        sequence &+= 1
        lock.unlock()
    }
}

/// GPU CoreImage filter pipeline that turns flat/opaque webcam feeds into crisp, luminous gaming streams.
public enum CameraFilterRenderer {
    public static func apply(
        to image: CIImage,
        preset: CameraFilterPreset,
        intensity: Double
    ) -> CIImage {
        let strength = Float(max(0.0, min(1.5, intensity)))
        guard preset != .natural, strength > 0.01 else {
            return image
        }

        var current = image
        let extent = image.extent

        switch preset {
        case .proGaming:
            current = applyExposure(current, ev: 0.22 * strength)
            current = applyHighlightShadow(current, shadow: 0.22 * strength, highlight: 1.0 - 0.12 * min(1.2, strength))
            current = applyColorControls(
                current,
                contrast: 1.0 + 0.16 * strength,
                saturation: 1.0 + 0.18 * strength,
                brightness: 0.02 * strength
            )
            current = applyVibrance(current, amount: 0.30 * strength)
            current = applySharpen(current, sharpness: 0.42 * strength, radius: 1.6)
            current = applyVignette(current, extent: extent, intensity: 0.22 * min(1.2, strength), radius: 1.45)

        case .cyberNeon:
            current = applyExposure(current, ev: 0.20 * strength)
            current = applyHighlightShadow(current, shadow: 0.18 * strength, highlight: 1.0 - 0.10 * min(1.2, strength))
            current = applyColorControls(
                current,
                contrast: 1.0 + 0.20 * strength,
                saturation: 1.0 + 0.26 * strength,
                brightness: 0.015 * strength
            )
            current = applyVibrance(current, amount: 0.38 * strength)
            current = applyCyberCoolTint(current, strength: strength)
            current = applySharpen(current, sharpness: 0.48 * strength, radius: 1.6)
            current = applyVignette(current, extent: extent, intensity: 0.32 * min(1.2, strength), radius: 1.35)

        case .studioCrisp:
            current = applyExposure(current, ev: 0.26 * strength)
            current = applyHighlightShadow(current, shadow: 0.26 * strength, highlight: 1.0 - 0.08 * min(1.2, strength))
            current = applyColorControls(
                current,
                contrast: 1.0 + 0.12 * strength,
                saturation: 1.0 + 0.10 * strength,
                brightness: 0.025 * strength
            )
            current = applyVibrance(current, amount: 0.18 * strength)
            current = applySharpen(current, sharpness: 0.45 * strength, radius: 1.5)

        case .natural:
            break
        }

        return current.cropped(to: extent)
    }

    private static func applyExposure(_ input: CIImage, ev: Float) -> CIImage {
        let f = CIFilter.exposureAdjust()
        f.inputImage = input
        f.ev = ev
        return f.outputImage ?? input
    }

    private static func applyHighlightShadow(_ input: CIImage, shadow: Float, highlight: Float) -> CIImage {
        let f = CIFilter.highlightShadowAdjust()
        f.inputImage = input
        f.shadowAmount = shadow
        f.highlightAmount = highlight
        return f.outputImage ?? input
    }

    private static func applyColorControls(_ input: CIImage, contrast: Float, saturation: Float, brightness: Float) -> CIImage {
        let f = CIFilter.colorControls()
        f.inputImage = input
        f.contrast = contrast
        f.saturation = saturation
        f.brightness = brightness
        return f.outputImage ?? input
    }

    private static func applyVibrance(_ input: CIImage, amount: Float) -> CIImage {
        let f = CIFilter.vibrance()
        f.inputImage = input
        f.amount = amount
        return f.outputImage ?? input
    }

    private static func applyCyberCoolTint(_ input: CIImage, strength: Float) -> CIImage {
        let f = CIFilter.temperatureAndTint()
        f.inputImage = input
        f.neutral = CIVector(x: 6500, y: 0)
        f.targetNeutral = CIVector(x: CGFloat(6500 + 420 * min(1.3, strength)), y: CGFloat(-6 * min(1.3, strength)))
        return f.outputImage ?? input
    }

    private static func applySharpen(_ input: CIImage, sharpness: Float, radius: Float) -> CIImage {
        let f = CIFilter.sharpenLuminance()
        f.inputImage = input
        f.sharpness = sharpness
        f.radius = radius
        return f.outputImage ?? input
    }

    private static func applyVignette(_ input: CIImage, extent: CGRect, intensity: Float, radius: Float) -> CIImage {
        let f = CIFilter.vignette()
        f.inputImage = input
        f.intensity = intensity
        f.radius = Float(max(extent.width, extent.height)) * 0.48 * radius
        return f.outputImage ?? input
    }
}
