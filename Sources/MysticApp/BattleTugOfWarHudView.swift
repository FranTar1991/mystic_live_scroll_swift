import MysticCore
import SwiftUI

/// High-energy, esports-styled animated Tug-of-War HUD for War Mode.
/// Renders beveled Red vs. Blue faction badges, a spring-smoothed plasma energy bar with
/// opposing directional chevrons, and a pulsing spark clash core at the boundary.
struct BattleTugOfWarHudView<TimerView: View>: View {
    let redCount: Int
    let blueCount: Int
    let redPoints: Int
    let bluePoints: Int
    let isSpanish: Bool
    let isFinalPush: Bool
    let isPaused: Bool
    @ViewBuilder var timerContent: () -> TimerView

    private var redFraction: Double {
        let total = redPoints + bluePoints
        guard total > 0 else { return 0.5 }
        return max(0.08, min(0.92, Double(redPoints) / Double(total)))
    }

    private var redPct: Int {
        let total = redPoints + bluePoints
        guard total > 0 else { return 50 }
        return Int((Double(redPoints) / Double(total) * 100.0).rounded())
    }

    private var bluePct: Int { 100 - redPct }
    private var redLeading: Bool { redPoints > bluePoints }
    private var blueLeading: Bool { bluePoints > redPoints }

