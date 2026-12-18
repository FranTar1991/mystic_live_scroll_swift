import SwiftUI

/// Procedural dark esports / cyber-gaming desk backdrop for Gaming Mode.
struct GamingStageBackdropView: View {
    var scrambled: Bool = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            ZStack {
                // Deep cyber-void esports base gradient
                LinearGradient(
                    colors: [
                        Color(hex: 0x050612),
                        Color(hex: 0x0A0D22),
                        Color(hex: 0x060715),
                        Color(hex: 0x03040A)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // Ambient RGB rig lighting washes (Magenta Left, Cyan Right, Violet Overhead)
                RadialGradient(
                    colors: [
                        Color(hex: 0xFF2BD6).opacity(0.28),
                        Color(hex: 0x8B5CF6).opacity(0.14),
                        .clear
                    ],
                    center: UnitPoint(x: 0.08, y: 0.42),
                    startRadius: 8,
                    endRadius: w * 0.68
                )

                RadialGradient(
                    colors: [
                        Color(hex: 0x22E5FF).opacity(0.26),
                        Color(hex: 0x3B82F6).opacity(0.12),
                        .clear
                    ],
                    center: UnitPoint(x: 0.92, y: 0.56),
                    startRadius: 8,
                    endRadius: w * 0.70
                )

                RadialGradient(
                    colors: [
                        Color(hex: 0x6D28D9).opacity(0.26),
                        Color(hex: 0x22E5FF).opacity(0.08),
                        .clear
                    ],
                    center: UnitPoint(x: 0.5, y: 0.06),
                    startRadius: 10,
                    endRadius: w * 0.62
                )

                // Procedural esports hex mesh, 3D perspective horizon grid, and HUD telemetry accents
                Canvas { ctx, size in
                    drawUpperTechGrid(ctx: &ctx, size: size)
                    drawPerspectiveDeskGrid(ctx: &ctx, size: size)
                    drawCornerHudMarks(ctx: &ctx, size: size)
                }

                // Overhead cool studio key-light spotlight aimed at desk center
                RadialGradient(
                    colors: [
                        Color(hex: 0xE0F2FE).opacity(0.12),
                        Color(hex: 0x22E5FF).opacity(0.06),
                        .clear
                    ],
                    center: UnitPoint(x: 0.58, y: 0.44),
                    startRadius: 12,
                    endRadius: w * 0.58
                )

                // Crisp outer studio vignette for 3D depth separation
                RadialGradient(
                    colors: [Color.clear, Color(hex: 0x020207).opacity(0.80)],
                    center: .center,
                    startRadius: min(w, h) * 0.28,
                    endRadius: max(w, h) * 0.64
                )
            }
            .scaleEffect(scrambled ? 1.035 : 1.0)
            .rotationEffect(.degrees(scrambled ? -0.8 : 0))
            .animation(.easeOut(duration: 0.22), value: scrambled)
            .allowsHitTesting(false)
        }
    }

    private func drawUpperTechGrid(ctx: inout GraphicsContext, size: CGSize) {
        let step: CGFloat = 26
        var gridPath = Path()
        var x: CGFloat = step * 0.5
        while x < size.width {
            var y: CGFloat = step * 0.5
            while y < size.height * 0.52 {
                gridPath.addEllipse(in: CGRect(x: x - 0.8, y: y - 0.8, width: 1.6, height: 1.6))
                y += step
            }
            x += step
        }
        ctx.fill(gridPath, with: .color(Color(hex: 0x22E5FF).opacity(0.09)))

        // Subtle diagonal cyber light streaks behind top stage
        var slash = Path()
        slash.move(to: CGPoint(x: 0, y: size.height * 0.16))
        slash.addLine(to: CGPoint(x: size.width * 0.42, y: 0))
        slash.move(to: CGPoint(x: size.width, y: size.height * 0.22))
        slash.addLine(to: CGPoint(x: size.width * 0.58, y: 0))
        ctx.stroke(slash, with: .color(Color(hex: 0x8B5CF6).opacity(0.14)), lineWidth: 1.0)
    }

