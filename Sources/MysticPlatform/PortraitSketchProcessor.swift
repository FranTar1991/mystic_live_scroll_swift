import AppKit
import CoreGraphics
import Foundation
import MysticCore

public struct ProcessedPortraitSketch: @unchecked Sendable {
    public let width: Int
    public let height: Int
    public let sketchImage: CGImage
    public let lineArtImage: CGImage?
    public let anchors: [CGPoint]
    public let isPaidTier: Bool

    public var sketchNSImage: NSImage {
        NSImage(cgImage: sketchImage, size: NSSize(width: width, height: height))
    }

    public var lineArtNSImage: NSImage? {
        lineArtImage.map { NSImage(cgImage: $0, size: NSSize(width: width, height: height)) }
    }
}

/// Offscreen CoreGraphics brush-reveal surface matching `overlay.js`'s circular stroke clip reveal.
public final class ProgressiveRevealCanvas {
    public let width: Int
    public let height: Int
    private let ctx: CGContext

    public init(width: Int, height: Int) {
        self.width = max(1, width)
        self.height = max(1, height)
        let cs = CGColorSpaceCreateDeviceRGB()
        self.ctx = CGContext(
            data: nil,
            width: self.width,
            height: self.height,
            bitsPerComponent: 8,
            bytesPerRow: self.width * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        self.ctx.clear(CGRect(x: 0, y: 0, width: self.width, height: self.height))
    }

    public func stampBrush(source: CGImage, normalizedPoint: CGPoint, radius: CGFloat) -> NSImage? {
        let cx = normalizedPoint.x * CGFloat(width)
        let cy = (1.0 - normalizedPoint.y) * CGFloat(height)
        let brushRect = CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2)

        ctx.saveGState()
        ctx.addEllipse(in: brushRect)
        ctx.clip()
        ctx.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
        ctx.restoreGState()

        return makeNSImage()
    }

    public func blendFull(source: CGImage, alpha: CGFloat = 1.0) -> NSImage? {
        ctx.saveGState()
        ctx.setAlpha(max(0, min(1, alpha)))
        ctx.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
        ctx.restoreGState()
        return makeNSImage()
    }

    private func makeNSImage() -> NSImage? {
        guard let img = ctx.makeImage() else { return nil }
        return NSImage(cgImage: img, size: NSSize(width: width, height: height))
    }
}

public enum PortraitSketchProcessor {
    public static func makeFallbackPortrait(username: String, size: Int = 400) -> CGImage {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: size * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!

        let fSize = CGFloat(size)
        ctx.setFillColor(CGColor(red: 0.94, green: 0.91, blue: 0.86, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: fSize, height: fSize))

        // Soft stylized bust silhouette so fallback sketches still reveal expressive contours
        let paletteIdx = abs(username.hashValue) % 4
        let tintColors: [(CGFloat, CGFloat, CGFloat)] = [
            (0.28, 0.36, 0.56),
            (0.55, 0.30, 0.42),
            (0.24, 0.46, 0.44),
            (0.52, 0.38, 0.22)
        ]
        let (tr, tg, tb) = tintColors[paletteIdx]

        ctx.setFillColor(CGColor(red: tr, green: tg, blue: tb, alpha: 0.88))
        let headRect = CGRect(x: fSize * 0.31, y: fSize * 0.40, width: fSize * 0.38, height: fSize * 0.42)
        ctx.fillEllipse(in: headRect)

        let bodyPath = CGMutablePath()
        bodyPath.addRoundedRect(
            in: CGRect(x: fSize * 0.18, y: fSize * 0.04, width: fSize * 0.64, height: fSize * 0.34),
            cornerWidth: fSize * 0.22,
            cornerHeight: fSize * 0.22
        )
        ctx.addPath(bodyPath)
        ctx.fillPath()

        return ctx.makeImage()!
    }

    public static func process(
        sourceImage: NSImage?,
        username: String,
        category: GiftCategory,
        isSepia: Bool = false,
        dimension: Int = 400
    ) -> ProcessedPortraitSketch {
        let W = max(128, dimension)
        let H = W
        let cgSource: CGImage
        if let nsImg = sourceImage,
           let cg = nsImg.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            cgSource = cg
        } else {
            cgSource = makeFallbackPortrait(username: username, size: W)
        }

