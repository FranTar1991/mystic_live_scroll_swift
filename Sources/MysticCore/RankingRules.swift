import Foundation

public enum GiftCategory: String, Codable, CaseIterable, Sendable {
    case viewer
    case small
    case medium
    case big
    case superBig = "super_big"
}

public struct GiftTierMeta: Equatable, Codable, Sendable {
    public let category: GiftCategory
    public let label: String
    public let priority: Int

    public init(category: GiftCategory, label: String, priority: Int) {
        self.category = category
        self.label = label
        self.priority = priority
    }
}

public enum BattleGiftAttackType: String, Codable, Equatable, Sendable {
    case bazooka
    case kamikaze
    case tank
    case airstrike
}

public struct GiftPointsBracket: Equatable, Sendable {
    public let upTo: Int?
    public let rate: Int

    public init(upTo: Int?, rate: Int) {
        self.upTo = upTo
        self.rate = rate
    }
}

public struct CommentScoreResult: Equatable, Sendable {
    public let points: Int
    public let country: CountryMatch?
    public let countryBonusAwarded: Bool
    public let throttled: Bool
}

public struct LeaderboardViewerRef: Equatable, Codable, Sendable {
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

public struct LeaderboardEntry: Equatable, Codable, Sendable {
    public let id: String
    public var uniqueId: String
    public var username: String
    public var avatarUrl: String?
    public var points: Int
    public var likes: Int
    public var comments: Int
    public var shares: Int
    public var gifts: Int
    public var diamonds: Int
    public var lastAction: String
    public var lastUpdatedMs: Int64

    public init(
        id: String,
        uniqueId: String = "",
        username: String,
        avatarUrl: String? = nil,
        points: Int,
        likes: Int = 0,
        comments: Int = 0,
        shares: Int = 0,
        gifts: Int = 0,
        diamonds: Int = 0,
        lastAction: String = "like",
        lastUpdatedMs: Int64 = 0
    ) {
        self.id = id
        self.uniqueId = uniqueId
        self.username = username
        self.avatarUrl = avatarUrl
        self.points = points
        self.likes = likes
        self.comments = comments
        self.shares = shares
        self.gifts = gifts
        self.diamonds = diamonds
        self.lastAction = lastAction
        self.lastUpdatedMs = lastUpdatedMs
    }
}

public struct RoundReward: Equatable, Sendable {
    public let rank: Int
    public let winner: LeaderboardEntry
    public let viewer: LeaderboardViewerRef
    public let points: Int
    public let category: GiftCategory
    public let categoryLabel: String
    public let priority: Double
}

public struct RoundRewardsBundle: Equatable, Sendable {
    public let top10: [LeaderboardEntry]
    public let top3Rewards: [RoundReward]
    public let rank4to10Rewards: [RoundReward]
}

public enum RankingRules {
    public static let leaderboardTopStatic = 3
    public static let leaderboardResetMs: Int64 = 3 * 60 * 1000

    public static let pointsPerJoin = 1
    public static let pointsPerLike = 2
    public static let pointsPerComment = 15
    public static let pointsPerCountryComment = 30
    public static let pointsPerShare = 0
    public static let battlePointsPerJoin = 0
    public static let battleStartingAmmo = 100
    public static let battlePointsPerCoin = 50

    public static let giftPointsBrackets: [GiftPointsBracket] = [
        GiftPointsBracket(upTo: 5, rate: 50),
        GiftPointsBracket(upTo: 15, rate: 60),
        GiftPointsBracket(upTo: 30, rate: 75),
        GiftPointsBracket(upTo: nil, rate: 90)
    ]

    public static let defaultBattleInactivitySec = 45
    public static let defaultBattleStarterPoints = 20
    public static let defaultBattleMinTeamSizeSwitch = 5
    public static let battleFinalPushWindowMs: Int64 = 30 * 1000
    public static let battleFinalPushMultiplier = 2

    public static let commentScoreCooldownMs: Int64 = 6000
    public static let impactFreezeCooldownMs: Int64 = 12000
    public static let impactFreezeDurationMs: Int64 = 2000
    public static let rank4To10Priority = 0.5

    public static let giftCategoryMeta: [GiftCategory: GiftTierMeta] = [
        .viewer: GiftTierMeta(category: .viewer, label: "Viewer (B&W)", priority: 0),
        .small: GiftTierMeta(category: .small, label: "Fanático", priority: 1),
        .medium: GiftTierMeta(category: .medium, label: "VIP", priority: 2),
        .big: GiftTierMeta(category: .big, label: "Super VIP", priority: 3),
        .superBig: GiftTierMeta(category: .superBig, label: "Leyenda", priority: 4)
    ]

    public static let top3RewardTiers: [GiftTierMeta] = [
        giftCategoryMeta[.big]!,    // #1 -> Super VIP
        giftCategoryMeta[.medium]!, // #2 -> VIP
        giftCategoryMeta[.small]!   // #3 -> Fanático
    ]

    public static func classifyGiftCategory(coins: Int, explicitCategory: String? = nil) -> GiftTierMeta {
        if let raw = explicitCategory?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           let cat = GiftCategory(rawValue: raw),
           let meta = giftCategoryMeta[cat] {
            return meta
        }
        let value = max(0, coins)
        if value >= 31 { return giftCategoryMeta[.superBig]! }
        if value >= 16 { return giftCategoryMeta[.big]! }
        if value >= 6 { return giftCategoryMeta[.medium]! }
        if value >= 1 { return giftCategoryMeta[.small]! }
        return giftCategoryMeta[.viewer]!
    }

