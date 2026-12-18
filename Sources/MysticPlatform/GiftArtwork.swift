import AppKit
import CoreGraphics
import Foundation

/// Vector CoreGraphics gift artwork matching the original `control.js` SVG gift catalog
/// when a TikTok CDN `giftPictureUrl` is not supplied (e.g., Simulator or fallback).
public enum GiftArtwork {
    public static func image(forGiftName rawName: String?, isTop3Reward: Bool = false, rewardRank: Int? = nil) -> NSImage {
        let cg = cgImage(forGiftName: rawName, isTop3Reward: isTop3Reward, rewardRank: rewardRank)
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }

    public static func cgImage(forGiftName rawName: String?, isTop3Reward: Bool = false, rewardRank: Int? = nil) -> CGImage {
        let size = 120
        let cs = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: size * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))

        // Flip to top-down coordinates so shapes read cleanly like SVG 0..120
        ctx.translateBy(x: 0, y: CGFloat(size))
        ctx.scaleBy(x: 1, y: -1)

        if let rank = rewardRank, rank >= 1 {
            if rank <= 3 {
                drawRankTrophy(rank: rank, in: ctx)
            } else {
                drawRankMedal(rank: rank, in: ctx)
            }
            return ctx.makeImage()!
        }

        if isTop3Reward {
            drawRankTrophy(rank: 1, in: ctx)
            return ctx.makeImage()!
        }

        let name = (rawName ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if name.contains("rose") || name.contains("rosa") {
            drawRose(in: ctx)
        } else if name.contains("doughnut") || name.contains("donut") || name.contains("dona") {
            drawDoughnut(in: ctx)
        } else if name.contains("heart") || name.contains("corazon") || name.contains("dino") {
            drawHeart(in: ctx)
        } else if name.contains("perfume") {
            drawPerfume(in: ctx)
        } else if name.contains("crane") || name.contains("cisne") {
            drawPaperCrane(in: ctx)
        } else if name.contains("sunglasses") || name.contains("gafas") || name.contains("lentes") {
            drawSunglasses(in: ctx)
        } else if name.contains("corgi") || name.contains("perro") {
            drawCorgi(in: ctx)
        } else if name.contains("money") || name.contains("dinero") {
            drawMoneyGun(in: ctx)
        } else if name.contains("galaxy") || name.contains("galaxia") {
            drawGalaxy(in: ctx)
        } else if name.contains("crown") || name.contains("corona") || name.contains("legend") {
            drawCrown(in: ctx)
        } else if name.contains("confetti") {
            drawConfetti(in: ctx)
        } else if rewardRank != nil {
            drawCrown(in: ctx)
        } else {
            drawGiftBox(in: ctx)
        }

        return ctx.makeImage()!
    }

    private static func drawRose(in ctx: CGContext) {
        // Stem
        ctx.setStrokeColor(CGColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1))
        ctx.setLineWidth(6)
        ctx.setLineCap(.round)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 60, y: 66))
        ctx.addCurve(to: CGPoint(x: 54, y: 112), control1: CGPoint(x: 60, y: 88), control2: CGPoint(x: 58, y: 102))
        ctx.strokePath()

        // Leaves
        ctx.setFillColor(CGColor(red: 0.13, green: 0.77, blue: 0.37, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.08, green: 0.33, blue: 0.18, alpha: 1))
        ctx.setLineWidth(2.5)
        ctx.fillEllipse(in: CGRect(x: 36, y: 72, width: 22, height: 14))
        ctx.strokeEllipse(in: CGRect(x: 36, y: 72, width: 22, height: 14))
        ctx.fillEllipse(in: CGRect(x: 60, y: 76, width: 22, height: 14))
        ctx.strokeEllipse(in: CGRect(x: 60, y: 76, width: 22, height: 14))

        // Outer rose bloom
        ctx.setFillColor(CGColor(red: 0.88, green: 0.11, blue: 0.28, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.53, green: 0.07, blue: 0.22, alpha: 1))
        ctx.setLineWidth(3)
        ctx.fillEllipse(in: CGRect(x: 35, y: 21, width: 50, height: 50))
        ctx.strokeEllipse(in: CGRect(x: 35, y: 21, width: 50, height: 50))

        // Mid petal cup
        ctx.setFillColor(CGColor(red: 0.96, green: 0.25, blue: 0.37, alpha: 1))
        ctx.setLineWidth(2.5)
        ctx.fillEllipse(in: CGRect(x: 44, y: 28, width: 32, height: 30))
        ctx.strokeEllipse(in: CGRect(x: 44, y: 28, width: 32, height: 30))

        // Inner swirl bud
        ctx.setFillColor(CGColor(red: 0.99, green: 0.64, blue: 0.69, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.62, green: 0.07, blue: 0.22, alpha: 1))
        ctx.setLineWidth(2)
        ctx.fillEllipse(in: CGRect(x: 52, y: 36, width: 16, height: 15))
        ctx.strokeEllipse(in: CGRect(x: 52, y: 36, width: 16, height: 15))
    }

    private static func drawHeart(in ctx: CGContext) {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 60, y: 100))
        p.addCurve(to: CGPoint(x: 32, y: 32), control1: CGPoint(x: 24, y: 76), control2: CGPoint(x: 16, y: 48))
        p.addCurve(to: CGPoint(x: 60, y: 38), control1: CGPoint(x: 44, y: 20), control2: CGPoint(x: 56, y: 28))
        p.addCurve(to: CGPoint(x: 88, y: 32), control1: CGPoint(x: 64, y: 28), control2: CGPoint(x: 76, y: 20))
        p.addCurve(to: CGPoint(x: 60, y: 100), control1: CGPoint(x: 104, y: 48), control2: CGPoint(x: 96, y: 76))
        p.closeSubpath()

        ctx.setFillColor(CGColor(red: 0.93, green: 0.28, blue: 0.60, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.62, green: 0.09, blue: 0.30, alpha: 1))
        ctx.setLineWidth(4)
        ctx.addPath(p)
        ctx.drawPath(using: .fillStroke)

        ctx.setFillColor(CGColor(red: 0.98, green: 0.81, blue: 0.91, alpha: 0.85))
        ctx.fillEllipse(in: CGRect(x: 36, y: 38, width: 12, height: 12))

        // Sparkle accent
        ctx.setFillColor(CGColor(red: 0.98, green: 0.75, blue: 0.14, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: 80, y: 24, width: 12, height: 12))
    }

    private static func drawDoughnut(in ctx: CGContext) {
        ctx.setFillColor(CGColor(red: 0.85, green: 0.47, blue: 0.02, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.47, green: 0.21, blue: 0.06, alpha: 1))
        ctx.setLineWidth(4)
        ctx.fillEllipse(in: CGRect(x: 18, y: 18, width: 84, height: 84))
        ctx.strokeEllipse(in: CGRect(x: 18, y: 18, width: 84, height: 84))

        // Pink frosting arc
        ctx.setFillColor(CGColor(red: 0.96, green: 0.45, blue: 0.71, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.75, green: 0.09, blue: 0.36, alpha: 1))
        ctx.setLineWidth(3)
        ctx.fillEllipse(in: CGRect(x: 22, y: 21, width: 76, height: 50))
        ctx.strokeEllipse(in: CGRect(x: 22, y: 21, width: 76, height: 50))

        // Center hole
        ctx.setFillColor(CGColor(red: 0.99, green: 0.98, blue: 0.97, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.47, green: 0.21, blue: 0.06, alpha: 1))
        ctx.setLineWidth(3.5)
        ctx.fillEllipse(in: CGRect(x: 45, y: 45, width: 30, height: 30))
        ctx.strokeEllipse(in: CGRect(x: 45, y: 45, width: 30, height: 30))

        // Sprinkles
        ctx.setFillColor(CGColor(red: 0.99, green: 0.88, blue: 0.28, alpha: 1))
        ctx.fill(CGRect(x: 38, y: 32, width: 9, height: 4))
        ctx.setFillColor(CGColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 1))
        ctx.fill(CGRect(x: 70, y: 30, width: 9, height: 4))
        ctx.setFillColor(CGColor(red: 0.29, green: 0.87, blue: 0.50, alpha: 1))
        ctx.fill(CGRect(x: 78, y: 46, width: 9, height: 4))
    }

    private static func drawPerfume(in ctx: CGContext) {
        ctx.setFillColor(CGColor(red: 0.98, green: 0.75, blue: 0.14, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.47, green: 0.21, blue: 0.06, alpha: 1))
        ctx.setLineWidth(3)
        let cap = CGRect(x: 46, y: 18, width: 28, height: 14)
        ctx.fill(cap); ctx.stroke(cap)

        ctx.setFillColor(CGColor(red: 0.85, green: 0.47, blue: 0.02, alpha: 1))
        ctx.fill(CGRect(x: 52, y: 32, width: 16, height: 10))

        ctx.setFillColor(CGColor(red: 0.98, green: 0.66, blue: 0.83, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.62, green: 0.09, blue: 0.30, alpha: 1))
        ctx.setLineWidth(3.5)
        let body = CGPath(roundedRect: CGRect(x: 30, y: 42, width: 60, height: 62), cornerWidth: 16, cornerHeight: 16, transform: nil)
        ctx.addPath(body); ctx.drawPath(using: .fillStroke)

        ctx.setFillColor(CGColor(red: 1.0, green: 0.95, blue: 0.95, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.75, green: 0.09, blue: 0.36, alpha: 1))
        ctx.setLineWidth(2)
        let label = CGRect(x: 40, y: 56, width: 40, height: 32)
        ctx.fill(label); ctx.stroke(label)
        ctx.setFillColor(CGColor(red: 0.93, green: 0.28, blue: 0.60, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: 53, y: 65, width: 14, height: 14))
    }

    private static func drawPaperCrane(in ctx: CGContext) {
        ctx.setFillColor(CGColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.01, green: 0.41, blue: 0.63, alpha: 1))
        ctx.setLineWidth(3)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 16, y: 58))
        p.addLine(to: CGPoint(x: 58, y: 46))
        p.addLine(to: CGPoint(x: 104, y: 34))
        p.addLine(to: CGPoint(x: 74, y: 78))
        p.addLine(to: CGPoint(x: 60, y: 96))
        p.addLine(to: CGPoint(x: 44, y: 82))
        p.closeSubpath()
        ctx.addPath(p); ctx.drawPath(using: .fillStroke)
    }

    private static func drawSunglasses(in ctx: CGContext) {
        ctx.setStrokeColor(CGColor(red: 0.12, green: 0.16, blue: 0.23, alpha: 1))
        ctx.setLineWidth(6)
        ctx.move(to: CGPoint(x: 12, y: 50))
        ctx.addLine(to: CGPoint(x: 108, y: 50))
        ctx.strokePath()

        ctx.setFillColor(CGColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1))
        ctx.setLineWidth(4)
        for rx in [14.0, 66.0] {
            let lens = CGPath(roundedRect: CGRect(x: rx, y: 46, width: 40, height: 30), cornerWidth: 10, cornerHeight: 10, transform: nil)
            ctx.addPath(lens); ctx.drawPath(using: .fillStroke)
        }
    }

    private static func drawCorgi(in ctx: CGContext) {
        ctx.setFillColor(CGColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.47, green: 0.21, blue: 0.06, alpha: 1))
        ctx.setLineWidth(3.5)
        ctx.fillEllipse(in: CGRect(x: 22, y: 36, width: 76, height: 64))
        ctx.strokeEllipse(in: CGRect(x: 22, y: 36, width: 76, height: 64))
        ctx.setFillColor(CGColor(red: 1.0, green: 0.98, blue: 0.92, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: 36, y: 56, width: 48, height: 40))
        ctx.setFillColor(CGColor(red: 0.11, green: 0.10, blue: 0.09, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: 41, y: 57, width: 10, height: 10))
        ctx.fillEllipse(in: CGRect(x: 69, y: 57, width: 10, height: 10))
        ctx.fillEllipse(in: CGRect(x: 53, y: 69, width: 14, height: 9))
    }

    private static func drawMoneyGun(in ctx: CGContext) {
        ctx.setFillColor(CGColor(red: 0.94, green: 0.27, blue: 0.27, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.50, green: 0.11, blue: 0.11, alpha: 1))
        ctx.setLineWidth(4)
        let gun = CGPath(roundedRect: CGRect(x: 20, y: 44, width: 66, height: 28), cornerWidth: 8, cornerHeight: 8, transform: nil)
        ctx.addPath(gun); ctx.drawPath(using: .fillStroke)
        ctx.fill(CGRect(x: 34, y: 72, width: 16, height: 28))

        ctx.setFillColor(CGColor(red: 0.13, green: 0.77, blue: 0.37, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.08, green: 0.33, blue: 0.18, alpha: 1))
        ctx.setLineWidth(2.5)
        let b1 = CGRect(x: 78, y: 34, width: 24, height: 14)
        ctx.fill(b1); ctx.stroke(b1)
        let b2 = CGRect(x: 82, y: 54, width: 24, height: 14)
        ctx.fill(b2); ctx.stroke(b2)
    }

    private static func drawGalaxy(in ctx: CGContext) {
        ctx.setStrokeColor(CGColor(red: 0.66, green: 0.33, blue: 0.97, alpha: 1))
        ctx.setLineWidth(8)
        ctx.strokeEllipse(in: CGRect(x: 14, y: 40, width: 92, height: 38))
        ctx.setFillColor(CGColor(red: 0.23, green: 0.51, blue: 0.96, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.12, green: 0.23, blue: 0.54, alpha: 1))
        ctx.setLineWidth(3)
        ctx.fillEllipse(in: CGRect(x: 38, y: 38, width: 44, height: 44))
        ctx.strokeEllipse(in: CGRect(x: 38, y: 38, width: 44, height: 44))
        ctx.setFillColor(CGColor(red: 0.98, green: 0.75, blue: 0.14, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: 24, y: 30, width: 8, height: 8))
        ctx.fillEllipse(in: CGRect(x: 88, y: 28, width: 7, height: 7))
        ctx.fillEllipse(in: CGRect(x: 84, y: 82, width: 9, height: 9))
    }

    private static func drawCrown(in ctx: CGContext) {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 18, y: 84))
        p.addLine(to: CGPoint(x: 24, y: 38))
        p.addLine(to: CGPoint(x: 46, y: 58))
        p.addLine(to: CGPoint(x: 60, y: 26))
        p.addLine(to: CGPoint(x: 74, y: 58))
        p.addLine(to: CGPoint(x: 96, y: 38))
        p.addLine(to: CGPoint(x: 102, y: 84))
        p.closeSubpath()

        ctx.setFillColor(CGColor(red: 0.98, green: 0.80, blue: 0.08, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.57, green: 0.25, blue: 0.05, alpha: 1))
        ctx.setLineWidth(4)
        ctx.addPath(p); ctx.drawPath(using: .fillStroke)

        let base = CGRect(x: 18, y: 84, width: 84, height: 14)
        ctx.setFillColor(CGColor(red: 0.85, green: 0.47, blue: 0.02, alpha: 1))
        ctx.fill(base); ctx.stroke(base)
        ctx.setFillColor(CGColor(red: 0.94, green: 0.27, blue: 0.27, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: 54, y: 64, width: 12, height: 12))
    }

    private static func drawConfetti(in ctx: CGContext) {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 26, y: 94))
        p.addLine(to: CGPoint(x: 52, y: 36))
        p.addLine(to: CGPoint(x: 84, y: 68))
        p.closeSubpath()
        ctx.setFillColor(CGColor(red: 0.98, green: 0.75, blue: 0.14, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.57, green: 0.25, blue: 0.05, alpha: 1))
        ctx.setLineWidth(3.5)
        ctx.addPath(p); ctx.drawPath(using: .fillStroke)
        ctx.setFillColor(CGColor(red: 0.96, green: 0.25, blue: 0.37, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: 68, y: 24, width: 11, height: 11))
        ctx.setFillColor(CGColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: 88, y: 40, width: 10, height: 10))
        ctx.setFillColor(CGColor(red: 0.66, green: 0.33, blue: 0.97, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: 86, y: 20, width: 9, height: 9))
    }

    private static func drawGiftBox(in ctx: CGContext) {
        ctx.setFillColor(CGColor(red: 0.96, green: 0.25, blue: 0.37, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.50, green: 0.11, blue: 0.11, alpha: 1))
        ctx.setLineWidth(4)
        let box = CGRect(x: 28, y: 50, width: 64, height: 46)
        ctx.fill(box); ctx.stroke(box)
        let lid = CGRect(x: 24, y: 36, width: 72, height: 18)
        ctx.setFillColor(CGColor(red: 0.98, green: 0.44, blue: 0.52, alpha: 1))
        ctx.fill(lid); ctx.stroke(lid)
        ctx.setFillColor(CGColor(red: 0.98, green: 0.75, blue: 0.14, alpha: 1))
        ctx.fill(CGRect(x: 53, y: 36, width: 14, height: 60))
    }

    private static func drawRankTrophy(rank: Int, in ctx: CGContext) {
        let fill: CGColor
        let stroke: CGColor
        let textCol: NSColor
        switch rank {
        case 1:
            fill = CGColor(red: 0.98, green: 0.80, blue: 0.08, alpha: 1)
            stroke = CGColor(red: 0.57, green: 0.25, blue: 0.05, alpha: 1)
            textCol = NSColor(red: 0.47, green: 0.21, blue: 0.06, alpha: 1)
        case 2:
            fill = CGColor(red: 0.89, green: 0.91, blue: 0.94, alpha: 1)
            stroke = CGColor(red: 0.28, green: 0.33, blue: 0.41, alpha: 1)
            textCol = NSColor(red: 0.12, green: 0.16, blue: 0.23, alpha: 1)
        default:
            fill = CGColor(red: 0.99, green: 0.73, blue: 0.45, alpha: 1)
            stroke = CGColor(red: 0.60, green: 0.20, blue: 0.07, alpha: 1)
            textCol = NSColor(red: 0.49, green: 0.18, blue: 0.07, alpha: 1)
        }

        // Cup handles
        ctx.setStrokeColor(stroke)
        ctx.setLineWidth(4)
        ctx.setLineCap(.round)
        let leftH = CGMutablePath()
        leftH.move(to: CGPoint(x: 36, y: 34))
        leftH.addCurve(to: CGPoint(x: 36, y: 58), control1: CGPoint(x: 20, y: 34), control2: CGPoint(x: 20, y: 58))
        ctx.addPath(leftH); ctx.strokePath()

        let rightH = CGMutablePath()
        rightH.move(to: CGPoint(x: 84, y: 34))
        rightH.addCurve(to: CGPoint(x: 84, y: 58), control1: CGPoint(x: 100, y: 34), control2: CGPoint(x: 100, y: 58))
        ctx.addPath(rightH); ctx.strokePath()

        // Cup body
        let cup = CGMutablePath()
        cup.move(to: CGPoint(x: 36, y: 26))
        cup.addLine(to: CGPoint(x: 84, y: 26))
        cup.addLine(to: CGPoint(x: 84, y: 56))
        cup.addCurve(to: CGPoint(x: 60, y: 82), control1: CGPoint(x: 84, y: 72), control2: CGPoint(x: 72, y: 82))
        cup.addCurve(to: CGPoint(x: 36, y: 56), control1: CGPoint(x: 48, y: 82), control2: CGPoint(x: 36, y: 72))
        cup.closeSubpath()

        ctx.setFillColor(fill)
        ctx.setStrokeColor(stroke)
        ctx.setLineWidth(4)
        ctx.addPath(cup); ctx.drawPath(using: .fillStroke)

        // Stem & pedestal
        let stem = CGRect(x: 53, y: 82, width: 14, height: 14)
        ctx.setFillColor(fill); ctx.fill(stem); ctx.stroke(stem)
        let base = CGPath(roundedRect: CGRect(x: 38, y: 96, width: 44, height: 10), cornerWidth: 4, cornerHeight: 4, transform: nil)
        ctx.addPath(base); ctx.drawPath(using: .fillStroke)

        drawCenteredRankText("#\(rank)", centerX: 60, topDownCenterY: 53, fontSize: 27, color: textCol, in: ctx)
    }

    private static func drawRankMedal(rank: Int, in ctx: CGContext) {
        let darkStroke = CGColor(red: 0.44, green: 0.10, blue: 0.46, alpha: 1)

        // Top ribbons
        ctx.setFillColor(CGColor(red: 0.75, green: 0.15, blue: 0.83, alpha: 1))
        ctx.setStrokeColor(darkStroke)
        ctx.setLineWidth(3.5)
        ctx.setLineJoin(.round)
        let rL = CGMutablePath()
        rL.move(to: CGPoint(x: 36, y: 12)); rL.addLine(to: CGPoint(x: 56, y: 12))
        rL.addLine(to: CGPoint(x: 64, y: 46)); rL.addLine(to: CGPoint(x: 46, y: 46))
        rL.closeSubpath()
        ctx.addPath(rL); ctx.drawPath(using: .fillStroke)

        ctx.setFillColor(CGColor(red: 0.91, green: 0.47, blue: 0.98, alpha: 1))
        let rR = CGMutablePath()
        rR.move(to: CGPoint(x: 84, y: 12)); rR.addLine(to: CGPoint(x: 64, y: 12))
        rR.addLine(to: CGPoint(x: 56, y: 46)); rR.addLine(to: CGPoint(x: 74, y: 46))
        rR.closeSubpath()
        ctx.addPath(rR); ctx.drawPath(using: .fillStroke)

        // Outer medal circle
        ctx.setFillColor(CGColor(red: 0.85, green: 0.27, blue: 0.94, alpha: 1))
        ctx.setStrokeColor(darkStroke)
        ctx.setLineWidth(4.5)
        ctx.fillEllipse(in: CGRect(x: 26, y: 36, width: 68, height: 68))
        ctx.strokeEllipse(in: CGRect(x: 26, y: 36, width: 68, height: 68))

        // Inner lighter ring
        ctx.setFillColor(CGColor(red: 0.94, green: 0.67, blue: 0.99, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.64, green: 0.11, blue: 0.69, alpha: 1))
        ctx.setLineWidth(2.5)
        ctx.fillEllipse(in: CGRect(x: 34, y: 44, width: 52, height: 52))
        ctx.strokeEllipse(in: CGRect(x: 34, y: 44, width: 52, height: 52))

        let textCol = NSColor(red: 0.29, green: 0.02, blue: 0.31, alpha: 1)
        drawCenteredRankText("#\(rank)", centerX: 60, topDownCenterY: 70, fontSize: rank >= 10 ? 22 : 26, color: textCol, in: ctx)
    }

    private static func drawCenteredRankText(_ text: String, centerX: CGFloat, topDownCenterY: CGFloat, fontSize: CGFloat, color: NSColor, in ctx: CGContext) {
        ctx.saveGState()
        // Restore upright text orientation
        ctx.scaleBy(x: 1, y: -1)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: fontSize, weight: .black),
            .foregroundColor: color
        ]
        let str = NSAttributedString(string: text, attributes: attrs)
        let sz = str.size()
        let drawPt = CGPoint(x: centerX - sz.width * 0.5, y: -topDownCenterY - sz.height * 0.5)
        let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsCtx
        str.draw(at: drawPt)
        NSGraphicsContext.restoreGraphicsState()
        ctx.restoreGState()
    }
}
