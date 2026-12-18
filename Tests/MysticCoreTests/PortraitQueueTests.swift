import Testing
@testable import MysticCore

@Suite("PortraitQueue")
struct PortraitQueueTests {
    @Test func standardModeAllowsLiveGiftInterruptionDuringTop10() {
        let q = PortraitQueue()
        let top1 = LiveViewer(id: "t1", username: "Winner1")
        let top2 = LiveViewer(id: "t2", username: "Winner2")
        let gifter = LiveViewer(id: "g1", username: "LiveGifter")

        q.enqueue(viewer: top2, tier: RankingRules.giftCategoryMeta[.medium]!, isGift: true, isTop3Reward: true, rewardRank: 2)
        q.enqueue(viewer: top1, tier: RankingRules.giftCategoryMeta[.big]!, isGift: true, isTop3Reward: true, rewardRank: 1)
        q.enqueue(viewer: gifter, tier: RankingRules.giftCategoryMeta[.small]!, isGift: true, coins: 2, giftName: "Rose")

        // Standard mode picks live gift first, then resumes #1 -> #2
        #expect(q.dequeueNext(battleModeActive: false)?.viewer.id == "g1")
        #expect(q.dequeueNext(battleModeActive: false)?.viewer.id == "t1")
        #expect(q.dequeueNext(battleModeActive: false)?.viewer.id == "t2")
    }

    @Test func battleModeFinishesPodiumBeforeLiveGifts() {
        let q = PortraitQueue()
        let top1 = LiveViewer(id: "t1", username: "Champion1")
        let top4 = LiveViewer(id: "t4", username: "Finish4")
        let gifter = LiveViewer(id: "g1", username: "LiveGifter")

        q.enqueue(viewer: gifter, tier: RankingRules.giftCategoryMeta[.superBig]!, isGift: true, coins: 100, giftName: "Hand Hearts")
        q.enqueue(viewer: top4, tier: RankingRules.giftCategoryMeta[.viewer]!, isGift: false, rankReward: 4, rewardRank: 4, priorityOverride: 0.5, isSepia: true, dedicatedBattleReward: true)
        q.enqueue(viewer: top1, tier: RankingRules.giftCategoryMeta[.big]!, isGift: true, isTop3Reward: true, rewardRank: 1, dedicatedBattleReward: true)

        // Battle mode finishes #1 -> #4 podium completely before LiveGifter cuts in
        #expect(q.dequeueNext(battleModeActive: true)?.viewer.id == "t1")
        #expect(q.dequeueNext(battleModeActive: true)?.viewer.id == "t4")
        #expect(q.dequeueNext(battleModeActive: true)?.viewer.id == "g1")
    }

    @Test func viewerUpgradesOnGiftAndOnePointPruningPreservesGifts() {
        let q = PortraitQueue()
        let v1 = LiveViewer(id: "u1", username: "Alice")
        let v2 = LiveViewer(id: "u2", username: "Bob")

        q.enqueue(viewer: v1, tier: RankingRules.giftCategoryMeta[.viewer]!, isGift: false)
        q.enqueue(viewer: v2, tier: RankingRules.giftCategoryMeta[.viewer]!, isGift: false)
        // u1 upgrades from viewer -> VIP
        q.enqueue(viewer: v1, tier: RankingRules.giftCategoryMeta[.medium]!, isGift: true, coins: 10, giftName: "Baby Dino")

        #expect(q.count == 2)
        let prunedCount = q.pruneUsers(["u1", "u2"])
        // u2 (free viewer) pruned, u1 (gifted VIP) preserved
        #expect(prunedCount == 1)
        #expect(q.dequeueNext(battleModeActive: false)?.viewer.id == "u1")
    }
}
