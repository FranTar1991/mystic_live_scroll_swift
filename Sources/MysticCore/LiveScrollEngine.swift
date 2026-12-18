import Foundation

public struct LiveViewer: Equatable, Codable, Sendable {
    public let id: String
    public let uniqueId: String
    public let username: String
    public let avatarUrl: String?

    public init(id: String, uniqueId: String = "", username: String, avatarUrl: String? = nil) {
        self.id = id
        self.uniqueId = uniqueId
        self.username = username
        self.avatarUrl = avatarUrl
    }
}

public enum LayoutMode: String, Codable, CaseIterable, Sendable {
    case standard
    case split
}

public enum LiveInputEvent: Equatable, Sendable {
    case join(viewer: LiveViewer, isFake: Bool = false)
    case like(viewer: LiveViewer, count: Int, isFake: Bool = false)
    case chat(viewer: LiveViewer, comment: String, isFake: Bool = false)
    case gift(
        viewer: LiveViewer,
        giftName: String,
        coins: Int,
        quantity: Int = 1,
        pictureUrl: String? = nil,
        explicitCategory: String? = nil,
        isFake: Bool = false
    )
    case share(viewer: LiveViewer)
}

public enum LiveOutputEffect: Equatable, Sendable {
    case logEvent(text: String)
    case portraitQueued(
        viewer: LiveViewer,
        tier: GiftTierMeta,
        coins: Int,
        giftName: String?,
        giftPictureUrl: String?,
        quantity: Int
    )
    case giftImpact(coins: Int, category: GiftCategory, triggerScramble: Bool)
    case countryBubble(viewer: LiveViewer, country: CountryMatch)
    case top3Updated(rank: Int, viewer: LiveViewer)
    case roundRewardsTriggered(rewards: RoundRewardsBundle, onePointPrunedIds: [String])
    case battleTeamSwitch(result: TeamSwitchResult)
    case battleGiftAttack(attack: BattleGiftAttackType, team: BattleTeam, viewer: LiveViewer)
    case playSoundEffect(name: String)
}

public struct LiveFeedItem: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let timestampMs: Int64
    public let kind: String
    public let message: String

    public init(id: UUID = UUID(), timestampMs: Int64, kind: String, message: String) {
        self.id = id
        self.timestampMs = timestampMs
        self.kind = kind
        self.message = message
    }
}

public final class LiveScrollEngine {
    public let clock: LeaderboardClock
    public let battleStore: BattleTeamStore
    public let battleAi: BattleAiDefender
    public let battleCombat: BattleCombatSimulation

    public private(set) var battleModeActive: Bool = false
    public private(set) var layoutMode: LayoutMode = .standard
    public private(set) var neonThemeEnabled: Bool = true
    public private(set) var eventCount: Int = 0
    public private(set) var viewers: [String: LiveViewer] = [:]
    public private(set) var eventFeed: [LiveFeedItem] = []

    private var leaderboardMap: [String: LeaderboardEntry] = [:]
    private var roundCountryBonusClaimed = Set<String>()
    private var commentLastScoredMs: [String: Int64] = [:]
    private var viewerIdAliases: [String: String] = [:]
    private var uniqueIdToViewerId: [String: String] = [:]
    private var previousTop3Ids: [String] = []
    private var lastImpactFreezeMs: Int64 = 0
    private var lastImpactFreezePriority: Int = 0
    private var activeOverlayCount: Int = 1

    public init(
        durationMs: Int64 = RankingRules.leaderboardResetMs,
        nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        self.clock = LeaderboardClock(durationMs: durationMs, nowMs: nowMs)
        weak var weakClock: LeaderboardClock? = self.clock
        self.battleStore = BattleTeamStore(
            nowFn: { Int64(Date().timeIntervalSince1970 * 1000) },
            isPaused: { weakClock?.isPaused ?? false }
        )
        self.battleAi = BattleAiDefender()
        self.battleCombat = BattleCombatSimulation()
    }

