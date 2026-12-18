import Foundation

public enum BattleTeam: String, Codable, CaseIterable, Sendable {
    case red
    case blue

    public var opposite: BattleTeam {
        self == .red ? .blue : .red
    }
}

public enum BattleWinnerTeam: String, Codable, Sendable {
    case red
    case blue
    case draw
}

public enum TeamSwitchFailureReason: String, Equatable, Sendable {
    case invalid
    case notInBattle = "not_in_battle"
    case onlyWhenPaused = "only_when_paused"
    case alreadySwitchedThisRound = "already_switched_this_round"
    case alreadyOnTeam = "already_on_team"
}

public struct BattlePublicEntry: Equatable, Sendable {
    public let id: String
    public let username: String
    public let avatarUrl: String?
    public let points: Int
    public let starterPointsEarned: Int
    public let interactionPoints: Int
    public let tugPoints: Int
    public let ptsLabel: String
    public let ammo: Int
    public let hasInteracted: Bool
    public let landed: Bool
    public let lastActiveAtMs: Int64
    public let removedForInactivity: Bool
    public let soldierVisible: Bool
    public let isFiring: Bool
    public let isBot: Bool
    public let team: BattleTeam
    public let sequence: Int
}

public struct TeamCounts: Equatable, Sendable {
    public var red: Int
    public var blue: Int
}

public struct BattleAssignmentResult: Equatable, Sendable {
    public let team: BattleTeam
    public let entry: BattlePublicEntry
    public let rank: Int?
}

public struct VisualShotResult: Equatable, Sendable {
    public let id: String
    public let team: BattleTeam
    public let hasInteracted: Bool
    public let starterPointsEarned: Int
    public let interactionPoints: Int
    public let totalPoints: Int
    public let didGainStarterPoint: Bool
    public let ptsLabel: String
    public let isFiring: Bool
}

public struct TeamSwitchResult: Equatable, Sendable {
    public let switched: Bool
    public let added: Bool
    public let reason: TeamSwitchFailureReason?
    public let fromTeam: BattleTeam?
    public let toTeam: BattleTeam?
    public let entry: BattlePublicEntry?
    public let rank: Int?
}

public struct BattleSyncCandidate: Equatable, Sendable {
    public let id: String
    public let username: String
    public let avatarUrl: String?
    public let points: Int
    public let lastAction: String

    public init(
        id: String,
        username: String,
        avatarUrl: String? = nil,
        points: Int,
        lastAction: String = "like"
    ) {
        self.id = id
        self.username = username
        self.avatarUrl = avatarUrl
        self.points = points
        self.lastAction = lastAction
    }
}

public struct BattleActivatedSoldier: Equatable, Sendable {
    public let id: String
    public let username: String
    public let avatarUrl: String?
    public let team: BattleTeam
}

public struct BattleSyncResult: Equatable, Sendable {
    public let redEntries: [BattlePublicEntry]
    public let blueEntries: [BattlePublicEntry]
    public let newlyActivated: [BattleActivatedSoldier]
}

public struct StandardTransferEntry: Equatable, Sendable {
    public let id: String
    public let username: String
    public let avatarUrl: String?
    public let points: Int
}

public final class BattleTeamStore {
    public static let defaultStartingAmmo = 100
    public static let defaultStarterPoints = 20
    public static let defaultInactivityTimeoutSec = 45
    public static let teamSwitchWindowMs: Int64 = 30 * 1000
    public static let minPlayersToLeaveTeam = 5

    private struct Participant {
        let id: String
        var username: String
        var avatarUrl: String?
        var starterPointsEarned: Int
        var interactionPoints: Int
        var tugPointsOffset: Int
        var hasInteracted: Bool
        var landed: Bool
        var isBot: Bool
        var enteredBattlefieldAtMs: Int64
        var lastActiveAtMs: Int64
        var removedForInactivity: Bool
        var team: BattleTeam
        var sequence: Int
    }

    private var teamByUserId: [String: BattleTeam] = [:]
    private var participants: [String: Participant] = [:]
    private var switchedThisRound = Set<String>()
    private var bankedTugPoints = TeamCounts(red: 0, blue: 0)
    private var pausedAtMs: Int64?
    private var joinSequence = 0

    private var inactivityTimeoutMs: Int64
    private var starterPointsLimit: Int
    private var minTeamSizeForSwitch: Int
    private let randomUnitFn: () -> Double
    private let nowFn: () -> Int64
    private let isPausedFn: (() -> Bool)?

    private static let redCommandRegex = try! NSRegularExpression(
        pattern: #"\b(rojo|roja|rojos|rojas|red|reds)\b"#,
        options: [.caseInsensitive]
    )
    private static let blueCommandRegex = try! NSRegularExpression(
        pattern: #"\b(azul|azules|blue|blues)\b"#,
        options: [.caseInsensitive]
    )

