import Testing
@testable import MysticCore

@Suite("LeaderboardClock")
struct LeaderboardClockTests {
    @Test func countdownTicksAndPausePreservesRemainingTime() {
        let clock = LeaderboardClock(durationMs: 180_000, nowMs: 1_000_000)
        #expect(clock.formattedCountdown(nowMs: 1_000_000) == "03:00")
        #expect(clock.formattedCountdown(nowMs: 1_005_000) == "02:55")

        clock.setManualPaused(true, nowMs: 1_005_000)
        #expect(clock.isPaused)
        #expect(clock.formattedCountdown(nowMs: 1_045_000) == "02:55")

        clock.setManualPaused(false, nowMs: 1_045_000)
        #expect(!clock.isPaused)
        #expect(clock.formattedCountdown(nowMs: 1_046_000) == "02:54")
    }

    @Test func recapHoldFailsafeExpiresAndWarToStandardUnpauses() {
        let clock = LeaderboardClock(durationMs: 180_000, recapHoldFailsafeMs: 10_000, nowMs: 10_000)
        clock.beginRoundReset(hasStandardRewards: true, hasBattleEntries: false, hasActiveOverlay: true, nowMs: 20_000)
        #expect(clock.isPaused)
        #expect(clock.standardRecapHold)

        #expect(!clock.tick(nowMs: 29_999))
        #expect(clock.isPaused)

        _ = clock.tick(nowMs: 30_000)
        #expect(!clock.standardRecapHold)
        #expect(!clock.isPaused)

        // Battle pre-round pause clears when switching back to Standard mode
        clock.setBattleMode(true, nowMs: 40_000)
        clock.beginRoundReset(hasStandardRewards: false, hasBattleEntries: true, hasActiveOverlay: true, nowMs: 41_000)
        clock.setBattleRecapHold(false, nowMs: 45_000)
        #expect(clock.isPaused)
        clock.setBattleMode(false, unpauseOnExit: true, nowMs: 46_000)
        #expect(!clock.isPaused)
        #expect(!clock.battleRecapHold)
    }
}
