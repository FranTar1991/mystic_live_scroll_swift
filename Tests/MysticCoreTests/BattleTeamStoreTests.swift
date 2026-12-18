import Testing
@testable import MysticCore

@Suite("BattleTeamStore")
struct BattleTeamStoreTests {
    @Test func teamSwitchCommandParsingAndPausedSwitchingEveryTime() {
        #expect(BattleTeamStore.parseTeamSwitchCommand("quiero ir al rojo!") == .red)
        #expect(BattleTeamStore.parseTeamSwitchCommand("AZUL por favor 🔵") == .blue)
        #expect(BattleTeamStore.parseTeamSwitchCommand("rojo o azul") == nil)

        var paused = false
        let store = BattleTeamStore(
            randomUnitFn: { 0.1 },
            nowFn: { 1_000 },
            isPaused: { paused }
        )
        store.upsertJoiner(id: "u1", username: "Alice", landed: true, nowMs: 1_000)
        let startTeam = store.getTeam("u1")!
        let otherTeam = startTeam.opposite

        // Blocked while active
        let unpausedAttempt = store.switchTeam(id: "u1", targetTeam: otherTeam, paused: false, nowMs: 2_000)
        #expect(!unpausedAttempt.switched)
        #expect(unpausedAttempt.reason == .onlyWhenPaused)

        // Allowed repeatedly when paused, including new viewers joining via switch command
        paused = true
        let first = store.switchTeam(id: "u1", targetTeam: otherTeam, bypassRoundLimit: true, nowMs: 3_000)
        #expect(first.switched)
        #expect(first.toTeam == otherTeam)

        let second = store.switchTeam(id: "u1", targetTeam: startTeam, bypassRoundLimit: true, nowMs: 4_000)
        #expect(second.switched)
        #expect(second.toTeam == startTeam)

        let joinOnPause = store.switchTeam(
            id: "u2",
            targetTeam: .blue,
            username: "Bob",
            allowJoinWhenPaused: true,
            bypassRoundLimit: true,
            nowMs: 5_000
        )
        #expect(joinOnPause.switched)
        #expect(joinOnPause.added)
        #expect(store.getTeam("u2") == .blue)
    }

    @Test func starterPointsPauseInactivityFreezeAndRoundCarryover() {
        var now: Int64 = 10_000
        var paused = false
        let store = BattleTeamStore(
            randomUnitFn: { 0.1 },
            nowFn: { now },
            inactivityTimeoutSec: 45,
            starterPointsLimit: 20,
            isPaused: { paused }
        )

        store.upsertJoiner(id: "r1", username: "Red1", landed: true, nowMs: now)
        store.upsertJoiner(id: "b1", username: "Blue1", landed: true, nowMs: now)
        #expect(store.canFire(userId: "r1", nowMs: now))

        // Consume all 20 starter points visually
        for _ in 0..<25 {
            _ = store.consumeVisualShot(userId: "r1", nowMs: now)
        }
        let redEntry = store.getTeamEntries(.red, nowMs: now).first { $0.id == "r1" }
        #expect(redEntry?.points == 20)
        #expect(!store.canFire(userId: "r1", nowMs: now))

        // Pause for 120s — neither player should be removed for inactivity
        paused = true
        store.onPause(nowMs: now)
        now += 120_000
        #expect(store.isSoldierVisible(userId: "r1", nowMs: now))
        #expect(store.isSoldierVisible(userId: "b1", nowMs: now))

        paused = false
        store.onResume(nowMs: now)
        #expect(store.isSoldierVisible(userId: "r1", nowMs: now))

        // Round carryover keeps active landed humans on their exact teams with reset points
        let synced = store.syncFromLeaderboardPayload(entries: [], wasReset: true, nowMs: now)
        #expect(synced.redEntries.map(\.id) == ["r1"])
        #expect(synced.blueEntries.map(\.id) == ["b1"])
        #expect(synced.redEntries.first?.points == 0)
    }

    @Test func battleRecapTop10DrawPicksTop5FromEachTeam() {
        let reds = (1...6).map { i in
            BattlePublicEntry(
                id: "r\(i)", username: "R\(i)", avatarUrl: nil, points: 100 - i,
                starterPointsEarned: 0, interactionPoints: 100 - i, tugPoints: 100 - i,
                ptsLabel: "", ammo: 0, hasInteracted: true, landed: true,
                lastActiveAtMs: 0, removedForInactivity: false, soldierVisible: true,
                isFiring: true, isBot: false, team: .red, sequence: i
            )
        }
        let blues = (1...6).map { i in
            BattlePublicEntry(
                id: "b\(i)", username: "B\(i)", avatarUrl: nil, points: 90 - i,
                starterPointsEarned: 0, interactionPoints: 90 - i, tugPoints: 90 - i,
                ptsLabel: "", ammo: 0, hasInteracted: true, landed: true,
                lastActiveAtMs: 0, removedForInactivity: false, soldierVisible: true,
                isFiring: true, isBot: false, team: .blue, sequence: 10 + i
            )
        }

        let drawTop10 = BattleTeamStore.buildBattleRecapTop10(winnerTeam: .draw, redEntries: reds, blueEntries: blues)
        #expect(drawTop10.count == 10)
        #expect(drawTop10.filter { $0.team == .red }.count == 5)
        #expect(drawTop10.filter { $0.team == .blue }.count == 5)
    }

    @Test func inactivityExpiresAllIdlePlayersWithoutLeavingLurkersForever() {
        var now: Int64 = 10_000
        let store = BattleTeamStore(
            randomUnitFn: { 0.1 },
            nowFn: { now },
            inactivityTimeoutSec: 30,
            starterPointsLimit: 20
        )
        let ai = BattleAiDefender(randomUnitFn: { 0.5 })

        // 4 players join (2 Red, 2 Blue) and nobody interacts
        store.upsertJoiner(id: "p1", username: "P1", landed: true, nowMs: now)
        store.upsertJoiner(id: "p2", username: "P2", landed: true, nowMs: now)
        store.upsertJoiner(id: "p3", username: "P3", landed: true, nowMs: now)
        store.upsertJoiner(id: "p4", username: "P4", landed: true, nowMs: now)
        #expect(store.getVisibleTeamEntries(.red, nowMs: now).count == 2)
        #expect(store.getVisibleTeamEntries(.blue, nowMs: now).count == 2)

        // Advance past inactivity timeout -> ALL 4 non-interacting players expire cleanly
        now += 31_000
        #expect(store.getVisibleTeamEntries(.red, nowMs: now).isEmpty)
        #expect(store.getVisibleTeamEntries(.blue, nowMs: now).isEmpty)

        // Now add 2 players, only 1 interacts -> inactive opponent expires and AI Defender steps in on tick
        store.upsertJoiner(id: "a1", username: "Active", landed: true, nowMs: now)
        store.upsertJoiner(id: "i1", username: "Idle", landed: true, nowMs: now)
        let activeTeam = store.getTeam("a1")!
        now += 20_000
        store.recordInteraction(id: "a1", username: "Active", pointsDelta: 15, landed: true, nowMs: now)
        now += 15_000 // i1 is at 35s (>30s), a1 is at 15s (<30s)

        ai.tick(dtSec: 0.05, teamStore: store, remainingSec: 120, isPaused: false, isFinalPush: false, nowMs: now)
        #expect(store.isSoldierVisible(userId: "a1", nowMs: now))
        #expect(!store.isSoldierVisible(userId: "i1", nowMs: now))
        #expect(ai.activeTeam == activeTeam.opposite)
    }
}