        let pixelCount = W * H
        var srcPixels = [UInt8](repeating: 255, count: pixelCount * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        srcPixels.withUnsafeMutableBytes { rawBuf in
            guard let ctx = CGContext(
                data: rawBuf.baseAddress,
                width: W,
                height: H,
                bitsPerComponent: 8,
                bytesPerRow: W * 4,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return }

            ctx.interpolationQuality = .high
            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

            let imgW = CGFloat(max(1, cgSource.width))
            let imgH = CGFloat(max(1, cgSource.height))
            let imgRatio = imgW / imgH
            let targetRatio = CGFloat(W) / CGFloat(H)

            var drawW = CGFloat(W)
            var drawH = CGFloat(H)
            var offX: CGFloat = 0
            var offY: CGFloat = 0
            if imgRatio > targetRatio {
                drawW = CGFloat(H) * imgRatio
                offX = -(drawW - CGFloat(W)) * 0.5
            } else {
                drawH = CGFloat(W) / imgRatio
                let headroomFactor: CGFloat = imgRatio < targetRatio * 0.92 ? 0.72 : 0.5
                offY = -(drawH - CGFloat(H)) * headroomFactor
            }
            ctx.draw(cgSource, in: CGRect(x: offX, y: offY, width: drawW, height: drawH))
        }

        // Unpremultiply + compute luminance
        var rBuf = [Double](repeating: 255, count: pixelCount)
        var gBuf = [Double](repeating: 255, count: pixelCount)
        var bBuf = [Double](repeating: 255, count: pixelCount)
        var lum = [Double](repeating: 255, count: pixelCount)

        for i in 0..<pixelCount {
            let idx = i * 4
            let a = Double(srcPixels[idx + 3])
            let r: Double
            let g: Double
            let b: Double
            if a > 0 && a < 255 {
                let inv = 255.0 / a
                r = min(255, Double(srcPixels[idx]) * inv)
                g = min(255, Double(srcPixels[idx + 1]) * inv)
                b = min(255, Double(srcPixels[idx + 2]) * inv)
            } else {
                r = Double(srcPixels[idx])
                g = Double(srcPixels[idx + 1])
                b = Double(srcPixels[idx + 2])
            }
            rBuf[i] = r
            gBuf[i] = g
            bBuf[i] = b
            lum[i] = 0.299 * r + 0.587 * g + 0.114 * b
        }

        let (lo, hi) = computeAutoLevels(lum: lum, width: W, height: H)
        let invSpan = 255.0 / Double(max(1, hi - lo))
        let levelsMix: Double = (category == .viewer) ? 0.58 : 0.45

        let isPaidTier = category != .viewer && !isSepia

        var outPixels = [UInt8](repeating: 0, count: pixelCount * 4)
        var linePixels = isPaidTier ? [UInt8](repeating: 0, count: pixelCount * 4) : [UInt8]()
        var candidateAnchors: [(pt: CGPoint, weight: Double)] = []
        let anchorStep = max(12, W / 28)

        let fW = Double(W)
        let fH = Double(H)
        let invHalfSpan = 1.0 / max(1.0, min(fW, fH) * 0.5)
        let edgeSeed = Double(abs(username.hashValue) % 628) * 0.01

        for y in 1..<(H - 1) {
            let ny = (Double(y) - fH * 0.5) / (fH * 0.45)
            let sqNy = (Double(y) - fH * 0.5) * invHalfSpan
            for x in 1..<(W - 1) {
                let i = y * W + x
                let idx = i * 4
                let nx = (Double(x) - fW * 0.5) / (fW * 0.45)
                let sqNx = (Double(x) - fW * 0.5) * invHalfSpan
                let radialDist = sqrt(nx * nx + ny * ny)
                let edgeFade = computeSquareCornerFade(nx: sqNx, ny: sqNy, seed: edgeSeed)

                if edgeFade <= 0.015 {
                    continue
                }

                // Auto-leveled base channels
                let r = rBuf[i] * (1.0 - levelsMix) + clampByte((rBuf[i] - Double(lo)) * invSpan) * levelsMix
                let g = gBuf[i] * (1.0 - levelsMix) + clampByte((gBuf[i] - Double(lo)) * invSpan) * levelsMix
                let b = bBuf[i] * (1.0 - levelsMix) + clampByte((bBuf[i] - Double(lo)) * invSpan) * levelsMix
                let lVal = 0.299 * r + 0.587 * g + 0.114 * b

                let gx =
                    -lum[(y - 1) * W + (x - 1)] + lum[(y - 1) * W + (x + 1)] +
                    -2.0 * lum[y * W + (x - 1)] + 2.0 * lum[y * W + (x + 1)] +
                    -lum[(y + 1) * W + (x - 1)] + lum[(y + 1) * W + (x + 1)]
                let gy =
                    -lum[(y - 1) * W + (x - 1)] - 2.0 * lum[(y - 1) * W + x] - lum[(y - 1) * W + (x + 1)] +
                    lum[(y + 1) * W + (x - 1)] + 2.0 * lum[(y + 1) * W + x] + lum[(y + 1) * W + (x + 1)]
                let edge = min(255.0, sqrt(gx * gx + gy * gy) * 0.55)

                let hatch1 = sin(Double(x + y) * 0.65) * 14.0
                let hatch2 = cos((Double(x) - Double(y) * 1.2) * 0.85) * 10.0
                let grain = hatch1 + hatch2

                if isPaidTier {
                    let inkStrength = min(1.0, (edge * 1.35 + max(0.0, 128.0 - lVal) * 0.45) / 215.0)
                    let inkR: Double = category == .superBig ? 96 : (category == .big ? 78 : 66)
                    let inkG: Double = category == .superBig ? 64 : (category == .big ? 54 : 48)
                    let inkB: Double = category == .superBig ? 26 : (category == .big ? 32 : 36)
                    let mix = max(0.0, min(1.0, inkStrength * 0.88))
                    let alpha = clampByte((45.0 + mix * 205.0) * edgeFade, min: 0, max: 238)
                    writePremultipliedPixel(
                        &linePixels,
                        idx: idx,
                        r: 252.0 * (1.0 - mix) + inkR * mix,
                        g: 247.0 * (1.0 - mix) + inkG * mix,
                        b: 236.0 * (1.0 - mix) + inkB * mix,
                        a: alpha
                    )
                }

                if isSepia {
                    // High-Definition Warm Antique Sepia Print (same tonal depth & micro-sharpness as B&W)
                    let tLum = max(0.0, min(1.0, lVal / 255.0))
                    let printTone = ((pow(tLum, 1.30) - 0.44) * 1.28 + 0.44) * 255.0
                    let neighborAvg = (lum[i - 1] + lum[i + 1] + lum[i - W] + lum[i + W]) * 0.25
                    let localSharpness = max(-22.0, min(22.0, (lVal - neighborAvg) * 0.58))
                    let inkLum = clampByte(printTone + localSharpness - edge * 0.24, min: 0, max: 255)
                    let t = inkLum / 255.0
                    let sepR = clampByte(18.0 + pow(t, 0.88) * 237.0, min: 0, max: 255)
                    let sepG = clampByte(10.0 + pow(t, 0.98) * 232.0, min: 0, max: 255)
                    let sepB = clampByte(5.0 + pow(t, 1.18) * 212.0, min: 0, max: 255)
                    writePremultipliedPixel(
                        &outPixels,
                        idx: idx,
                        r: sepR,
                        g: sepG,
                        b: sepB,
                        a: edgeFade * 255.0
                    )
                } else {
                    switch category {
                    case .viewer:
                        // Crisp High-Definition Printer-Quality B&W (deep 0 blacks, smooth tonal gradient)
                        let tLum = max(0.0, min(1.0, lVal / 255.0))
                        let printTone = ((pow(tLum, 1.32) - 0.45) * 1.28 + 0.45) * 255.0
                        let neighborAvg = (lum[i - 1] + lum[i + 1] + lum[i - W] + lum[i + W]) * 0.25
                        let localSharpness = max(-22.0, min(22.0, (lVal - neighborAvg) * 0.55))
                        let inkVal = clampByte(printTone + localSharpness - edge * 0.22, min: 0, max: 255)
                        let printAlpha = edgeFade * 255.0
                        writePremultipliedPixel(&outPixels, idx: idx, r: inkVal, g: inkVal, b: inkVal, a: printAlpha)

                    case .small:
                        let (vr, vg, vb) = boostColorVibrance(r: r, g: g, b: b, lum: lVal, satBoost: 1.66, contrastMult: 1.12)
                        let bloom = sin(Double(x) * 0.045) * cos(Double(y) * 0.045) * 5.0
                        let cr = clampByte(vr + bloom + grain * 0.34 - edge * 0.56, min: 16, max: 254)
                        let cg = clampByte(vg + bloom * 0.6 + grain * 0.34 - edge * 0.56, min: 14, max: 252)
                        let cb = clampByte(vb - bloom * 0.3 + grain * 0.34 - edge * 0.56, min: 12, max: 250)
                        writePremultipliedPixel(
                            &outPixels,
                            idx: idx,
                            r: 252.0 * (1.0 - edgeFade) + cr * edgeFade,
                            g: 247.0 * (1.0 - edgeFade) + cg * edgeFade,
                            b: 238.0 * (1.0 - edgeFade) + cb * edgeFade,
                            a: 248.0 * edgeFade
                        )

                    case .medium:
                        let (vr, vg, vb) = boostColorVibrance(r: r, g: g, b: b, lum: lVal, satBoost: 1.82, contrastMult: 1.16)
                        let rimGlow = max(0.0, 1.0 - abs(radialDist - 0.88) * 3.8) * 16.0
                        let fineHatch = sin((Double(x) * 1.15 + Double(y) * 0.85) * 0.55) * 5.5
                        let cr = clampByte(vr + 4.0 + rimGlow + fineHatch - edge * 0.56, min: 14, max: 255)
                        let cg = clampByte(vg + 2.0 + rimGlow * 0.72 + fineHatch - edge * 0.56, min: 12, max: 253)
                        let cb = clampByte(vb + rimGlow * 0.28 + fineHatch - edge * 0.56, min: 12, max: 252)
                        writePremultipliedPixel(
                            &outPixels,
                            idx: idx,
                            r: 253.0 * (1.0 - edgeFade) + cr * edgeFade,
                            g: 249.0 * (1.0 - edgeFade) + cg * edgeFade,
                            b: 241.0 * (1.0 - edgeFade) + cb * edgeFade,
                            a: 250.0 * edgeFade
                        )

                    case .big:
                        let (vr, vg, vb) = boostColorVibrance(r: r, g: g, b: b, lum: lVal, satBoost: 1.94, contrastMult: 1.20)
                        let brushTex = sin(Double(x) * 0.45 + Double(y) * 0.25) * 4.5 + cos(Double(x) * 0.2 - Double(y) * 0.5) * 3.5
                        let goldRim = max(0.0, 1.0 - abs(radialDist - 0.86) * 3.2) * 30.0
                        let isGoldFleck = edge > 96.0 && lVal > 150.0 && ((x * 7 + y * 13) % 11 == 0)
                        var cr = vr + 6.0 + goldRim + brushTex - edge * 0.5
                        var cg = vg + 3.0 + goldRim * 0.78 + brushTex - edge * 0.5
                        var cb = vb - 2.0 + goldRim * 0.14 + brushTex - edge * 0.5
                        if isGoldFleck { cr = 252; cg = 216; cb = 88 }
                        writePremultipliedPixel(
                            &outPixels,
                            idx: idx,
                            r: 254.0 * (1.0 - edgeFade) + clampByte(cr, min: 12, max: 255) * edgeFade,
                            g: 250.0 * (1.0 - edgeFade) + clampByte(cg, min: 10, max: 254) * edgeFade,
                            b: 240.0 * (1.0 - edgeFade) + clampByte(cb, min: 10, max: 252) * edgeFade,
                            a: 252.0 * edgeFade
                        )

                    case .superBig:
                        let (vr, vg, vb) = boostColorVibrance(r: r, g: g, b: b, lum: lVal, satBoost: 2.04, contrastMult: 1.24)
                        let oilStroke = sin(Double(x) * 0.35 + cos(Double(y) * 0.12) * 2.2) * 4.5
                        let royalHalo = max(0.0, 1.0 - abs(radialDist - 0.85) * 2.9) * 40.0
                        let highlightGold = lVal > 192.0 ? (lVal - 192.0) * 0.34 : 0.0
                        let isGoldLeaf = edge > 84.0 && lVal > 142.0 && ((x * 11 + y * 17) % 9 == 0)
                        var cr = vr + 8.0 + royalHalo + highlightGold + oilStroke - edge * 0.46
                        var cg = vg + 4.0 + royalHalo * 0.82 + highlightGold * 0.8 + oilStroke - edge * 0.46
                        var cb = vb - 3.0 + royalHalo * 0.16 + oilStroke - edge * 0.46
                        if isGoldLeaf { cr = 253; cg = 224; cb = 96 }
                        writePremultipliedPixel(
                            &outPixels,
                            idx: idx,
                            r: 255.0 * (1.0 - edgeFade) + clampByte(cr, min: 10, max: 255) * edgeFade,
                            g: 252.0 * (1.0 - edgeFade) + clampByte(cg, min: 10, max: 254) * edgeFade,
                            b: 242.0 * (1.0 - edgeFade) + clampByte(cb, min: 9, max: 250) * edgeFade,
                            a: 255.0 * edgeFade
                        )
                    }
                }

                if x % anchorStep == 0 && y % anchorStep == 0 && edgeFade > 0.35 && (edge > 34.0 || lVal < 148.0) {
                    candidateAnchors.append((CGPoint(x: Double(x) / fW, y: Double(y) / fH), edge + (255.0 - lVal)))
                }
            }
        }

        let sketchImg = makeCGImage(from: outPixels, width: W, height: H, colorSpace: colorSpace)
        let lineImg = isPaidTier ? makeCGImage(from: linePixels, width: W, height: H, colorSpace: colorSpace) : nil
        let orderedAnchors = buildChoreographedAnchors(from: candidateAnchors)

        return ProcessedPortraitSketch(
            width: W,
            height: H,
            sketchImage: sketchImg,
            lineArtImage: lineImg,
            anchors: orderedAnchors,
            isPaidTier: isPaidTier
        )
    }