    public func setActiveOverlayCount(_ count: Int, nowMs: Int64) {
        activeOverlayCount = max(0, count)
        if activeOverlayCount == 0 {
            clock.setStandardRecapHold(false, nowMs: nowMs)
            clock.setBattleRecapHold(false, nowMs: nowMs)
            clock.setManualPaused(false, nowMs: nowMs)
        }
    }

    public func sortedLeaderboardEntries() -> [LeaderboardEntry] {
        leaderboardMap.values
            .filter { $0.points > 0 }
            .sorted { a, b in
                if a.points != b.points { return a.points > b.points }
                return a.lastUpdatedMs < b.lastUpdatedMs
            }
    }

    public func setBattleMode(_ enabled: Bool, nowMs: Int64) {
        guard enabled != battleModeActive else { return }
        if !enabled {
            let transferred = battleStore.getStandardLeaderboardTransferEntries(nowMs: nowMs)
            for item in transferred {
                let key = item.id.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !key.isEmpty else { continue }
                if var existing = leaderboardMap[key] {
                    existing.points = max(existing.points, max(1, item.points))
                    if existing.avatarUrl == nil { existing.avatarUrl = item.avatarUrl }
                    leaderboardMap[key] = existing
                } else {
                    leaderboardMap[key] = LeaderboardEntry(
                        id: key,
                        username: item.username,
                        avatarUrl: item.avatarUrl,
                        points: max(1, item.points),
                        lastAction: "battle_sync",
                        lastUpdatedMs: nowMs
                    )
                }
            }
            battleStore.reset()
            battleAi.reset(teamStore: battleStore, nowMs: nowMs)
            battleCombat.reset()
        } else {
            let currentEntries = sortedLeaderboardEntries().map {
                BattleSyncCandidate(
                    id: $0.id,
                    username: $0.username,
                    avatarUrl: $0.avatarUrl,
                    points: $0.points,
                    lastAction: $0.lastAction
                )
            }
            battleStore.reset()
            battleCombat.reset()
            battleStore.syncFromLeaderboardPayload(entries: currentEntries, wasReset: false, defaultLanded: true, nowMs: nowMs)
            battleStore.markAllLanded(nowMs: nowMs)
            battleAi.sync(teamStore: battleStore, nowMs: nowMs)
            layoutMode = .standard
        }
        battleModeActive = enabled
        clock.setBattleMode(enabled, unpauseOnExit: true, nowMs: nowMs)
        if !enabled {
            battleStore.onResume(nowMs: nowMs)
        } else if clock.isPaused {
            battleStore.onPause(nowMs: nowMs)
        }
    }

    public func setLayoutMode(_ mode: LayoutMode, nowMs: Int64) {
        if mode == .split && battleModeActive {
            setBattleMode(false, nowMs: nowMs)
        }
        layoutMode = mode
    }

    public func setNeonTheme(_ enabled: Bool) {
        neonThemeEnabled = enabled
    }

    public func setPaused(_ paused: Bool, nowMs: Int64) {
        clock.setManualPaused(paused, nowMs: nowMs)
        if clock.isPaused {
            battleStore.onPause(nowMs: nowMs)
        } else {
            battleStore.onResume(nowMs: nowMs)
        }
    }

    public func setTimerSeconds(_ seconds: Int, nowMs: Int64) {
        clock.setTimerSeconds(seconds, nowMs: nowMs)
    }

    @discardableResult
    public func moveBattlePlayer(userId: String, targetTeam: BattleTeam, bypassRoundLimit: Bool = true, nowMs: Int64) -> TeamSwitchResult {
        guard battleModeActive else {
            return TeamSwitchResult(switched: false, added: false, reason: .invalid, fromTeam: nil, toTeam: nil, entry: nil, rank: nil)
        }
        let res = battleStore.switchTeam(
            id: userId,
            targetTeam: targetTeam,
            bypassRoundLimit: bypassRoundLimit,
            paused: clock.isPaused,
            nowMs: nowMs
        )
        if res.switched {
            battleAi.sync(teamStore: battleStore, nowMs: nowMs)
        }
        return res
    }

