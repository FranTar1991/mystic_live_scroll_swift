import Testing
@testable import MysticCore

@Suite("OverlayWindowSizeRules")
struct OverlayWindowSizeRulesTests {
    @Test func preservesExact9x16AndClampsBounds() {
        let tooSmall = OverlayWindowSizeRules.clamp9x16(width: 120)
        #expect(tooSmall.width == 270)
        #expect(tooSmall.height == 480)

        let enlarged = OverlayWindowSizeRules.clamp9x16(width: 630)
        #expect(enlarged.width == 630)
        #expect(enlarged.height == 1120)

        let screenCapped = OverlayWindowSizeRules.clamp9x16(
            width: 900,
            height: 1600,
            maxVisibleWidth: 1440,
            maxVisibleHeight: 960
        )
        #expect(screenCapped.width == 540)
        #expect(screenCapped.height == 960)
    }

    @Test func fullscreenRankingHudConfigClampsWithinSafeBounds() {
        let outOfBounds = FullscreenRankingHudConfig(
            visible: false,
            xPct: 140,
            yPct: -10,
            widthPct: 120,
            heightPct: 5,
            opacity: 2.5
        ).clamped()
        #expect(outOfBounds.visible == false)
        #expect(outOfBounds.xPct == 92.0)
        #expect(outOfBounds.yPct == 15.0)
        #expect(outOfBounds.widthPct == 96.0)
        #expect(outOfBounds.heightPct == 28.0)
        #expect(outOfBounds.opacity == 1.0)
        #expect(outOfBounds.usesWideSplitLayout == true)

        let narrowHud = FullscreenRankingHudConfig(widthPct: 59.0).clamped()
        #expect(narrowHud.usesWideSplitLayout == false)
        let wideHud = FullscreenRankingHudConfig(widthPct: 60.0).clamped()
        #expect(wideHud.usesWideSplitLayout == true)

        let canvasBounds = FullscreenCanvasHudConfig(
            visible: true,
            xPct: -5,
            yPct: 120,
            widthPct: 10,
            heightPct: 90,
            opacity: 0.05
        ).clamped()
        #expect(canvasBounds.xPct == 12.0)
        #expect(canvasBounds.yPct == 85.0)
        #expect(canvasBounds.widthPct == 24.0)
        #expect(canvasBounds.heightPct == 62.0)
        #expect(canvasBounds.opacity == 0.25)

        let bannerBounds = PodiumBannerLayoutConfig(
            xPct: 120,
            yPct: -5,
            widthPct: 15,
            heightPt: 140
        ).clamped()
        #expect(bannerBounds.xPct == 90.0)
        #expect(bannerBounds.yPct == 2.0)
        #expect(bannerBounds.widthPct == 35.0)
        #expect(bannerBounds.heightPt == 90.0)
    }
}