    // MARK: - Private helpers

    private static func computeSquareCornerFade(nx: Double, ny: Double, seed: Double) -> Double {
        let absX = abs(nx)
        let absY = abs(ny)
        let boxDist = max(absX, absY)
        if boxDist >= 1.0 { return 0.0 }

        // Soft Gaussian-like outer border taper so no pixel hits a hard edge
        var borderFade = 1.0
        if boxDist > 0.88 {
            let u = (boxDist - 0.88) / 0.12
            borderFade = (1.0 - u * u) * exp(-2.2 * u * u)
        }

        // Smooth squircle (p = 3.2) with gentle organic brush feather from overlay-sketch-engine.js
        let squircleDist = pow(pow(absX, 3.2) + pow(absY, 3.2), 1.0 / 3.2)
        let theta = atan2(ny, nx)
        let angularWave =
            sin(theta * 2.0 + 0.6 + seed) * 0.022 +
            sin(theta * 3.0 + 1.1 - seed * 0.8) * 0.026 +
            cos(theta * 5.0 - 1.3 + seed * 1.3) * 0.016
        let spatialWave =
            sin(nx * 5.2 + ny * 3.8 + seed) * 0.014 +
            cos(nx * 7.4 - ny * 6.1 - seed * 0.7) * 0.010
        let d = squircleDist + angularWave + spatialWave

        var shapeFade = 1.0
        if d > 0.74 {
            let c = min(1.0, (d - 0.74) / 0.32)
            shapeFade = pow(0.5 * (1.0 + cos(.pi * c)), 1.2)
        }
        return max(0.0, min(1.0, borderFade * shapeFade))
    }