    @discardableResult
    public func tick(nowMs: Int64) -> [LiveOutputEffect] {
        let shouldReset = clock.tick(nowMs: nowMs)
        guard shouldReset else { return [] }
        if battleModeActive {
            let redEntries = battleStore.getVisibleTeamEntries(.red, nowMs: nowMs)
            let blueEntries = battleStore.getVisibleTeamEntries(.blue, nowMs: nowMs)
            let banked = battleStore.getBankedTugPoints()
            let redTotal = redEntries.reduce(0) { $0 + $1.tugPoints } + banked.red
            let blueTotal = blueEntries.reduce(0) { $0 + $1.tugPoints } + banked.blue
            let winner: BattleWinnerTeam = redTotal > blueTotal ? .red : (blueTotal > redTotal ? .blue : .draw)
            return resetRound(
                automatic: true,
                awardTop3: true,
                winnerTeamForBattle: winner,
                aiTeam: battleAi.activeTeam,
                nowMs: nowMs
            )
        }
        return resetRound(automatic: true, awardTop3: true, nowMs: nowMs)
    }

    @discardableResult
    public func resetRound(
        automatic: Bool = false,
        silent: Bool = false,
        awardTop3: Bool = true,
        winnerTeamForBattle: BattleWinnerTeam = .draw,
        aiTeam: BattleTeam? = nil,
        nowMs: Int64
    ) -> [LiveOutputEffect] {
        var effects: [LiveOutputEffect] = []

        if battleModeActive {
            let red = battleStore.getVisibleTeamEntries(.red, nowMs: nowMs)
            let blue = battleStore.getVisibleTeamEntries(.blue, nowMs: nowMs)
            let hasBattleEntries = !red.isEmpty || !blue.isEmpty
            let recapEntries = BattleTeamStore.buildBattleRecapTop10(
                winnerTeam: winnerTeamForBattle,
                redEntries: red,
                blueEntries: blue,
                aiTeam: aiTeam
            ).map {
                LeaderboardEntry(
                    id: $0.id,
                    username: $0.username,
                    avatarUrl: $0.avatarUrl,
                    points: $0.points,
                    lastAction: "battle",
                    lastUpdatedMs: nowMs
                )
            }
            let rewards = awardTop3 ? RankingRules.buildRoundRewards(sortedEntries: recapEntries) : RoundRewardsBundle(top10: [], top3Rewards: [], rank4to10Rewards: [])
            let pruned = RankingRules.collectOnePointParticipantIds(entries: sortedLeaderboardEntries(), includeZeroPoints: true)

            clearRoundMaps()
            clock.beginRoundReset(
                hasStandardRewards: false,
                hasBattleEntries: hasBattleEntries,
                hasActiveOverlay: activeOverlayCount > 0,
                silent: silent,
                nowMs: nowMs
            )
            battleAi.reset(teamStore: battleStore, nowMs: nowMs)
            battleCombat.reset()
            battleStore.syncFromLeaderboardPayload(entries: [], wasReset: true, silent: silent, defaultLanded: true, nowMs: nowMs)
            battleAi.sync(teamStore: battleStore, nowMs: nowMs)
            if clock.isPaused {
                battleStore.onPause(nowMs: nowMs)
            }

            if !silent && !rewards.top10.isEmpty {
                effects.append(.roundRewardsTriggered(rewards: rewards, onePointPrunedIds: pruned))
            }
            appendFeed(kind: "reset", message: automatic ? "Battle round finished" : "Battle round reset", nowMs: nowMs, effects: &effects)
            return effects
        }

        let sorted = sortedLeaderboardEntries()
        let rewards = awardTop3
            ? RankingRules.buildRoundRewards(sortedEntries: sorted)
            : RoundRewardsBundle(top10: [], top3Rewards: [], rank4to10Rewards: [])
        let pruned = RankingRules.collectOnePointParticipantIds(entries: sorted, includeZeroPoints: false)

        clearRoundMaps()
        clock.beginRoundReset(
            hasStandardRewards: !rewards.top10.isEmpty && !silent,
            hasBattleEntries: false,
            hasActiveOverlay: activeOverlayCount > 0,
            silent: silent,
            nowMs: nowMs
        )

        if !silent && !rewards.top10.isEmpty {
            effects.append(.roundRewardsTriggered(rewards: rewards, onePointPrunedIds: pruned))
        }
        appendFeed(kind: "reset", message: automatic ? "3-minute ranking round finished" : "Leaderboard reset", nowMs: nowMs, effects: &effects)
        return effects
    }

