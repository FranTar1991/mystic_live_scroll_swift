import Foundation

public struct AiShotProfile: Equatable, Sendable {
    public let nextDelaySec: Double
    public let points: Int
}

public struct AiDefenderSnapshot: Equatable, Sendable {
    public let active: Bool
    public let team: BattleTeam?
    public let reason: String
    public let name: String
    public let points: Int
    public let attacksUsed: Int
    public let maxAttacks: Int
    public let airstrikeUsed: Bool
}

public struct AiSpecialAttackSpec: Equatable, Sendable {
    public let attack: BattleGiftAttackType
    public let category: GiftCategory
    public let coins: Int
    public let basePoints: Int
    public let giftName: String
}

public final class BattleAiDefender {
    public static let aiDefenderId = "solo_ai_opponent"
    public static let maxSpecialAttacks = 6

    public static let specialAttackSpecs: [BattleGiftAttackType: AiSpecialAttackSpec] = [
        .bazooka: AiSpecialAttackSpec(attack: .bazooka, category: .small, coins: 4, basePoints: 80, giftName: "AI Bazooka"),
        .kamikaze: AiSpecialAttackSpec(attack: .kamikaze, category: .medium, coins: 10, basePoints: 180, giftName: "AI Kamikaze"),
        .tank: AiSpecialAttackSpec(attack: .tank, category: .big, coins: 20, basePoints: 320, giftName: "AI Tank"),
        .airstrike: AiSpecialAttackSpec(attack: .airstrike, category: .superBig, coins: 40, basePoints: 550, giftName: "AI Airstrike")
    ]

    public private(set) var activeTeam: BattleTeam?
    public private(set) var attacksUsed: Int = 0
    public private(set) var airstrikeUsed: Bool = false

    private var shotTimerSec: Double = 0.35
    private var specialTimerSec: Double = 9.0
    private let displayName: String
    private let randomUnitFn: () -> Double

    public init(
        displayName: String = "Defensor IA",
        randomUnitFn: @escaping () -> Double = { Double.random(in: 0..<1) }
    ) {
        self.displayName = displayName
        self.randomUnitFn = randomUnitFn
    }

    public static func getSoloDefenderTeam(humanCounts: TeamCounts) -> BattleTeam? {
        if humanCounts.red > 0 && humanCounts.blue == 0 { return .blue }
        if humanCounts.blue > 0 && humanCounts.red == 0 { return .red }
        return nil
    }

    public static func computeShotProfile(
        deficit: Int,
        enemyCount: Int,
        isFinalPush: Bool,
        randomUnitFn: () -> Double
    ) -> AiShotProfile {
        let safeEnemies = max(1, enemyCount)
        let mult = isFinalPush ? 2 : 1

        var minDelay = 0.44
        var delaySpan = 0.16
        var basePoints = 2

        if deficit >= 80 || (safeEnemies >= 3 && deficit >= 20) {
            minDelay = 0.32
            delaySpan = 0.12
            basePoints = 4
        } else if deficit >= 25 || safeEnemies >= 2 {
            minDelay = 0.36
            delaySpan = 0.14
            basePoints = 3
        } else if deficit <= -60 {
            minDelay = 0.60
            delaySpan = 0.20
            basePoints = 2
        }

        return AiShotProfile(
            nextDelaySec: minDelay + randomUnitFn() * delaySpan,
            points: basePoints * mult
        )
    }

    public static func selectSpecialAttack(
        deficit: Int,
        enemyCount: Int,
        remainingSec: Int,
        attacksUsed: Int,
        airstrikeUsed: Bool,
        randomUnitFn: () -> Double
    ) -> BattleGiftAttackType? {
        guard attacksUsed < maxSpecialAttacks else { return nil }
        guard deficit > -50 else { return nil }

        let critical =
            deficit >= 75 ||
            (remainingSec <= 45 && deficit >= 25) ||
            (enemyCount >= 4 && attacksUsed >= 2 && deficit >= 0)

        let pressured =
            deficit >= -20 ||
            (enemyCount >= 2 && remainingSec <= 135) ||
            (remainingSec <= 40 && deficit >= -35)

        guard pressured else { return nil }
        if !airstrikeUsed && critical {
            return .airstrike
        }

        let roll = randomUnitFn()
        if deficit >= 40 || enemyCount >= 3 {
            if roll < 0.42 { return .tank }
            if roll < 0.80 { return .kamikaze }
            return .bazooka
        }
        if roll < 0.45 { return .kamikaze }
        if roll < 0.78 { return .tank }
        return .bazooka
    }

