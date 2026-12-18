import AppKit
import Foundation
import MysticCore
import MysticPlatform
import Observation
import SwiftUI

@MainActor
@Observable
public final class MysticAppStore {
    public let engine: LiveScrollEngine
    public let portraitQueue = PortraitQueue()
    public let plotterQueue = PlotterPriorityQueue()
    public let plotterRenderer = PlotterPageCanvasRenderer()
    public let plotterAudio: any PlotterAudioControlling
    public let profilesStore: any TikTokProfilesStoring
    public let audio: any StageAudioManaging
    public let bridge: any TikTokEventSource
    let avatarLoader: any AvatarDataLoading
    public let cameraService: any CameraCaptureManaging

    public var tikTokStatus = TikTokStatus()
    public var profileUsernameInput: String = ""
    public var profileApiKeyInput: String = ""
    public var profiles: [TikTokAccountProfile] = []
    public var activeProfileName: String = ""

    public var language: String = "es"
    public var countdownText: String = "03:00"
    public var remainingSeconds: Int = 180
    public var isPaused: Bool = false
    public var battleModeActive: Bool = false
    public var layoutMode: LayoutMode = .standard
    public var neonThemeEnabled: Bool = true
    public var speedMultiplier: Double = 0.65
    public var carouselSpeedMultiplier: Double = 1.0
    public var isFinalPushActive: Bool = false

    // Calibration offsets (relative to exact graphite tip at (27/540, 297/360))
    public var handOffsetX: Double = 0
    public var handOffsetY: Double = 0
    public var handScalePct: Double = 100
    public var handRotateDeg: Double = 0
    public var nameHandOffsetX: Double = 0
    public var nameHandOffsetY: Double = 0
    public var nameHandScalePct: Double = 100
    public var nameHandRotateDeg: Double = 0
    public var captionBox = CaptionBoxLayout.defaultNormal
    public var vipCaptionBox = CaptionBoxLayout.defaultVip
    public var captionEditMode: Bool = false
    public var captionEditTargetVip: Bool = false
    public var flagBubblesEnabled: Bool = true {
        didSet {
            if !flagBubblesEnabled {
                countryBubbleQueue.removeAll()
                activeCountryBubbles.removeAll()
            }
        }
    }