    @discardableResult
    public func handleEvent(_ event: LiveInputEvent, nowMs: Int64) -> [LiveOutputEffect] {
        eventCount += 1
        var effects: [LiveOutputEffect] = []

        switch event {
        case let .join(viewer, _):
            let cleanViewer = upsertViewer(viewer)
            let isBattlePaused = battleModeActive && clock.isPaused
            let joinPts = battleModeActive
                ? RankingRules.battlePointsPerJoin
                : (isBattlePaused ? 0 : RankingRules.pointsPerJoin)
            if joinPts > 0 {
                addLeaderboardPoints(viewer: cleanViewer, points: joinPts, action: "join", nowMs: nowMs, effects: &effects)
            }
            if battleModeActive {
                battleStore.upsertJoiner(id: cleanViewer.id, username: cleanViewer.username, avatarUrl: cleanViewer.avatarUrl, landed: true, nowMs: nowMs)
                battleAi.sync(teamStore: battleStore, nowMs: nowMs)
            }
            effects.append(.portraitQueued(
                viewer: cleanViewer,
                tier: RankingRules.giftCategoryMeta[.viewer]!,
                coins: 0,
                giftName: nil,
                giftPictureUrl: nil,
                quantity: 1
            ))
            appendFeed(kind: "join", message: "@\(cleanViewer.username) joined", nowMs: nowMs, effects: &effects)

        case let .like(viewer, count, _):
            let cleanViewer = upsertViewer(viewer)
            let safeLikes = max(1, min(500, count))
            let isBattlePaused = battleModeActive && clock.isPaused
            let isFinalPush = !isBattlePaused && RankingRules.isBattleFinalPushActive(
                remainingMs: clock.remainingMs(nowMs: nowMs),
                battleModeActive: battleModeActive,
                paused: clock.isPaused
            )
            let basePts = isBattlePaused ? 0 : RankingRules.calculateLikePoints(safeLikes)
            let pts = RankingRules.applyBattleFinalPushMultiplier(basePts, isFinalPush: isFinalPush)
            if pts > 0 {
                addLeaderboardPoints(viewer: cleanViewer, points: pts, likes: safeLikes, action: "like", nowMs: nowMs, effects: &effects)
                if battleModeActive {
                    battleStore.recordInteraction(
                        id: cleanViewer.id,
                        username: cleanViewer.username,
                        avatarUrl: cleanViewer.avatarUrl,
                        pointsDelta: pts,
                        landed: true,
                        nowMs: nowMs
                    )
                    battleAi.sync(teamStore: battleStore, nowMs: nowMs)
                }
            }
            appendFeed(kind: "like", message: "@\(cleanViewer.username) sent \(safeLikes) likes (+\(pts) pts)", nowMs: nowMs, effects: &effects)

        case let .chat(viewer, rawComment, _):
            let cleanViewer = upsertViewer(viewer)
            let comment = String(rawComment.trimmingCharacters(in: .whitespacesAndNewlines).prefix(140))
            let switchTeamTarget = battleModeActive ? BattleTeamStore.parseTeamSwitchCommand(comment) : nil
            let isBattlePaused = battleModeActive && clock.isPaused

            if let targetTeam = switchTeamTarget {
                let res = battleStore.switchTeam(
                    id: cleanViewer.id,
                    targetTeam: targetTeam,
                    username: cleanViewer.username,
                    avatarUrl: cleanViewer.avatarUrl,
                    allowJoinWhenPaused: true,
                    bypassRoundLimit: true,
                    paused: clock.isPaused,
                    nowMs: nowMs
                )
                if res.switched {
                    battleAi.sync(teamStore: battleStore, nowMs: nowMs)
                }
                effects.append(.battleTeamSwitch(result: res))
                appendFeed(
                    kind: "switch",
                    message: res.switched
                        ? "@\(cleanViewer.username) → \(targetTeam.rawValue.uppercased())"
                        : "@\(cleanViewer.username) switch blocked (\(res.reason?.rawValue ?? "blocked"))",
                    nowMs: nowMs,
                    effects: &effects
                )
                return effects
            }

            let score = isBattlePaused
                ? CommentScoreResult(points: 0, country: CountryMatcher.extractCountry(from: comment), countryBonusAwarded: false, throttled: false)
                : RankingRules.evaluateCommentScore(
                    comment: comment,
                    nowMs: nowMs,
                    lastScoredAtMs: commentLastScoredMs[cleanViewer.id] ?? 0,
                    hasClaimedCountryBonus: roundCountryBonusClaimed.contains(cleanViewer.id)
                )

            let isFinalPush = !isBattlePaused && RankingRules.isBattleFinalPushActive(
                remainingMs: clock.remainingMs(nowMs: nowMs),
                battleModeActive: battleModeActive,
                paused: clock.isPaused
            )
            let pts = RankingRules.applyBattleFinalPushMultiplier(score.points, isFinalPush: isFinalPush)

            if pts > 0 {
                commentLastScoredMs[cleanViewer.id] = nowMs
                if score.countryBonusAwarded {
                    roundCountryBonusClaimed.insert(cleanViewer.id)
                }
                addLeaderboardPoints(viewer: cleanViewer, points: pts, comments: 1, action: "chat", nowMs: nowMs, effects: &effects)
                if battleModeActive {
                    battleStore.recordInteraction(
                        id: cleanViewer.id,
                        username: cleanViewer.username,
                        avatarUrl: cleanViewer.avatarUrl,
                        pointsDelta: pts,
                        landed: true,
                        nowMs: nowMs
                    )
                    battleAi.sync(teamStore: battleStore, nowMs: nowMs)
                }
            } else if battleModeActive && !isBattlePaused && battleStore.getTeam(cleanViewer.id) == nil {
                battleStore.recordInteraction(
                    id: cleanViewer.id,
                    username: cleanViewer.username,
                    avatarUrl: cleanViewer.avatarUrl,
                    pointsDelta: 0,
                    landed: true,
                    nowMs: nowMs
                )
                battleAi.sync(teamStore: battleStore, nowMs: nowMs)
            }
            if let country = score.country {
                effects.append(.countryBubble(viewer: cleanViewer, country: country))
            }
            let countryTag = score.country.map { " [\($0.flag)]" } ?? ""
            let throttleTag = score.throttled ? " [COOLDOWN]" : ""
            appendFeed(kind: "chat", message: "@\(cleanViewer.username): \"\(comment)\"\(countryTag)\(throttleTag) (+\(pts) pts)", nowMs: nowMs, effects: &effects)

        case let .gift(viewer, giftName, coins, quantity, pictureUrl, explicitCategory, isFake):
            let cleanViewer = upsertViewer(viewer)
            let safeCoins = max(1, coins)
            let safeQty = max(1, quantity)
            let tier = RankingRules.classifyGiftCategory(coins: safeCoins, explicitCategory: explicitCategory)
            let isBattlePaused = battleModeActive && clock.isPaused
            let isFinalPush = !isBattlePaused && RankingRules.isBattleFinalPushActive(
                remainingMs: clock.remainingMs(nowMs: nowMs),
                battleModeActive: battleModeActive,
                paused: clock.isPaused
            )

            var earnedPts = 0
            if !isFake && !isBattlePaused {
                let base = battleModeActive
                    ? RankingRules.calculateBattleGiftPoints(coins: safeCoins)
                    : RankingRules.calculateStandardGiftPoints(coins: safeCoins)
                earnedPts = RankingRules.applyBattleFinalPushMultiplier(base, isFinalPush: isFinalPush)
                addLeaderboardPoints(
                    viewer: cleanViewer,
                    points: earnedPts,
                    gifts: safeQty,
                    diamonds: safeCoins,
                    action: "gift",
                    nowMs: nowMs,
                    effects: &effects
                )
                if battleModeActive {
                    if let assigned = battleStore.recordInteraction(
                        id: cleanViewer.id,
                        username: cleanViewer.username,
                        avatarUrl: cleanViewer.avatarUrl,
                        pointsDelta: earnedPts,
                        landed: true,
                        nowMs: nowMs
                    ) {
                        let attack = RankingRules.resolveBattleGiftAttack(coins: safeCoins, explicitCategory: explicitCategory)
                        effects.append(.battleGiftAttack(attack: attack, team: assigned.team, viewer: cleanViewer))
                    }
                    battleAi.sync(teamStore: battleStore, nowMs: nowMs)
                }
            }

            let scramble = RankingRules.shouldTriggerImpactFreeze(
                nowMs: nowMs,
                lastFreezeAtMs: lastImpactFreezeMs,
                lastFreezePriority: lastImpactFreezePriority,
                incomingPriority: tier.priority
            )
            if scramble {
                lastImpactFreezeMs = nowMs
                lastImpactFreezePriority = tier.priority
            }

            effects.append(.giftImpact(coins: safeCoins, category: tier.category, triggerScramble: scramble))
            effects.append(.portraitQueued(
                viewer: cleanViewer,
                tier: tier,
                coins: safeCoins,
                giftName: giftName,
                giftPictureUrl: pictureUrl,
                quantity: safeQty
            ))
            appendFeed(kind: "gift", message: "[\(tier.label)] @\(cleanViewer.username): \(safeQty)x \(giftName) (\(safeCoins) coins → +\(earnedPts) pts)", nowMs: nowMs, effects: &effects)

        case let .share(viewer):
            let cleanViewer = upsertViewer(viewer)
            appendFeed(kind: "share", message: "@\(cleanViewer.username) shared the LIVE", nowMs: nowMs, effects: &effects)
        }

        return effects
    }

