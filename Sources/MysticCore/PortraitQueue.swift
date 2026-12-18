import Foundation

public struct QueuedGiftTally: Equatable, Sendable {
    public let key: String
    public var name: String
    public var pictureUrl: String?
    public var quantity: Int
    public var coins: Int

    public init(key: String, name: String, pictureUrl: String? = nil, quantity: Int, coins: Int) {
        self.key = key
        self.name = name
        self.pictureUrl = pictureUrl
        self.quantity = quantity
        self.coins = coins
    }
}

public struct PortraitDrawJob: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let ticket: Int
    public let userKey: String
    public var viewer: LiveViewer
    public var tier: GiftTierMeta
    public var isGift: Bool
    public var coins: Int
    public var giftName: String?
    public var giftPictureUrl: String?
    public var gifts: [QueuedGiftTally]
    public var quantity: Int
    public var priority: Double
    public var holdMs: Int
    public var badgeOverride: String?
    public var rankTitle: String?
    public var isTop3Reward: Bool
    public var rankReward: Int?
    public var rewardRank: Int?
    public var battleTeam: BattleTeam?
    public var isSepia: Bool

    public var isRewardJob: Bool {
        isTop3Reward || (rankReward.map { (4...10).contains($0) } ?? false)
    }

    public var isLivePaidGift: Bool {
        !isRewardJob && isGift
    }
}

public final class PortraitQueue {
    public static let maxConsecutivePriorityDraws = 4

    public private(set) var items: [PortraitDrawJob] = []
    private var nextTicket = 0
    private var consecutivePriorityDraws = 0

    public init() {}

    public var count: Int { items.count }
    public var isEmpty: Bool { items.isEmpty }

    public var hasRemainingRewards: Bool {
        items.contains { $0.isRewardJob }
    }

    public static func defaultHoldMs(for category: GiftCategory) -> Int {
        switch category {
        case .viewer: return 0
        case .small: return 2000
        case .medium: return 4500
        case .big: return 7500
        case .superBig: return 11000
        }
    }

    @discardableResult
    public func enqueue(
        viewer: LiveViewer,
        tier: GiftTierMeta,
        isGift: Bool,
        coins: Int = 0,
        giftName: String? = nil,
        giftPictureUrl: String? = nil,
        quantity: Int = 1,
        badgeOverride: String? = nil,
        rankTitle: String? = nil,
        isTop3Reward: Bool = false,
        rankReward: Int? = nil,
        rewardRank: Int? = nil,
        battleTeam: BattleTeam? = nil,
        priorityOverride: Double? = nil,
        holdMsOverride: Int? = nil,
        isSepia: Bool = false,
        dedicatedBattleReward: Bool = false
    ) -> PortraitDrawJob {
        let userKey = normalizeUserKey(viewer.id.isEmpty ? viewer.username : viewer.id)
        let effectivePriority = priorityOverride ?? Double(tier.priority)
        let effectiveHoldMs = holdMsOverride ?? Self.defaultHoldMs(for: tier.category)
        let incomingCoins = max(0, coins)
        let incomingQty = max(1, quantity)
        let incomingGift: QueuedGiftTally? = (isGift && !isTop3Reward)
            ? QueuedGiftTally(
                key: (giftName ?? "Gift").trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
                name: (giftName ?? "Gift").trimmingCharacters(in: .whitespacesAndNewlines),
                pictureUrl: giftPictureUrl,
                quantity: incomingQty,
                coins: incomingCoins
            )
            : nil

        // Merge with existing pending job for same viewer unless this is a dedicated Battle podium entry
        if !dedicatedBattleReward,
           let existingIdx = items.firstIndex(where: { $0.userKey == userKey && !$0.isRewardJob }) {
            var existing = items[existingIdx]
            if let avatar = viewer.avatarUrl, !avatar.isEmpty {
                existing.viewer = LiveViewer(
                    id: existing.viewer.id,
                    uniqueId: viewer.uniqueId.isEmpty ? existing.viewer.uniqueId : viewer.uniqueId,
                    username: viewer.username,
                    avatarUrl: avatar
                )
            }

            if !isGift {
                if let rankReward, existing.priority < effectivePriority {
                    items.remove(at: existingIdx)
                    existing.priority = effectivePriority
                    existing.rankReward = rankReward
                    existing.rewardRank = rewardRank ?? rankReward
                    existing.holdMs = max(existing.holdMs, effectiveHoldMs)
                    if let pic = giftPictureUrl { existing.giftPictureUrl = pic }
                    if isSepia { existing.isSepia = true }
                    insertByPriority(existing)
                } else {
                    items[existingIdx] = existing
                }
                return existing
            }

            items.remove(at: existingIdx)
            let prevPriority = existing.priority
            existing.coins += incomingCoins
            existing.quantity += incomingQty
            if let incomingGift {
                mergeGiftTally(&existing.gifts, incoming: incomingGift)
            }

            var bestTier = RankingRules.classifyGiftCategory(coins: existing.coins)
            if tier.priority > bestTier.priority { bestTier = tier }
            if existing.tier.priority > bestTier.priority { bestTier = existing.tier }

            existing.tier = bestTier
            existing.isGift = true
            existing.priority = Double(bestTier.priority)
            existing.holdMs = max(existing.holdMs, Self.defaultHoldMs(for: bestTier.category))
            if !isTop3Reward {
                existing.isTop3Reward = false
            } else if prevPriority < 1 {
                existing.isTop3Reward = true
            }
            if let lead = existing.gifts.first {
                existing.giftName = lead.name
                existing.giftPictureUrl = lead.pictureUrl ?? existing.giftPictureUrl
            } else if let pic = giftPictureUrl {
                existing.giftName = giftName ?? existing.giftName
                existing.giftPictureUrl = pic
            }
            insertByPriority(existing)
            return existing
        }

        nextTicket += 1
        let created = PortraitDrawJob(
            id: UUID(),
            ticket: nextTicket,
            userKey: userKey,
            viewer: viewer,
            tier: tier,
            isGift: isGift,
            coins: incomingCoins,
            giftName: giftName,
            giftPictureUrl: giftPictureUrl,
            gifts: incomingGift.map { [$0] } ?? [],
            quantity: incomingQty,
            priority: effectivePriority,
            holdMs: effectiveHoldMs,
            badgeOverride: badgeOverride,
            rankTitle: rankTitle,
            isTop3Reward: isTop3Reward,
            rankReward: rankReward,
            rewardRank: rewardRank,
            battleTeam: battleTeam,
            isSepia: isSepia
        )
        insertByPriority(created)
        return created
    }

