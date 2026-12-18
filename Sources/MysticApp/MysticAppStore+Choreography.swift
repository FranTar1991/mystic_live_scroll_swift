import AppKit
import Foundation
import ImageIO
import MysticCore
import MysticPlatform
import SwiftUI

extension MysticAppStore {
    public func triggerGiftImpact(coins: Int, category: GiftCategory, triggerScramble: Bool) {
        audio.playSound(named: "gift-explosion.mp3", volumeScale: Float(explosionVolume))
        let heavy = category == .big || category == .superBig || coins >= 16
        let amp: CGFloat = heavy ? 1.42 : 1.0

        impactShakeBox.cancel()
        impactShakeBox.task = Task { @MainActor [weak self] in
            guard let self else { return }
            let frames: [(dx: CGFloat, dy: CGFloat, deg: Double, scale: CGFloat, op: Double, fScale: CGFloat, ms: Int)] = [
                (-11 * amp, 12 * amp, -1.6 * Double(amp), 1.032, 0.92, 1.02, 70),
                (12 * amp, -10 * amp, 1.5 * Double(amp), 0.972, 0.72, 1.06, 75),
                (-9 * amp, 8 * amp, -1.1 * Double(amp), 1.018, 0.44, 1.09, 85),
                (8 * amp, -7 * amp, 0.9 * Double(amp), 0.985, 0.24, 1.11, 95),
                (-5 * amp, 5 * amp, -0.55 * Double(amp), 1.008, 0.12, 1.12, 100),
                (4 * amp, -3 * amp, 0.35 * Double(amp), 0.994, 0.05, 1.13, 110),
                (-2 * amp, 2 * amp, -0.15 * Double(amp), 1.002, 0.02, 1.14, 115),
                (0, 0, 0, 1.0, 0, 0.84, 0)
            ]
            self.giftImpactFlashScale = 0.84
            for frame in frames {
                if Task.isCancelled { break }
                withAnimation(.easeOut(duration: 0.07)) {
                    self.giftShakeOffset = CGSize(width: frame.dx, height: frame.dy)
                    self.giftShakeAngle = frame.deg
                    self.giftShakeScale = frame.scale
                    self.giftImpactFlashOpacity = frame.op
                    self.giftImpactFlashScale = frame.fScale
                }
                if frame.ms > 0 {
                    try? await Task.sleep(for: .milliseconds(frame.ms))
                }
            }
        }

        if triggerScramble {
            impactScrambleBox.cancel()
            giftBombScrambled = true
            impactScrambleBox.task = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(2000))
                if !Task.isCancelled {
                    self?.giftBombScrambled = false
                }
            }
        }
    }

    func showVictoryBanner(winner: BattleWinnerTeam, redPoints: Int, bluePoints: Int) {
        victoryBannerActive = true
        victoryBanner = BattleVictorySnapshot(winner: winner, redPoints: redPoints, bluePoints: bluePoints)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(2500))
            guard let self else { return }
            self.victoryBanner = nil
            self.victoryBannerActive = false
            self.ensureDrawLoopRunning()
        }
    }

    func showSwitchCue(username: String, targetTeam: BattleTeam) {
        let banner = BattleSwitchCueBanner(username: username, targetTeam: targetTeam)
        latestSwitchCue = banner
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(2000))
            if self?.latestSwitchCue?.id == banner.id {
                self?.latestSwitchCue = nil
            }
        }
    }

    // MARK: - Queue & Draw Loop

    func ensureDrawLoopRunning() {
        guard !isProcessingQueue, !manualAnimationPaused, !portraitQueue.isEmpty else { return }
        isProcessingQueue = true
        drawBox.task = Task { @MainActor [weak self] in
            await self?.runDrawQueue()
        }
    }

    private func runDrawQueue() async {
        defer {
            isProcessingQueue = false
            audio.stopSketchLoop()
            vipSpotlightActive = false
            activeShoutout = nil
            let nowMs = currentNowMs()
            if engine.battleModeActive && engine.clock.battleRecapHold && !portraitQueue.hasRemainingRewards && !manualAnimationPaused {
                battleRewardShowcaseActive = false
                audio.stopSound(named: "battle-game/sounds/round-finale.mp3")
                engine.clock.setBattleRecapHold(false, nowMs: nowMs)
                if !engine.clock.isPaused {
                    engine.setPaused(true, nowMs: nowMs)
                }
            }
            if !engine.battleModeActive && engine.clock.standardRecapHold && !portraitQueue.hasRemainingRewards && !manualAnimationPaused {
                engine.clock.setStandardRecapHold(false, nowMs: nowMs)
            }
            if !manualAnimationPaused {
                statusText = "Ready for TikTok Live"
            }
            syncSnapshot(nowMs: nowMs)
        }

        while !Task.isCancelled {
            while victoryBannerActive {
                try? await Task.sleep(for: .milliseconds(100))
            }
            if manualAnimationPaused {
                await waitWhilePaused()
            }
            guard let job = portraitQueue.dequeueNext(battleModeActive: engine.battleModeActive) else {
                break
            }
            refreshQueueCounters()

            let isBattleRewardShowcase = engine.battleModeActive && job.isRewardJob
            battleRewardShowcaseActive = isBattleRewardShowcase

            await performSheetSwapIfNeeded()
            if manualAnimationPaused { await waitWhilePaused() }

            statusText = "Drawing @\(job.viewer.username) (\(job.tier.label))…"
            let shouldZoom = !engine.battleModeActive && !job.isTop3Reward &&
                (job.tier.category == .medium || job.tier.category == .big || job.tier.category == .superBig)
            vipSpotlightActive = shouldZoom

            let isVipOrHigher = job.tier.category == .medium || job.tier.category == .big || job.tier.category == .superBig
            if isVipOrHigher {
                let rankBadge = (job.isTop3Reward ? job.rewardRank.map { "TOP #\($0)" } : nil)
                let catLabel: String = rankBadge ?? {
                    switch job.tier.category {
                    case .medium: return "VIP"
                    case .big: return "Super VIP"
                    case .superBig: return "Leyenda"
                    case .small: return "Fanático"
                    case .viewer: return language == "es" ? "Espectador" : "Viewer"
                    }
                }()
                activeShoutout = ShoutoutBannerState(
                    username: job.viewer.username,
                    category: job.tier.category,
                    categoryLabel: catLabel
                )
            } else {
                activeShoutout = nil
            }

            if job.isGift && !job.isTop3Reward {
                let vol: Float
                switch job.tier.category {
                case .small: vol = Float(fanCalloutVolume)
                case .medium: vol = Float(vipCalloutVolume)
                case .big: vol = Float(superVipCalloutVolume)
                case .superBig: vol = Float(legendCalloutVolume)
                case .viewer: vol = 0.85
                }
                audio.playCallout(for: job.tier.category, volumeScale: vol)
            }

            let avatarData = await avatarLoader.loadAvatarData(urlString: job.viewer.avatarUrl, uniqueId: job.viewer.uniqueId)
            let avatarImg = avatarData.flatMap { NSImage(data: $0) }
            let giftData = await avatarLoader.loadAvatarData(urlString: job.giftPictureUrl, uniqueId: "")
            let giftImg = giftData.flatMap { NSImage(data: $0) }
                ?? ((job.isGift || job.rankReward != nil)
                    ? GiftArtwork.image(forGiftName: job.giftName, isTop3Reward: job.isTop3Reward, rewardRank: job.rewardRank)
                    : nil)

            let processed = PortraitSketchProcessor.process(
                sourceImage: avatarImg,
                username: job.viewer.username,
                category: job.tier.category,
                isSepia: job.isSepia,
                dimension: 380
            )
            let revealCanvas = ProgressiveRevealCanvas(width: processed.width, height: processed.height)

            var state = ActiveDrawingRenderState(
                job: job,
                processed: processed,
                giftImage: giftImg
            )
            state.handActive = true
            state.animationPhase = .drawing
            activeRender = state

            let effSpeed = effectiveDrawSpeed()
            let drawRate = Float(min(2.2, max(0.5, effSpeed / 0.65)))

            if processed.isPaidTier, let lineImg = processed.lineArtImage {
                audio.startSketchLoop(named: "pencil-asmr.wav", rate: drawRate, volumeScale: 0.65)
                let stage1Ms = Int((1250.0 / effSpeed).rounded())
                await animateProgress(durationMs: max(380, stage1Ms)) { p in
                    let basePt = Self.sampleAnchor(processed.anchors, progress: p)
                    let flick = p * 38.0
                    let strokePt = CGPoint(
                        x: max(0.06, min(0.94, basePt.x + cos(flick) * 0.032)),
                        y: max(0.06, min(0.94, basePt.y + sin(flick * 1.35) * 0.026))
                    )
                    let brushRadius = CGFloat(26.0 + (1.0 - p) * 12.0)
                    state.lineArtProgress = p
                    state.handNormalizedPos = strokePt
                    state.handTiltDeg = sin(flick * 0.55) * 4.0
                    state.revealedNSImage = revealCanvas.stampBrush(source: lineImg, normalizedPoint: strokePt, radius: brushRadius)
                    self.activeRender = state
                }
                audio.stopSketchLoop()
            }

            audio.startSketchLoop(named: "pencil-asmr.wav", rate: drawRate, volumeScale: 0.72)
            let stage2BaseMs: Double = job.tier.category == .viewer ? 2200 : (job.tier.category == .small ? 2500 : 3100)
            let stage2Ms = Int((stage2BaseMs / effSpeed).rounded())
            await animateProgress(durationMs: max(500, stage2Ms)) { p in
                let anchorP = processed.isPaidTier ? (1.0 - p) : p
                let basePt = Self.sampleAnchor(processed.anchors, progress: anchorP)
                let flick = p * 44.0
                let amp = (1.0 - p * 0.35) * 0.044
                let strokePt = CGPoint(
                    x: max(0.06, min(0.94, basePt.x + cos(flick) * amp)),
                    y: max(0.06, min(0.94, basePt.y + sin(flick * 1.35) * amp * 0.85))
                )
                let brushRadius = CGFloat(36.0 + (1.0 - p) * 18.0)

                state.revealProgress = p
                state.frameProgress = 0
                state.handNormalizedPos = strokePt
                state.handTiltDeg = sin(flick * 0.5) * 3.8
                let stamped = revealCanvas.stampBrush(source: processed.sketchImage, normalizedPoint: strokePt, radius: brushRadius)
                if p > 0.86 {
                    state.revealedNSImage = revealCanvas.blendFull(source: processed.sketchImage, alpha: CGFloat((p - 0.86) / 0.14))
                } else {
                    state.revealedNSImage = stamped
                }
                self.activeRender = state
            }
            state.revealedNSImage = revealCanvas.blendFull(source: processed.sketchImage, alpha: 1.0)
            audio.stopSketchLoop()

            // Stage 3: Synced clockwise circle frame trace (VIP, Super VIP, Leyenda)
            if job.tier.category != .viewer && job.tier.category != .small && !job.isSepia {
                audio.startSketchLoop(named: "pencil-asmr.wav", rate: drawRate, volumeScale: 0.62)
                let ringMs = Int((580.0 / effSpeed).rounded())
                await animateProgress(durationMs: max(220, ringMs)) { p in
                    let angle = -Double.pi * 0.5 + (Double.pi * 2.0 * p)
                    let radius = 0.450
                    state.frameProgress = p
                    state.handNormalizedPos = CGPoint(x: 0.5 + cos(angle) * radius, y: 0.5 + sin(angle) * radius)
                    state.handTiltDeg = cos(angle) * 4.0
                    self.activeRender = state
                }
                audio.stopSketchLoop()
            }

            state.animationPhase = .writingName
            audio.startSketchLoop(named: "writing-name-asmr.wav", rate: drawRate, volumeScale: 0.68)
            let sigMs = Int((1000.0 / effSpeed).rounded())
            await animateProgress(durationMs: max(320, sigMs)) { p in
                state.signatureProgress = p
                state.handTiltDeg = sin(p * 26.0) * 2.5
                self.activeRender = state
            }
            audio.stopSketchLoop()

            state.handActive = false
            state.animationPhase = .holding
            state.handTiltDeg = 0
            state.isHolding = true
            activeRender = state
            vipSpotlightActive = false

            let holdMs = effectiveHoldMs(baseMs: job.holdMs)
            if holdMs > 0 {
                statusText = "Showcasing @\(job.viewer.username) (\(job.tier.label))"
                await waitPausable(ms: holdMs)
            } else {
                statusText = "Finished @\(job.viewer.username)"
                let restMs = max(220, Int((800.0 / queueSpeedBoost()).rounded()))
                await waitPausable(ms: restMs)
            }

            let hasMoreRewards = portraitQueue.hasRemainingRewards
            if isBattleRewardShowcase && !hasMoreRewards && !manualAnimationPaused {
                await performSheetSwapIfNeeded(markBlank: true)
                battleRewardShowcaseActive = false
                audio.stopSound(named: "battle-game/sounds/round-finale.mp3")
                let nowMs = currentNowMs()
                if !engine.clock.isPaused {
                    engine.setPaused(true, nowMs: nowMs)
                }
                engine.clock.setBattleRecapHold(false, nowMs: nowMs)
                syncSnapshot(nowMs: nowMs)
                break
            } else if !engine.battleModeActive && engine.clock.standardRecapHold && !hasMoreRewards && !manualAnimationPaused {
                let nowMs = currentNowMs()
                engine.clock.setStandardRecapHold(false, nowMs: nowMs)
                syncSnapshot(nowMs: nowMs)
            }
        }
    }

    private func performSheetSwapIfNeeded(markBlank: Bool = false) async {
        if !hasActiveSheet {
            if !markBlank {
                hasActiveSheet = true
            } else {
                activeRender = nil
            }
            return
        }
        statusText = "Swapping fresh sheet…"
        activeShoutout = nil
        audio.playSound(named: "paper-remove.mp3", volumeScale: 0.7)
        paperSwapOffsetX = 460
        paperSwapOpacity = 0.05
        try? await Task.sleep(for: .milliseconds(240))

        activeRender = nil
        paperSwapOffsetX = 460
        try? await Task.sleep(for: .milliseconds(30))

        paperSwapOffsetX = 0
        paperSwapOpacity = 1.0
        try? await Task.sleep(for: .milliseconds(240))
        hasActiveSheet = !markBlank
    }

    private func animateProgress(durationMs: Int, onStep: @escaping (Double) -> Void) async {
        let stepIntervalMs = 16
        var elapsedMs = 0
        while elapsedMs < durationMs {
            if Task.isCancelled { return }
            if manualAnimationPaused {
                await waitWhilePaused()
            }
            let p = min(1.0, Double(elapsedMs) / Double(max(1, durationMs)))
            onStep(p)
            try? await Task.sleep(for: .milliseconds(stepIntervalMs))
            elapsedMs += stepIntervalMs
        }
        onStep(1.0)
    }

    private func waitWhilePaused() async {
        guard manualAnimationPaused else { return }
        await withCheckedContinuation { continuation in
            pauseContinuations.append(continuation)
        }
    }

    private func waitPausable(ms: Int) async {
        var remaining = ms
        while remaining > 0 {
            if Task.isCancelled { return }
            if manualAnimationPaused {
                await waitWhilePaused()
            }
            let slice = min(100, remaining)
            try? await Task.sleep(for: .milliseconds(slice))
            if !manualAnimationPaused {
                remaining -= slice
            }
        }
    }

    private func queueSpeedBoost() -> Double {
        let pending = portraitQueue.count
        if pending <= 2 { return 1.0 }
        return min(3.2, 1.0 + Double(pending - 2) * 0.14)
    }

    private func effectiveDrawSpeed() -> Double {
        min(5.0, max(0.4, speedMultiplier * queueSpeedBoost()))
    }

    private func effectiveHoldMs(baseMs: Int) -> Int {
        guard baseMs > 0 else { return 0 }
        let boost = max(1.0, queueSpeedBoost())
        return max(900, Int((Double(baseMs) / boost).rounded()))
    }

    private static func sampleAnchor(_ anchors: [CGPoint], progress: Double) -> CGPoint {
        guard !anchors.isEmpty else { return CGPoint(x: 0.5, y: 0.45) }
        let idx = min(anchors.count - 1, max(0, Int(progress * Double(anchors.count - 1))))
        return anchors[idx]
    }

    // MARK: - Podium, Avatars & Country Bubble Queue

    func ensureViewerAvatarCached(_ viewer: LiveViewer) {
        let key = viewer.id.lowercased()
        if cachedAvatars[key] != nil { return }
        Task { @MainActor [weak self] in
            guard let self else { return }
            if let data = await self.avatarLoader.loadAvatarData(urlString: viewer.avatarUrl, uniqueId: viewer.uniqueId),
               let img = Self.decodeThumbnailImage(from: data, maxDimension: 256) {
                self.pruneAvatarCacheIfNeeded()
                self.cachedAvatars[key] = img
                if let idx = self.topGifters.firstIndex(where: { $0.id == key }) {
                    let old = self.topGifters[idx]
                    self.topGifters[idx] = TopGifterBadge(
                        id: old.id,
                        username: old.username,
                        category: old.category,
                        giftName: old.giftName,
                        avatar: img,
                        updatedAtMs: old.updatedAtMs
                    )
                }
            }
        }
    }

    private func pruneAvatarCacheIfNeeded() {
        let maxEntries = 150
        guard cachedAvatars.count >= maxEntries else { return }
        var keep = Set<String>()
        for entry in leaderboard { keep.insert(entry.id.lowercased()) }
        for entry in redTeam { keep.insert(entry.id.lowercased()) }
        for entry in blueTeam { keep.insert(entry.id.lowercased()) }
        for gifter in topGifters { keep.insert(gifter.id.lowercased()) }
        for key in cachedAvatars.keys where !keep.contains(key) {
            cachedAvatars.removeValue(forKey: key)
            if cachedAvatars.count < maxEntries - 25 { break }
        }
    }

    private static func decodeThumbnailImage(from data: Data, maxDimension: CGFloat) -> NSImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else {
            return NSImage(data: data)
        }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(maxDimension),
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        if let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) {
            return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        }
        return NSImage(data: data)
    }

    func pushTopGifter(viewer: LiveViewer, category: GiftCategory, giftName: String) {
        let key = viewer.id.lowercased()
        let existing = topGifters.first { $0.id == key }
        topGifters.removeAll { $0.id == key }

        let maxPodiumCount = 25
        while topGifters.count >= maxPodiumCount {
            if let evictIdx = topGifters.lastIndex(where: { $0.category != .superBig }) {
                topGifters.remove(at: evictIdx)
            } else {
                topGifters.removeLast()
            }
        }

        let incomingPriority = RankingRules.giftCategoryMeta[category]?.priority ?? 1
        let existingPriority = existing.flatMap { RankingRules.giftCategoryMeta[$0.category]?.priority } ?? 0
        let bestCategory: GiftCategory = (existingPriority > incomingPriority) ? (existing?.category ?? category) : category
        let resolvedGiftName = (existingPriority > incomingPriority) ? (existing?.giftName ?? giftName) : giftName

        let cachedImg = cachedAvatars[key] ?? existing?.avatar
        let badge = TopGifterBadge(
            id: key,
            username: viewer.username,
            category: bestCategory,
            giftName: resolvedGiftName,
            avatar: cachedImg,
            updatedAtMs: currentNowMs()
        )
        topGifters.append(badge)
        topGifters.sort { lhs, rhs in
            let lPri = RankingRules.giftCategoryMeta[lhs.category]?.priority ?? 1
            let rPri = RankingRules.giftCategoryMeta[rhs.category]?.priority ?? 1
            if lPri != rPri { return lPri > rPri }
            return lhs.updatedAtMs > rhs.updatedAtMs
        }
    }

    func enqueueCountryBubble(_ queued: QueuedCountryBubble) {
        if countryBubbleQueue.count >= CountryBubblePlanner.maxQueued {
            countryBubbleQueue.removeFirst()
        }
        countryBubbleQueue.append(queued)
        drainCountryBubbleQueue()
    }

    func drainCountryBubbleQueue() {
        guard flagBubblesEnabled else {
            countryBubbleQueue.removeAll()
            return
        }
        while !countryBubbleQueue.isEmpty {
            let now = Date()
            let flyingCount = activeCountryBubbles.count {
                now.timeIntervalSince($0.spawnedAt) < $0.travelDurationSec
            }
            guard flyingCount < CountryBubblePlanner.maxConcurrentFlying else { break }

            let next = countryBubbleQueue.removeFirst()
            let isRightSide = next.team == .blue
            let existingTargets = activeCountryBubbles
                .filter { $0.isRightSide == isRightSide && now.timeIntervalSince($0.spawnedAt) < ($0.travelDurationSec + 0.35) }
                .map { CountryBubblePoint(x: $0.targetX, y: $0.targetY) }

            let trajectory = CountryBubblePlanner.planTrajectory(
                isRightSide: isRightSide,
                existingTargets: existingTargets
            )

            let item = CountryBubbleItem(
                flag: next.flag,
                countryName: next.countryName,
                username: next.username,
                team: next.team,
                trajectory: trajectory,
                spawnedAt: now
            )
            activeCountryBubbles.append(item)

            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(Int((trajectory.travelDurationSec * 1000.0).rounded())))
                guard let self else { return }
                if self.flagBubblesEnabled,
                   !self.vipSpotlightActive,
                   !self.battleRewardShowcaseActive,
                   self.activeCountryBubbles.contains(where: { $0.id == item.id }) {
                    self.audio.playBubblePopSound()
                }
                self.drainCountryBubbleQueue()
            }

            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(Int(((trajectory.travelDurationSec + 1.92) * 1000.0).rounded())))
                guard let self else { return }
                self.activeCountryBubbles.removeAll { $0.id == item.id }
                self.drainCountryBubbleQueue()
            }
        }
    }
}
