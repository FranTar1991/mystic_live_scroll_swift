import AppKit
import MysticCore
import MysticPlatform
import SwiftUI

public struct TopGifterBadge: Identifiable, Equatable {
    public let id: String
    public let username: String
    public let category: GiftCategory
    public let giftName: String
    public let avatar: NSImage?
    public let updatedAtMs: Int64

    public init(
        id: String,
        username: String,
        category: GiftCategory,
        giftName: String,
        avatar: NSImage?,
        updatedAtMs: Int64 = 0
    ) {
        self.id = id
        self.username = username
        self.category = category
        self.giftName = giftName
        self.avatar = avatar
        self.updatedAtMs = updatedAtMs
    }
}

public enum DrawingAnimationPhase: Equatable, Sendable {
    case idle
    case drawing
    case writingName
    case holding
}

public struct StageTargetFrames: Equatable, Sendable {
    public var portraitRect: CGRect = .zero
    public var signatureRect: CGRect = .zero
}

struct StageTargetFramesKey: PreferenceKey {
    static let defaultValue = StageTargetFrames()
    static func reduce(value: inout StageTargetFrames, nextValue: () -> StageTargetFrames) {
        let next = nextValue()
        if next.portraitRect != .zero { value.portraitRect = next.portraitRect }
        if next.signatureRect != .zero { value.signatureRect = next.signatureRect }
    }
}

public struct ActiveDrawingRenderState {
    public var job: PortraitDrawJob
    public var processed: ProcessedPortraitSketch
    public var giftImage: NSImage?
    public var revealedNSImage: NSImage?
    public var revealProgress: Double = 0
    public var lineArtProgress: Double = 0
    public var frameProgress: Double = 0
    public var signatureProgress: Double = 0
    public var handNormalizedPos: CGPoint = CGPoint(x: 0.5, y: 0.5)
    public var handTiltDeg: Double = 0
    public var handActive: Bool = false
    public var animationPhase: DrawingAnimationPhase = .idle
    public var isHolding: Bool = false
}

struct PaperStageView: View {
    var store: MysticAppStore
    var isCompactBattle: Bool = false
    var isExpandedCameraHud: Bool = false

    private var cornerRadius: CGFloat { (isCompactBattle || isExpandedCameraHud) ? 9 : 6 }

    var body: some View {
        let activeCategory = store.activeRender?.job.tier.category ?? .viewer
        let tierGlow = tierGlowColor(for: activeCategory)

        ZStack {
            if !isCompactBattle {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Color(hex: 0xDDD0B7))
                    .offset(x: 4, y: 5)
                    .rotationEffect(.degrees(1.1))
                    .opacity(0.6)

                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Color(hex: 0xEAE0CC))
                    .offset(x: -3, y: 3)
                    .rotationEffect(.degrees(-0.7))
                    .opacity(0.75)
            }