    // MARK: - Private

    private func upsertViewer(_ raw: LiveViewer) -> LiveViewer {
        let rawId = raw.id.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawIdLower = rawId.lowercased()
        let hasExplicitId = !rawId.isEmpty && rawId != "0" && rawIdLower != "guest" && rawIdLower != "invitado"

        let trimmedHandle = raw.uniqueId.trimmingCharacters(in: .whitespacesAndNewlines)
        let normUnique = (trimmedHandle.hasPrefix("@") ? String(trimmedHandle.dropFirst()) : trimmedHandle)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        let rawNameTrimmed = String(raw.username.trimmingCharacters(in: .whitespacesAndNewlines).prefix(32))
        let lowerName = rawNameTrimmed.lowercased()
        let isGenericName = rawNameTrimmed.isEmpty || lowerName == "invitado" || lowerName == "guest"

        let canonicalId: String
        if hasExplicitId {
            if let mapped = viewerIdAliases[rawId] ?? viewerIdAliases[rawIdLower] {
                canonicalId = mapped
            } else if !normUnique.isEmpty, let existingByHandle = uniqueIdToViewerId[normUnique] {
                canonicalId = existingByHandle
            } else if let existingByIdAsHandle = uniqueIdToViewerId[rawIdLower] {
                canonicalId = existingByIdAsHandle
            } else {
                canonicalId = rawId
            }
        } else if !normUnique.isEmpty {
            canonicalId = uniqueIdToViewerId[normUnique] ?? normUnique
        } else if !isGenericName {
            canonicalId = viewers.values.first(where: { $0.username.caseInsensitiveCompare(rawNameTrimmed) == .orderedSame })?.id
                ?? lowerName
        } else {
            canonicalId = "guest"
        }

        if hasExplicitId {
            viewerIdAliases[rawId] = canonicalId
            viewerIdAliases[rawIdLower] = canonicalId
        }
        if !normUnique.isEmpty {
            uniqueIdToViewerId[normUnique] = canonicalId
        }

        let prev = viewers[canonicalId]
        let mergedUnique = normUnique.isEmpty ? (prev?.uniqueId ?? "") : normUnique
        let mergedName: String
        if !isGenericName {
            mergedName = rawNameTrimmed
        } else if let prevName = prev?.username, !prevName.isEmpty {
            mergedName = prevName
        } else {
            mergedName = rawNameTrimmed.isEmpty ? "Invitado" : rawNameTrimmed
        }
        let nonEmptyAvatar = (raw.avatarUrl?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false) ? raw.avatarUrl : nil
        let merged = LiveViewer(
            id: canonicalId,
            uniqueId: mergedUnique,
            username: mergedName,
            avatarUrl: nonEmptyAvatar ?? prev?.avatarUrl
        )
        viewers[canonicalId] = merged
        return merged
    }

