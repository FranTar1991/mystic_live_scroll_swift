import AppKit
import CoreGraphics
import Foundation
import MysticCore

public final class PlotterPageCanvasRenderer {
    public let width: Int
    public let height: Int

    public private(set) var placedBoxes: [PlotterRect] = []
    public private(set) var currentPageImage: CGImage
    public private(set) var previousPageImage: CGImage?

    private let colorSpace = CGColorSpaceCreateDeviceRGB()
    private let pageCtx: CGContext

    public init(
        width: Int = Int(PlotterDomain.canvasWidth),
        height: Int = Int(PlotterDomain.canvasHeight)
    ) {
        self.width = width
        self.height = height
        self.pageCtx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        Self.paintFreshParchment(in: pageCtx, width: width, height: height)
        self.currentPageImage = pageCtx.makeImage()!
    }

    public func advanceToFreshPage() {
        previousPageImage = pageCtx.makeImage()
        placedBoxes.removeAll()
        Self.paintFreshParchment(in: pageCtx, width: width, height: height)
        currentPageImage = pageCtx.makeImage()!
    }

    public func allocateSlot(for job: PlotterJob) -> PlotterRect {
        let (targetW, targetH): (Double, Double)
        switch job.layoutTier {
        case .page:
            targetW = PlotterDomain.pageGiftSize
            targetH = PlotterDomain.pageGiftSize
        case .big:
            targetW = PlotterDomain.vipWidth
            targetH = PlotterDomain.vipHeight
        case .small:
            let preset = PlotterDomain.normalSizePresets.randomElement() ?? PlotterDomain.normalSizePresets[1]
            targetW = preset.w
            targetH = preset.h
        }

        // Only >30 coin Legends force their own dedicated sheet; everything else packs onto the current sheet if it fits
        if job.layoutTier == .page {
            if !placedBoxes.isEmpty {
                advanceToFreshPage()
            }
            let x = (Double(width) - targetW) * 0.5
            let y = (Double(height) - targetH) * 0.5
            let rect = PlotterRect(x: x, y: y, w: targetW, h: targetH)
            placedBoxes.append(rect)
            return rect
        }

        if let spot = PlotterDomain.pickRandomClearSpot(placedBoxes: placedBoxes, width: targetW, height: targetH) {
            placedBoxes.append(spot)
            return spot
        }

        advanceToFreshPage()
        let fallback = PlotterDomain.pickRandomClearSpot(placedBoxes: placedBoxes, width: targetW, height: targetH)
            ?? PlotterRect(x: (Double(width) - targetW) * 0.5, y: PlotterDomain.pageTopY + 40, w: targetW, h: targetH)
        placedBoxes.append(fallback)
        return fallback
    }

    /// Renders a portrait card incrementally onto the active sheet (`progress: 0...1`)
    /// with category frame, 4:30 clock corner gift icon, `@username`, and optional stamp.
    public func drawCard(
        in rect: PlotterRect,
        portraitImage: CGImage,
        giftImage: CGImage?,
        job: PlotterJob,
        progress: Double,
        stampVisible: Bool = false,
        language: String = "es"
    ) {
        let p = max(0.0, min(1.0, progress))
        // CoreGraphics has bottom-left origin; flip Y to match top-down coordinates
        let cgY = Double(height) - rect.y - rect.h
        let cardRect = CGRect(x: rect.x, y: cgY, width: rect.w, height: rect.h)

        pageCtx.saveGState()
        defer { pageCtx.restoreGState() }

        // Clear card backing cleanly so redraws at increasing `progress` never accumulate alpha
        pageCtx.setFillColor(CGColor(red: 0.975, green: 0.955, blue: 0.905, alpha: 1))
        pageCtx.fill(cardRect.insetBy(dx: -4, dy: -4))

        // Border frame
        let borderColor = frameCGColor(for: job)
        pageCtx.setStrokeColor(borderColor)
        pageCtx.setLineWidth(job.isVip ? 7 : 4.5)
        pageCtx.stroke(cardRect.insetBy(dx: 4, dy: 4))

        // Portrait inside upper area (leaving room cleanly at bottom for @handle & thanks)
        let portraitSize = rect.w * 0.68
        let pX = rect.x + (rect.w - portraitSize) * 0.5
        let pY = cgY + rect.h - portraitSize - rect.h * 0.08
        let portraitRect = CGRect(x: pX, y: pY, width: portraitSize, height: portraitSize)

        let revealRect = CGRect(
            x: portraitRect.minX,
            y: portraitRect.maxY - portraitRect.height * p,
            width: portraitRect.width,
            height: portraitRect.height * p
        )

        // Crisp image draw inside elliptical clip masked progressively top-to-bottom
        pageCtx.saveGState()
        pageCtx.addEllipse(in: portraitRect)
        pageCtx.clip()
        pageCtx.clip(to: revealRect)
        pageCtx.draw(portraitImage, in: portraitRect)
        pageCtx.restoreGState()

        // Portrait ring
        pageCtx.setStrokeColor(borderColor)
        pageCtx.setLineWidth(job.isVip ? 5.5 : 3.5)
        pageCtx.strokeEllipse(in: portraitRect)

        // 4:30 clock corner Gift badge (only for gifters, overlapping bottom-right of portrait)
        if job.isGifter && p > 0.25 {
            let radius = portraitSize * 0.5
            let angle = Double.pi / 4.0
            let badgeSize = max(44.0, portraitSize * 0.26)
            let bx = portraitRect.midX + radius * cos(angle) - badgeSize * 0.5
            let by = portraitRect.midY - radius * sin(angle) - badgeSize * 0.5
            let badgeRect = CGRect(x: bx, y: by, width: badgeSize, height: badgeSize)

            pageCtx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.96))
            pageCtx.fillEllipse(in: badgeRect)
            pageCtx.setStrokeColor(borderColor)
            pageCtx.setLineWidth(3.0)
            pageCtx.strokeEllipse(in: badgeRect)