    public func nextJobIndex(preferRewardsFirst: Bool) -> Int? {
        guard !items.isEmpty else { return nil }

        var bestRewardIdx: Int?
        var bestRewardRank = Int.max
        var bestGiftIdx: Int?
        var bestGiftPriority = -Double.infinity

        for (idx, item) in items.enumerated() {
            if let rank = item.rewardRank ?? item.rankReward {
                if rank < bestRewardRank {
                    bestRewardRank = rank
                    bestRewardIdx = idx
                }
            } else if item.isLivePaidGift {
                if item.priority > bestGiftPriority {
                    bestGiftPriority = item.priority
                    bestGiftIdx = idx
                }
            }
        }

        // Battle Mode winner podium finishes completely before live gifts cut in
        if preferRewardsFirst, let bestRewardIdx {
            return bestRewardIdx
        }

        if let bestGiftIdx {
            if bestRewardIdx == nil && consecutivePriorityDraws >= Self.maxConsecutivePriorityDraws,
               let freeIdx = items.firstIndex(where: { !$0.isGift && $0.priority < 1 }) {
                return freeIdx
            }
            return bestGiftIdx
        }

        if let bestRewardIdx {
            return bestRewardIdx
        }

        if consecutivePriorityDraws >= Self.maxConsecutivePriorityDraws,
           let freeIdx = items.firstIndex(where: { !$0.isGift && $0.priority < 1 }) {
            return freeIdx
        }
        return 0
    }

    @discardableResult
    public func dequeueNext(battleModeActive: Bool) -> PortraitDrawJob? {
        guard let idx = nextJobIndex(preferRewardsFirst: battleModeActive) else { return nil }
        let picked = items.remove(at: idx)
        if picked.priority >= 1 || picked.isGift {
            consecutivePriorityDraws += 1
        } else {
            consecutivePriorityDraws = 0
        }
        return picked
    }

    @discardableResult
    public func pruneUsers(_ userKeys: [String]) -> Int {
        let pruneSet = Set(userKeys.map { normalizeUserKey($0) }.filter { !$0.isEmpty })
        guard !pruneSet.isEmpty else { return 0 }
        let before = items.count
        items.removeAll { job in
            if job.isRewardJob || job.isGift || job.priority > 0 { return false }
            return pruneSet.contains(job.userKey)
        }
        return before - items.count
    }

    public func clear() {
        items.removeAll()
        consecutivePriorityDraws = 0
    }

    // MARK: - Private

    private func insertByPriority(_ job: PortraitDrawJob) {
        if let insertIdx = items.firstIndex(where: { $0.priority < job.priority }) {
            items.insert(job, at: insertIdx)
        } else {
            items.append(job)
        }
    }

    private func mergeGiftTally(_ list: inout [QueuedGiftTally], incoming: QueuedGiftTally) {
        if let idx = list.firstIndex(where: { $0.key == incoming.key }) {
            list[idx].quantity += incoming.quantity
            list[idx].coins += incoming.coins
            if let pic = incoming.pictureUrl, list[idx].pictureUrl == nil {
                list[idx].pictureUrl = pic
            }
        } else {
            list.append(incoming)
        }
        list.sort { a, b in
            if a.coins != b.coins { return a.coins > b.coins }
            return a.quantity > b.quantity
        }
    }

    private func normalizeUserKey(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