    public static func calculateLikePoints(_ likeCount: Int) -> Int {
        let safeLikes = max(1, min(500, likeCount))
        return safeLikes * pointsPerLike
    }

    public static func calculateBattleGiftPoints(coins: Int) -> Int {
        let safeCoins = max(1, min(1_000_000, coins))
        return safeCoins * battlePointsPerCoin
    }

    public static func calculateStandardGiftPoints(coins: Int) -> Int {
        var remaining = max(1, min(1_000_000, coins))
        var total = 0
        var prevCap = 0
        for bracket in giftPointsBrackets {
            if remaining <= 0 { break }
            let span = bracket.upTo.map { $0 - prevCap } ?? remaining
            let slice = min(remaining, span)
            total += slice * bracket.rate
            remaining -= slice
            if let cap = bracket.upTo {
                prevCap = cap
            }
        }
        return total
    }

    public static func isBattleFinalPushActive(
        remainingMs: Int64,
        battleModeActive: Bool,
        paused: Bool
    ) -> Bool {
        guard battleModeActive, !paused else { return false }
        return remainingMs > 0 && remainingMs <= battleFinalPushWindowMs
    }

    public static func applyBattleFinalPushMultiplier(_ points: Int, isFinalPush: Bool) -> Int {
        let safePts = max(0, points)
        return isFinalPush ? safePts * battleFinalPushMultiplier : safePts
    }

    public static func resolveBattleGiftAttack(coins: Int, explicitCategory: String? = nil) -> BattleGiftAttackType {
        let tier = classifyGiftCategory(coins: coins, explicitCategory: explicitCategory)
        switch tier.category {
        case .small, .viewer:
            return .bazooka
        case .medium:
            return .kamikaze
        case .big:
            return .tank
        case .superBig:
            return .airstrike
        }
    }

    public static func evaluateCommentScore(
        comment: String?,
        nowMs: Int64,
        lastScoredAtMs: Int64 = 0,
        hasClaimedCountryBonus: Bool = false
    ) -> CommentScoreResult {
        let country = CountryMatcher.extractCountry(from: comment)
        if lastScoredAtMs > 0 && (nowMs - lastScoredAtMs) < commentScoreCooldownMs {
            return CommentScoreResult(
                points: 0,
                country: country,
                countryBonusAwarded: false,
                throttled: true
            )
        }
        let countryBonusAwarded = country != nil && !hasClaimedCountryBonus
        return CommentScoreResult(
            points: countryBonusAwarded ? pointsPerCountryComment : pointsPerComment,
            country: country,
            countryBonusAwarded: countryBonusAwarded,
            throttled: false
        )
    }

    public static func shouldTriggerImpactFreeze(
        nowMs: Int64,
        lastFreezeAtMs: Int64 = 0,
        lastFreezePriority: Int = 0,
        incomingPriority: Int = 1
    ) -> Bool {
        if lastFreezeAtMs == 0 || (nowMs - lastFreezeAtMs) >= impactFreezeCooldownMs {
            return true
        }
        return incomingPriority > lastFreezePriority
    }

    public static func buildRoundRewards(sortedEntries: [LeaderboardEntry]) -> RoundRewardsBundle {
        let top10 = Array(sortedEntries.prefix(10))

        let top3Rewards: [RoundReward] = top10.prefix(3).enumerated().map { idx, winner in
            let rank = idx + 1
            let tier = idx < top3RewardTiers.count ? top3RewardTiers[idx] : giftCategoryMeta[.small]!
            return RoundReward(
                rank: rank,
                winner: winner,
                viewer: LeaderboardViewerRef(
                    id: winner.id,
                    uniqueId: winner.uniqueId,
                    username: winner.username,
                    avatarUrl: winner.avatarUrl
                ),
                points: winner.points,
                category: tier.category,
                categoryLabel: tier.label,
                priority: Double(tier.priority)
            )
        }

        let rank4to10Rewards: [RoundReward] = top10.dropFirst(3).enumerated().map { offset, winner in
            let rank = offset + 4
            return RoundReward(
                rank: rank,
                winner: winner,
                viewer: LeaderboardViewerRef(
                    id: winner.id,
                    uniqueId: winner.uniqueId,
                    username: winner.username,
                    avatarUrl: winner.avatarUrl
                ),
                points: winner.points,
                category: .viewer,
                categoryLabel: "Top #\(rank)",
                priority: rank4To10Priority
            )
        }

        return RoundRewardsBundle(
            top10: top10,
            top3Rewards: top3Rewards,
            rank4to10Rewards: rank4to10Rewards
        )
    }

    public static func collectOnePointParticipantIds(
        entries: [LeaderboardEntry],
        includeZeroPoints: Bool = false
    ) -> [String] {
        var seen = Set<String>()
        var ids: [String] = []
        for entry in entries {
            let trimmed = entry.id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !trimmed.isEmpty else { continue }
            let isNonInteracting = includeZeroPoints
                ? entry.points <= pointsPerJoin
                : entry.points == pointsPerJoin
            guard isNonInteracting else { continue }
            if seen.insert(trimmed).inserted {
                ids.append(trimmed)
            }
        }
        return ids
    }
}