    public init(
        randomUnitFn: @escaping () -> Double = { Double.random(in: 0..<1) },
        nowFn: @escaping () -> Int64 = { Int64(Date().timeIntervalSince1970 * 1000) },
        inactivityTimeoutSec: Int = defaultInactivityTimeoutSec,
        starterPointsLimit: Int = defaultStarterPoints,
        minTeamSizeForSwitch: Int = minPlayersToLeaveTeam,
        isPaused: (() -> Bool)? = nil
    ) {
        self.randomUnitFn = randomUnitFn
        self.nowFn = nowFn
        self.inactivityTimeoutMs = Int64(max(5, inactivityTimeoutSec)) * 1000
        self.starterPointsLimit = max(0, min(500, starterPointsLimit))
        self.minTeamSizeForSwitch = max(1, min(20, minTeamSizeForSwitch))
        self.isPausedFn = isPaused
    }

    public static func parseTeamSwitchCommand(_ comment: String?) -> BattleTeam? {
        guard let comment else { return nil }
        let raw = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }
        let normalized = CountryMatcher.normalize(raw)
        let nsRange = NSRange(normalized.startIndex..<normalized.endIndex, in: normalized)

        let wantsRed = redCommandRegex.firstMatch(in: normalized, options: [], range: nsRange) != nil
            || raw.contains("🔴")
        let wantsBlue = blueCommandRegex.firstMatch(in: normalized, options: [], range: nsRange) != nil
            || raw.contains("🔵")