    @discardableResult
    public func sync(teamStore: BattleTeamStore, nowMs: Int64) -> Bool {
        let humanCounts = teamStore.getHumanActiveCounts(nowMs: nowMs)
        guard let desiredTeam = Self.getSoloDefenderTeam(humanCounts: humanCounts) else {
            if activeTeam != nil {
                teamStore.removeBot(bankPoints: false, nowMs: nowMs)
                activeTeam = nil
                return true
            }
            return false
        }

        let prevTeam = activeTeam
        teamStore.upsertBot(id: Self.aiDefenderId, username: displayName, team: desiredTeam, nowMs: nowMs)
        activeTeam = desiredTeam
        if prevTeam == nil {
            shotTimerSec = 0.25 + randomUnitFn() * 0.15
            specialTimerSec = 8.0 + randomUnitFn() * 4.0
            return true
        } else if prevTeam != desiredTeam {
            shotTimerSec = 0.25
            specialTimerSec = max(2.0, specialTimerSec)
            return true
        }
        return false
    }

    public func tick(
        dtSec: Double,
        teamStore: BattleTeamStore,
        remainingSec: Int,
        isPaused: Bool,
        isFinalPush: Bool,
        nowMs: Int64,
        onBotShot: ((String) -> Void)? = nil,
        onTriggerSpecial: ((AiSpecialAttackSpec, BattleTeam, Int) -> Void)? = nil
    ) {
        if activeTeam == nil || isPaused {
            _ = sync(teamStore: teamStore, nowMs: nowMs)
        }
        guard let activeTeam, !isPaused else { return }

        let humanCounts = teamStore.getHumanActiveCounts(nowMs: nowMs)
        let enemyTeam = activeTeam.opposite
        let ownHumans = activeTeam == .red ? humanCounts.red : humanCounts.blue
        let enemyHumans = enemyTeam == .red ? humanCounts.red : humanCounts.blue
        if ownHumans != 0 || enemyHumans < 1 {
            sync(teamStore: teamStore, nowMs: nowMs)
            return
        }

        let dt = max(0, min(dtSec, 0.1))
        guard dt > 0 else { return }

        let totals = computeTeamScoreTotals(teamStore: teamStore, nowMs: nowMs)
        let ownPoints = activeTeam == .red ? totals.red : totals.blue
        let enemyPoints = activeTeam == .red ? totals.blue : totals.red
        let deficit = enemyPoints - ownPoints

        shotTimerSec -= dt
        if shotTimerSec <= 0 {
            let profile = Self.computeShotProfile(
                deficit: deficit,
                enemyCount: enemyHumans,
                isFinalPush: isFinalPush,
                randomUnitFn: randomUnitFn
            )
            shotTimerSec = profile.nextDelaySec
            teamStore.addBotPoints(id: Self.aiDefenderId, delta: profile.points, nowMs: nowMs)
            onBotShot?(Self.aiDefenderId)
        }

        specialTimerSec -= dt
        if specialTimerSec <= 0 && attacksUsed < Self.maxSpecialAttacks {
            if let chosen = Self.selectSpecialAttack(
                deficit: deficit,
                enemyCount: enemyHumans,
                remainingSec: remainingSec,
                attacksUsed: attacksUsed,
                airstrikeUsed: airstrikeUsed,
                randomUnitFn: randomUnitFn
            ), let spec = Self.specialAttackSpecs[chosen] {
                let awardedPoints = spec.basePoints * (isFinalPush ? 2 : 1)
                teamStore.addBotPoints(id: Self.aiDefenderId, delta: awardedPoints, nowMs: nowMs)
                attacksUsed += 1
                if chosen == .airstrike { airstrikeUsed = true }
                specialTimerSec = 14.0 + randomUnitFn() * 6.0
                onTriggerSpecial?(spec, activeTeam, awardedPoints)
            } else {
                specialTimerSec = 2.5 + randomUnitFn() * 1.5
            }
        }
    }

    public func reset(teamStore: BattleTeamStore, nowMs: Int64) {
        teamStore.removeBot(bankPoints: false, nowMs: nowMs)
        activeTeam = nil
        shotTimerSec = 0.35
        specialTimerSec = 9.0
        attacksUsed = 0
        airstrikeUsed = false
    }

    private func computeTeamScoreTotals(teamStore: BattleTeamStore, nowMs: Int64) -> TeamCounts {
        let banked = teamStore.getBankedTugPoints()
        let redPts = banked.red + teamStore.getTeamEntries(.red, nowMs: nowMs).reduce(0) { $0 + $1.tugPoints }
        let bluePts = banked.blue + teamStore.getTeamEntries(.blue, nowMs: nowMs).reduce(0) { $0 + $1.tugPoints }
        return TeamCounts(red: redPts, blue: bluePts)
    }
}
