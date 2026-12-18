import MysticCore
import MysticPlatform
import SwiftUI

struct OverlayWindowView: View {
    var store: MysticAppStore
    @Environment(\.openWindow) var openWindow
    @State var stageFrames = StageTargetFrames()
    @State var captionDragOrigin: (x: Double, y: Double)?
    @State var rankingHudDragOrigin: (x: Double, y: Double)?
    @State var canvasHudDragOrigin: (x: Double, y: Double)?

    let stageW: CGFloat = 450
    let stageH: CGFloat = 800

    var body: some View {
        let finaleActive = store.countdownFinaleActive
        let finaleUrgent = store.countdownFinaleUrgent

        GeometryReader { winGeo in
            let scale = max(0.3, min(winGeo.size.width / stageW, winGeo.size.height / stageH))

            ZStack {
                Color(hex: 0x05040A)

                ZStack(alignment: .topLeading) {
                backgroundLayer

                if store.battleModeActive && !store.battleRewardShowcaseActive {
                    battleModeStage()
                } else if store.layoutMode == .split && !store.battleModeActive {
                    splitModeStage()
                } else {
                    standardOrShowcaseStage()
                }

                // Layer 4.0: Country Flag Soap Bubbles (scoped TimelineView runs only while bubbles are active)
                if store.flagBubblesEnabled && !store.activeCountryBubbles.isEmpty && !store.vipSpotlightActive && !store.battleRewardShowcaseActive {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                        ZStack(alignment: .topLeading) {
                            ForEach(store.activeCountryBubbles) { bubble in
                                countrySoapBubble(bubble, now: timeline.date)
                            }
                        }
                        .frame(width: stageW, height: stageH)
                    }
                    .allowsHitTesting(false)
                    .zIndex(35)
                }

                // Layer 4.1: Configurable Futuristic Marquee Banner (shown in podium slot when no gifters yet)
                if !store.battleModeActive && !store.vipSpotlightActive && !store.battleRewardShowcaseActive && store.hasActivePodiumEmptyBanner {
                    let bCfg = store.podiumBannerLayout
                    let bW = stageW * CGFloat(bCfg.widthPct / 100.0)
                    let bH = CGFloat(bCfg.heightPt)
                    let bX = stageW * CGFloat(bCfg.xPct / 100.0)
                    let bY = stageH * CGFloat(bCfg.yPct / 100.0)
                    let cleanHide = store.layoutMode == .split && store.cameraFullscreenActive && store.cameraCleanViewActive
                    PodiumTickerBannerView(
                        text: store.podiumEmptyBannerText.trimmingCharacters(in: .whitespacesAndNewlines),
                        height: bH,
                        isGaming: store.neonThemeEnabled
                    )
                    .frame(width: bW, height: bH)
                    .giftBombScramble(active: store.giftBombScrambled, deg: 3.2, dx: -10, dy: -8)
                    .position(x: bX, y: bY)
                    .opacity(cleanHide ? 0 : 1)
                    .animation(.easeInOut(duration: 0.25), value: cleanHide)
                    .zIndex(30)
                }

                // Layer 4.2: Persistent Queue Counters (Upper-Left of Paper in Standard/Split; Upper-Left of Camera below LIVE CAM in Fullscreen)
                if !store.battleModeActive && !store.vipSpotlightActive && !store.battleRewardShowcaseActive {
                    let isSplit = store.layoutMode == .split
                    let isCamFull = isSplit && store.cameraFullscreenActive
                    let camRect = expandedCameraRect
                    let badgeX: CGFloat = isCamFull
                        ? camRect.minX + 43
                        : (isSplit ? stageW * 0.505 + 34 : stageW * 0.354 + 39)
                    let badgeY: CGFloat = isCamFull
                        ? camRect.minY + 51
                        : (isSplit ? stageH * 0.185 + 23 : stageH * 0.19 + 26)
                    queueCountersBadge(compact: false)
                        .scaleEffect(isCamFull ? 0.78 : (isSplit ? 0.82 : 0.90))
                        .giftBombScramble(active: store.giftBombScrambled, deg: -10.5, dx: 14, dy: -8)
                        .position(x: badgeX, y: badgeY)
                        .opacity(store.cameraCleanViewActive ? 0 : 1)
                        .allowsHitTesting(!store.cameraCleanViewActive)
                        .animation(.easeInOut(duration: 0.32), value: !store.topGifters.isEmpty && !store.cameraCleanViewActive)
                        .animation(.easeInOut(duration: 0.25), value: store.cameraCleanViewActive)
                        .zIndex(42)
                }

                // Layer 4.7: Final 10-Second Countdown Edge Flash Vignette (scoped TimelineView runs only during final 10s)
                if finaleActive {
                    TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { timeline in
                        let period = finaleUrgent ? 0.5 : 1.0
                        let pulse = 0.5 - 0.5 * cos((2.0 * Double.pi * timeline.date.timeIntervalSinceReferenceDate) / period)
                        let finaleFlashOpacity = 0.22 + 0.70 * pulse
                        ZStack {
                            RadialGradient(
                                colors: [
                                    Color.clear,
                                    Color(hex: 0xFBBF24).opacity(0.24),
                                    Color(hex: 0xEF4444).opacity(0.48)
                                ],
                                center: .center,
                                startRadius: 180,
                                endRadius: 430
                            )
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(
                                    finaleUrgent ? Color(hex: 0xF87171).opacity(0.75) : Color(hex: 0xFDE047).opacity(0.50),
                                    lineWidth: finaleUrgent ? 14 : 10
                                )
                                .blur(radius: finaleUrgent ? 16 : 12)
                        }
                        .frame(width: stageW, height: stageH)
                        .opacity(finaleFlashOpacity)
                    }
                    .allowsHitTesting(false)
                    .zIndex(44)
                }

                // Layer 4.8: Gift Impact Radial Shockwave Flash
                if store.giftImpactFlashOpacity > 0.005 {
                    RadialGradient(
                        colors: [
                            Color(hex: 0xFFFBEB).opacity(0.85),
                            Color(hex: 0xFBBF24).opacity(0.56),
                            Color(hex: 0xEF4444).opacity(0.34),
                            Color(hex: 0x7F1D1D).opacity(0.25)
                        ],
                        center: UnitPoint(x: 0.54, y: 0.48),
                        startRadius: 8,
                        endRadius: 430
                    )
                    .frame(width: stageW, height: stageH)
                    .scaleEffect(store.giftImpactFlashScale)
                    .opacity(store.giftImpactFlashOpacity)
                    .blendMode(.screen)
                    .allowsHitTesting(false)
                    .zIndex(46)
                }

                // Layer 5: Photorealistic Studio Artist Hand (in War Mode rendered inside battleModeStage behind Blue Team ranking)
                if !(store.battleModeActive && !store.battleRewardShowcaseActive)
                    && !store.cameraCleanViewActive
                    && (!store.cameraFullscreenActive || store.fullscreenCanvasHud.visible || store.vipSpotlightActive) {
                    artistHandOverlay
                        .zIndex(50)
                }

                // Layer 6: Premium Animated Gift Shout-Out Caption Banner
                if store.captionEditMode {
                    let preview = ShoutoutBannerState(
                        username: "Fran_tardencilla",
                        category: .superBig,
                        categoryLabel: "Leyenda"
                    )
                    shoutoutBannerOverlay(preview, isDragPreview: true)
                        .zIndex(62)
                } else if let shoutout = store.activeShoutout,
                          !(store.layoutMode == .split && !store.battleModeActive && !store.vipSpotlightActive) {
                    shoutoutBannerOverlay(shoutout, isDragPreview: false)
                        .zIndex(store.battleModeActive && !store.battleRewardShowcaseActive ? 48 : 56)
                }

                // Layer 7: Subtle Lower-Left Overlay Quick Controls
                overlayQuickControlsBar
                    .frame(width: stageW - 20, alignment: .leading)
                    .position(x: stageW * 0.5, y: stageH - 18)
                    .zIndex(60)
            }
            .frame(width: stageW, height: stageH)
            .clipShape(RoundedRectangle(cornerRadius: finaleActive ? 16 : 0))
            .overlay(
                RoundedRectangle(cornerRadius: finaleActive ? 16 : 0)
                    .stroke(
                        finaleActive
                            ? (finaleUrgent ? Color(hex: 0xF87171).opacity(0.88) : Color(hex: 0xFBBF24).opacity(0.72))
                            : Color.clear,
                        lineWidth: finaleUrgent ? 3 : 2
                    )
            )
            .shadow(
                color: finaleActive ? Color(hex: 0xEF4444).opacity(finaleUrgent ? 0.72 : 0.48) : .clear,
                radius: finaleUrgent ? 20 : 14
            )
            .scaleEffect(store.giftShakeScale * (finaleActive ? 0.975 : 1.0))
            .rotationEffect(.degrees(store.giftShakeAngle))
            .offset(store.giftShakeOffset)
            .animation(.easeOut(duration: 0.25), value: finaleActive)
            .frame(width: stageW, height: stageH)
            .background(Color(hex: 0x05040A))
            .coordinateSpace(name: "overlayStage")
            .onPreferenceChange(StageTargetFramesKey.self) { frames in
                stageFrames = frames
            }
            .clipped()
            .scaleEffect(scale, anchor: .center)
            }
            .frame(width: winGeo.size.width, height: winGeo.size.height)
            .background(Color(hex: 0x05040A))
            .background(
                OverlayWindowConfigurator(
                    savedSize: store.savedOverlayWindowSize,
                    allowBackgroundWindowDrag: !(store.battleModeActive && store.isPaused)
                        && !store.fullscreenRankingDragMode
                        && !store.fullscreenCanvasDragMode
                        && !store.captionEditMode,
                    onSaveSize: { store.saveOverlayWindowSize($0) }
                )
            )
            .preferredColorScheme(.dark)
        }
        .frame(minWidth: 270, minHeight: 480)
        .onAppear {
            store.setOverlayWindowOpen(true)
        }
        .onDisappear {
            store.setOverlayWindowOpen(false)
        }
    }

    // MARK: - Layer 5: Full-Size Hand Aligned Directly at Graphite Tip

    @ViewBuilder
    private var artistHandOverlay: some View {
        if let handImg = store.artistHandImage {
            let render = store.activeRender
            let isActive = render?.handActive == true
            let isWritingName = render?.animationPhase == .writingName
            let isCompactBattle = store.battleModeActive && !store.battleRewardShowcaseActive
            let isCamFull = store.layoutMode == .split && store.cameraFullscreenActive && !store.battleModeActive && !store.vipSpotlightActive
            let handSizeMul: CGFloat = isCompactBattle
                ? 0.65
                : (isCamFull ? max(0.58, min(0.95, CGFloat(store.fullscreenCanvasHud.widthPct / 48.0))) : 1.0)

            let calDx = CGFloat(isWritingName ? store.nameHandOffsetX : store.handOffsetX) * (stageW / 540.0)
            let calDy = CGFloat(isWritingName ? store.nameHandOffsetY : store.handOffsetY) * (stageH / 960.0)
            let calScale = (isWritingName ? store.nameHandScalePct : store.handScalePct) / 100.0
            let calRot = isWritingName ? store.nameHandRotateDeg : store.handRotateDeg

            let baseW: CGFloat = 450.0 * handSizeMul * CGFloat(calScale)
            let baseH: CGFloat = baseW * (360.0 / 540.0)
            let tipNormX: CGFloat = 27.0 / 540.0
            let tipNormY: CGFloat = 297.0 / 360.0

            let fallbackPortrait = CGRect(x: 170, y: 185, width: 255, height: 255)
            let portraitRect = stageFrames.portraitRect == .zero ? fallbackPortrait : stageFrames.portraitRect
            let sigRect = stageFrames.signatureRect == .zero
                ? CGRect(x: portraitRect.minX + 20, y: portraitRect.maxY + 18, width: portraitRect.width - 40, height: 26)
                : stageFrames.signatureRect

            let stageTip: CGPoint = {
                guard let r = render, r.handActive else {
                    return CGPoint(x: stageW * 0.88, y: stageH * 0.84)
                }
                if r.animationPhase == .writingName {
                    return CGPoint(
                        x: sigRect.minX + CGFloat(r.signatureProgress) * sigRect.width,
                        y: sigRect.midY
                    )
                } else {
                    return CGPoint(
                        x: portraitRect.minX + r.handNormalizedPos.x * portraitRect.width,
                        y: portraitRect.minY + r.handNormalizedPos.y * portraitRect.height
                    )
                }
            }()

            let tipX = stageTip.x + calDx
            let tipY = stageTip.y + calDy
            let centerX = tipX + (0.5 - tipNormX) * baseW
            let centerY = tipY + (0.5 - tipNormY) * baseH
            let totalRot = (isActive ? (render?.handTiltDeg ?? 0) : 4.0) + calRot

            Image(nsImage: handImg)
                .resizable()
                .frame(width: baseW, height: baseH)
                .shadow(color: .black.opacity(0.26), radius: 8, x: 4, y: 6)
                .rotationEffect(.degrees(totalRot), anchor: UnitPoint(x: tipNormX, y: tipNormY))
                .position(x: centerX, y: centerY)
                .opacity(isActive ? 0.98 : 0.0)
                .animation(.easeOut(duration: 0.18), value: isActive)
                .allowsHitTesting(false)
        }
    }

    // MARK: - Layer 1: Backdrop

    private var backgroundLayer: some View {
        ZStack {
            if store.battleModeActive && !store.battleRewardShowcaseActive {
                let totalPts = store.redTotalPoints + store.blueTotalPoints
                let redFrac = totalPts > 0 ? Double(store.redTotalPoints) / Double(totalPts) : 0.5
                BattleArenaBackdropView(
                    arenaImage: store.battleArenaImage,
                    redFraction: redFrac,
                    isFinalPush: store.isFinalPushActive,
                    isPaused: store.isPaused || store.victoryBannerActive
                )
                .frame(width: stageW, height: stageH)
            } else if store.neonThemeEnabled {
                GamingStageBackdropView(scrambled: store.giftBombScrambled)
                    .frame(width: stageW, height: stageH)
            } else if let desk = store.deskBackgroundImage {
                Image(nsImage: desk)
                    .resizable()
                    .scaledToFill()
                    .frame(width: stageW, height: stageH)
                    .clipped()
                    .contrast(store.giftBombScrambled ? 1.08 : 1.0)
                    .scaleEffect(store.giftBombScrambled ? 1.035 : 1.0)
                    .rotationEffect(.degrees(store.giftBombScrambled ? -0.8 : 0))
                    .animation(.easeOut(duration: 0.22), value: store.giftBombScrambled)
            } else {
                Color(hex: 0x1A120B)
            }
        }
        .frame(width: stageW, height: stageH)
        .clipped()
    }

    // MARK: - Stage Layouts

    private var spotlightPaperGeometry: (w: CGFloat, h: CGFloat, x: CGFloat, y: CGFloat)? {
        if store.vipSpotlightActive {
            let isPartial = store.activeRender?.job.tier.category == .medium
            if isPartial {
                return (stageW * 0.78, stageH * 0.70, stageW * 0.11, stageH * 0.15)
            } else {
                return (stageW * 0.94, stageH * 0.86, stageW * 0.03, stageH * 0.04)
            }
        }
        if store.battleRewardShowcaseActive {
            return (stageW * 0.90, stageH * 0.82, stageW * 0.05, stageH * 0.06)
        }
        return nil
    }

    private func standardOrShowcaseStage() -> some View {
        ZStack(alignment: .topLeading) {
            if !store.battleModeActive && !store.vipSpotlightActive && !store.battleRewardShowcaseActive {
                topGiftersRack()
                    .frame(width: stageW - 16)
                    .giftBombScramble(active: store.giftBombScrambled, deg: 3.6, dx: -10, dy: -11)
                    .position(x: stageW * 0.5, y: 60)
            }

            if !store.vipSpotlightActive && !store.battleRewardShowcaseActive {
                leaderboardPanel(
                    title: store.language == "es" ? "RANKING" : "RANKING",
                    entries: store.leaderboard,
                    teamAccent: nil,
                    width: stageW * 0.315,
                    height: stageH * 0.71
                )
                .giftBombScramble(active: store.giftBombScrambled, deg: -5.2, dx: -16, dy: 14)
                .position(x: 10 + (stageW * 0.315) * 0.5, y: 144 + (stageH * 0.71) * 0.5)
            }

            let spot = spotlightPaperGeometry
            let paperW: CGFloat = spot?.w ?? stageW * 0.625
            let paperH: CGFloat = spot?.h ?? stageH * 0.62
            let paperX: CGFloat = spot?.x ?? stageW * 0.354
            let paperY: CGFloat = spot?.y ?? stageH * 0.19

            PaperStageView(store: store, isCompactBattle: false)
                .frame(width: paperW, height: paperH)
                .giftBombScramble(active: store.giftBombScrambled, deg: 6.8, dx: 18, dy: -14, scale: 0.985)
                .position(x: paperX + paperW * 0.5, y: paperY + paperH * 0.5)
                .animation(.easeInOut(duration: 0.38), value: store.vipSpotlightActive)
        }
    }

    /// Shared expanded camera bounds in Split Mode, automatically reserving headroom when the top podium or marquee banner is shown.
    private var expandedCameraRect: CGRect {
        let hasPodium = !store.topGifters.isEmpty && !store.cameraCleanViewActive
        let hasEmptyBanner = store.hasActivePodiumEmptyBanner && !store.cameraCleanViewActive
        let bannerBottom = stageH * CGFloat(store.podiumBannerLayout.yPct / 100.0) + CGFloat(store.podiumBannerLayout.heightPt) * 0.5 + 10
        let emptyBannerTop = (store.podiumBannerLayout.yPct <= 20.0) ? max(56, min(140, bannerBottom)) : 56
        let w = stageW * 0.92
        let x = (stageW - w) * 0.5
        let top: CGFloat = hasPodium ? 132 : (hasEmptyBanner ? emptyBannerTop : 56)
        let bottom: CGFloat = 752
        return CGRect(x: x, y: top, width: w, height: max(320, bottom - top))
    }

    private func clampedHudCenter(
        _ raw: CGFloat,
        size: CGFloat,
        minBound: CGFloat,
        maxBound: CGFloat,
        margin: CGFloat = 6
    ) -> CGFloat {
        let lo = minBound + size * 0.5 + margin
        let hi = maxBound - size * 0.5 - margin
        guard lo <= hi else { return (minBound + maxBound) * 0.5 }
        return min(max(raw, lo), hi)
    }

    private func splitModeStage() -> some View {
        let isCamFull = store.cameraFullscreenActive && !store.vipSpotlightActive
        let cleanHide = store.cameraCleanViewActive
        let camRect = expandedCameraRect
        let hasPodium = !store.topGifters.isEmpty && !cleanHide

        return ZStack(alignment: .topLeading) {
            if !store.vipSpotlightActive {
                topGiftersRack()
                    .frame(width: stageW - 12)
                    .giftBombScramble(active: store.giftBombScrambled, deg: 3.6, dx: -10, dy: -11)
                    .position(x: stageW * 0.5, y: isCamFull ? (store.topGifters.isEmpty ? 46 : 54) : 60)
                    .opacity(cleanHide ? 0 : 1)
                    .allowsHitTesting(!cleanHide)
                    .animation(.easeInOut(duration: 0.25), value: cleanHide)
                    .zIndex(29)

                let lbW = stageW * 0.97
                let lbH = stageH * 0.30
                leaderboardPanel(
                    title: "RANKING",
                    entries: store.leaderboard,
                    teamAccent: nil,
                    width: lbW,
                    height: lbH,
                    twoColumns: true,
                    isScrollActive: !isCamFull && !cleanHide
                )
                .giftBombScramble(active: store.giftBombScrambled, deg: -3.2, dx: 0, dy: 14, scale: 0.985)
                .position(x: stageW * 0.5, y: stageH * 0.650 + lbH * 0.5)
                .scaleEffect(isCamFull ? 0.92 : 1.0)
                .offset(y: isCamFull ? 36 : 0)
                .opacity((isCamFull || cleanHide) ? 0 : 1)
                .allowsHitTesting(!isCamFull && !cleanHide)
                .animation(.easeInOut(duration: 0.25), value: cleanHide)
            }

            let spot = spotlightPaperGeometry
            let canvasCfg = store.fullscreenCanvasHud
            let showCanvas = !cleanHide && (!isCamFull || canvasCfg.visible)
            let paperW: CGFloat = spot?.w ?? (isCamFull ? camRect.width * CGFloat(canvasCfg.widthPct / 100.0) : stageW * 0.48)
            let paperH: CGFloat = spot?.h ?? (isCamFull ? camRect.height * CGFloat(canvasCfg.heightPct / 100.0) : stageH * 0.455)
            let paperCenterX: CGFloat = spot.map { $0.x + $0.w * 0.5 }
                ?? (isCamFull
                    ? clampedHudCenter(
                        camRect.minX + camRect.width * CGFloat(canvasCfg.xPct / 100.0),
                        size: paperW,
                        minBound: camRect.minX,
                        maxBound: camRect.maxX
                    )
                    : (stageW * 0.505 + (stageW * 0.48) * 0.5))
            let paperCenterY: CGFloat = spot.map { $0.y + $0.h * 0.5 }
                ?? (isCamFull
                    ? clampedHudCenter(
                        camRect.minY + camRect.height * CGFloat(canvasCfg.yPct / 100.0),
                        size: paperH,
                        minBound: camRect.minY,
                        maxBound: camRect.maxY
                    )
                    : (stageH * 0.185 + (stageH * 0.455) * 0.5))
            let isDraggingCanvas = isCamFull && store.fullscreenCanvasDragMode && showCanvas

            PaperStageView(store: store, isCompactBattle: false, isExpandedCameraHud: isCamFull)
                .frame(width: paperW, height: paperH)
                .opacity(cleanHide ? 0 : (isCamFull ? (canvasCfg.visible ? canvasCfg.opacity : 0) : 1.0))
                .overlay {
                    if isDraggingCanvas {
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color(hex: 0xFDE047), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                            .overlay(alignment: .top) {
                                Text(store.language == "es" ? "✥ Arrastra el papel" : "✥ Drag canvas")
                                    .font(.system(size: 8.5, weight: .black, design: .monospaced))
                                    .foregroundStyle(Color(hex: 0x1E1B4B))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color(hex: 0xFDE047), in: Capsule())
                                    .offset(y: -11)
                            }
                    }
                }
                .giftBombScramble(active: store.giftBombScrambled, deg: 6.8, dx: 18, dy: -14, scale: 0.985)
                .position(x: paperCenterX, y: paperCenterY)
                .allowsHitTesting(showCanvas)
                .gesture(
                    DragGesture(minimumDistance: 2)
                        .onChanged { value in
                            guard isCamFull, store.fullscreenCanvasDragMode else { return }
                            if canvasHudDragOrigin == nil {
                                canvasHudDragOrigin = (store.fullscreenCanvasHud.xPct, store.fullscreenCanvasHud.yPct)
                            }
                            if let origin = canvasHudDragOrigin {
                                let dxPct = Double(value.translation.width / max(1, camRect.width)) * 100.0
                                let dyPct = Double(value.translation.height / max(1, camRect.height)) * 100.0
                                var updated = store.fullscreenCanvasHud
                                updated.xPct = origin.x + dxPct
                                updated.yPct = origin.y + dyPct
                                store.fullscreenCanvasHud = updated.clamped()
                            }
                        }
                        .onEnded { _ in
                            canvasHudDragOrigin = nil
                        },
                    including: isDraggingCanvas ? .gesture : .subviews
                )
                .animation(.easeInOut(duration: 0.38), value: store.vipSpotlightActive)
                .animation(.easeInOut(duration: 0.32), value: hasPodium)
                .animation(.easeInOut(duration: 0.25), value: cleanHide)
                .zIndex(isCamFull ? 27 : 5)

            if !store.vipSpotlightActive {
                // Dark cyber spotlight backdrop while expanded camera floats over stage without covering whole screen
                Color(hex: 0x04030B)
                    .opacity(isCamFull ? 0.54 : 0.0)
                    .frame(width: stageW, height: stageH)
                    .allowsHitTesting(false)
                    .zIndex(15)

                let paneW: CGFloat = isCamFull ? camRect.width : stageW * 0.48
                let paneH: CGFloat = isCamFull ? camRect.height : stageH * 0.455
                let paneX: CGFloat = isCamFull ? camRect.midX : (stageW * 0.015 + (stageW * 0.48) * 0.5)
                let paneY: CGFloat = isCamFull ? camRect.midY : (stageH * 0.185 + (stageH * 0.455) * 0.5)

                GamingCameraFrameView(
                    cameraActive: store.cameraActive,
                    neonEnabled: store.neonThemeEnabled,
                    isSpanish: store.language == "es",
                    statusText: store.cameraStatusText,
                    showHudBadge: true,
                    videoAspectRatio: store.cameraVideoAspectRatio,
                    cameraZoom: store.cameraZoom,
                    isFullscreen: isCamFull,
                    transitionTrigger: store.cameraFullscreenTransitionId,
                    onToggleFullscreen: {
                        let expanding = !store.cameraFullscreenActive
                        let anim: Animation = expanding
                            ? .spring(response: 0.48, dampingFraction: 0.78)
                            : .timingCurve(0.20, 0.95, 0.30, 1.0, duration: 0.44)
                        withAnimation(anim) {
                            store.toggleCameraFullscreen()
                        }
                    },
                    cleanViewActive: store.cameraCleanViewActive,
                    onToggleCleanView: {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            store.toggleCameraCleanView()
                        }
                    },
                    cameraDevices: store.cameraDevices,
                    selectedCameraId: store.selectedCameraId,
                    onActivateCamera: { store.activateCameraDevice($0) },
                    onStopCamera: { store.stopCamera(userInitiated: true) },
                    onRefreshCameras: { store.refreshCameraDevices() }
                ) {
                    CameraPreviewView(
                        session: store.cameraCaptureSession,
                        frameBufferBox: store.cameraFrameBufferBox,
                        filterPreset: store.cameraFilterPreset,
                        filterIntensity: store.cameraFilterIntensity,
                        zoom: store.cameraZoom,
                        mirrored: store.cameraMirrored
                    )
                }
                .onAppear {
                    store.refreshCameraDevices()
                }
                .frame(width: paneW, height: paneH)
                .giftBombScramble(active: store.giftBombScrambled, deg: -4.8, dx: -14, dy: -10, scale: 0.98)
                .position(x: paneX, y: paneY)
                .animation(.easeInOut(duration: 0.32), value: hasPodium)
                .zIndex(isCamFull ? 24 : 6)

                // Translucent Gaming HUD Ranking (configurable position, size, opacity & visibility)
                let hudCfg = store.fullscreenRankingHud
                let showHud = isCamFull && hudCfg.visible && !cleanHide
                let hudW = camRect.width * CGFloat(hudCfg.widthPct / 100.0)
                let hudH = camRect.height * CGFloat(hudCfg.heightPct / 100.0)
                let hudX = clampedHudCenter(
                    camRect.minX + camRect.width * CGFloat(hudCfg.xPct / 100.0),
                    size: hudW,
                    minBound: camRect.minX,
                    maxBound: camRect.maxX
                )
                let hudY = clampedHudCenter(
                    camRect.minY + camRect.height * CGFloat(hudCfg.yPct / 100.0),
                    size: hudH,
                    minBound: camRect.minY,
                    maxBound: camRect.maxY
                )
                let isDraggingHud = store.fullscreenRankingDragMode && showHud

                leaderboardPanel(
                    title: "RANKING",
                    entries: store.leaderboard,
                    teamAccent: nil,
                    width: hudW,
                    height: hudH,
                    twoColumns: hudCfg.usesWideSplitLayout,
                    translucentHud: true,
                    hudOpacity: hudCfg.opacity,
                    isScrollActive: showHud && !isDraggingHud
                )
                .overlay {
                    if isDraggingHud {
                        CyberBevelShape(cut: 11)
                            .stroke(Color(hex: 0xFDE047), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                            .overlay(alignment: .top) {
                                Text(store.language == "es" ? "✥ Arrastra para mover" : "✥ Drag to place")
                                    .font(.system(size: 8.5, weight: .black, design: .monospaced))
                                    .foregroundStyle(Color(hex: 0x1E1B4B))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color(hex: 0xFDE047), in: Capsule())
                                    .offset(y: -11)
                            }
                    }
                }
                .position(x: hudX, y: hudY)
                .scaleEffect(showHud ? 1.0 : 0.94, anchor: .trailing)
                .offset(x: showHud ? 0 : 130)
                .opacity(showHud ? 1 : 0)
                .allowsHitTesting(showHud)
                .gesture(
                    DragGesture(minimumDistance: 2)
                        .onChanged { value in
                            guard store.fullscreenRankingDragMode else { return }
                            if rankingHudDragOrigin == nil {
                                rankingHudDragOrigin = (store.fullscreenRankingHud.xPct, store.fullscreenRankingHud.yPct)
                            }
                            if let origin = rankingHudDragOrigin {
                                let dxPct = Double(value.translation.width / max(1, camRect.width)) * 100.0
                                let dyPct = Double(value.translation.height / max(1, camRect.height)) * 100.0
                                var updated = store.fullscreenRankingHud
                                updated.xPct = origin.x + dxPct
                                updated.yPct = origin.y + dyPct
                                store.fullscreenRankingHud = updated.clamped()
                            }
                        }
                        .onEnded { _ in
                            rankingHudDragOrigin = nil
                        },
                    including: isDraggingHud ? .gesture : .subviews
                )
                .animation(.easeInOut(duration: 0.32), value: hasPodium)
                .animation(.easeInOut(duration: 0.25), value: cleanHide)
                .zIndex(28)
            }
        }
    }

    private func battleModeStage() -> some View {
        ZStack(alignment: .topLeading) {
            tugOfWarHud
                .frame(width: stageW - 20)
                .position(x: stageW * 0.5, y: 64)
                .zIndex(25)

            if !store.battleCtaLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                battleCtaBanner
                    .position(x: stageW * 0.5, y: 124)
                    .zIndex(25)
            }

            queueCountersBadge(compact: true)
                .position(x: stageW * 0.5, y: 162)
                .zIndex(25)

            let colW = stageW * 0.315
            let colH = stageH * 0.66
            let redPanelX = stageW * 0.022 + colW * 0.5
            let bluePanelX = stageW * (1.0 - 0.022) - colW * 0.5
            battleLeaderboardPanel(title: store.language == "es" ? "EQUIPO ROJO" : "RED TEAM", team: .red, entries: store.redTeam, accent: Color(hex: 0xEF4444), width: colW, height: colH)
                .rotationEffect(.degrees(store.battleRedPanelShake ? -2.2 : 0))
                .offset(x: store.battleRedPanelShake ? -5 : 0, y: store.battleRedPanelShake ? 2 : 0)
                .animation(.spring(response: 0.16, dampingFraction: 0.32), value: store.battleRedPanelShake)
                .position(x: redPanelX, y: stageH * 0.18 + colH * 0.5)
                .zIndex(20)

            battleLeaderboardPanel(title: store.language == "es" ? "EQUIPO AZUL" : "BLUE TEAM", team: .blue, entries: store.blueTeam, accent: Color(hex: 0x3B82F6), width: colW, height: colH)
                .rotationEffect(.degrees(store.battleBluePanelShake ? 2.2 : 0))
                .offset(x: store.battleBluePanelShake ? 5 : 0, y: store.battleBluePanelShake ? 2 : 0)
                .animation(.spring(response: 0.16, dampingFraction: 0.32), value: store.battleBluePanelShake)
                .position(x: bluePanelX, y: stageH * 0.18 + colH * 0.5)
                .zIndex(20)

            // Attention-grabbing War Mode special attack toast docked over attacking team's header
            if let toast = store.activeBattleAttackToast {
                let isRed = toast.team == .red
                BattleAttackToastCard(
                    toast: toast,
                    avatar: store.cachedAvatars[toast.senderId.lowercased()]
                )
                .id(toast.id)
                .position(x: isRed ? redPanelX : bluePanelX, y: 152)
                .transition(.move(edge: isRed ? .leading : .trailing).combined(with: .opacity))
                .allowsHitTesting(false)
                .zIndex(42)
            }

            let centerW = stageW * 0.292
            let centerH = stageH * 0.352
            PaperStageView(store: store, isCompactBattle: true)
                .frame(width: centerW, height: centerH)
                .position(x: stageW * 0.354 + centerW * 0.5, y: stageH * 0.272 + centerH * 0.5)
                .zIndex(18)

            // Artist hand draws on center paper while passing BEHIND the Red & Blue ranking panels
            artistHandOverlay
                .zIndex(19)

            // Full-stage combat canvas so soldiers align directly outside their Red/Blue ranking rows
            BattleArenaView(store: store)
                .frame(width: stageW, height: stageH)
                .position(x: stageW * 0.5, y: stageH * 0.5)
                .allowsHitTesting(false)
                .zIndex(34)
        }
    }

    private var overlayQuickControlsBar: some View {
        let gaming = store.neonThemeEnabled
        return HStack(spacing: 6) {
            Button(store.battleModeActive ? "⚔️ War: On" : "⚔️ War") {
                store.setBattleMode(!store.battleModeActive)
            }
            .buttonStyle(QuickOverlayButtonStyle(highlighted: store.battleModeActive, isGaming: gaming))

            Button(store.layoutMode == .split ? "◫ Split: On" : "◫ Split") {
                store.setLayoutMode(store.layoutMode == .split ? .standard : .split)
            }
            .buttonStyle(QuickOverlayButtonStyle(highlighted: store.layoutMode == .split, isGaming: gaming))

            Button(store.isPaused ? "▶ Resume" : "❚❚ Pause") {
                store.togglePause()
            }
            .buttonStyle(QuickOverlayButtonStyle(highlighted: store.isPaused, isGaming: gaming))

            Button("🖨️ Plotter") {
                store.activatePlotterOnOpen()
                openWindow(id: "plotter")
            }
            .buttonStyle(QuickOverlayButtonStyle(highlighted: false, isGaming: gaming))
        }
    }
}