    private func drawPerspectiveDeskGrid(ctx: inout GraphicsContext, size: CGSize) {
        let horizonY = size.height * 0.52
        let vanishX = size.width * 0.50

        // Glowing horizon energy line
        let horizonLine = Path { p in
            p.move(to: CGPoint(x: 0, y: horizonY))
            p.addLine(to: CGPoint(x: size.width, y: horizonY))
        }
        ctx.stroke(
            horizonLine,
            with: .linearGradient(
                Gradient(colors: [
                    Color(hex: 0xFF2BD6).opacity(0.0),
                    Color(hex: 0xFF2BD6).opacity(0.32),
                    Color(hex: 0x22E5FF).opacity(0.45),
                    Color(hex: 0x22E5FF).opacity(0.0)
                ]),
                startPoint: CGPoint(x: 0, y: horizonY),
                endPoint: CGPoint(x: size.width, y: horizonY)
            ),
            lineWidth: 1.5
        )

        // Perspective radiating floor rays
        var rays = Path()
        let rayCount = 12
        for i in -rayCount...rayCount {
            let spread = CGFloat(i) * (size.width * 0.125)
            rays.move(to: CGPoint(x: vanishX + spread * 0.14, y: horizonY))
            rays.addLine(to: CGPoint(x: vanishX + spread * 1.45, y: size.height))
        }
        ctx.stroke(rays, with: .color(Color(hex: 0x22E5FF).opacity(0.11)), lineWidth: 0.9)

        // Foreshortened horizontal depth lines
        var horizontals = Path()
        let rows = 11
        for i in 1...rows {
            let t = CGFloat(i) / CGFloat(rows)
            let y = horizonY + (size.height - horizonY) * (t * t)
            horizontals.move(to: CGPoint(x: 0, y: y))
            horizontals.addLine(to: CGPoint(x: size.width, y: y))
        }
        ctx.stroke(
            horizontals,
            with: .linearGradient(
                Gradient(colors: [
                    Color(hex: 0x8B5CF6).opacity(0.08),
                    Color(hex: 0x22E5FF).opacity(0.16)
                ]),
                startPoint: CGPoint(x: 0, y: horizonY),
                endPoint: CGPoint(x: 0, y: size.height)
            ),
            lineWidth: 0.85
        )
    }

    private func drawCornerHudMarks(ctx: inout GraphicsContext, size: CGSize) {
        let m: CGFloat = 10
        let len: CGFloat = 18

        var cyanMarks = Path()
        cyanMarks.move(to: CGPoint(x: m, y: m + len))
        cyanMarks.addLine(to: CGPoint(x: m, y: m))
        cyanMarks.addLine(to: CGPoint(x: m + len, y: m))
        cyanMarks.move(to: CGPoint(x: size.width - m - len, y: size.height - m))
        cyanMarks.addLine(to: CGPoint(x: size.width - m, y: size.height - m))
        cyanMarks.addLine(to: CGPoint(x: size.width - m, y: size.height - m - len))
        ctx.stroke(cyanMarks, with: .color(Color(hex: 0x22E5FF).opacity(0.32)), lineWidth: 1.4)

        var magentaMarks = Path()
        magentaMarks.move(to: CGPoint(x: size.width - m - len, y: m))
        magentaMarks.addLine(to: CGPoint(x: size.width - m, y: m))
        magentaMarks.addLine(to: CGPoint(x: size.width - m, y: m + len))
        magentaMarks.move(to: CGPoint(x: m, y: size.height - m - len))
        magentaMarks.addLine(to: CGPoint(x: m, y: size.height - m))
        magentaMarks.addLine(to: CGPoint(x: m + len, y: size.height - m))
        ctx.stroke(magentaMarks, with: .color(Color(hex: 0xFF2BD6).opacity(0.30)), lineWidth: 1.4)
    }
}