    // Battle config
    public var battleInactivitySec: Int = 45 {
        didSet { engine.battleStore.setInactivityTimeoutSec(battleInactivitySec) }
    }
    public var battleStarterPoints: Int = 20 {
        didSet { engine.battleStore.setStarterPointsLimit(battleStarterPoints) }
    }
    public var battleCtaLabel: String = "Tap tap para disparar"
    public var podiumEmptyBannerText: String = "🎁 ENVÍA UN REGALO PARA APARECER EN EL PODIO · ¡TU RETRATO A COLOR EN VIVO!" {
        didSet {
            UserDefaults.standard.set(podiumEmptyBannerText, forKey: Self.podiumEmptyBannerTextKey)
        }
    }
    public var podiumBannerLayout: PodiumBannerLayoutConfig = .defaultConfig {
        didSet {
            let clamped = podiumBannerLayout.clamped()
            if clamped != podiumBannerLayout {
                podiumBannerLayout = clamped
                return
            }
            if let encoded = try? JSONEncoder().encode(clamped) {
                UserDefaults.standard.set(encoded, forKey: Self.podiumBannerLayoutKey)
            }
        }
    }
    public var hasActivePodiumEmptyBanner: Bool {
        topGifters.isEmpty && !podiumEmptyBannerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var leaderboard: [LeaderboardEntry] = []
    public var redTeam: [BattlePublicEntry] = []
    public var blueTeam: [BattlePublicEntry] = []
    public var redTotalPoints: Int = 0
    public var blueTotalPoints: Int = 0
    public var aiDefenderState: AiDefenderSnapshot?
    public var eventFeed: [LiveFeedItem] = []
    public var recentJoins: [String] = []
    public var recentGifters: [String] = []
    public var totalViewersSeen: Int = 0
    public var samplePortraits: [SamplePortraitOption] = []
    public internal(set) var allSamplePortraits: [SamplePortraitOption] = []
    public var cachedAvatars: [String: NSImage] = [:]

    public var statusText: String = "Ready for TikTok Live"
    public var queueCount: Int = 0
    public var premiumQueueCount: Int = 0
    public var freeQueueCount: Int = 0
    public var activeRender: ActiveDrawingRenderState?
    public var topGifters: [TopGifterBadge] = []
    public var vipSpotlightActive: Bool = false
    public var battleRewardShowcaseActive: Bool = false
    public var victoryBanner: BattleVictorySnapshot?
    public var latestSwitchCue: BattleSwitchCueBanner?
    public var activeBattleAttackToast: BattleAttackToastState?
    public var battleRedPanelShake: Bool = false
    public var battleBluePanelShake: Bool = false
    public var activeShoutout: ShoutoutBannerState?
    public var combatFrameTick: UInt64 = 0

    public var countdownFinaleActive: Bool {
        !isPaused && remainingSeconds > 0 && remainingSeconds <= 10
    }

    public var countdownFinaleUrgent: Bool {
        countdownFinaleActive && remainingSeconds <= 3
    }

    public var paperSwapOffsetX: CGFloat = 0
    public var paperSwapOpacity: Double = 1
    public var giftShakeOffset: CGSize = .zero
    public var giftShakeAngle: Double = 0
    public var giftShakeScale: CGFloat = 1.0
    public var giftImpactFlashOpacity: Double = 0
    public var giftImpactFlashScale: CGFloat = 0.84
    public var giftBombScrambled: Bool = false
    public var lastCountryBubble: String?
    public var activeCountryBubbles: [CountryBubbleItem] = []
    public var deskBackgroundImage: NSImage?
    public var artistHandImage: NSImage?
    public var battleArenaImage: NSImage?
    public var rewardStripImage: NSImage?

    // LiveFX Camera State
    public var cameraDevices: [CameraDeviceInfo] = []
    public var selectedCameraId: String = ""
    public var cameraZoom: Double = 1.0
    public var cameraMirrored: Bool = true {
        didSet {
            cameraService.cameraMirrored = cameraMirrored
        }
    }
    public var cameraFocusLocked: Bool = false {
        didSet {
            cameraService.cameraFocusLocked = cameraFocusLocked
            UserDefaults.standard.set(cameraFocusLocked, forKey: Self.cameraFocusLockedKey)
        }
    }
    public var cameraActive: Bool = false
    public var cameraStatusText: String = "Cámara en espera."
    public var cameraPreviewInControlTab: Bool = false
    public var overlayWindowOpen: Bool = false
    public var cameraUserDisabled: Bool = true
    public var cameraVideoAspectRatio: Double = 16.0 / 9.0
    public var cameraFilterPreset: CameraFilterPreset = .proGaming {
        didSet {
            UserDefaults.standard.set(cameraFilterPreset.rawValue, forKey: Self.cameraFilterPresetKey)
        }
    }
    public var cameraFilterIntensity: Double = 1.0 {
        didSet {
            UserDefaults.standard.set(cameraFilterIntensity, forKey: Self.cameraFilterIntensityKey)
        }
    }
    public var savedOverlayWindowSize = CGSize(
        width: OverlayWindowSizeRules.canonicalWidth,
        height: OverlayWindowSizeRules.canonicalHeight
    )
    public var fullscreenRankingHud: FullscreenRankingHudConfig = .defaultConfig {
        didSet {
            let clamped = fullscreenRankingHud.clamped()
            if clamped != fullscreenRankingHud {
                fullscreenRankingHud = clamped
                return
            }
            if let encoded = try? JSONEncoder().encode(clamped) {
                UserDefaults.standard.set(encoded, forKey: Self.fullscreenRankingHudKey)
            }
        }
    }
    public var fullscreenRankingDragMode: Bool = false
    public var fullscreenCanvasHud: FullscreenCanvasHudConfig = .defaultConfig {
        didSet {
            let clamped = fullscreenCanvasHud.clamped()
            if clamped != fullscreenCanvasHud {
                fullscreenCanvasHud = clamped
                return
            }
            if let encoded = try? JSONEncoder().encode(clamped) {
                UserDefaults.standard.set(encoded, forKey: Self.fullscreenCanvasHudKey)
            }
        }
    }
    public var fullscreenCanvasDragMode: Bool = false
    public var cameraCleanViewActive: Bool = false
    var wasPausedBeforeCleanView: Bool = false
    public var cameraFullscreenActive: Bool = false
    public var cameraFullscreenTransitionId: Int = 0
    var cameraPausedByFullscreen: Bool = false

    // 3D Plotter State
    public var plotterSceneState = PlotterSceneState()
    public var plotterWindowOpen: Bool = false
    public var plotterQueueCount: Int = 0
    public var plotterStatusText: String = "Plotter Ready"
    public var plotterBannerText: String?
    public var plotterAutoFakeEnabled: Bool = false {
        didSet {
            if plotterAutoFakeEnabled {
                ensurePlotterFakeQueued()
            }
        }
    }
    public var plotterVolume: Double = PlotterDomain.defaultVolume {
        didSet { plotterAudio.volume = plotterVolume }
    }
    public var plotterLaserVolume: Double = PlotterDomain.defaultLaserVolume {
        didSet { plotterAudio.laserVolume = plotterLaserVolume }
    }
    public var plotterLaserToneHz: Double = PlotterDomain.defaultLaserToneHz {
        didSet { plotterAudio.laserToneHz = plotterLaserToneHz }
    }
    public var plotterLaserStyle: PlotterLaserStyle = .velvet {
        didSet { plotterAudio.laserStyle = plotterLaserStyle }
    }

    public var soundEnabled: Bool = true {
        didSet {
            audio.soundEnabled = soundEnabled
            if !soundEnabled { audio.stopSketchLoop() }
        }
    }
    public var masterVolume: Double = 0.65 {
        didSet { audio.masterVolume = Float(masterVolume) }
    }
    public var countdownVolume: Double = 0.75 {
        didSet { audio.countdownVolume = Float(countdownVolume) }
    }
    public var explosionVolume: Double = 0.85
    public var fanfareVolume: Double = 0.85
    public var fanCalloutVolume: Double = 0.85
    public var vipCalloutVolume: Double = 0.85
    public var superVipCalloutVolume: Double = 0.85
    public var legendCalloutVolume: Double = 0.90

    final class TaskBox: @unchecked Sendable {
        var task: Task<Void, Never>?
        func cancel() { task?.cancel() }
    }
    let clockBox = TaskBox()
    let drawBox = TaskBox()
    let combatBox = TaskBox()
    let plotterBox = TaskBox()
    let impactShakeBox = TaskBox()
    let impactScrambleBox = TaskBox()
    var hasActiveSheet: Bool = false
    var isProcessingQueue: Bool = false
    var manualAnimationPaused: Bool = false
    var isProcessingPlotter: Bool = false
    var activePlotterUserKey: String?
    var fakePortraitFiles: [URL] = []
    var fakePortraitIdx: Int = 0
    var victoryBannerActive: Bool = false
    var pauseContinuations: [CheckedContinuation<Void, Never>] = []
    var lastShotAudioMs: Int64 = 0
    var simCounter = 0
    var countryBubbleQueue: [QueuedCountryBubble] = []

    public init(
        engine: LiveScrollEngine? = nil,
        profilesStore: (any TikTokProfilesStoring)? = nil,
        audio: (any StageAudioManaging)? = nil,
        plotterAudio: (any PlotterAudioControlling)? = nil,
        bridge: (any TikTokEventSource)? = nil,
        avatarLoader: (any AvatarDataLoading)? = nil,
        cameraService: (any CameraCaptureManaging)? = nil
    ) {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        self.engine = engine ?? LiveScrollEngine(nowMs: nowMs)
        self.profilesStore = profilesStore ?? TikTokProfilesStore()
        self.audio = audio ?? AudioEngineManager()
        self.plotterAudio = plotterAudio ?? PlotterAudioController()
        self.bridge = bridge ?? TikTokBridgeClient()
        self.avatarLoader = avatarLoader ?? AvatarCache.shared
        self.cameraService = cameraService ?? CameraCaptureService()
        self.artistHandImage = AudioEngineManager.resolveAssetUrl(named: "artist-hand.png").flatMap { NSImage(contentsOf: $0) }
        self.deskBackgroundImage = AudioEngineManager.resolveAssetUrl(named: "desk-bg.jpg").flatMap { NSImage(contentsOf: $0) }
        self.battleArenaImage = AudioEngineManager.resolveAssetUrl(named: "battle-game/battlefield-arena-portrait.webp").flatMap { NSImage(contentsOf: $0) }
        self.rewardStripImage = AudioEngineManager.resolveAssetUrl(named: "gift-tier-rose-big-legendary.png").flatMap { NSImage(contentsOf: $0) }

        refreshProfiles()
        loadLiveFxAndOverlayPreferences()
        loadPlotterFakePortraits()
        plotterSceneState.currentPageImage = plotterRenderer.currentPageImage
        syncSnapshot(nowMs: nowMs)
        wireBridgeCallbacks()
        wireCameraCallbacks()
        startClockTimer()
    }

    deinit {
        clockBox.cancel()
        drawBox.cancel()
        combatBox.cancel()
        plotterBox.cancel()
        impactShakeBox.cancel()
        impactScrambleBox.cancel()
    }

    public func shutdownAllResources() {
        clockBox.cancel()
        drawBox.cancel()
        combatBox.cancel()
        plotterBox.cancel()
        impactShakeBox.cancel()
        impactScrambleBox.cancel()

        let waiters = pauseContinuations
        pauseContinuations.removeAll()
        for waiter in waiters {
            waiter.resume()
        }

        cameraFullscreenActive = false
        overlayWindowOpen = false
        cameraPreviewInControlTab = false
        plotterWindowOpen = false

        cameraService.shutdown()
        audio.stopAll()
        plotterAudio.stopAll()
        bridge.shutdown()
        cachedAvatars.removeAll()
    }

    // MARK: - Connection & Stage Controls

    public func saveProfileAndConnect() {
        let cleanUser = TikTokAccountProfile.normalizeUsername(profileUsernameInput)
        guard !cleanUser.isEmpty else { return }
        profilesStore.upsertProfile(username: cleanUser, eulerApiKey: profileApiKeyInput, setActive: true)
        refreshProfiles()
        bridge.connect(username: cleanUser, eulerApiKey: profileApiKeyInput)
    }

    public func selectProfile(_ username: String) {
        profilesStore.selectProfile(username: username)
        refreshProfiles()
    }

    public func deleteProfile(_ username: String) {
        profilesStore.deleteProfile(username: username)
        refreshProfiles()
    }

    public func disconnectTikTok() {
        bridge.disconnect()
    }

    public func togglePause() {
        let nowMs = currentNowMs()
        let inRecapHold = engine.clock.standardRecapHold || engine.clock.battleRecapHold
        let nextPaused = inRecapHold ? !manualAnimationPaused : !engine.clock.isPaused
        if !nextPaused {
            cameraPausedByFullscreen = false
        }
        applyGamePaused(nextPaused, nowMs: nowMs)
    }

    func applyGamePaused(_ nextPaused: Bool, nowMs: Int64? = nil) {
        let resolvedNowMs = nowMs ?? currentNowMs()
        manualAnimationPaused = nextPaused
        engine.setPaused(nextPaused, nowMs: resolvedNowMs)
        if nextPaused {
            audio.stopSketchLoop()
            statusText = "Paused · \(portraitQueue.count) queued"
        } else {
            audio.stopSound(named: "battle-game/sounds/round-finale.mp3")
            let waiters = pauseContinuations
            pauseContinuations.removeAll()
            for waiter in waiters {
                waiter.resume()
            }
            if !battleModeActive && engine.clock.standardRecapHold && !portraitQueue.hasRemainingRewards {
                engine.clock.setStandardRecapHold(false, nowMs: resolvedNowMs)
            }
            statusText = isProcessingQueue ? "Resuming…" : "Ready for TikTok Live"
            ensureDrawLoopRunning()
        }
        syncSnapshot(nowMs: resolvedNowMs)
    }

    public func setBattleMode(_ enabled: Bool) {
        let nowMs = currentNowMs()
        battleRewardShowcaseActive = false
        victoryBanner = nil
        victoryBannerActive = false
        activeBattleAttackToast = nil
        vipSpotlightActive = false
        if enabled {
            exitCameraFullscreenIfNeeded()
        } else {
            manualAnimationPaused = false
            audio.stopSound(named: "battle-game/sounds/round-finale.mp3")
        }
        engine.setBattleMode(enabled, nowMs: nowMs)
        if enabled {
            startCombatLoop()
        } else {
            combatBox.cancel()
            let waiters = pauseContinuations
            pauseContinuations.removeAll()
            for waiter in waiters { waiter.resume() }
            ensureDrawLoopRunning()
        }
        syncCameraForModeTransition()
        syncSnapshot(nowMs: nowMs)
    }

    public func setLayoutMode(_ mode: LayoutMode) {
        let nowMs = currentNowMs()
        if mode != .split {
            exitCameraFullscreenIfNeeded()
        }
        engine.setLayoutMode(mode, nowMs: nowMs)
        syncCameraForModeTransition()
        syncSnapshot(nowMs: nowMs)
    }

    public func setNeonTheme(_ enabled: Bool) {
        engine.setNeonTheme(enabled)
        neonThemeEnabled = enabled
    }

    public func applyTimerInput(_ raw: String) {
        guard let seconds = parseTimerSeconds(raw) else { return }
        let nowMs = currentNowMs()
        engine.setTimerSeconds(seconds, nowMs: nowMs)
        syncSnapshot(nowMs: nowMs)
    }

    @discardableResult
    public func moveBattlePlayer(userId: String, targetTeam: BattleTeam) -> TeamSwitchResult {
        let nowMs = currentNowMs()
        let result = engine.moveBattlePlayer(userId: userId, targetTeam: targetTeam, bypassRoundLimit: true, nowMs: nowMs)
        if result.switched {
            let name = result.entry?.username ?? userId
            showSwitchCue(username: name, targetTeam: targetTeam)
            audio.playSound(named: "arrival.wav", volumeScale: 0.65)
            syncSnapshot(nowMs: nowMs)
        }
        return result
    }

    public func resetLeaderboard(awardTop3: Bool) {
        let nowMs = currentNowMs()
        let preRed = redTotalPoints
        let preBlue = blueTotalPoints
        let winner: BattleWinnerTeam = preRed > preBlue
            ? .red
            : (preBlue > preRed ? .blue : .draw)
        let hadBattlePoints = battleModeActive && (!redTeam.isEmpty || !blueTeam.isEmpty || preRed > 0 || preBlue > 0)

        let effects = engine.resetRound(
            automatic: false,
            silent: !awardTop3,
            awardTop3: awardTop3,
            winnerTeamForBattle: winner,
            aiTeam: engine.battleAi.activeTeam,
            nowMs: nowMs
        )

        if battleModeActive && awardTop3 && hadBattlePoints {
            showVictoryBanner(winner: winner, redPoints: preRed, bluePoints: preBlue)
        }

        applyEffects(effects, nowMs: nowMs)
        if awardTop3 {
            audio.playSound(named: battleModeActive ? "battle-game/sounds/round-finale.mp3" : "callout-reset.m4a")
        }
        syncSnapshot(nowMs: nowMs)
    }

    public func clearQueue() {
        portraitQueue.clear()
        queueCount = 0
        battleRewardShowcaseActive = false
        audio.stopSound(named: "battle-game/sounds/round-finale.mp3")
        victoryBanner = nil
        victoryBannerActive = false
        activeBattleAttackToast = nil
        vipSpotlightActive = false
        let nowMs = currentNowMs()
        if engine.clock.standardRecapHold {
            engine.clock.setStandardRecapHold(false, nowMs: nowMs)
        }
        if engine.clock.battleRecapHold {
            engine.clock.setBattleRecapHold(false, nowMs: nowMs)
        }
        statusText = "Queue cleared"
        syncSnapshot(nowMs: nowMs)
    }

    // MARK: - Event Loops & Snapshot Synchronization

    private func refreshProfiles() {
        profiles = profilesStore.profiles
        activeProfileName = profilesStore.activeUsername
        if let active = profilesStore.activeProfile() {
            profileUsernameInput = active.username
            profileApiKeyInput = active.eulerApiKey
        }
    }

    private func wireBridgeCallbacks() {
        bridge.onStatus = { [weak self] status in
            Task { @MainActor in
                self?.tikTokStatus = status
            }
        }
        bridge.onEvent = { [weak self] event in
            Task { @MainActor in
                guard let self else { return }
                let nowMs = self.currentNowMs()
                let effects = self.engine.handleEvent(event, nowMs: nowMs)
                self.applyEffects(effects, nowMs: nowMs)
                self.syncSnapshot(nowMs: nowMs)
            }
        }
    }

    private func startClockTimer() {
        clockBox.cancel()
        clockBox.task = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled, let self else { break }
                let nowMs = self.currentNowMs()
                let preRed = self.redTotalPoints
                let preBlue = self.blueTotalPoints
                let effects = self.engine.tick(nowMs: nowMs)
                if !effects.isEmpty {
                    let hasRoundRewards = effects.contains(where: { if case .roundRewardsTriggered = $0 { return true }; return false })
                    if self.battleModeActive && hasRoundRewards {
                        let winner: BattleWinnerTeam = preRed > preBlue ? .red : (preBlue > preRed ? .blue : .draw)
                        self.showVictoryBanner(winner: winner, redPoints: preRed, bluePoints: preBlue)
                        self.audio.playSound(named: "battle-game/sounds/round-finale.mp3")
                    } else if !self.battleModeActive && hasRoundRewards {
                        self.audio.playSound(named: "callout-reset.m4a")
                    }
                    self.applyEffects(effects, nowMs: nowMs)
                }
                self.syncSnapshot(nowMs: nowMs)
                self.audio.handleCountdownTick(remainingSec: self.remainingSeconds, isPaused: self.isPaused)
            }
        }
    }

    private func startCombatLoop() {
        combatBox.cancel()
        combatBox.task = Task { @MainActor [weak self] in
            var lastTickNs = DispatchTime.now().uptimeNanoseconds
            var lastMetricsSyncMs: Int64 = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(33))
                guard !Task.isCancelled, let self, self.battleModeActive else { break }

                let nowNs = DispatchTime.now().uptimeNanoseconds
                let dtSec = min(0.1, Double(nowNs - lastTickNs) / 1_000_000_000.0)
                lastTickNs = nowNs
                let nowMs = self.currentNowMs()

                self.engine.battleAi.tick(
                    dtSec: dtSec,
                    teamStore: self.engine.battleStore,
                    remainingSec: self.remainingSeconds,
                    isPaused: self.isPaused || self.victoryBannerActive,
                    isFinalPush: self.isFinalPushActive,
                    nowMs: nowMs,
                    onBotShot: { [weak self] botId in
                        self?.engine.battleCombat.fireBotShot(botId: botId)
                        self?.playCombatCues([.bulletShot(team: self?.engine.battleAi.activeTeam ?? .blue)], nowMs: nowMs)
                    },
                    onTriggerSpecial: { [weak self] spec, team, _ in
                        guard let self else { return }
                        let cues = self.engine.battleCombat.triggerGiftAttack(
                            attack: spec.attack,
                            team: team,
                            senderId: BattleAiDefender.aiDefenderId,
                            senderName: "Defensor IA"
                        )
                        self.showBattleAttackToast(
                            senderId: BattleAiDefender.aiDefenderId,
                            senderName: "Defensor IA",
                            team: team,
                            attack: spec.attack
                        )
                        self.playCombatCues(cues, nowMs: nowMs)
                    }
                )

                let cues = self.engine.battleCombat.step(
                    dtSec: dtSec,
                    isPaused: self.isPaused || self.victoryBannerActive,
                    teamStore: self.engine.battleStore,
                    nowMs: nowMs
                )
                if !cues.isEmpty {
                    self.playCombatCues(cues, nowMs: nowMs)
                }

                self.combatFrameTick &+= 1
                if !cues.isEmpty || (nowMs - lastMetricsSyncMs) >= 250 {
                    lastMetricsSyncMs = nowMs
                    self.syncBattleMetricsOnly(nowMs: nowMs)
                }
            }
        }
    }

    private func playCombatCues(_ cues: [CombatSoundCue], nowMs: Int64) {
        for cue in cues {
            switch cue {
            case .bulletShot:
                if nowMs - lastShotAudioMs >= 120 {
                    lastShotAudioMs = nowMs
                    audio.playSound(named: "battle-game/sounds/bullet-shot.mp3", volumeScale: 0.22)
                }
            case .specialLaunch:
                audio.playSound(named: "battle-game/sounds/war-cry.mp3", volumeScale: 0.72)
            case let .explosion(attack):
                let file = (attack == .airstrike || attack == .bazooka)
                    ? "battle-game/sounds/missile-explosion.mp3"
                    : "battle-game/sounds/explosion-fx.mp3"
                audio.playSound(named: file, volumeScale: 0.78)
            case let .enemyPanelShake(targetTeam):
                triggerBattlePanelShake(targetTeam)
            }
        }
    }

    func showBattleAttackToast(senderId: String, senderName: String, team: BattleTeam, attack: BattleGiftAttackType) {
        let toast = BattleAttackToastState(
            senderId: senderId,
            senderName: senderName.replacingOccurrences(of: "@", with: ""),
            team: team,
            attack: attack
        )
        activeBattleAttackToast = toast
        let toastId = toast.id
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(2800))
            guard let self, self.activeBattleAttackToast?.id == toastId else { return }
            self.activeBattleAttackToast = nil
        }
    }

    private func triggerBattlePanelShake(_ team: BattleTeam) {
        if team == .red {
            battleRedPanelShake = true
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(260))
                self?.battleRedPanelShake = false
            }
        } else {
            battleBluePanelShake = true
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(260))
                self?.battleBluePanelShake = false
            }
        }
    }

    func applyEffects(_ effects: [LiveOutputEffect], nowMs: Int64) {
        for effect in effects {
            switch effect {
            case let .portraitQueued(viewer, tier, coins, giftName, giftPictureUrl, quantity):
                let isGift = tier.category != .viewer
                portraitQueue.enqueue(
                    viewer: viewer,
                    tier: tier,
                    isGift: isGift,
                    coins: coins,
                    giftName: giftName,
                    giftPictureUrl: giftPictureUrl,
                    quantity: quantity
                )
                refreshQueueCounters()
                ensureViewerAvatarCached(viewer)
                totalViewersSeen = max(totalViewersSeen, engine.viewers.count)
                if isGift {
                    let gText = "@\(viewer.username) · \(quantity)x \(giftName ?? "Gift") (\(coins)c)"
                    recentGifters.removeAll { $0.hasPrefix("@\(viewer.username) ") }
                    recentGifters.insert(gText, at: 0)
                    if recentGifters.count > 20 { recentGifters = Array(recentGifters.prefix(20)) }
                    if !engine.battleModeActive {
                        pushTopGifter(viewer: viewer, category: tier.category, giftName: giftName ?? "Gift")
                    }
                } else {
                    recentJoins.removeAll { $0 == "@\(viewer.username)" }
                    recentJoins.insert("@\(viewer.username)", at: 0)
                    if recentJoins.count > 20 { recentJoins = Array(recentJoins.prefix(20)) }
                }
                ensureDrawLoopRunning()

                plotterQueue.enqueue(
                    userId: viewer.id,
                    uniqueId: viewer.uniqueId.isEmpty ? viewer.username : viewer.uniqueId,
                    nickname: viewer.username,
                    avatarUrl: viewer.avatarUrl ?? "",
                    isGifter: isGift,
                    isFake: false,
                    giftName: giftName ?? "",
                    giftPictureUrl: giftPictureUrl ?? "",
                    coins: coins,
                    activeJobUserKey: activePlotterUserKey,
                    nowMs: nowMs
                )
                plotterQueueCount = plotterQueue.count
                if plotterWindowOpen {
                    ensurePlotterLoopRunning()
                }

            case let .battleGiftAttack(attack, team, viewer):
                let cues = engine.battleCombat.triggerGiftAttack(
                    attack: attack,
                    team: team,
                    senderId: viewer.id,
                    senderName: viewer.username
                )
                showBattleAttackToast(
                    senderId: viewer.id,
                    senderName: viewer.username,
                    team: team,
                    attack: attack
                )
                playCombatCues(cues, nowMs: nowMs)

            case let .battleTeamSwitch(res):
                if res.switched, let target = res.toTeam {
                    showSwitchCue(username: res.entry?.username ?? "Player", targetTeam: target)
                    audio.playSound(named: "arrival.wav", volumeScale: 0.65)
                }

            case let .countryBubble(viewer, country):
                lastCountryBubble = "\(country.flag) @\(viewer.username)"
                if flagBubblesEnabled {
                    let team = engine.battleModeActive ? engine.battleStore.getTeam(viewer.id) : nil
                    enqueueCountryBubble(
                        QueuedCountryBubble(
                            flag: country.flag,
                            countryName: country.name,
                            username: viewer.username,
                            team: team
                        )
                    )
                }

            case let .giftImpact(coins, category, triggerScramble):
                triggerGiftImpact(coins: coins, category: category, triggerScramble: triggerScramble)

            case let .playSoundEffect(name):
                audio.playSound(named: name)

            case .top3Updated:
                break

            case let .roundRewardsTriggered(rewards, prunedIds):
                portraitQueue.pruneUsers(prunedIds)
                for r in rewards.top3Rewards {
                    let meta = RankingRules.classifyGiftCategory(coins: 1, explicitCategory: r.category.rawValue)
                    portraitQueue.enqueue(
                        viewer: LiveViewer(id: r.viewer.id, uniqueId: r.viewer.uniqueId, username: r.viewer.username, avatarUrl: r.viewer.avatarUrl),
                        tier: meta,
                        isGift: true,
                        coins: r.points,
                        giftName: "Top #\(r.rank)",
                        badgeOverride: "TOP #\(r.rank) · \(r.categoryLabel.uppercased())",
                        rankTitle: r.categoryLabel,
                        isTop3Reward: true,
                        rewardRank: r.rank,
                        battleTeam: engine.battleModeActive ? engine.battleStore.getTeam(r.viewer.id) : nil,
                        dedicatedBattleReward: engine.battleModeActive
                    )
                }
                for r in rewards.rank4to10Rewards {
                    portraitQueue.enqueue(
                        viewer: LiveViewer(id: r.viewer.id, uniqueId: r.viewer.uniqueId, username: r.viewer.username, avatarUrl: r.viewer.avatarUrl),
                        tier: RankingRules.giftCategoryMeta[.viewer]!,
                        isGift: false,
                        coins: 0,
                        giftName: "Top #\(r.rank)",
                        isTop3Reward: false,
                        rankReward: r.rank,
                        rewardRank: r.rank,
                        battleTeam: engine.battleModeActive ? engine.battleStore.getTeam(r.viewer.id) : nil,
                        priorityOverride: RankingRules.rank4To10Priority,
                        holdMsOverride: 2400,
                        isSepia: true,
                        dedicatedBattleReward: engine.battleModeActive
                    )
                }
                refreshQueueCounters()
                ensureDrawLoopRunning()

            default:
                break
            }
        }
    }

    func refreshQueueCounters() {
        queueCount = portraitQueue.count
        premiumQueueCount = portraitQueue.items.filter { $0.isGift }.count
        freeQueueCount = portraitQueue.items.filter { !$0.isGift }.count
    }

    func syncBattleMetricsOnly(nowMs: Int64) {
        guard battleModeActive else { return }
        engine.battleAi.sync(teamStore: engine.battleStore, nowMs: nowMs)
        let nextRed = engine.battleStore.getVisibleTeamEntries(.red, nowMs: nowMs)
        let nextBlue = engine.battleStore.getVisibleTeamEntries(.blue, nowMs: nowMs)
        let banked = engine.battleStore.getBankedTugPoints()
        let nextRedPts = nextRed.reduce(0) { $0 + $1.tugPoints } + banked.red
        let nextBluePts = nextBlue.reduce(0) { $0 + $1.tugPoints } + banked.blue

        if redTeam != nextRed { redTeam = nextRed }
        if blueTeam != nextBlue { blueTeam = nextBlue }
        if redTotalPoints != nextRedPts { redTotalPoints = nextRedPts }
        if blueTotalPoints != nextBluePts { blueTotalPoints = nextBluePts }
    }

    func syncSnapshot(nowMs: Int64) {
        countdownText = engine.clock.formattedCountdown(nowMs: nowMs)
        remainingSeconds = engine.clock.remainingSeconds(nowMs: nowMs)
        isPaused = engine.clock.isPaused
        battleModeActive = engine.battleModeActive
        layoutMode = engine.layoutMode
        neonThemeEnabled = engine.neonThemeEnabled
        isFinalPushActive = RankingRules.isBattleFinalPushActive(
            remainingMs: engine.clock.remainingMs(nowMs: nowMs),
            battleModeActive: battleModeActive,
            paused: isPaused
        )
        refreshQueueCounters()
        totalViewersSeen = max(totalViewersSeen, engine.viewers.count)
        leaderboard = engine.sortedLeaderboardEntries()
        eventFeed = engine.eventFeed

        if battleModeActive {
            syncBattleMetricsOnly(nowMs: nowMs)
        } else {
            redTeam = []
            blueTeam = []
            redTotalPoints = 0
            blueTotalPoints = 0
        }
    }

    func currentNowMs() -> Int64 {
        Int64(Date().timeIntervalSince1970 * 1000)
    }

    private func parseTimerSeconds(_ raw: String) -> Int? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains(":") {
            let parts = trimmed.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2 else { return nil }
            return max(5, min(3600, parts[0] * 60 + parts[1]))
        }
        guard let numeric = Int(trimmed) else { return nil }
        return max(5, min(3600, numeric))
    }
}
