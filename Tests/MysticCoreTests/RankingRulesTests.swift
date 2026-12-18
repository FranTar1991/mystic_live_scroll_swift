import Testing
@testable import MysticCore

@Suite("RankingRules")
struct RankingRulesTests {
    @Test func giftCategoryLabelsMatchAudioTiers() {
        #expect(RankingRules.classifyGiftCategory(coins: 0).label == "Viewer (B&W)")
        #expect(RankingRules.classifyGiftCategory(coins: 1).label == "Fanático")
        #expect(RankingRules.classifyGiftCategory(coins: 5).label == "Fanático")
        #expect(RankingRules.classifyGiftCategory(coins: 10).label == "VIP")
        #expect(RankingRules.classifyGiftCategory(coins: 30).label == "Super VIP")
        #expect(RankingRules.classifyGiftCategory(coins: 31).label == "Leyenda")
    }

    @Test func progressiveStandardGiftPoints() {
        #expect(RankingRules.calculateStandardGiftPoints(coins: 1) == 50)
        #expect(RankingRules.calculateStandardGiftPoints(coins: 5) == 250)
        #expect(RankingRules.calculateStandardGiftPoints(coins: 10) == 550)
        #expect(RankingRules.calculateStandardGiftPoints(coins: 30) == 1975)
        #expect(RankingRules.calculateStandardGiftPoints(coins: 100) == 8275)
    }

    @Test func commentCooldownAndOneTimeCountryBonus() {
        let first = RankingRules.evaluateCommentScore(
            comment: "Hola desde Nicaragua",
            nowMs: 10_000,
            lastScoredAtMs: 0,
            hasClaimedCountryBonus: false
        )
        #expect(!first.throttled)
        #expect(first.countryBonusAwarded)
        #expect(first.points == 30)

        let throttled = RankingRules.evaluateCommentScore(
            comment: "Otra vez",
            nowMs: 13_000,
            lastScoredAtMs: 10_000,
            hasClaimedCountryBonus: true
        )
        #expect(throttled.throttled)
        #expect(throttled.points == 0)

        let afterCooldown = RankingRules.evaluateCommentScore(
            comment: "Saludos Nicaragua",
            nowMs: 16_500,
            lastScoredAtMs: 10_000,
            hasClaimedCountryBonus: true
        )
        #expect(!afterCooldown.throttled)
        #expect(!afterCooldown.countryBonusAwarded)
        #expect(afterCooldown.points == 15)
    }

    @Test func battleFinalPushAndRoundRewards() {
        #expect(RankingRules.isBattleFinalPushActive(remainingMs: 30_000, battleModeActive: true, paused: false))
        #expect(!RankingRules.isBattleFinalPushActive(remainingMs: 30_000, battleModeActive: true, paused: true))
        #expect(RankingRules.applyBattleFinalPushMultiplier(150, isFinalPush: true) == 300)

        let entries = (1...12).map { i in
            LeaderboardEntry(id: "u\(i)", username: "User\(i)", points: 1000 - i * 10)
        }
        let rewards = RankingRules.buildRoundRewards(sortedEntries: entries)
        #expect(rewards.top3Rewards.count == 3)
        #expect(rewards.top3Rewards[0].categoryLabel == "Super VIP")
        #expect(rewards.top3Rewards[1].categoryLabel == "VIP")
        #expect(rewards.top3Rewards[2].categoryLabel == "Fanático")
        #expect(rewards.rank4to10Rewards.count == 7)

        let pruned = RankingRules.collectOnePointParticipantIds(
            entries: [
                LeaderboardEntry(id: "p1", username: "One", points: 1),
                LeaderboardEntry(id: "p2", username: "Zero", points: 0),
                LeaderboardEntry(id: "p3", username: "Active", points: 25)
            ],
            includeZeroPoints: true
        )
        #expect(pruned == ["p1", "p2"])
    }
}
