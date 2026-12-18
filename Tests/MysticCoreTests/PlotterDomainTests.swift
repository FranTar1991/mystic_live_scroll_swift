import Testing
@testable import MysticCore

@Suite("PlotterDomain & Priority Queue")
struct PlotterDomainTests {
    @Test func coinClassificationAndPlotterCategoryIsolation() {
        let tier1 = PlotterDomain.classifyCoins(10)
        #expect(tier1.category == .small)
        #expect(tier1.layoutTier == .small)
        #expect(!tier1.isVip)
        #expect(PlotterDomain.stampSpec(for: tier1.category, language: "en").label == "FANS")
        #expect(PlotterDomain.gifterHoldSeconds(for: tier1.category) == 2.0)

        let tier2 = PlotterDomain.classifyCoins(30)
        #expect(tier2.category == .medium)
        #expect(tier2.layoutTier == .big)
        #expect(tier2.isVip)
        #expect(PlotterDomain.stampSpec(for: tier2.category, language: "en").label == "STARS")
        #expect(PlotterDomain.stampSpec(for: tier2.category, language: "es").label == "ESTRELLAS")
        #expect(PlotterDomain.gifterHoldSeconds(for: tier2.category) == 3.0)

        let tier3 = PlotterDomain.classifyCoins(31)
        #expect(tier3.category == .superBig)
        #expect(tier3.layoutTier == .page)
        #expect(PlotterDomain.stampSpec(for: tier3.category, language: "en").label == "LEGENDS")
        #expect(PlotterDomain.gifterHoldSeconds(for: tier3.category) == 4.0)
    }

    @Test func priorityQueueStreakAccumulationAndDedup() {
        let q = PlotterPriorityQueue()
        // Fake < Real Joiner < Real Gifter (coins DESC)
        q.enqueue(userId: "fake1", nickname: "Fake", isGifter: false, isFake: true)
        q.enqueue(userId: "v1", nickname: "Joiner", isGifter: false, isFake: false)
        // Duplicate joiner rejected
        #expect(q.enqueue(userId: "v1", nickname: "Joiner", isGifter: false, isFake: false) == nil)

        // Rapid streak gifts for g1: 5 + 10 = 15 coins -> upgraded to STARS (medium)
        q.enqueue(userId: "g1", nickname: "Gifter1", isGifter: true, isFake: false, coins: 5)
        let merged = q.enqueue(userId: "g1", nickname: "Gifter1", isGifter: true, isFake: false, coins: 10)
        #expect(merged?.coins == 15)
        #expect(merged?.category == .medium)

        // v1 upgrades to gifter with higher coins (50) -> beats g1
        q.enqueue(userId: "v1", nickname: "Joiner", isGifter: true, isFake: false, coins: 50)
        #expect(q.dequeueNext()?.userKey == "v1")
        #expect(q.dequeueNext()?.userKey == "g1")
        #expect(q.dequeueNext()?.userKey == "fake1")
    }

    @Test func pagePlannerFindsNonOverlappingClearSpot() {
        let existing = [PlotterRect(x: 40, y: 58, w: 348, h: 348)]
        let next = PlotterDomain.pickRandomClearSpot(placedBoxes: existing, width: 294, height: 294) { 0.05 }
        #expect(next != nil)
        if let next {
            #expect(!next.overlaps(existing[0], minGap: 28))
        }
    }
}
