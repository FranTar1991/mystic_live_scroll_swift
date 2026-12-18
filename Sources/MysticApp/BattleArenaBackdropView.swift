import AppKit
import SwiftUI

/// Lightweight, GPU-friendly dynamic esports War Mode backdrop.
/// Combines tactical battlefield texture, Red vs. Blue territory plasma auras that shift with
/// Tug-of-War momentum, a perspective cyber-war grid, pulsing frontline beam, and rising embers.
/// Pauses its 24fps timeline completely when the game is paused to conserve CPU/GPU resources.
struct BattleArenaBackdropView: View {
    var arenaImage: NSImage?
    var redFraction: Double
    var isFinalPush: Bool
    var isPaused: Bool

    var body: some View {
        let clampedRed = max(0.15, min(0.85, redFraction))

        ZStack {
            // 1. Deep obsidian esports base
            LinearGradient(
                colors: [Color(hex: 0x05060F), Color(hex: 0x090814), Color(hex: 0x04050B)],
                startPoint: .top,
                endPoint: .bottom
            )

            // 2. Subtle tactical arena texture underneath for battlefield depth
            if let arenaImage {
                Image(nsImage: arenaImage)
                    .resizable()
                    .scaledToFill()
                    .saturation(0.82)
                    .contrast(1.18)
                    .opacity(0.24)
                    .blendMode(.screen)
            }

            // 3. Dynamic Red vs. Blue territory auras (momentum-reactive, GPU-cached)
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let splitX = w * CGFloat(clampedRed)

                ZStack {
                    RadialGradient(
                        colors: [
                            Color(hex: 0xEF4444).opacity(0.34 + 0.16 * clampedRed),
                            Color(hex: 0x991B1B).opacity(0.14),
                            .clear
                        ],
                        center: UnitPoint(x: 0.14, y: 0.52),
                        startRadius: 12,
                        endRadius: w * 0.72
                    )

                    RadialGradient(
                        colors: [
                            Color(hex: 0x2563EB).opacity(0.34 + 0.16 * (1.0 - clampedRed)),
                            Color(hex: 0x06B6D4).opacity(0.14),
                            .clear
                        ],
                        center: UnitPoint(x: 0.86, y: 0.52),
                        startRadius: 12,
                        endRadius: w * 0.72
                    )

                    // Subtle vertical frontline clash aura following momentum
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    .clear,
                                    Color(hex: 0xEF4444).opacity(0.10),
                                    Color(hex: 0xFDE047).opacity(isFinalPush ? 0.24 : 0.11),
                                    Color(hex: 0x38BDF8).opacity(0.10),
                                    .clear
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: 76, height: h)
                        .position(x: splitX, y: h * 0.5)
                        .animation(.spring(response: 0.55, dampingFraction: 0.8), value: clampedRed)
                }
            }
            .allowsHitTesting(false)

            // 4. Lightweight 15fps animated cyber grid, frontline pulse & rising faction embers
            TimelineView(.animation(minimumInterval: 1.0 / 15.0, paused: isPaused)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                Canvas { context, size in
                    drawCyberWarGrid(context: &context, size: size, time: t, redFrac: clampedRed)
                    drawRisingEmbers(context: &context, size: size, time: t)
                }
            }
            .drawingGroup()
            .allowsHitTesting(false)