        if wantsRed && wantsBlue { return nil }
        if wantsRed { return .red }
        if wantsBlue { return .blue }
        return nil
    }

    public static func buildBattleRecapTop10(
        winnerTeam: BattleWinnerTeam,
        redEntries: [BattlePublicEntry],
        blueEntries: [BattlePublicEntry],
        aiTeam: BattleTeam? = nil
    ) -> [BattlePublicEntry] {
        func isEligible(_ e: BattlePublicEntry) -> Bool {
            !e.isBot && !(e.removedForInactivity && !e.hasInteracted)
        }

        func sorted(_ list: [BattlePublicEntry]) -> [BattlePublicEntry] {
            list.sorted { a, b in
                if a.points != b.points { return a.points > b.points }
                if a.hasInteracted != b.hasInteracted { return a.hasInteracted && !b.hasInteracted }
                return a.sequence < b.sequence
            }
        }

        let safeRed = redEntries.filter(isEligible)
        let safeBlue = blueEntries.filter(isEligible)

        switch winnerTeam {
        case .red:
            if aiTeam == .red || safeRed.isEmpty {
                return Array(sorted(safeBlue).prefix(10))
            }
            return Array(sorted(safeRed).prefix(10))
        case .blue:
            if aiTeam == .blue || safeBlue.isEmpty {
                return Array(sorted(safeRed).prefix(10))
            }
            return Array(sorted(safeBlue).prefix(10))
        case .draw:
            let top5Red = sorted(safeRed).prefix(5)
            let top5Blue = sorted(safeBlue).prefix(5)
            return Array(sorted(Array(top5Red) + Array(top5Blue)).prefix(10))
        }
    }

    public static func formatCompactPoints(_ pts: Int) -> String {
        let n = max(0, pts)
        if n >= 1_000_000 {
            return String(format: "%.1fM", Double(n) / 1_000_000.0)
        }
        if n >= 100_000 {
            return "\(Int((Double(n) / 1000.0).rounded()))k"
        }
        if n >= 10_000 {
            return String(format: "%.1fk", Double(n) / 1000.0)
        }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US")
        return formatter.string(from: NSNumber(value: n)) ?? "\(n)"
    }

    @discardableResult
    public func setInactivityTimeoutSec(_ seconds: Int) -> Int {
        let safe = max(5, min(600, seconds))
        inactivityTimeoutMs = Int64(safe) * 1000
        return safe
    }

    public func getInactivityTimeoutSec() -> Int {
        Int(inactivityTimeoutMs / 1000)
    }

    @discardableResult
    public func setStarterPointsLimit(_ limit: Int) -> Int {
        let safe = max(0, min(500, limit))
        starterPointsLimit = safe
        return safe
    }

    public func getStarterPointsLimit() -> Int {
        starterPointsLimit
    }

    @discardableResult
    public func setMinTeamSizeForSwitch(_ minSize: Int) -> Int {
        let safe = max(1, min(20, minSize))
        minTeamSizeForSwitch = safe
        return safe
    }

    public func getMinTeamSizeForSwitch() -> Int {
        minTeamSizeForSwitch
    }

    public func onPause(nowMs: Int64? = nil) {
        let now = nowMs ?? nowFn()
        if pausedAtMs == nil {
            pausedAtMs = now
        }
    }

    public func onResume(nowMs: Int64? = nil) {
        let now = nowMs ?? nowFn()
        guard let pausedStart = pausedAtMs else { return }
        let pausedDuration = max(0, now - pausedStart)
        pausedAtMs = nil
        shiftTimersByPauseDuration(pausedDuration, now: now)
    }

    @discardableResult
    public func syncPauseClock(nowMs: Int64? = nil) -> Bool {
        let now = nowMs ?? nowFn()
        let pausedNow = isPausedFn?() ?? false
        if pausedNow {
            if pausedAtMs == nil {
                pausedAtMs = now
            }
        } else if let pausedStart = pausedAtMs {
            let pausedDuration = max(0, now - pausedStart)
            pausedAtMs = nil
            shiftTimersByPauseDuration(pausedDuration, now: now)
        }
        return pausedNow
    }

    public func getHumanActiveCounts(nowMs: Int64? = nil) -> TeamCounts {
        let now = nowMs ?? nowFn()
        evaluateInactivity(now: now)
        return countActiveHumansByTeam()
    }

    public func getTeam(_ userId: String) -> BattleTeam? {
        let key = normalizeKey(userId)
        return key.isEmpty ? nil : teamByUserId[key]
    }

    @discardableResult
    public func upsertJoiner(
        id: String,
        username: String,
        avatarUrl: String? = nil,
        landed: Bool = false,
        nowMs: Int64? = nil
    ) -> BattleAssignmentResult? {
        let now = nowMs ?? nowFn()
        let key = normalizeKey(id.isEmpty ? username : id)
        guard !key.isEmpty else { return nil }

        let countsBefore = evaluateInactivity(now: now)
        let team = assignTeam(userId: key, now: now)
        let teamWasEmpty = count(for: team, in: countsBefore) == 0

        if var existing = participants[key] {
            if !username.isEmpty { existing.username = username }
            if let avatarUrl { existing.avatarUrl = avatarUrl }
            existing.lastActiveAtMs = now
            existing.removedForInactivity = false
            if landed { existing.landed = true }
            participants[key] = existing
        } else {
            joinSequence += 1
            participants[key] = Participant(
                id: key,
                username: username.isEmpty ? "Guest" : username,
                avatarUrl: avatarUrl,
                starterPointsEarned: 0,
                interactionPoints: 0,
                tugPointsOffset: 0,
                hasInteracted: false,
                landed: landed,
                isBot: false,
                enteredBattlefieldAtMs: now,
                lastActiveAtMs: now,
                removedForInactivity: false,
                team: team,
                sequence: joinSequence
            )
        }

        wakeStandbyTeamIfNeeded(enteringTeam: team, wasEmptyBefore: teamWasEmpty, now: now)

        let countsAfter = countActiveByTeam()
        let current = participants[key]!
        return BattleAssignmentResult(
            team: team,
            entry: toPublicEntry(current, counts: countsAfter),
            rank: getRankInTeam(userId: key, team: team, nowMs: now)
        )
    }

    @discardableResult
    public func recordInteraction(
        id: String,
        username: String,
        avatarUrl: String? = nil,
        pointsDelta: Int = 0,
        landed: Bool = true,
        nowMs: Int64? = nil
    ) -> BattleAssignmentResult? {
        let now = nowMs ?? nowFn()
        let key = normalizeKey(id.isEmpty ? username : id)
        guard !key.isEmpty else { return nil }

        let countsBefore = evaluateInactivity(now: now)
        let team = assignTeam(userId: key, now: now)
        let teamWasEmpty = count(for: team, in: countsBefore) == 0
        let safeDelta = max(0, pointsDelta)

        if var existing = participants[key] {
            if !username.isEmpty { existing.username = username }
            if let avatarUrl { existing.avatarUrl = avatarUrl }
            existing.hasInteracted = true
            existing.lastActiveAtMs = now
            existing.removedForInactivity = false
            if landed { existing.landed = true }
            if safeDelta > 0 { existing.interactionPoints += safeDelta }
            participants[key] = existing
        } else {
            joinSequence += 1
            participants[key] = Participant(
                id: key,
                username: username.isEmpty ? "Guest" : username,
                avatarUrl: avatarUrl,
                starterPointsEarned: 0,
                interactionPoints: safeDelta,
                tugPointsOffset: 0,
                hasInteracted: true,
                landed: landed,
                isBot: false,
                enteredBattlefieldAtMs: now,
                lastActiveAtMs: now,
                removedForInactivity: false,
                team: team,
                sequence: joinSequence
            )
        }

        wakeStandbyTeamIfNeeded(enteringTeam: team, wasEmptyBefore: teamWasEmpty, now: now)

        let countsAfter = countActiveByTeam()
        let current = participants[key]!
        return BattleAssignmentResult(
            team: team,
            entry: toPublicEntry(current, counts: countsAfter),
            rank: getRankInTeam(userId: key, team: team, nowMs: now)
        )
    }

    @discardableResult
    public func markLanded(userId: String, nowMs: Int64? = nil) -> Bool {
        let now = nowMs ?? nowFn()
        let key = normalizeKey(userId)
        guard !key.isEmpty, var entry = participants[key], !entry.landed else { return false }
        entry.landed = true
        entry.lastActiveAtMs = now
        entry.enteredBattlefieldAtMs = now
        participants[key] = entry
        return true
    }

    public func markAllLanded(nowMs: Int64? = nil) {
        let now = nowMs ?? nowFn()
        for (key, var entry) in participants where !entry.landed {
            entry.landed = true
            entry.lastActiveAtMs = now
            participants[key] = entry
        }
    }

    public func isSoldierVisible(userId: String, nowMs: Int64? = nil) -> Bool {
        let now = nowMs ?? nowFn()
        evaluateInactivity(now: now)
        let key = normalizeKey(userId)
        guard let entry = participants[key] else { return false }
        return isSoldierVisibleEntry(entry)
    }

    public func canFire(userId: String, nowMs: Int64? = nil) -> Bool {
        let now = nowMs ?? nowFn()
        let counts = evaluateInactivity(now: now)
        let key = normalizeKey(userId)
        guard let entry = participants[key] else { return false }
        return canFireEntry(entry, counts: counts)
    }

    public func consumeVisualShot(userId: String, nowMs: Int64? = nil) -> VisualShotResult? {
        let now = nowMs ?? nowFn()
        let counts = evaluateInactivity(now: now)
        let key = normalizeKey(userId)
        guard var entry = participants[key], canFireEntry(entry, counts: counts) else { return nil }

        var didGainStarterPoint = false
        if !entry.hasInteracted && entry.starterPointsEarned < starterPointsLimit {
            entry.starterPointsEarned += 1
            didGainStarterPoint = true
            participants[key] = entry
        }

        let totalPoints = getTotalPoints(entry)
        let stillFiring = canFireEntry(entry, counts: counts)
        return VisualShotResult(
            id: entry.id,
            team: entry.team,
            hasInteracted: entry.hasInteracted,
            starterPointsEarned: entry.starterPointsEarned,
            interactionPoints: entry.interactionPoints,
            totalPoints: totalPoints,
            didGainStarterPoint: didGainStarterPoint,
            ptsLabel: "\(Self.formatCompactPoints(totalPoints)) pts",
            isFiring: stillFiring
        )
    }

    @discardableResult
    public func syncFromLeaderboardPayload(
        entries incoming: [BattleSyncCandidate],
        wasReset: Bool,
        silent: Bool = false,
        defaultLanded: Bool = false,
        nowMs: Int64? = nil
    ) -> BattleSyncResult {
        let now = nowMs ?? nowFn()

        if wasReset {
            if silent {
                reset()
            } else {
                evaluateInactivity(now: now)
                resetForRoundRoster(now: now)
                if isPausedFn?() == true {
                    pausedAtMs = now
                } else {
                    pausedAtMs = nil
                }
            }
        }

        var seenKeys = Set<String>()
        var newlyActivated: [BattleActivatedSoldier] = []

        for item in incoming {
            let key = normalizeKey(item.id.isEmpty ? item.username : item.id)
            guard !key.isEmpty else { continue }
            seenKeys.insert(key)

            let countsBefore = evaluateInactivity(now: now)
            let team = assignTeam(userId: key, now: now)
            let teamWasEmpty = count(for: team, in: countsBefore) == 0
            let serverPoints = max(0, item.points)
            let serverInteracted = serverPoints > 0 && item.lastAction != "join"

            if var existing = participants[key] {
                if !item.username.isEmpty { existing.username = item.username }
                if let avatarUrl = item.avatarUrl { existing.avatarUrl = avatarUrl }
                let prevPoints = existing.interactionPoints
                if serverInteracted {
                    let wasRemoved = existing.removedForInactivity
                    existing.hasInteracted = true
                    if serverPoints > prevPoints {
                        existing.lastActiveAtMs = now
                        existing.removedForInactivity = false
                        wakeStandbyTeamIfNeeded(enteringTeam: team, wasEmptyBefore: teamWasEmpty, now: now)
                        if wasRemoved {
                            newlyActivated.append(
                                BattleActivatedSoldier(
                                    id: existing.id,
                                    username: existing.username,
                                    avatarUrl: existing.avatarUrl,
                                    team: existing.team
                                )
                            )
                        }
                    }
                    existing.interactionPoints = max(prevPoints, serverPoints)
                }
                participants[key] = existing
            } else {
                joinSequence += 1
                let created = Participant(
                    id: key,
                    username: item.username.isEmpty ? "Guest" : item.username,
                    avatarUrl: item.avatarUrl,
                    starterPointsEarned: 0,
                    interactionPoints: serverInteracted ? serverPoints : 0,
                    tugPointsOffset: 0,
                    hasInteracted: serverInteracted,
                    landed: defaultLanded,
                    isBot: false,
                    enteredBattlefieldAtMs: now,
                    lastActiveAtMs: now,
                    removedForInactivity: false,
                    team: team,
                    sequence: joinSequence
                )
                participants[key] = created
                wakeStandbyTeamIfNeeded(enteringTeam: team, wasEmptyBefore: teamWasEmpty, now: now)
                newlyActivated.append(
                    BattleActivatedSoldier(
                        id: created.id,
                        username: created.username,
                        avatarUrl: created.avatarUrl,
                        team: created.team
                    )
                )
            }
        }

        if wasReset {
            switchedThisRound.removeAll()
            bankedTugPoints = TeamCounts(red: 0, blue: 0)
            if silent {
                for key in participants.keys where !seenKeys.contains(key) {
                    participants.removeValue(forKey: key)
                }
            }
        }

        return BattleSyncResult(
            redEntries: getTeamEntries(.red, nowMs: now),
            blueEntries: getTeamEntries(.blue, nowMs: now),
            newlyActivated: newlyActivated
        )
    }

    public func switchTeam(
        id: String,
        targetTeam: BattleTeam,
        username: String = "",
        avatarUrl: String? = nil,
        allowJoinWhenPaused: Bool = false,
        bypassRoundLimit: Bool = false,
        ignorePause: Bool = false,
        paused: Bool? = nil,
        nowMs: Int64? = nil
    ) -> TeamSwitchResult {
        let now = nowMs ?? nowFn()
        let actor = normalizeKey(id)
        guard !actor.isEmpty else {
            return TeamSwitchResult(switched: false, added: false, reason: .invalid, fromTeam: nil, toTeam: nil, entry: nil, rank: nil)
        }

        let currentlyPaused = paused ?? isStorePaused()
        if !ignorePause && !currentlyPaused {
            return TeamSwitchResult(switched: false, added: false, reason: .onlyWhenPaused, fromTeam: nil, toTeam: nil, entry: nil, rank: nil)
        }

        let counts = evaluateInactivity(now: now)
        guard let found = findParticipantEntry(id: actor) else {
            if !allowJoinWhenPaused || !currentlyPaused {
                return TeamSwitchResult(switched: false, added: false, reason: .notInBattle, fromTeam: nil, toTeam: nil, entry: nil, rank: nil)
            }
            let targetWasEmpty = count(for: targetTeam, in: counts) == 0
            joinSequence += 1
            let created = Participant(
                id: actor,
                username: username.isEmpty ? actor : username,
                avatarUrl: avatarUrl,
                starterPointsEarned: 0,
                interactionPoints: 0,
                tugPointsOffset: 0,
                hasInteracted: false,
                landed: true,
                isBot: false,
                enteredBattlefieldAtMs: now,
                lastActiveAtMs: now,
                removedForInactivity: false,
                team: targetTeam,
                sequence: joinSequence
            )
            participants[actor] = created
            teamByUserId[actor] = targetTeam
            wakeStandbyTeamIfNeeded(enteringTeam: targetTeam, wasEmptyBefore: targetWasEmpty, now: now)
            let updatedCounts = evaluateInactivity(now: now)
            return TeamSwitchResult(
                switched: true,
                added: true,
                reason: nil,
                fromTeam: targetTeam.opposite,
                toTeam: targetTeam,
                entry: toPublicEntry(created, counts: updatedCounts),
                rank: getRankInTeam(userId: actor, team: targetTeam, nowMs: now)
            )
        }

        let key = found.key
        var existing = found.entry
        if existing.isBot {
            return TeamSwitchResult(switched: false, added: false, reason: .invalid, fromTeam: nil, toTeam: nil, entry: nil, rank: nil)
        }

        if !bypassRoundLimit && switchedThisRound.contains(key) {
            return TeamSwitchResult(switched: false, added: false, reason: .alreadySwitchedThisRound, fromTeam: nil, toTeam: nil, entry: nil, rank: nil)
        }

        let sourceTeam = existing.team
        if sourceTeam == targetTeam {
            return TeamSwitchResult(switched: false, added: false, reason: .alreadyOnTeam, fromTeam: sourceTeam, toTeam: targetTeam, entry: nil, rank: nil)
        }

        let targetWasEmpty = count(for: targetTeam, in: counts) == 0
        let currentTotal = getTotalPoints(existing)
        let earnedOnSource = max(0, currentTotal - existing.tugPointsOffset)
        if sourceTeam == .red {
            bankedTugPoints.red += earnedOnSource
        } else {
            bankedTugPoints.blue += earnedOnSource
        }
        existing.tugPointsOffset = currentTotal
        existing.team = targetTeam
        existing.lastActiveAtMs = now
        existing.removedForInactivity = false
        existing.landed = true
        participants[key] = existing

        if !bypassRoundLimit {
            switchedThisRound.insert(key)
        }
        teamByUserId[key] = targetTeam
        wakeStandbyTeamIfNeeded(enteringTeam: targetTeam, wasEmptyBefore: targetWasEmpty, now: now)

        let updatedCounts = evaluateInactivity(now: now)
        return TeamSwitchResult(
            switched: true,
            added: false,
            reason: nil,
            fromTeam: sourceTeam,
            toTeam: targetTeam,
            entry: toPublicEntry(existing, counts: updatedCounts),
            rank: getRankInTeam(userId: key, team: targetTeam, nowMs: now)
        )
    }

    public func getTeamEntries(_ team: BattleTeam, nowMs: Int64? = nil) -> [BattlePublicEntry] {
        let now = nowMs ?? nowFn()
        let counts = evaluateInactivity(now: now)
        let list = participants.values
            .filter { $0.team == team }
            .map { toPublicEntry($0, counts: counts) }
        return sortEntries(list)
    }

    public func getVisibleTeamEntries(_ team: BattleTeam, nowMs: Int64? = nil) -> [BattlePublicEntry] {
        let now = nowMs ?? nowFn()
        let counts = evaluateInactivity(now: now)
        let list = participants.values
            .filter { $0.team == team && $0.landed && !$0.removedForInactivity }
            .map { toPublicEntry($0, counts: counts) }
        return sortEntries(list)
    }

    public func getRankInTeam(userId: String, team: BattleTeam? = nil, nowMs: Int64? = nil) -> Int? {
        let now = nowMs ?? nowFn()
        let key = normalizeKey(userId)
        guard !key.isEmpty, let resolvedTeam = team ?? getTeam(key) else { return nil }
        let list = getVisibleTeamEntries(resolvedTeam, nowMs: now)
        guard let idx = list.firstIndex(where: { normalizeKey($0.id) == key }) else { return nil }
        return idx + 1
    }

    @discardableResult
    public func upsertBot(
        id: String = "solo_ai_opponent",
        username: String = "Defensor IA",
        avatarUrl: String? = nil,
        team: BattleTeam = .blue,
        nowMs: Int64? = nil
    ) -> BattlePublicEntry? {
        let now = nowMs ?? nowFn()
        let key = normalizeKey(id)
        guard !key.isEmpty else { return nil }

        let countsBefore = evaluateInactivity(now: now)
        let teamWasEmpty = count(for: team, in: countsBefore) == 0

        if var existing = participants[key] {
            guard existing.isBot else { return nil }
            if existing.team != team {
                existing.team = team
                existing.interactionPoints = 0
                existing.starterPointsEarned = 0
                existing.tugPointsOffset = 0
            }
            if !username.isEmpty { existing.username = username }
            if let avatarUrl { existing.avatarUrl = avatarUrl }
            existing.landed = true
            existing.hasInteracted = true
            existing.removedForInactivity = false
            existing.lastActiveAtMs = now
            participants[key] = existing
            teamByUserId[key] = team
            wakeStandbyTeamIfNeeded(enteringTeam: team, wasEmptyBefore: teamWasEmpty, now: now)
            return toPublicEntry(existing, counts: evaluateInactivity(now: now))
        }

        joinSequence += 1
        let created = Participant(
            id: key,
            username: username.isEmpty ? "Defensor IA" : username,
            avatarUrl: avatarUrl,
            starterPointsEarned: 0,
            interactionPoints: 0,
            tugPointsOffset: 0,
            hasInteracted: true,
            landed: true,
            isBot: true,
            enteredBattlefieldAtMs: now,
            lastActiveAtMs: now,
            removedForInactivity: false,
            team: team,
            sequence: joinSequence
        )
        participants[key] = created
        teamByUserId[key] = team
        wakeStandbyTeamIfNeeded(enteringTeam: team, wasEmptyBefore: teamWasEmpty, now: now)
        return toPublicEntry(created, counts: evaluateInactivity(now: now))
    }

    @discardableResult
    public func removeBot(bankPoints: Bool = false, nowMs: Int64? = nil) -> Bool {
        let now = nowMs ?? nowFn()
        var removed = false
        for (key, entry) in participants where entry.isBot {
            if bankPoints {
                let currentTotal = getTotalPoints(entry)
                let earned = max(0, currentTotal - entry.tugPointsOffset)
                if earned > 0 {
                    if entry.team == .red { bankedTugPoints.red += earned }
                    else { bankedTugPoints.blue += earned }
                }
            }
            participants.removeValue(forKey: key)
            teamByUserId.removeValue(forKey: key)
            removed = true
        }
        if removed {
            evaluateInactivity(now: now)
        }
        return removed
    }

    @discardableResult
    public func addBotPoints(id: String = "solo_ai_opponent", delta: Int, nowMs: Int64? = nil) -> BattlePublicEntry? {
        let now = nowMs ?? nowFn()
        let key = normalizeKey(id)
        guard var entry = participants[key], entry.isBot else { return nil }
        let safeDelta = max(0, delta)
        if safeDelta > 0 {
            entry.interactionPoints += safeDelta
        }
        entry.lastActiveAtMs = now
        entry.removedForInactivity = false
        participants[key] = entry
        return toPublicEntry(entry, counts: evaluateInactivity(now: now))
    }

    public func getBankedTugPoints() -> TeamCounts {
        bankedTugPoints
    }

    public func getStandardLeaderboardTransferEntries(nowMs: Int64? = nil) -> [StandardTransferEntry] {
        let now = nowMs ?? nowFn()
        evaluateInactivity(now: now)
        return participants.values
            .filter { !$0.isBot && !$0.removedForInactivity && $0.landed }
            .sorted { a, b in
                let pa = max(1, getTotalPoints(a))
                let pb = max(1, getTotalPoints(b))
                if pa != pb { return pa > pb }
                return a.sequence < b.sequence
            }
            .map {
                StandardTransferEntry(
                    id: $0.id,
                    username: $0.username,
                    avatarUrl: $0.avatarUrl,
                    points: max(1, getTotalPoints($0))
                )
            }
    }

    public func reset() {
        teamByUserId.removeAll()
        participants.removeAll()
        switchedThisRound.removeAll()
        bankedTugPoints = TeamCounts(red: 0, blue: 0)
        pausedAtMs = nil
        joinSequence = 0
    }

    // MARK: - Private helpers

    private func resetForRoundRoster(now: Int64) {
        switchedThisRound.removeAll()
        bankedTugPoints = TeamCounts(red: 0, blue: 0)
        for (key, var entry) in participants {
            if entry.isBot || entry.removedForInactivity || !entry.landed {
                participants.removeValue(forKey: key)
                teamByUserId.removeValue(forKey: key)
                continue
            }
            entry.starterPointsEarned = 0
            entry.interactionPoints = 0
            entry.tugPointsOffset = 0
            entry.hasInteracted = false
            entry.landed = true
            entry.removedForInactivity = false
            entry.enteredBattlefieldAtMs = now
            entry.lastActiveAtMs = now
            participants[key] = entry
            teamByUserId[key] = entry.team
        }
    }

    private func normalizeKey(_ userId: String) -> String {
        userId.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func getTotalPoints(_ entry: Participant) -> Int {
        max(0, entry.starterPointsEarned) + max(0, entry.interactionPoints)
    }

    private func count(for team: BattleTeam, in counts: TeamCounts) -> Int {
        team == .red ? counts.red : counts.blue
    }

    private func countActiveByTeam() -> TeamCounts {
        var counts = TeamCounts(red: 0, blue: 0)
        for entry in participants.values where !entry.removedForInactivity {
            if entry.team == .red { counts.red += 1 }
            else { counts.blue += 1 }
        }
        return counts
    }

    private func countActiveHumansByTeam() -> TeamCounts {
        var counts = TeamCounts(red: 0, blue: 0)
        for entry in participants.values where !entry.removedForInactivity && !entry.isBot {
            if entry.team == .red { counts.red += 1 }
            else { counts.blue += 1 }
        }
        return counts
    }

    private func shiftTimersByPauseDuration(_ pausedDurationMs: Int64, now: Int64) {
        guard pausedDurationMs > 0 else { return }
        for (key, var entry) in participants where !entry.removedForInactivity {
            entry.lastActiveAtMs = min(now, entry.lastActiveAtMs + pausedDurationMs)
            entry.enteredBattlefieldAtMs = min(now, entry.enteredBattlefieldAtMs + pausedDurationMs)
            participants[key] = entry
        }
    }

    private func isStorePaused() -> Bool {
        pausedAtMs != nil || (isPausedFn?() ?? false)
    }

    @discardableResult
    private func evaluateInactivity(now: Int64) -> TeamCounts {
        syncPauseClock(nowMs: now)
        var counts = countActiveByTeam()
        if isStorePaused() || counts.red == 0 || counts.blue == 0 {
            return counts
        }

        let expiredKeys = participants
            .filter { _, entry in
                !entry.isBot && entry.landed && !entry.removedForInactivity && (now - entry.lastActiveAtMs) >= inactivityTimeoutMs
            }
            .sorted { $0.value.lastActiveAtMs < $1.value.lastActiveAtMs }
            .map { $0.key }

        // Both teams were active during this window, so every participant whose
        // inactivity timer has elapsed expires together (no lurker is spared by
        // processing order).
        for key in expiredKeys {
            guard var entry = participants[key] else { continue }
            entry.removedForInactivity = true
            participants[key] = entry
            if entry.team == .red {
                counts.red = max(0, counts.red - 1)
            } else {
                counts.blue = max(0, counts.blue - 1)
            }
        }
        return counts
    }

    private func wakeStandbyTeamIfNeeded(enteringTeam: BattleTeam, wasEmptyBefore: Bool, now: Int64) {
        guard wasEmptyBefore else { return }
        let otherTeam = enteringTeam.opposite
        for (key, var entry) in participants where entry.team == otherTeam && !entry.removedForInactivity {
            if (now - entry.lastActiveAtMs) < inactivityTimeoutMs {
                entry.lastActiveAtMs = now
                participants[key] = entry
            }
        }
    }

    private func pickBalancedRandomTeam(now: Int64) -> BattleTeam {
        evaluateInactivity(now: now)
        let counts = countActiveHumansByTeam()
        if counts.red < counts.blue { return .red }
        if counts.blue < counts.red { return .blue }
        return randomUnitFn() < 0.5 ? .red : .blue
    }

    private func assignTeam(userId: String, now: Int64) -> BattleTeam {
        let key = normalizeKey(userId)
        guard !key.isEmpty else { return pickBalancedRandomTeam(now: now) }
        if let existing = teamByUserId[key] { return existing }
        let chosen = pickBalancedRandomTeam(now: now)
        teamByUserId[key] = chosen
        return chosen
    }

    private func isSoldierVisibleEntry(_ entry: Participant) -> Bool {
        entry.landed && !entry.removedForInactivity
    }

    private func canFireEntry(_ entry: Participant, counts: TeamCounts) -> Bool {
        guard isSoldierVisibleEntry(entry) else { return false }
        guard count(for: entry.team.opposite, in: counts) > 0 else { return false }
        if entry.hasInteracted { return true }
        return entry.starterPointsEarned < starterPointsLimit
    }

    private func sortEntries(_ list: [BattlePublicEntry]) -> [BattlePublicEntry] {
        list.sorted { a, b in
            if a.points != b.points { return a.points > b.points }
            if a.hasInteracted != b.hasInteracted { return a.hasInteracted && !b.hasInteracted }
            return a.sequence < b.sequence
        }
    }

    private func toPublicEntry(_ entry: Participant, counts: TeamCounts) -> BattlePublicEntry {
        let starterPts = max(0, entry.starterPointsEarned)
        let interactionPts = max(0, entry.interactionPoints)
        let totalPts = starterPts + interactionPts
        let tugOffset = max(0, entry.tugPointsOffset)
        let tugContribution = max(0, totalPts - tugOffset)
        return BattlePublicEntry(
            id: entry.id,
            username: entry.username,
            avatarUrl: entry.avatarUrl,
            points: totalPts,
            starterPointsEarned: starterPts,
            interactionPoints: interactionPts,
            tugPoints: tugContribution,
            ptsLabel: "\(Self.formatCompactPoints(totalPts)) pts",
            ammo: max(0, starterPointsLimit - starterPts),
            hasInteracted: entry.hasInteracted,
            landed: entry.landed,
            lastActiveAtMs: entry.lastActiveAtMs,
            removedForInactivity: entry.removedForInactivity,
            soldierVisible: isSoldierVisibleEntry(entry),
            isFiring: canFireEntry(entry, counts: counts),
            isBot: entry.isBot,
            team: entry.team,
            sequence: entry.sequence
        )
    }

    private func findParticipantEntry(id: String) -> (key: String, entry: Participant)? {
        let key = normalizeKey(id)
        guard !key.isEmpty else { return nil }
        if let direct = participants[key] {
            return (key, direct)
        }
        let lower = key.lowercased()
        for (k, entry) in participants {
            if k.lowercased() == lower || entry.username.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == lower {
                return (k, entry)
            }
        }
        return nil
    }
}
