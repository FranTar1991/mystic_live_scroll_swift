import MysticCore
import MysticPlatform
import SwiftUI

extension OverlayWindowView {
    // MARK: - Top Gifters Podium Carousel

    @ViewBuilder
    func topGiftersRack() -> some View {
        let isNeon = store.neonThemeEnabled
        let items = store.topGifters

        if items.count > 5 {
            let chipWidth: CGFloat = 76
            let chipSpacing: CGFloat = 8
            let stepW = chipWidth + chipSpacing
            let groupW = CGFloat(items.count) * stepW
            let durationSec = max(12.0, Double(items.count) * 2.6)

            TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { timeline in
                let cycle = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: durationSec)
                let offsetX = -groupW * CGFloat(cycle / durationSec)

                HStack(alignment: .bottom, spacing: chipSpacing) {
                    ForEach(0..<2, id: \.self) { _ in
                        HStack(alignment: .bottom, spacing: chipSpacing) {
                            ForEach(items) { gifter in
                                topGifterChip(gifter, isNeon: isNeon, fixedWidth: chipWidth)
                            }
                        }
                    }
                }
                .padding(.top, 16)
                .offset(x: offsetX)
                .frame(width: stageW - 16, alignment: .bottomLeading)
                .clipped()
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .black, location: 0.05),
                            .init(color: .black, location: 0.95),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
            }
            .drawingGroup()
        } else {
            HStack(alignment: .bottom, spacing: 5) {
                Spacer(minLength: 0)
                ForEach(items) { gifter in
                    topGifterChip(gifter, isNeon: isNeon, fixedWidth: nil)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 16)
        }
    }

    private func topGifterChip(_ gifter: TopGifterBadge, isNeon: Bool, fixedWidth: CGFloat?) -> some View {
        let colors = tierBadgeColors(for: gifter.category)
        let ringSize: CGFloat = isNeon
            ? (gifter.category == .superBig ? 62 : 56)
            : (gifter.category == .superBig ? 68 : 62)

        let chipCardGradient: [Color] = {
            switch gifter.category {
            case .superBig: return [Color(hex: 0x3730A3).opacity(0.92), Color(hex: 0x110E30).opacity(0.96)]
            case .big: return [Color(hex: 0x2E0C44).opacity(0.88), Color(hex: 0x10061A).opacity(0.94)]
            case .medium: return [Color(hex: 0x2E0A18).opacity(0.88), Color(hex: 0x0E060C).opacity(0.94)]
            default: return [Color(hex: 0x081622).opacity(0.86), Color(hex: 0x070810).opacity(0.94)]
            }
        }()

        let chipBorder: Color = {
            switch gifter.category {
            case .superBig: return Color(hex: 0xFDE047).opacity(0.94)
            case .big: return Color(hex: 0xD946EF).opacity(0.85)
            case .medium: return Color(hex: 0xFF1E56).opacity(0.82)
            default: return Color(hex: 0x22D3EE).opacity(0.68)
            }
        }()

        return VStack(spacing: 2) {
            ZStack(alignment: .bottomTrailing) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [colors.bgTop, colors.bgBottom, colors.border],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: ringSize, height: ringSize)
                        .shadow(color: colors.ringGlow.opacity(isNeon ? 0.85 : 0.65), radius: isNeon ? 10 : 8)

                    if let av = gifter.avatar {
                        Image(nsImage: av)
                            .resizable()
                            .scaledToFill()
                            .frame(width: ringSize - 6, height: ringSize - 6)
                            .clipShape(Circle())
                    } else {
                        Text(String(gifter.username.prefix(1)).uppercased())
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: ringSize - 6, height: ringSize - 6)
                            .background(Color(hex: 0x1C1917), in: Circle())
                    }
                }
                .overlay(alignment: .top) {
                    if gifter.category == .superBig {
                        Text("👑")
                            .font(.system(size: 18))
                            .offset(y: -14)
                    }
                }

                // 4:30 clock corner Gift badge
                ZStack {
                    Circle().fill(Color(hex: 0x0F121C).opacity(0.94))
                    Circle().stroke(colors.border, lineWidth: 1.4)
                    Image(nsImage: GiftArtwork.image(forGiftName: gifter.giftName))
                        .resizable()
                        .scaledToFit()
                        .padding(3.5)
                }
                .frame(width: 24, height: 24)
                .offset(x: 4, y: 3)
            }

            Text(tierDisplayName(for: gifter.category))
                .font(.system(size: 7.5, weight: .black))
                .tracking(0.6)
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(
                    LinearGradient(colors: [colors.bgTop, colors.bgBottom], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 4)
                )
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(colors.border, lineWidth: 0.8))
                .foregroundStyle(colors.text)

            Text(gifter.username)
                .font(.system(size: 8.5, weight: .bold))
                .lineLimit(1)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(Color(hex: 0x080A14).opacity(0.9), in: Capsule())
                .overlay(
                    Capsule().stroke(
                        isNeon ? Color(hex: 0x22E5FF).opacity(0.55) : Color(hex: 0xFBBF24).opacity(0.35),
                        lineWidth: 0.8
                    )
                )
                .foregroundStyle(Color(hex: 0xF8FAFC))
        }
        .padding(.horizontal, isNeon ? 5 : 1)
        .padding(.vertical, isNeon ? 5 : 1)
        .background {
            if isNeon {
                CyberBevelShape(cut: 9)
                    .fill(LinearGradient(colors: chipCardGradient, startPoint: .top, endPoint: .bottom))
            }
        }
        .overlay {
            if isNeon {
                CyberBevelShape(cut: 9)
                    .strokeBorder(chipBorder, lineWidth: 1.2)
            }
        }
        .shadow(color: isNeon ? colors.ringGlow.opacity(0.55) : .clear, radius: 10)
        .frame(width: fixedWidth)
        .frame(maxWidth: fixedWidth == nil ? 83 : fixedWidth)
    }

    // MARK: - Battle Tug-of-War HUD & CTA

    var tugOfWarHud: some View {
        BattleTugOfWarHudView(
            redCount: store.redTeam.count,
            blueCount: store.blueTeam.count,
            redPoints: store.redTotalPoints,
            bluePoints: store.blueTotalPoints,
            isSpanish: store.language == "es",
            isFinalPush: store.isFinalPushActive,
            isPaused: store.isPaused || store.victoryBannerActive
        ) {
            timerPill(compact: true)
        }
    }

    var battleCtaBanner: some View {
        let shape = CyberBevelShape(cut: 8)
        return HStack(spacing: 6) {
            Text("⚡").font(.system(size: 11))
            Text(store.battleCtaLabel.uppercased())
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .tracking(1.0)
                .foregroundStyle(Color(hex: 0xFEF9C3))
                .shadow(color: .black.opacity(0.85), radius: 2, y: 1)
            Text("⚡").font(.system(size: 11))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 5.5)
        .background(
            shape.fill(
                LinearGradient(
                    colors: [Color(hex: 0x991B1B).opacity(0.92), Color(hex: 0x0F172A).opacity(0.94), Color(hex: 0x1D4ED8).opacity(0.92)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
        )
        .overlay(
            shape.strokeBorder(
                LinearGradient(
                    colors: [Color(hex: 0xFCA5A5), Color(hex: 0xFDE047), Color(hex: 0x7DD3FC)],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                lineWidth: 1.35
            )
        )
        .shadow(color: Color(hex: 0xFACC15).opacity(0.38), radius: 8)
    }

    // MARK: - Layer 6: Tier Gift Shout-Out Banner

    @ViewBuilder
    func shoutoutBannerOverlay(_ shoutout: ShoutoutBannerState, isDragPreview: Bool) -> some View {
        let isLiveBattle = store.battleModeActive && !store.battleRewardShowcaseActive && !isDragPreview
        let isVipLayout = isDragPreview
            ? (store.captionEditTargetVip || store.vipSpotlightActive || store.battleRewardShowcaseActive)
            : (store.vipSpotlightActive || store.battleRewardShowcaseActive)

        if isLiveBattle {
            let boxWidth = stageW * 0.44
            shoutoutCardView(shoutout)
                .frame(width: boxWidth)
                .scaleEffect(0.62, anchor: .top)
                .offset(x: (stageW - boxWidth) * 0.5, y: stageH * 0.546)
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.78).combined(with: .opacity).combined(with: .offset(y: 18)),
                    removal: .opacity
                ))
                .animation(.spring(response: 0.42, dampingFraction: 0.68), value: shoutout.id)
                .allowsHitTesting(false)
        } else {
            let box = isVipLayout ? store.vipCaptionBox : store.captionBox
            let boxWidth = stageW * CGFloat(box.widthPct / 100.0)
            let boxLeft = stageW * CGFloat(box.xPct / 100.0)
            let boxTop = stageH * CGFloat(box.yPct / 100.0)
            let scale = CGFloat(box.scalePct / 100.0)

            shoutoutCardView(shoutout)
                .overlay {
                    if isDragPreview {
                        RoundedRectangle(cornerRadius: 15)
                            .stroke(style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                            .foregroundStyle(Color(hex: 0xFDE047))
                            .padding(-4)
                    }
                }
                .overlay(alignment: .top) {
                    if isDragPreview {
                        Text(store.language == "es" ? "✥ Arrastra para mover" : "✥ Drag to position")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color(hex: 0xFEF08A))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color(hex: 0x0F172A).opacity(0.92), in: Capsule())
                            .overlay(Capsule().stroke(Color(hex: 0xFDE047).opacity(0.8), lineWidth: 1))
                            .offset(y: -24)
                    }
                }
                .frame(width: boxWidth)
                .scaleEffect(scale, anchor: .top)
                .offset(x: boxLeft, y: boxTop)
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.78).combined(with: .opacity).combined(with: .offset(y: 18)),
                    removal: .opacity
                ))
                .animation(.spring(response: 0.42, dampingFraction: 0.68), value: shoutout.id)
                .allowsHitTesting(isDragPreview)
                .gesture(
                    DragGesture(coordinateSpace: .named("overlayStage"))
                        .onChanged { value in
                            guard isDragPreview else { return }
                            if captionDragOrigin == nil {
                                let cur = isVipLayout ? store.vipCaptionBox : store.captionBox
                                captionDragOrigin = (cur.xPct, cur.yPct)
                            }
                            let origin = captionDragOrigin ?? (box.xPct, box.yPct)
                            let dxPct = Double(value.translation.width / stageW) * 100.0
                            let dyPct = Double(value.translation.height / stageH) * 100.0
                            let nx = max(0.0, min(95.0, ((origin.x + dxPct) * 2.0).rounded() / 2.0))
                            let ny = max(0.0, min(95.0, ((origin.y + dyPct) * 2.0).rounded() / 2.0))
                            if isVipLayout {
                                store.vipCaptionBox.xPct = nx
                                store.vipCaptionBox.yPct = ny
                            } else {
                                store.captionBox.xPct = nx
                                store.captionBox.yPct = ny
                            }
                        }
                        .onEnded { _ in
                            captionDragOrigin = nil
                        }
                )
        }
    }

    @ViewBuilder
    private func shoutoutCardView(_ shoutout: ShoutoutBannerState) -> some View {
        let isEs = store.language == "es"
        let prefixText = isEs ? "Tenemos a" : "We have"
        let connectorText = isEs ? "de" : "in"
        let cleanHandle = shoutout.username.hasPrefix("@") ? shoutout.username : "@\(shoutout.username)"
        let tierSuffix: String = {
            switch shoutout.category {
            case .superBig: return "👑"
            case .big: return "★"
            default: return "✦"
            }
        }()
        let pillLabel = "\(shoutout.categoryLabel.uppercased()) \(tierSuffix)"

        let cardColors: [Color] = {
            switch shoutout.category {
            case .superBig:
                return [Color(hex: 0x1E1B4B).opacity(0.97), Color(hex: 0x4F46E5).opacity(0.94), Color(hex: 0x312E81).opacity(0.97)]
            case .big:
                return [Color(hex: 0x581C87).opacity(0.96), Color(hex: 0xA855F7).opacity(0.94), Color(hex: 0x6B21A8).opacity(0.96)]
            default:
                return [Color(hex: 0x881337).opacity(0.96), Color(hex: 0xE11D48).opacity(0.94), Color(hex: 0x881337).opacity(0.96)]
            }
        }()

        let borderStroke: Color = {
            switch shoutout.category {
            case .superBig: return Color(hex: 0xFDE047)
            case .big: return Color(hex: 0xE879F9)
            default: return Color(hex: 0xFF2E7A)
            }
        }()

        let glowColor: Color = {
            switch shoutout.category {
            case .superBig: return Color(hex: 0xFDE047)
            case .big: return Color(hex: 0xD946EF)
            default: return Color(hex: 0xFF1E56)
            }
        }()

        VStack(spacing: 4) {
            if shoutout.category == .superBig {
                Text("👑")
                    .font(.system(size: 28))
                    .shadow(color: Color(hex: 0xFACC15).opacity(0.95), radius: 10)
            }

            HStack(spacing: 5) {
                Text(prefixText)
                    .font(.system(size: shoutout.category == .superBig ? 14 : 13, weight: .black))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.92), radius: 2, y: 1.5)

                Text(cleanHandle)
                    .font(.system(size: shoutout.category == .superBig ? 15 : 13.5, weight: .black))
                    .foregroundStyle(shoutout.category == .superBig ? .white : Color(hex: 0xFEF08A))
                    .shadow(color: Color(hex: 0xFACC15).opacity(0.85), radius: 6)
                    .lineLimit(1)
            }

            HStack(spacing: 5) {
                Text(connectorText)
                    .font(.system(size: shoutout.category == .superBig ? 14 : 13, weight: .black))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.92), radius: 2, y: 1.5)

                Text(pillLabel)
                    .font(.system(size: shoutout.category == .superBig ? 13 : 12, weight: .black))
                    .tracking(0.6)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 2.5)
                    .background(shoutoutCategoryPillBackground(for: shoutout.category), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(shoutout.category == .medium ? Color(hex: 0xFDE047) : Color(hex: 0xFFFBEB), lineWidth: 1.5)
                    )
                    .foregroundStyle(shoutout.category == .medium ? .white : (shoutout.category == .big ? Color(hex: 0x2E1065) : Color(hex: 0x140600)))
                    .shadow(color: glowColor.opacity(0.82), radius: 8)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, shoutout.category == .superBig ? 14 : 12)
        .padding(.vertical, shoutout.category == .superBig ? 11 : 8)
        .background(
            LinearGradient(colors: cardColors, startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 15)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15)
                .stroke(borderStroke, lineWidth: shoutout.category == .superBig ? 3 : (shoutout.category == .big ? 2.5 : 2))
        )
        .overlay {
            if shoutout.category != .medium {
                RoundedRectangle(cornerRadius: 13)
                    .stroke(Color(hex: 0xFDE047).opacity(shoutout.category == .superBig ? 0.60 : 0.45), lineWidth: 1.5)
                    .padding(3)
            }
        }
        .shadow(color: glowColor.opacity(0.85), radius: shoutout.category == .superBig ? 22 : 14)
        .shadow(color: .black.opacity(0.72), radius: 12, y: 6)
    }

    private func shoutoutCategoryPillBackground(for category: GiftCategory) -> LinearGradient {
        switch category {
        case .superBig:
            return LinearGradient(colors: [.white, Color(hex: 0xFEF08A), Color(hex: 0xF59E0B)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .big:
            return LinearGradient(colors: [Color(hex: 0xF0ABFC), Color(hex: 0xFDE047)], startPoint: .topLeading, endPoint: .bottomTrailing)
        default:
            return LinearGradient(colors: [Color(hex: 0x4C0519), Color(hex: 0x700B29)], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    // MARK: - Queue Counters & Country Soap Bubbles

    func queueCountersBadge(compact: Bool) -> some View {
        let isNeon = store.neonThemeEnabled
        return VStack(spacing: 3) {
            HStack(spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    Text("\(store.premiumQueueCount)")
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .foregroundStyle(Color(hex: 0xFDE047))
                        .frame(width: 30, height: 24)
                        .background(Color(hex: 0x181030).opacity(0.94), in: CyberBevelShape(cut: isNeon ? 4.5 : 0))
                        .clipShape(RoundedRectangle(cornerRadius: isNeon ? 2 : 7))
                        .overlay {
                            if isNeon {
                                CyberBevelShape(cut: 4.5).strokeBorder(Color(hex: 0xFACC15), lineWidth: 1.2)
                            } else {
                                RoundedRectangle(cornerRadius: 7).stroke(Color(hex: 0xFACC15), lineWidth: 1.2)
                            }
                        }
                        .shadow(color: isNeon ? Color(hex: 0xFACC15).opacity(0.55) : .clear, radius: 7)
                    Text("👑").font(.system(size: 11)).offset(x: 5, y: -7)
                }

                Text("\(store.freeQueueCount)")
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 24)
                    .background(Color(hex: 0x070B1A).opacity(0.94), in: CyberBevelShape(cut: isNeon ? 4.5 : 0))
                    .clipShape(RoundedRectangle(cornerRadius: isNeon ? 2 : 7))
                    .overlay {
                        if isNeon {
                            CyberBevelShape(cut: 4.5).strokeBorder(Color(hex: 0x22E5FF).opacity(0.88), lineWidth: 1.2)
                        } else {
                            RoundedRectangle(cornerRadius: 7).stroke(Color(hex: 0x22E5FF).opacity(0.62), lineWidth: 1.2)
                        }
                    }
                    .shadow(color: isNeon ? Color(hex: 0x22E5FF).opacity(0.50) : .clear, radius: 7)
            }
            if !compact {
                Text(store.language == "es" ? "EN ESPERA" : "WAITING")
                    .font(.system(size: 8, weight: .heavy, design: isNeon ? .monospaced : .default))
                    .tracking(0.8)
                    .foregroundStyle(isNeon ? Color(hex: 0xA5F3FC) : Color(hex: 0xFEF3C7))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 1.5)
                    .background((isNeon ? Color(hex: 0x070917) : Color(hex: 0x0E0A07)).opacity(0.88), in: Capsule())
                    .overlay(Capsule().stroke((isNeon ? Color(hex: 0x22E5FF) : Color(hex: 0xEAB308)).opacity(isNeon ? 0.52 : 0.35), lineWidth: 0.8))
            }
        }
        .scaleEffect(compact ? 0.82 : 1.0)
    }

    func countrySoapBubble(_ item: CountryBubbleItem, now: Date) -> some View {
        let elapsed = max(0.0, now.timeIntervalSince(item.spawnedAt))
        let travelT = min(1.0, elapsed / max(0.1, item.travelDurationSec))
        let easeU = 1.0 - pow(1.0 - travelT, 2.0)
        let invU = 1.0 - easeU
        let bezierX = invU * invU * item.startX + 2.0 * invU * easeU * item.ctrlX + easeU * easeU * item.targetX
        let bezierY = invU * invU * item.startY + 2.0 * invU * easeU * item.ctrlY + easeU * easeU * item.targetY
        let wobbleFade = 1.0 - travelT * 0.72
        let wobbleX = sin(elapsed * 4.2 + item.wobblePhase) * 0.011 * wobbleFade
        let wobbleY = cos(elapsed * 3.5 + item.wobblePhase) * 0.008 * wobbleFade

        let rawX = bezierX + wobbleX
        let curX = item.isRightSide ? max(0.70, rawX) : min(0.30, rawX)
        let curY = max(0.10, min(0.95, bezierY + wobbleY))
        let anchorX = stageW * (travelT >= 1.0 ? item.targetX : curX)
        let anchorY = stageH * (travelT >= 1.0 ? item.targetY : curY)

        let isPopped = elapsed >= item.travelDurationSec
        let tAfterPop = max(0.0, elapsed - item.travelDurationSec)
        let d = CGFloat(item.diameter)

        let rimTint: Color = item.team == .red
            ? Color(hex: 0xF87171)
            : (item.team == .blue ? Color(hex: 0x60A5FA) : Color(hex: 0x7DD3FC))

        let swellProg = min(1.0, tAfterPop / 0.22)
        let launchScale = travelT < 0.12 ? (0.58 + (travelT / 0.12) * 0.42) : 1.0
        let breathScale = 1.0 + sin(elapsed * 5.0 + item.wobblePhase) * 0.035
        let bubbleScale = isPopped ? (1.0 + 0.42 * swellProg) : (launchScale * breathScale)
        let bubbleOpacity = isPopped ? max(0.0, 1.0 - swellProg) : min(1.0, elapsed / 0.14)

        let ringProg = min(1.0, tAfterPop / 0.52)
        let ringScale = 0.55 + 1.15 * (1.0 - pow(1.0 - ringProg, 2.0))
        let ringOpacity = isPopped ? max(0.0, (1.0 - ringProg) * 0.90) : 0.0

        let dropProg = min(1.0, tAfterPop / 0.58)
        let dropEase = 1.0 - pow(1.0 - dropProg, 2.0)
        let dropOpacity = isPopped ? max(0.0, 1.0 - dropProg) : 0.0

        let labelProg = min(1.0, tAfterPop / 1.85)
        let labelFadeIn = min(1.0, tAfterPop / 0.12)
        let labelFadeOut = labelProg > 0.65 ? max(0.0, 1.0 - (labelProg - 0.65) / 0.35) : 1.0
        let labelOpacity = isPopped ? (labelFadeIn * labelFadeOut) : 0.0
        let labelDriftY = -36.0 * labelProg

        return ZStack {
            if bubbleOpacity > 0.01 {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    .white.opacity(0.45),
                                    rimTint.opacity(0.24),
                                    Color(hex: 0xC084FC).opacity(0.18),
                                    .white.opacity(0.06)
                                ],
                                center: UnitPoint(x: 0.30, y: 0.25),
                                startRadius: 2,
                                endRadius: d * 0.56
                            )
                        )
                        .frame(width: d, height: d)
                        .overlay(
                            Circle()
                                .stroke(
                                    LinearGradient(
                                        colors: [.white.opacity(0.90), rimTint.opacity(0.75), Color(hex: 0xF472B6).opacity(0.65), .white.opacity(0.85)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.7
                                )
                        )
                        .overlay(alignment: .topLeading) {
                            Ellipse()
                                .fill(Color.white.opacity(0.72))
                                .frame(width: d * 0.30, height: d * 0.15)
                                .rotationEffect(.degrees(-28))
                                .offset(x: d * 0.16, y: d * 0.13)
                        }
                        .shadow(color: rimTint.opacity(0.45), radius: 7)

                    Text(item.flag)
                        .font(.system(size: d * 0.50))
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                }
                .scaleEffect(bubbleScale)
                .opacity(bubbleOpacity)
                .overlay(alignment: .bottom) {
                    if !isPopped {
                        Text("@\(item.username)")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(Color.black.opacity(0.78), in: Capsule())
                            .offset(y: 13)
                    }
                }
            }

            if isPopped && ringOpacity > 0.01 {
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [.white.opacity(0.95), rimTint.opacity(0.85)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 2.2
                    )
                    .frame(width: d, height: d)
                    .scaleEffect(ringScale)
                    .opacity(ringOpacity)
            }

            if isPopped && dropOpacity > 0.01 {
                ForEach(0..<10, id: \.self) { idx in
                    let angle = Double(idx) * (2.0 * .pi / 10.0) + item.wobblePhase
                    let radius = (Double(d) * 0.36) + (Double(d) * 0.85) * dropEase
                    Circle()
                        .fill(idx.isMultiple(of: 2) ? Color.white.opacity(0.92) : rimTint.opacity(0.92))
                        .frame(width: 4.5, height: 4.5)
                        .offset(x: cos(angle) * radius, y: sin(angle) * radius)
                        .opacity(dropOpacity)
                }
            }

            if isPopped && labelOpacity > 0.01 {
                VStack(spacing: 1) {
                    Text("@\(item.username)")
                        .font(.system(size: 9.5, weight: .heavy))
                        .foregroundStyle(Color(hex: 0xFDE047))
                        .lineLimit(1)
                    Text("\(item.flag) \(item.countryName)")
                        .font(.system(size: 10.5, weight: .heavy))
                        .foregroundStyle(Color(hex: 0x7DD3FC))
                        .lineLimit(1)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.black.opacity(0.84), in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(rimTint.opacity(0.55), lineWidth: 1))
                .shadow(color: .black.opacity(0.45), radius: 5, y: 2)
                .offset(y: labelDriftY)
                .opacity(labelOpacity)
            }
        }
        .position(x: anchorX, y: anchorY)
        .allowsHitTesting(false)
    }
}