    var body: some View {
        let hudShape = CyberBevelShape(cut: 12)

        VStack(spacing: 7) {
            // Top Row: Red Faction Badge · Center Timer / 2x Final Push · Blue Faction Badge
            HStack(spacing: 6) {
                factionBadge(
                    label: isSpanish ? "ROJO" : "RED",
                    count: redCount,
                    points: redPoints,
                    isLeading: redLeading,
                    isRed: true
                )

                Spacer(minLength: 4)

                VStack(spacing: 2) {
                    timerContent()
                    if isFinalPush {
                        Text("⚡ 2X FINAL PUSH")
                            .font(.system(size: 7.5, weight: .black, design: .monospaced))
                            .tracking(0.8)
                            .foregroundStyle(Color(hex: 0x1E1B4B))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(
                                LinearGradient(
                                    colors: [Color(hex: 0xFEF08A), Color(hex: 0xF59E0B)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                in: Capsule()
                            )
                            .shadow(color: Color(hex: 0xFACC15).opacity(0.8), radius: 5)
                    }
                }

                Spacer(minLength: 4)

                factionBadge(
                    label: isSpanish ? "AZUL" : "BLUE",
                    count: blueCount,
                    points: bluePoints,
                    isLeading: blueLeading,
                    isRed: false
                )
            }

            // Animated Plasma Tug-of-War Bar
            ZStack {
                TimelineView(.animation(minimumInterval: 1.0 / 15.0, paused: isPaused)) { timeline in
                    let t = timeline.date.timeIntervalSinceReferenceDate
                    Canvas { context, size in
                        drawEnergyBar(context: &context, size: size, time: t, redFrac: redFraction)
                    }
                }
                .drawingGroup()
                .clipShape(CyberBevelShape(cut: 5))
                .overlay(
                    CyberBevelShape(cut: 5)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color(hex: 0xFCA5A5).opacity(0.75),
                                    Color(hex: 0xFDE047).opacity(isFinalPush ? 0.95 : 0.65),
                                    Color(hex: 0x7DD3FC).opacity(0.75)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            lineWidth: 1.15
                        )
                )
                .shadow(color: Color(hex: 0xEF4444).opacity(redLeading ? 0.42 : 0.18), radius: 6, x: -4)
                .shadow(color: Color(hex: 0x38BDF8).opacity(blueLeading ? 0.42 : 0.18), radius: 6, x: 4)

                // Crisp percentage labels
                HStack {
                    Text("\(redPct)%")
                        .font(.system(size: 9.5, weight: .black, design: .monospaced))
                        .foregroundStyle(Color(hex: 0xFFF1F2))
                        .shadow(color: .black.opacity(0.95), radius: 2, y: 1)
                        .padding(.leading, 8)
                    Spacer()
                    Text("\(bluePct)%")
                        .font(.system(size: 9.5, weight: .black, design: .monospaced))
                        .foregroundStyle(Color(hex: 0xF0F9FF))
                        .shadow(color: .black.opacity(0.95), radius: 2, y: 1)
                        .padding(.trailing, 8)
                }
            }
            .frame(height: 19)
            .animation(.spring(response: 0.42, dampingFraction: 0.74), value: redFraction)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .background(
            hudShape.fill(
                LinearGradient(
                    colors: [Color(hex: 0x0A0B18).opacity(0.92), Color(hex: 0x05060E).opacity(0.96)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        )
        .overlay(
            hudShape.strokeBorder(
                LinearGradient(
                    colors: isFinalPush
                        ? [Color(hex: 0xFDE047), Color(hex: 0xF97316), Color(hex: 0xFDE047)]
                        : [Color(hex: 0xEF4444).opacity(0.82), Color(hex: 0x8B5CF6).opacity(0.55), Color(hex: 0x22E5FF).opacity(0.82)],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                lineWidth: isFinalPush ? 1.8 : 1.35
            )
        )
        .shadow(color: (isFinalPush ? Color(hex: 0xFACC15) : Color(hex: 0x22E5FF)).opacity(0.28), radius: 10)
    }

    // MARK: - Subviews

    private func factionBadge(
        label: String,
        count: Int,
        points: Int,
        isLeading: Bool,
        isRed: Bool
    ) -> some View {
        let primary = isRed ? Color(hex: 0xEF4444) : Color(hex: 0x38BDF8)
        let darkBg = isRed ? Color(hex: 0x450A0A) : Color(hex: 0x0C2244)
        let labelColor = isRed ? Color(hex: 0xFECACA) : Color(hex: 0xBAE6FD)
        let shape = CyberBevelShape(cut: 7)

        return HStack(spacing: 6) {
            if isRed {
                factionDot(color: primary, isLeading: isLeading)
            }
            VStack(alignment: isRed ? .leading : .trailing, spacing: 1) {
                HStack(spacing: 3) {
                    if isRed && isLeading {
                        Text("👑").font(.system(size: 8.5))
                    }
                    Text(isRed ? "\(label) (\(count))" : "(\(count)) \(label)")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .tracking(0.6)
                        .foregroundStyle(labelColor)
                    if !isRed && isLeading {
                        Text("👑").font(.system(size: 8.5))
                    }
                }
                Text("\(BattleTeamStore.formatCompactPoints(points)) pts")
                    .font(.system(size: 12.5, weight: .black, design: .monospaced))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                    .shadow(color: primary.opacity(0.65), radius: 4)
            }
            if !isRed {
                factionDot(color: primary, isLeading: isLeading)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4.5)
        .background(
            shape.fill(
                LinearGradient(
                    colors: [darkBg.opacity(0.86), Color(hex: 0x090A14).opacity(0.92)],
                    startPoint: isRed ? .leading : .trailing,
                    endPoint: isRed ? .trailing : .leading
                )
            )
        )
        .overlay(
            shape.strokeBorder(
                isLeading ? Color(hex: 0xFDE047).opacity(0.92) : primary.opacity(0.62),
                lineWidth: isLeading ? 1.4 : 1.0
            )
        )
        .shadow(color: primary.opacity(isLeading ? 0.45 : 0.16), radius: isLeading ? 7 : 3)
    }

    private func factionDot(color: Color, isLeading: Bool) -> some View {
        Circle()
            .fill(isLeading ? Color(hex: 0xFDE047) : color)
            .frame(width: 7.5, height: 7.5)
            .shadow(color: (isLeading ? Color(hex: 0xFACC15) : color).opacity(0.95), radius: 4)
    }

    // MARK: - Animated Plasma Energy Bar Canvas

    private func drawEnergyBar(
        context: inout GraphicsContext,
        size: CGSize,
        time: TimeInterval,
        redFrac: Double
    ) {
        let w = size.width
        let h = size.height
        let splitX = max(14, min(w - 14, w * CGFloat(redFrac)))

        // 1. Red plasma fill (left -> splitX)
        let redRect = CGRect(x: 0, y: 0, width: splitX, height: h)
        context.fill(
            Path(redRect),
            with: .linearGradient(
                Gradient(colors: [Color(hex: 0x991B1B), Color(hex: 0xEF4444), Color(hex: 0xFB923C)]),
                startPoint: CGPoint(x: 0, y: h * 0.5),
                endPoint: CGPoint(x: splitX, y: h * 0.5)
            )
        )

        // 2. Blue plasma fill (splitX -> right)
        let blueRect = CGRect(x: splitX, y: 0, width: max(0, w - splitX), height: h)
        context.fill(
            Path(blueRect),
            with: .linearGradient(
                Gradient(colors: [Color(hex: 0x22E5FF), Color(hex: 0x2563EB), Color(hex: 0x1E3A8A)]),
                startPoint: CGPoint(x: splitX, y: h * 0.5),
                endPoint: CGPoint(x: w, y: h * 0.5)
            )
        )

        // 3. Animated opposing diagonal energy chevrons streaming toward clash core
        let stripeSpacing: CGFloat = 14
        let shift = CGFloat((time * 42.0).truncatingRemainder(dividingBy: Double(stripeSpacing)))

        context.drawLayer { ctx in
            ctx.clip(to: Path(redRect))
            var x: CGFloat = -stripeSpacing + shift
            while x < splitX + stripeSpacing {
                var p = Path()
                p.move(to: CGPoint(x: x - 5, y: h))
                p.addLine(to: CGPoint(x: x + 3, y: 0))
                p.addLine(to: CGPoint(x: x + 7.5, y: 0))
                p.addLine(to: CGPoint(x: x - 0.5, y: h))
                p.closeSubpath()
                ctx.fill(p, with: .color(.white.opacity(0.16)))
                x += stripeSpacing
            }
        }

        context.drawLayer { ctx in
            ctx.clip(to: Path(blueRect))
            var x: CGFloat = w + stripeSpacing - shift
            while x > splitX - stripeSpacing {
                var p = Path()
                p.move(to: CGPoint(x: x + 5, y: h))
                p.addLine(to: CGPoint(x: x - 3, y: 0))
                p.addLine(to: CGPoint(x: x - 7.5, y: 0))
                p.addLine(to: CGPoint(x: x + 0.5, y: h))
                p.closeSubpath()
                ctx.fill(p, with: .color(.white.opacity(0.16)))
                x -= stripeSpacing
            }
        }

        // 4. Glossy top specular rail
        context.fill(
            Path(CGRect(x: 0, y: 0, width: w, height: h * 0.36)),
            with: .linearGradient(
                Gradient(colors: [.white.opacity(0.28), .clear]),
                startPoint: CGPoint(x: 0, y: 0),
                endPoint: CGPoint(x: 0, y: h * 0.36)
            )
        )

        // 5. Pulsing white-hot Clash Core & plasma flares at exact splitX
        let pulse = 0.72 + 0.28 * sin(time * 12.0)
        let glowR = CGFloat(13.0 + 4.0 * pulse)
        let glowRect = CGRect(x: splitX - glowR, y: h * 0.5 - glowR, width: glowR * 2, height: glowR * 2)
        context.fill(
            Path(ellipseIn: glowRect),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: .white.opacity(0.95), location: 0.0),
                    .init(color: Color(hex: 0xFEF08A).opacity(0.85 * pulse), location: 0.38),
                    .init(color: Color(hex: 0xF97316).opacity(0.30 * pulse), location: 0.72),
                    .init(color: .clear, location: 1.0)
                ]),
                center: CGPoint(x: splitX, y: h * 0.5),
                startRadius: 1,
                endRadius: glowR
            )
        )

        // Vertical lightning seam at splitX
        var bolt = Path()
        bolt.move(to: CGPoint(x: splitX - 1.5, y: 0))
        bolt.addLine(to: CGPoint(x: splitX + 1.8, y: h * 0.45))
        bolt.addLine(to: CGPoint(x: splitX - 1.4, y: h * 0.65))
        bolt.addLine(to: CGPoint(x: splitX + 1.2, y: h))
        context.stroke(bolt, with: .color(.white.opacity(0.95)), lineWidth: 2.0)
    }
}