            // 5. Final Push golden voltage border glow
            if isFinalPush {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color(hex: 0xFACC15).opacity(0.55),
                                Color(hex: 0xF97316).opacity(0.35),
                                Color(hex: 0xFACC15).opacity(0.55)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 2.5
                    )
                    .blur(radius: 3)
                    .allowsHitTesting(false)
            }

            // 6. Dark edge vignette for high contrast behind HUD and sprites
            RadialGradient(
                colors: [.clear, Color.black.opacity(0.52)],
                center: .center,
                startRadius: 140,
                endRadius: 460
            )
            .allowsHitTesting(false)
        }
        .clipped()
    }

    private func drawCyberWarGrid(context: inout GraphicsContext, size: CGSize, time: TimeInterval, redFrac: Double) {
        let w = size.width
        let h = size.height
        let horizonY = h * 0.58
        let midX = w * 0.5
        let scroll = CGFloat(time.truncatingRemainder(dividingBy: 1.6) / 1.6)

        // Perspective horizontal floor lines (scrolling subtly toward viewer)
        for i in 0..<8 {
            let frac = (CGFloat(i) + scroll) / 8.0
            let eased = frac * frac
            let y = horizonY + eased * (h - horizonY)
            let alpha = Double(0.06 + 0.16 * eased)

            var leftLine = Path()
            leftLine.move(to: CGPoint(x: 0, y: y))
            leftLine.addLine(to: CGPoint(x: midX, y: y))
            context.stroke(leftLine, with: .color(Color(hex: 0xEF4444).opacity(alpha)), lineWidth: 0.8)

            var rightLine = Path()
            rightLine.move(to: CGPoint(x: midX, y: y))
            rightLine.addLine(to: CGPoint(x: w, y: y))
            context.stroke(rightLine, with: .color(Color(hex: 0x38BDF8).opacity(alpha)), lineWidth: 0.8)
        }

        // Perspective converging floor spokes
        let spokeCount = 8
        for i in 0...spokeCount {
            let t = CGFloat(i) / CGFloat(spokeCount)
            let bottomX = t * w
            let topX = midX + (bottomX - midX) * 0.24
            var spoke = Path()
            spoke.move(to: CGPoint(x: topX, y: horizonY))
            spoke.addLine(to: CGPoint(x: bottomX, y: h))
            let color: Color = i < spokeCount / 2
                ? Color(hex: 0xEF4444).opacity(0.14)
                : (i == spokeCount / 2 ? Color(hex: 0xFDE047).opacity(0.22) : Color(hex: 0x38BDF8).opacity(0.14))
            context.stroke(spoke, with: .color(color), lineWidth: i == spokeCount / 2 ? 1.2 : 0.75)
        }

        // Subtle pulsing center tactical divider line
        let pulse = 0.55 + 0.45 * sin(time * 3.2)
        var centerBeam = Path()
        centerBeam.move(to: CGPoint(x: midX, y: h * 0.15))
        centerBeam.addLine(to: CGPoint(x: midX, y: h * 0.90))
        context.stroke(
            centerBeam,
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: .clear, location: 0.0),
                    .init(color: Color(hex: 0xFDE047).opacity(0.16 * pulse), location: 0.5),
                    .init(color: .clear, location: 1.0)
                ]),
                startPoint: CGPoint(x: midX, y: h * 0.15),
                endPoint: CGPoint(x: midX, y: h * 0.90)
            ),
            style: StrokeStyle(lineWidth: 1.2, dash: [5, 5])
        )
    }

    private func drawRisingEmbers(context: inout GraphicsContext, size: CGSize, time: TimeInterval) {
        let w = size.width
        let h = size.height
        let emberCount = 18

        for i in 0..<emberCount {
            let isRed = i < emberCount / 2
            let seed = Double(i * 73 + 19)
            let speed = 0.08 + Double(i % 5) * 0.025
            let phase = (time * speed + seed * 0.13).truncatingRemainder(dividingBy: 1.0)
            let y = h * CGFloat(1.0 - phase)
            let baseXFrac = isRed
                ? (0.04 + (Double((i * 37) % 41) / 100.0))
                : (0.55 + (Double((i * 43) % 41) / 100.0))
            let drift = sin(time * 2.2 + seed) * 7.0
            let x = w * CGFloat(baseXFrac) + CGFloat(drift)
            let radius = CGFloat(1.3 + Double(i % 3) * 0.85)
            let fade = sin(phase * Double.pi)
            let color: Color = isRed
                ? (i.isMultiple(of: 3) ? Color(hex: 0xFDE047) : Color(hex: 0xFB7185))
                : (i.isMultiple(of: 3) ? Color(hex: 0xA5F3FC) : Color(hex: 0x38BDF8))

            let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
            context.fill(Path(ellipseIn: rect), with: .color(color.opacity(fade * 0.72)))
        }
    }
}
