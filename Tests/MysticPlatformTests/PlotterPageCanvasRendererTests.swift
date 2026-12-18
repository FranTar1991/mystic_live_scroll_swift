import Testing
@testable import MysticCore
@testable import MysticPlatform

@Suite("PlotterPageCanvasRenderer")
struct PlotterPageCanvasRendererTests {
    @Test func sharedPagePackingAndDedicatedPageForOver30Coins() {
        let renderer = PlotterPageCanvasRenderer()
        let q = PlotterPriorityQueue()

        let smallGifter = q.enqueue(userId: "s1", uniqueId: "SmallFan", isGifter: true, coins: 5)!
        let medGifter = q.enqueue(userId: "m1", uniqueId: "MidStar", isGifter: true, coins: 20)!
        let bigGifter = q.enqueue(userId: "b1", uniqueId: "BigLegend", isGifter: true, coins: 50)!

        let r1 = renderer.allocateSlot(for: smallGifter)
        let r2 = renderer.allocateSlot(for: medGifter)
        // Small & medium both fit onto the same sheet without flipping pages
        #expect(renderer.placedBoxes.count == 2)
        #expect(!r1.overlaps(r2, minGap: 20))
        #expect(renderer.previousPageImage == nil)

        // > 30 coin Legend forces a dedicated fresh sheet and saves previous page edge
        let r3 = renderer.allocateSlot(for: bigGifter)
        #expect(renderer.placedBoxes.count == 1)
        #expect(r3.w == PlotterDomain.pageGiftSize)
        #expect(renderer.previousPageImage != nil)
    }
}
