import Foundation

/// Pure state machine for the leaderboard round countdown, manual pause,
/// Standard/Battle recap holds, and automatic failsafe expiration.
public final class LeaderboardClock {
    public private(set) var roundId: Int = 1
    public private(set) var resetIntervalMs: Int64
    public private(set) var resetAtMs: Int64
    public private(set) var isPaused: Bool = false
    public private(set) var manualPaused: Bool = false
    public private(set) var battleRecapHold: Bool = false
    public private(set) var standardRecapHold: Bool = false
    public private(set) var pausedRemainingMs: Int64?
    public private(set) var battleModeActive: Bool = false

    private var standardRecapHoldUntilMs: Int64?
    private var battleRecapHoldUntilMs: Int64?
    private let recapHoldFailsafeMs: Int64

    public init(
        durationMs: Int64 = RankingRules.leaderboardResetMs,
        recapHoldFailsafeMs: Int64 = 180_000,
        nowMs: Int64
    ) {
        let safeMs = max(1000, durationMs)
        self.resetIntervalMs = safeMs
        self.recapHoldFailsafeMs = max(5000, recapHoldFailsafeMs)
        self.resetAtMs = nowMs + safeMs
    }

    public func remainingMs(nowMs: Int64) -> Int64 {
        if isPaused {
            return max(0, pausedRemainingMs ?? 0)
        }
        return max(0, resetAtMs - nowMs)
    }

    public func remainingSeconds(nowMs: Int64) -> Int {
        Int(ceil(Double(remainingMs(nowMs: nowMs)) / 1000.0))
    }

    public func formattedCountdown(nowMs: Int64) -> String {
        let totalSec = max(0, remainingSeconds(nowMs: nowMs))
        let mins = totalSec / 60
        let secs = totalSec % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    public func setBattleMode(_ enabled: Bool, unpauseOnExit: Bool = true, nowMs: Int64) {
        guard enabled != battleModeActive else { return }
        battleModeActive = enabled
        if !enabled {
            battleRecapHold = false
            battleRecapHoldUntilMs = nil
            if unpauseOnExit {
                manualPaused = false
            }
        } else {
            standardRecapHold = false
            standardRecapHoldUntilMs = nil
        }
        syncEffectivePause(nowMs: nowMs)
    }

    public func setManualPaused(_ paused: Bool, nowMs: Int64) {
        manualPaused = paused
        syncEffectivePause(nowMs: nowMs)
    }

    public func setStandardRecapHold(_ active: Bool, nowMs: Int64) {
        standardRecapHold = active
        standardRecapHoldUntilMs = active ? (nowMs + recapHoldFailsafeMs) : nil
        syncEffectivePause(nowMs: nowMs)
    }

    public func setBattleRecapHold(_ active: Bool, nowMs: Int64) {
        let wasHeld = battleRecapHold
        battleRecapHold = active
        battleRecapHoldUntilMs = active ? (nowMs + recapHoldFailsafeMs) : nil
        if wasHeld && !active && battleModeActive {
            manualPaused = true
            if pausedRemainingMs == nil {
                pausedRemainingMs = resetIntervalMs
            }
        }
        syncEffectivePause(nowMs: nowMs)
    }

    public func setTimerSeconds(_ seconds: Int, nowMs: Int64) {
        let clampedSec = max(5, min(3600, seconds))
        scheduleReset(durationMs: Int64(clampedSec) * 1000, nowMs: nowMs)
    }

    /// Evaluates elapsed time against the round reset deadline and failsafe holds.
    /// Returns `true` if a round reset due to countdown expiry is needed right now.
    @discardableResult
    public func tick(nowMs: Int64) -> Bool {
        var releasedHold = false
        if standardRecapHold, let until = standardRecapHoldUntilMs, nowMs >= until {
            standardRecapHold = false
            standardRecapHoldUntilMs = nil
            releasedHold = true
        }
        if battleRecapHold, let until = battleRecapHoldUntilMs, nowMs >= until {
            battleRecapHold = false
            battleRecapHoldUntilMs = nil
            releasedHold = true
        }
        if releasedHold {
            syncEffectivePause(nowMs: nowMs)
        }
        guard !isPaused else { return false }
        return nowMs >= resetAtMs
    }

    public func beginRoundReset(
        hasStandardRewards: Bool,
        hasBattleEntries: Bool,
        hasActiveOverlay: Bool = true,
        silent: Bool = false,
        nowMs: Int64
    ) {
        roundId += 1
        standardRecapHoldUntilMs = nil
        battleRecapHoldUntilMs = nil

        if silent || !hasActiveOverlay {
            standardRecapHold = false
            battleRecapHold = false
            if !hasActiveOverlay {
                manualPaused = false
                isPaused = false
                pausedRemainingMs = nil
            }
        } else if battleModeActive {
            manualPaused = true
            isPaused = true
            pausedRemainingMs = resetIntervalMs
            standardRecapHold = false
            if hasBattleEntries {
                battleRecapHold = true
                battleRecapHoldUntilMs = nowMs + recapHoldFailsafeMs
            } else {
                battleRecapHold = false
            }
        } else if hasStandardRewards {
            battleRecapHold = false
            standardRecapHold = true
            isPaused = true
            pausedRemainingMs = resetIntervalMs
            standardRecapHoldUntilMs = nowMs + recapHoldFailsafeMs
        } else {
            battleRecapHold = false
            standardRecapHold = false
            isPaused = manualPaused
        }

        scheduleReset(durationMs: resetIntervalMs, nowMs: nowMs)
    }

    private func scheduleReset(durationMs: Int64, nowMs: Int64) {
        let safeMs = max(1000, durationMs)
        resetAtMs = nowMs + safeMs
        if isPaused {
            pausedRemainingMs = safeMs
        } else {
            pausedRemainingMs = nil
        }
    }

    private func syncEffectivePause(nowMs: Int64) {
        let next = manualPaused || battleRecapHold || standardRecapHold
        guard next != isPaused else { return }
        isPaused = next
        if isPaused {
            pausedRemainingMs = max(0, resetAtMs - nowMs)
        } else {
            let resumeMs = max(1000, pausedRemainingMs ?? resetIntervalMs)
            pausedRemainingMs = nil
            resetAtMs = nowMs + resumeMs
        }
    }
}