            ZStack {
                paperBaseFill
                if store.neonThemeEnabled {
                    neonPaperSpotlight
                }
                sheetContent
                tierInnerFrame(category: activeCategory)
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(
                        store.neonThemeEnabled ? Color(hex: 0xE0F2FE).opacity(0.92) : Color.black.opacity(0.14),
                        lineWidth: store.neonThemeEnabled ? 1.1 : 0.8
                    )
            )
            .shadow(
                color: store.neonThemeEnabled || activeCategory != .viewer
                    ? (activeCategory == .viewer ? Color(hex: 0x22E5FF).opacity(0.45) : tierGlow.opacity(store.neonThemeEnabled ? 0.82 : 0.30))
                    : Color.clear,
                radius: store.neonThemeEnabled ? 22 : 12
            )
            .shadow(
                color: store.neonThemeEnabled && activeCategory == .viewer ? Color(hex: 0xFF2BD6).opacity(0.22) : .clear,
                radius: 16,
                x: 4,
                y: -4
            )
            .shadow(
                color: Color.black.opacity(store.neonThemeEnabled ? 0.72 : 0.50),
                radius: 14,
                x: -6,
                y: 12
            )
            .offset(x: store.paperSwapOffsetX)
            .opacity(store.paperSwapOpacity)
        }
        .animation(.easeInOut(duration: 0.25), value: store.paperSwapOffsetX)
    }

    private var paperBaseFill: some View {
        Group {
            if store.neonThemeEnabled {
                RadialGradient(
                    colors: [
                        Color.white,
                        Color(hex: 0xFCF8EE),
                        Color(hex: 0xEFE4CF),
                        Color(hex: 0xDDD0B7)
                    ],
                    center: UnitPoint(x: 0.5, y: 0.34),
                    startRadius: 12,
                    endRadius: 260
                )
            } else {
                LinearGradient(
                    colors: [
                        Color(hex: 0xFBF7EF),
                        Color(hex: 0xF3ECDE),
                        Color(hex: 0xE8DECB)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }

    private var neonPaperSpotlight: some View {
        RadialGradient(
            colors: [
                Color.white.opacity(0.35),
                Color(hex: 0xFFFAE8).opacity(0.16),
                Color(hex: 0x1E1812).opacity(0.06),
                Color(hex: 0x0C090A).opacity(0.20)
            ],
            center: UnitPoint(x: 0.5, y: 0.28),
            startRadius: 8,
            endRadius: 220
        )
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func tierInnerFrame(category: GiftCategory) -> some View {
        if category != .viewer {
            let colors = tierBadgeColors(for: category)
            let framePad: CGFloat = isCompactBattle ? 4 : 7
            let frameRadius = max(3, cornerRadius - 2)
            ZStack {
                RoundedRectangle(cornerRadius: frameRadius)
                    .stroke(
                        colors.ringGlow.opacity(store.neonThemeEnabled ? 0.78 : 0.48),
                        lineWidth: category == .superBig ? 6 : 4.5
                    )
                    .blur(radius: store.neonThemeEnabled ? 5.5 : 3.5)

                RoundedRectangle(cornerRadius: frameRadius)
                    .stroke(
                        colors.ringGlow,
                        lineWidth: category == .superBig ? 2.6 : 2.0
                    )
            }
            .padding(framePad)
            .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private var sheetContent: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            if let render = store.activeRender {
                let portraitSide: CGFloat = isCompactBattle
                    ? min(w * 0.84, h * 0.48)
                    : (isExpandedCameraHud ? min(w * 0.96, h * 0.78) : min(w * 0.93, h * 0.70))
                let topClearance: CGFloat = isCompactBattle ? 16 : (isExpandedCameraHud ? 10 : 24)
                let glowColor = render.job.tier.category == .viewer
                    ? Color(hex: 0x78644B).opacity(0.24)
                    : tierGlowColor(for: render.job.tier.category).opacity(store.neonThemeEnabled ? 0.46 : 0.30)

                ZStack(alignment: .topLeading) {
                    VStack(spacing: (isCompactBattle || isExpandedCameraHud) ? 3 : 6) {
                        Spacer(minLength: topClearance)

                        // Portrait Stage Box — brush-revealed composite painted directly beneath the moving nib
                        ZStack(alignment: .bottomTrailing) {
                            ZStack {
                                // Subtle Gaussian border glow framing the feathered portrait edges
                                RoundedRectangle(cornerRadius: portraitSide * 0.14)
                                    .stroke(glowColor, lineWidth: isCompactBattle ? 4 : 8)
                                    .frame(width: portraitSide * 0.86, height: portraitSide * 0.86)
                                    .blur(radius: isCompactBattle ? 5 : 10)
                                    .opacity(max(0.2, min(1.0, render.lineArtProgress + render.revealProgress)))

                                if let revealedImg = render.revealedNSImage {
                                    Image(nsImage: revealedImg)
                                        .resizable()
                                        .interpolation(.high)
                                        .blendMode(.multiply)
                                        .frame(width: portraitSide, height: portraitSide)
                                }

                                if render.job.tier.category != .viewer && render.job.tier.category != .small && !render.job.isSepia {
                                    let ringColors = tierBadgeColors(for: render.job.tier.category)
                                    let ringDia = portraitSide * 0.92
                                    Circle()
                                        .trim(from: 0, to: render.frameProgress)
                                        .stroke(
                                            ringColors.ringGlow.opacity(0.65),
                                            style: StrokeStyle(lineWidth: isCompactBattle ? 3.5 : 5.5, lineCap: .round)
                                        )
                                        .blur(radius: isCompactBattle ? 2 : 3.5)
                                        .rotationEffect(.degrees(-90))
                                        .frame(width: ringDia, height: ringDia)

                                    Circle()
                                        .trim(from: 0, to: render.frameProgress)
                                        .stroke(
                                            ringColors.ringGlow,
                                            style: StrokeStyle(lineWidth: isCompactBattle ? 1.8 : 2.5, lineCap: .round)
                                        )
                                        .rotationEffect(.degrees(-90))
                                        .frame(width: ringDia, height: ringDia)
                                }
                            }
                            .frame(width: portraitSide, height: portraitSide)
                            .background(
                                GeometryReader { pGeo in
                                    Color.clear.preference(
                                        key: StageTargetFramesKey.self,
                                        value: StageTargetFrames(
                                            portraitRect: pGeo.frame(in: .named("overlayStage")),
                                            signatureRect: .zero
                                        )
                                    )
                                }
                            )

                            if render.job.isGift || render.job.rankReward != nil {
                                giftSketchNote(render: render, portraitSide: portraitSide)
                            }
                        }
                        .frame(width: portraitSide, height: portraitSide)

                        // Handwritten Cursive Signature (@username)
                        let signatureFontSize: CGFloat = isCompactBattle
                            ? 14
                            : (isExpandedCameraHud ? max(21, min(32, w * 0.145)) : 26)
                        Text("@\(render.job.viewer.username)")
                            .font(.custom("Snell Roundhand", size: signatureFontSize).weight(.bold))
                            .foregroundStyle(signatureColor(for: render.job.tier.category))
                            .rotationEffect(.degrees(-1.5))
                            .lineLimit(1)
                            .minimumScaleFactor(0.55)
                            .mask(
                                Rectangle()
                                    .scaleEffect(x: max(0.001, render.signatureProgress), y: 1, anchor: .leading)
                            )
                            .background(
                                GeometryReader { sGeo in
                                    Color.clear.preference(
                                        key: StageTargetFramesKey.self,
                                        value: StageTargetFrames(
                                            portraitRect: .zero,
                                            signatureRect: sGeo.frame(in: .named("overlayStage"))
                                        )
                                    )
                                }
                            )
                            .padding(.horizontal, isExpandedCameraHud ? 4 : 6)

                        if isCompactBattle, let giftName = render.job.giftName, !giftName.isEmpty {
                            Text(render.job.coins > 0 ? "\(render.job.quantity)x \(giftName)" : giftName)
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(Color(hex: 0x5C240C))
                                .lineLimit(1)
                        }

                        Spacer(minLength: isExpandedCameraHud ? 2 : 4)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if render.job.tier.category != .viewer || render.job.badgeOverride != nil || render.job.rankReward != nil {
                        let tColors = (render.job.rankReward ?? 0) >= 4
                            ? (bgTop: Color(hex: 0xD946EF), bgBottom: Color(hex: 0x7E22CE), border: Color(hex: 0xF5D0FE), text: Color.white, ringGlow: Color(hex: 0xD946EF))
                            : tierBadgeColors(for: render.job.tier.category)
                        let pill = Text(badgeTitle(for: render.job))
                            .font(.system(size: isCompactBattle ? 6.5 : 8.5, weight: .black))
                            .tracking(0.8)
                            .padding(.horizontal, isCompactBattle ? 5 : 7)
                            .padding(.vertical, 2)
                            .background(
                                LinearGradient(colors: [tColors.bgTop, tColors.bgBottom], startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: Capsule()
                            )
                            .overlay(Capsule().stroke(tColors.border, lineWidth: 1))
                            .foregroundStyle(tColors.text)

                        if isCompactBattle || store.vipSpotlightActive || store.battleRewardShowcaseActive {
                            pill
                                .padding(.top, isCompactBattle ? 6 : 10)
                                .padding(.leading, isCompactBattle ? 6 : 11)
                        } else {
                            pill
                                .frame(maxWidth: .infinity, alignment: .top)
                                .padding(.top, 9)
                        }
                    }

                    if store.battleRewardShowcaseActive, let battleTeam = render.job.battleTeam {
                        BattleTeamMedalBadge(team: battleTeam, isSpanish: store.language == "es")
                            .frame(width: 48, height: 48)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .padding(.top, 9)
                            .padding(.trailing, 11)
                    } else if render.job.tier.category == .superBig || render.job.rewardRank == 1 {
                        Text("👑")
                            .font(.system(size: isCompactBattle ? 14 : 22))
                            .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .padding(.top, isCompactBattle ? 5 : 8)
                            .padding(.trailing, isCompactBattle ? 6 : 11)
                    }
                }
            } else {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "pencil.and.scribble")
                        .font(.system(size: isCompactBattle ? 24 : 38))
                        .foregroundStyle(Color(hex: 0x4A3828).opacity(0.45))
                    Text(store.statusText)
                        .font(.system(size: isCompactBattle ? 10 : 12.5, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x4A3828).opacity(0.7))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func giftSketchNote(render: ActiveDrawingRenderState, portraitSide: CGFloat) -> some View {
        let giftBoxSize = max(24, portraitSide * 0.28)
        let colors = tierBadgeColors(for: render.job.tier.category)
        return VStack(spacing: 1) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.94))
                    .shadow(color: .black.opacity(0.25), radius: 3, y: 1.5)
                Circle()
                    .stroke(colors.ringGlow, lineWidth: 1.8)
                if let gImg = render.giftImage {
                    Image(nsImage: gImg)
                        .resizable()
                        .scaledToFit()
                        .padding(4)
                } else {
                    Text(render.job.isTop3Reward ? "🏆" : "🎁")
                        .font(.system(size: giftBoxSize * 0.52))
                }
            }
            .frame(width: giftBoxSize, height: giftBoxSize)

            if !isCompactBattle && render.job.isGift {
                Text(store.language == "es" ? "¡Gracias ;D" : "Thank you ;D")
                    .font(.custom("Snell Roundhand", size: 13).weight(.bold))
                    .foregroundStyle(Color(hex: 0x7C2D12))
                    .mask(
                        Rectangle()
                            .scaleEffect(x: max(0.001, render.signatureProgress), y: 1, anchor: .leading)
                    )
            }
        }
        .rotationEffect(.degrees(-3.5))
        .offset(x: isCompactBattle ? 2 : 2, y: 2)
    }

    private func signatureColor(for category: GiftCategory) -> Color {
        switch category {
        case .viewer: return Color(hex: 0x292524)
        case .small: return Color(hex: 0x4A2518)
        case .medium: return Color(hex: 0x8C3412)
        case .big: return Color(hex: 0x8A5600)
        case .superBig: return Color(hex: 0xB45309)
        }
    }

    private func tierGlowColor(for category: GiftCategory) -> Color {
        switch category {
        case .viewer: return Color.black
        case .small: return Color(hex: 0x00F5D4)
        case .medium: return Color(hex: 0xFF1E56)
        case .big: return Color(hex: 0xD946EF)
        case .superBig: return Color(hex: 0xFDE047)
        }
    }

    private func badgeTitle(for job: PortraitDrawJob) -> String {
        if let custom = job.badgeOverride, !custom.isEmpty {
            return custom
        }
        if let rank = job.rankReward {
            return "TOP #\(rank)"
        }
        return tierDisplayName(for: job.tier.category)
    }
}

/// Team-colored ribbon medal shown in the upper-right corner of the paper sheet during Battle Mode podium showcase.
private struct BattleTeamMedalBadge: View {
    let team: BattleTeam
    let isSpanish: Bool

    var body: some View {
        let isBlue = team == .blue
        let label = isBlue ? (isSpanish ? "AZUL" : "BLUE") : (isSpanish ? "ROJO" : "RED")
        let ribL = isBlue ? Color(hex: 0x1D4ED8) : Color(hex: 0xB91C1C)
        let ribR = isBlue ? Color(hex: 0x60A5FA) : Color(hex: 0xF87171)
        let rim = isBlue ? Color(hex: 0x2563EB) : Color(hex: 0xDC2626)
        let inner = isBlue ? Color(hex: 0x93C5FD) : Color(hex: 0xFCA5A5)
        let stroke = isBlue ? Color(hex: 0x1E3A8A) : Color(hex: 0x7F1D1D)
        let innerStroke = isBlue ? Color(hex: 0x1D4ED8) : Color(hex: 0xB91C1C)
        let textCol = isBlue ? Color(hex: 0x172554) : Color(hex: 0x450A0A)

        Canvas { context, size in
            let sx = size.width / 120.0
            let sy = size.height / 120.0
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * sx, y: y * sy) }

            // Left ribbon
            var leftRibbon = Path()
            leftRibbon.move(to: pt(36, 12))
            leftRibbon.addLine(to: pt(56, 12))
            leftRibbon.addLine(to: pt(64, 46))
            leftRibbon.addLine(to: pt(46, 46))
            leftRibbon.closeSubpath()
            context.fill(leftRibbon, with: .color(ribL))
            context.stroke(leftRibbon, with: .color(stroke), style: StrokeStyle(lineWidth: 3.5 * sx, lineJoin: .round))

            // Right ribbon
            var rightRibbon = Path()
            rightRibbon.move(to: pt(84, 12))
            rightRibbon.addLine(to: pt(64, 12))
            rightRibbon.addLine(to: pt(56, 46))
            rightRibbon.addLine(to: pt(74, 46))
            rightRibbon.closeSubpath()
            context.fill(rightRibbon, with: .color(ribR))
            context.stroke(rightRibbon, with: .color(stroke), style: StrokeStyle(lineWidth: 3.5 * sx, lineJoin: .round))

            // Outer medallion circle
            let outerRect = CGRect(x: 26 * sx, y: 36 * sy, width: 68 * sx, height: 68 * sy)
            context.fill(Path(ellipseIn: outerRect), with: .color(rim))
            context.stroke(Path(ellipseIn: outerRect), with: .color(stroke), lineWidth: 4.5 * sx)

            // Inner disc
            let innerRect = CGRect(x: 34 * sx, y: 44 * sy, width: 52 * sx, height: 52 * sy)
            context.fill(Path(ellipseIn: innerRect), with: .color(inner))
            context.stroke(Path(ellipseIn: innerRect), with: .color(innerStroke), lineWidth: 2.5 * sx)

            // Glossy white highlight arc
            var arc = Path()
            arc.addArc(
                center: pt(60, 70),
                radius: 22 * sx,
                startAngle: .degrees(215),
                endAngle: .degrees(300),
                clockwise: false
            )
            context.stroke(arc, with: .color(.white.opacity(0.68)), style: StrokeStyle(lineWidth: 3.6 * sx, lineCap: .round))

            // Team label
            let fontSize = (label.count >= 4 ? 15.0 : 18.0) * sx
            context.draw(
                Text(label)
                    .font(.system(size: fontSize, weight: .black))
                    .foregroundStyle(textCol),
                at: pt(60, 70)
            )
        }
        .shadow(color: .black.opacity(0.28), radius: 4, y: 2)
        .allowsHitTesting(false)
    }
}
