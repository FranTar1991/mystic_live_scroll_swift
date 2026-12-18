import Testing
@testable import MysticCore
@testable import MysticPlatform

@Suite("PortraitSketchProcessor")
struct PortraitSketchProcessorTests {
    @Test func producesPrinterQualityBWAndPaidTierLineArt() {
        let bw = PortraitSketchProcessor.process(sourceImage: nil, username: "ViewerBW", category: .viewer, dimension: 160)
        #expect(bw.width == 160)
        #expect(bw.height == 160)
        #expect(bw.lineArtImage == nil)
        #expect(!bw.isPaidTier)
        #expect(!bw.anchors.isEmpty)

        let legend = PortraitSketchProcessor.process(sourceImage: nil, username: "LegendVIP", category: .superBig, dimension: 160)
        #expect(legend.isPaidTier)
        #expect(legend.lineArtImage != nil)
        #expect(!legend.anchors.isEmpty)

        let sepia = PortraitSketchProcessor.process(sourceImage: nil, username: "Rank5Sepia", category: .viewer, isSepia: true, dimension: 160)
        #expect(!sepia.isPaidTier)
        #expect(sepia.lineArtImage == nil)
        #expect(!sepia.anchors.isEmpty)
    }
}