    private static func boostColorVibrance(
        r: Double,
        g: Double,
        b: Double,
        lum: Double,
        satBoost: Double,
        contrastMult: Double
    ) -> (Double, Double, Double) {
        let sr = lum + (r - lum) * satBoost
        let sg = lum + (g - lum) * satBoost
        let sb = lum + (b - lum) * satBoost
        return (
            (sr - 128.0) * contrastMult + 128.0,
            (sg - 128.0) * contrastMult + 128.0,
            (sb - 128.0) * contrastMult + 128.0
        )
    }

    private static func computeAutoLevels(lum: [Double], width W: Int, height H: Int) -> (Int, Int) {
        var hist = [Int](repeating: 0, count: 256)
        var total = 0
        for y in stride(from: 2, to: H - 2, by: 2) {
            let ny = (Double(y) - Double(H) * 0.5) / (Double(H) * 0.45)
            for x in stride(from: 2, to: W - 2, by: 2) {
                let nx = (Double(x) - Double(W) * 0.5) / (Double(W) * 0.45)
                if nx * nx + ny * ny > 1.0 { continue }
                let bin = max(0, min(255, Int(lum[y * W + x].rounded())))
                hist[bin] += 1
                total += 1
            }
        }
        guard total >= 64 else { return (0, 255) }
        let loTarget = Double(total) * 0.025
        let hiTarget = Double(total) * 0.975
        var acc = 0.0
        var lo = 0
        var hi = 255
        for i in 0..<256 {
            acc += Double(hist[i])
            if acc >= loTarget {
                lo = i
                break
            }
        }
        acc = 0.0
        for i in 0..<256 {
            acc += Double(hist[i])
            if acc >= hiTarget {
                hi = i
                break
            }
        }
        if hi - lo < 48 { return (0, 255) }
        return (lo, hi)
    }