    private func addLeaderboardPoints(
        viewer: LiveViewer,
        points: Int,
        likes: Int = 0,
        comments: Int = 0,
        gifts: Int = 0,
        diamonds: Int = 0,
        action: String,
        nowMs: Int64,
        effects: inout [LiveOutputEffect]
    ) {
        var entry = leaderboardMap[viewer.id] ?? LeaderboardEntry(
            id: viewer.id,
            uniqueId: viewer.uniqueId,
            username: viewer.username,
            avatarUrl: viewer.avatarUrl,
            points: 0,
            lastAction: action,
            lastUpdatedMs: nowMs
        )
        if !viewer.uniqueId.isEmpty { entry.uniqueId = viewer.uniqueId }
        if !viewer.username.isEmpty && viewer.username.lowercased() != "invitado" {
            entry.username = viewer.username
        }
        if let avatar = viewer.avatarUrl { entry.avatarUrl = avatar }
        entry.points += max(0, points)
        entry.likes += likes
        entry.comments += comments
        entry.gifts += gifts
        entry.diamonds += diamonds
        entry.lastAction = action
        entry.lastUpdatedMs = nowMs
        leaderboardMap[viewer.id] = entry

        let nextTop3 = sortedLeaderboardEntries().prefix(3).map { $0.id }
        for (idx, topId) in nextTop3.enumerated() {
            let prevRank = previousTop3Ids.firstIndex(of: topId)
            if prevRank == nil || prevRank! > idx, let winner = leaderboardMap[topId] {
                effects.append(.top3Updated(
                    rank: idx + 1,
                    viewer: LiveViewer(id: winner.id, uniqueId: winner.uniqueId, username: winner.username, avatarUrl: winner.avatarUrl)
                ))
                break
            }
        }
        previousTop3Ids = nextTop3
    }

    private func clearRoundMaps() {
        leaderboardMap.removeAll()
        roundCountryBonusClaimed.removeAll()
        commentLastScoredMs.removeAll()
        previousTop3Ids.removeAll()
    }

    private func appendFeed(kind: String, message: String, nowMs: Int64, effects: inout [LiveOutputEffect]) {
        eventFeed.insert(LiveFeedItem(timestampMs: nowMs, kind: kind, message: message), at: 0)
        if eventFeed.count > 120 {
            eventFeed.removeLast(eventFeed.count - 120)
        }
        effects.append(.logEvent(text: message))
    }
}