            if let gImg = giftImage {
                pageCtx.saveGState()
                pageCtx.addEllipse(in: badgeRect.insetBy(dx: 4, dy: 4))
                pageCtx.clip()
                pageCtx.draw(gImg, in: badgeRect.insetBy(dx: 4, dy: 4))
                pageCtx.restoreGState()
            }
        }

        // @username below portrait (never overlapped by laser head since head lifts)
        if p > 0.65 {
            let labelY = cgY + rect.h * 0.10
            let fontSize = max(20.0, rect.w * 0.085)
            drawCenteredText(
                "@\(job.uniqueId)",
                centerX: rect.x + rect.w * 0.5,
                y: labelY,
                fontSize: fontSize,
                color: NSColor(red: 0.12, green: 0.10, blue: 0.09, alpha: 1)
            )
            if job.isGifter {
                let thanks = PlotterDomain.thanksLine(for: job.category, handle: job.uniqueId, language: language)
                drawCenteredText(
                    thanks,
                    centerX: rect.x + rect.w * 0.5,
                    y: labelY - fontSize * 0.95,
                    fontSize: max(14.0, fontSize * 0.58),
                    color: NSColor(cgColor: borderColor) ?? .systemPink
                )
            }
        }

        // Category Stamp (for gifters when stamp descends)
        if stampVisible && job.isGifter {
            let spec = PlotterDomain.stampSpec(for: job.category, language: language)
            let stampW = rect.w * 0.44
            let stampH = max(36.0, rect.h * 0.12)
            let sx = rect.x + rect.w * 0.06
            let sy = cgY + rect.h - stampH - rect.h * 0.06
            let stampRect = CGRect(x: sx, y: sy, width: stampW, height: stampH)

            pageCtx.setFillColor(borderColor)
            pageCtx.fill(stampRect)
            pageCtx.setStrokeColor(CGColor(red: 0.99, green: 0.88, blue: 0.28, alpha: 1))
            pageCtx.setLineWidth(3.0)
            pageCtx.stroke(stampRect)

            drawCenteredText(
                "\(spec.icon) \(spec.label)",
                centerX: stampRect.midX,
                y: stampRect.minY + stampH * 0.26,
                fontSize: max(16.0, stampH * 0.48),
                color: .white
            )
        }

        currentPageImage = pageCtx.makeImage()!
    }

    // MARK: - Private

    private static func paintFreshParchment(in ctx: CGContext, width: Int, height: Int) {
        ctx.setFillColor(CGColor(red: 0.975, green: 0.955, blue: 0.905, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

        // Subtle plotter sheet border margin
        ctx.setStrokeColor(CGColor(red: 0.82, green: 0.78, blue: 0.70, alpha: 0.65))
        ctx.setLineWidth(3)
        ctx.stroke(CGRect(x: 18, y: 18, width: width - 36, height: height - 36))
    }

    private func frameCGColor(for job: PlotterJob) -> CGColor {
        if !job.isGifter {
            return CGColor(red: 0.15, green: 0.13, blue: 0.11, alpha: 1)
        }
        switch job.category {
        case .viewer:
            return CGColor(red: 0.15, green: 0.13, blue: 0.11, alpha: 1)
        case .small:
            return CGColor(red: 0.02, green: 0.71, blue: 0.83, alpha: 1)
        case .medium:
            return CGColor(red: 0.95, green: 0.25, blue: 0.37, alpha: 1)
        case .big:
            return CGColor(red: 0.66, green: 0.33, blue: 0.97, alpha: 1)
        case .superBig:
            return CGColor(red: 0.26, green: 0.22, blue: 0.79, alpha: 1)
        }
    }

    private func drawCenteredText(_ text: String, centerX: CGFloat, y: CGFloat, fontSize: CGFloat, color: NSColor) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.boldSystemFont(ofSize: fontSize),
            .foregroundColor: color
        ]
        let str = NSAttributedString(string: text, attributes: attrs)
        let size = str.size()
        let drawPoint = CGPoint(x: centerX - size.width * 0.5, y: y)

        NSGraphicsContext.saveGraphicsState()
        let nsCtx = NSGraphicsContext(cgContext: pageCtx, flipped: false)
        NSGraphicsContext.current = nsCtx
        str.draw(at: drawPoint)
        NSGraphicsContext.restoreGraphicsState()
    }
}