    private static func writePremultipliedPixel(_ buf: inout [UInt8], idx: Int, r: Double, g: Double, b: Double, a: Double) {
        let clampedA = UInt8(max(0, min(255, Int(a.rounded()))))
        let alphaFactor = Double(clampedA) / 255.0
        buf[idx] = UInt8(max(0, min(255, Int((r * alphaFactor).rounded()))))
        buf[idx + 1] = UInt8(max(0, min(255, Int((g * alphaFactor).rounded()))))
        buf[idx + 2] = UInt8(max(0, min(255, Int((b * alphaFactor).rounded()))))
        buf[idx + 3] = clampedA
    }

    private static func clampByte(_ val: Double, min lo: Double = 0, max hi: Double = 255) -> Double {
        if val < lo { return lo }
        if val > hi { return hi }
        return val
    }

    private static func makeCGImage(from pixels: [UInt8], width: Int, height: Int, colorSpace: CGColorSpace) -> CGImage {
        let data = Data(pixels) as CFData
        let provider = CGDataProvider(data: data)!
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )!
    }

    private static func buildChoreographedAnchors(from raw: [(pt: CGPoint, weight: Double)]) -> [CGPoint] {
        guard !raw.isEmpty else {
            return [
                CGPoint(x: 0.35, y: 0.35),
                CGPoint(x: 0.65, y: 0.35),
                CGPoint(x: 0.50, y: 0.52),
                CGPoint(x: 0.42, y: 0.68),
                CGPoint(x: 0.58, y: 0.68)
            ]
        }
        // Nearest-neighbor path starting from top-center eye region for natural sketching motion
        var remaining = raw.sorted { $0.weight > $1.weight }.prefix(140).map { $0.pt }
        var path: [CGPoint] = []
        var current = remaining.removeFirst()
        path.append(current)
        while !remaining.isEmpty {
            var bestIdx = 0
            var bestDist = Double.infinity
            for (idx, pt) in remaining.enumerated() {
                let dx = pt.x - current.x
                let dy = pt.y - current.y
                let d = dx * dx + dy * dy
                if d < bestDist {
                    bestDist = d
                    bestIdx = idx
                }
            }
            current = remaining.remove(at: bestIdx)
            path.append(current)
        }
        return path
    }
}