private struct QuickOverlayButtonStyle: ButtonStyle {
    var highlighted: Bool
    var isGaming: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 9.5, weight: .bold, design: isGaming ? .monospaced : .default))
            .foregroundStyle(
                isGaming
                    ? (highlighted ? Color(hex: 0x22E5FF) : Color(hex: 0xE0F2FE).opacity(0.88))
                    : (highlighted ? Color(hex: 0xFDE68A) : Color(hex: 0xFEF3C7).opacity(0.85))
            )
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                (isGaming ? Color(hex: 0x070916) : Color(hex: 0x100B08)).opacity(highlighted ? 0.88 : 0.68),
                in: Capsule()
            )
            .overlay(
                Capsule().stroke(
                    isGaming
                        ? (highlighted ? Color(hex: 0xFF2BD6).opacity(0.85) : Color(hex: 0x22E5FF).opacity(0.38))
                        : (highlighted ? Color(hex: 0xFBBF24).opacity(0.65) : Color.white.opacity(0.18)),
                    lineWidth: highlighted ? 1.2 : 0.9
                )
            )
            .shadow(color: isGaming && highlighted ? Color(hex: 0x22E5FF).opacity(0.38) : .clear, radius: 5)
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
    }
}

extension View {
    func giftBombScramble(active: Bool, deg: Double, dx: CGFloat, dy: CGFloat, scale: CGFloat = 1.0) -> some View {
        self
            .rotationEffect(.degrees(active ? deg : 0))
            .scaleEffect(active ? scale : 1.0)
            .offset(x: active ? dx : 0, y: active ? dy : 0)
            .animation(.spring(response: 0.36, dampingFraction: 0.68), value: active)
    }
}
