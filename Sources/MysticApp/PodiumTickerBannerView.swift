import SwiftUI

/// Futuristic esports marquee banner displayed in the top podium slot when no gifters have arrived yet.
/// Hosts its own lightweight 24fps TimelineView so only this banner redraws (never the whole overlay window).
struct PodiumTickerBannerView: View {
    let text: String
    var height: CGFloat = 38
    var isGaming: Bool = true

    @State private var singleCopyWidth: CGFloat = 0

    var body: some View {
        let shape = CyberBevelShape(cut: min(12, max(6, height * 0.25)))
        let primary = isGaming ? Color(hex: 0x22E5FF) : Color(hex: 0xFDE047)
        let mid = isGaming ? Color(hex: 0x8B5CF6) : Color(hex: 0xF59E0B)
        let secondary = isGaming ? Color(hex: 0xFF2BD6) : Color(hex: 0xFB923C)
        let fontSize = max(10, min(22, height * 0.33))

        TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let pulse = 0.72 + 0.28 * sin(t * 4.2)
            let unitW = max(240, singleCopyWidth)
            let travel = CGFloat((t * 58.0).truncatingRemainder(dividingBy: Double(unitW)))
            let sheenPhase = CGFloat((t.truncatingRemainder(dividingBy: 3.6)) / 3.6)
            let sheenX = -1.2 + sheenPhase * 2.4

            ZStack {
                shape.fill(
                    LinearGradient(
                        colors: isGaming
                            ? [Color(hex: 0x070B1E).opacity(0.94), Color(hex: 0x0B0820).opacity(0.96), Color(hex: 0x050714).opacity(0.95)]
                            : [Color(hex: 0x1E130B).opacity(0.94), Color(hex: 0x120B07).opacity(0.96)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )

                shape.fill(
                    LinearGradient(
                        colors: [
                            primary.opacity(0.16 * pulse),
                            .clear,
                            secondary.opacity(0.16 * pulse)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )

                GeometryReader { geo in
                    LinearGradient(
                        colors: [.clear, Color.white.opacity(0.16), primary.opacity(0.22), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 72, height: geo.size.height * 2.2)
                    .rotationEffect(.degrees(18))
                    .offset(x: geo.size.width * 0.5 + sheenX * geo.size.width * 0.65, y: -geo.size.height * 0.6)
                }
                .clipShape(shape)
                .allowsHitTesting(false)

                GeometryReader { geo in
                    HStack(spacing: 0) {
                        tickerSegment(fontSize: fontSize, primary: primary, secondary: secondary)
                            .background(
                                GeometryReader { mGeo in
                                    Color.clear
                                        .onAppear { singleCopyWidth = mGeo.size.width }
                                        .onChange(of: mGeo.size.width) { _, w in
                                            if w > 10 { singleCopyWidth = w }
                                        }
                                }
                            )
                        tickerSegment(fontSize: fontSize, primary: primary, secondary: secondary)
                        tickerSegment(fontSize: fontSize, primary: primary, secondary: secondary)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .offset(x: -travel)
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
                    .clipped()
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.0),
                                .init(color: .black, location: 0.08),
                                .init(color: .black, location: 0.92),
                                .init(color: .clear, location: 1.0)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                }
                .padding(.horizontal, 18)

                HStack {
                    Text("▸▸")
                        .font(.system(size: max(8.5, fontSize * 0.78), weight: .black, design: .monospaced))
                        .foregroundStyle(primary.opacity(0.9 * pulse))
                        .shadow(color: primary, radius: 5)
                        .padding(.leading, 8)
                    Spacer()
                    Text("◂◂")
                        .font(.system(size: max(8.5, fontSize * 0.78), weight: .black, design: .monospaced))
                        .foregroundStyle(secondary.opacity(0.9 * pulse))
                        .shadow(color: secondary, radius: 5)
                        .padding(.trailing, 8)
                }
                .allowsHitTesting(false)
            }
            .frame(height: height)
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [primary, mid, secondary, primary],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    lineWidth: 1.5
                )
            )
            .shadow(color: primary.opacity(0.45 * pulse), radius: 10, x: -2)
            .shadow(color: secondary.opacity(0.38 * pulse), radius: 12, x: 2)
            .drawingGroup()
        }
        .allowsHitTesting(false)
    }

    private func tickerSegment(fontSize: CGFloat, primary: Color, secondary: Color) -> some View {
        HStack(spacing: 18) {
            Text(text.uppercased())
                .font(.system(size: fontSize, weight: .black, design: .monospaced))
                .tracking(1.3)
                .foregroundStyle(
                    LinearGradient(
                        colors: [.white, isGaming ? Color(hex: 0xCFFAFE) : Color(hex: 0xFEF08A), .white],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .shadow(color: primary.opacity(0.85), radius: 5)
                .fixedSize()

            Text("✦")
                .font(.system(size: max(8, fontSize * 0.78), weight: .black))
                .foregroundStyle(secondary)
                .shadow(color: secondary.opacity(0.9), radius: 4)
        }
        .padding(.trailing, 18)
    }
}
