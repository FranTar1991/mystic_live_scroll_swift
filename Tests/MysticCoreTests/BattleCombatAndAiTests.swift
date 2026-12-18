import Testing
@testable import MysticCore

@Suite("BattleCombat & AI Defender")
struct BattleCombatAndAiTests {
    @Test func soloAiDefenderLifecycleAndScalingRules() {
        let store = BattleTeamStore(randomUnitFn: { 0.1 }, nowFn: { 10_000 })
        let ai = BattleAiDefender(randomUnitFn: { 0.5 })

        // Human joins Red only -> AI fills Blue
        store.upsertJoiner(id: "r1", username: "RedHero", landed: true, nowMs: 10_000)
        // Ensure r1 is on red for deterministic check
        if store.getTeam("r1") != .red {
            _ = store.switchTeam(id: "r1", targetTeam: .red, ignorePause: true, nowMs: 10_000)
        }
        XCTAssertTrue_Sync(ai.sync(teamStore: store, nowMs: 10_100))
        #expect(ai.activeTeam == .blue)

        // Human joins/moves to Blue -> AI exits cleanly
        store.upsertJoiner(id: "b1", username: "BlueHero", landed: true, nowMs: 10_200)
        if store.getTeam("b1") != .blue {
            _ = store.switchTeam(id: "b1", targetTeam: .blue, ignorePause: true, nowMs: 10_200)
        }
        ai.sync(teamStore: store, nowMs: 10_300)
        #expect(ai.activeTeam == nil)

        // Critical deficit selects Airstrike once
        let atk = BattleAiDefender.selectSpecialAttack(
            deficit: 100,
            enemyCount: 3,
            remainingSec: 40,
            attacksUsed: 0,
            airstrikeUsed: false,
            randomUnitFn: { 0.5 }
        )
        #expect(atk == .airstrike)
        #expect(BattleAiDefender.selectSpecialAttack(deficit: 100, enemyCount: 3, remainingSec: 40, attacksUsed: 6, airstrikeUsed: true, randomUnitFn: { 0.5 }) == nil)
    }

    @Test func sweptCollisionBulletPauseFreezeAndGiftAttacks() {
        #expect(BattleCombatSimulation.segmentHitsBox(x0: 0.1, y0: 0.5, x1: 0.9, y1: 0.5, cx: 0.5, cy: 0.5, rx: 0.04, ry: 0.04))
        #expect(!BattleCombatSimulation.segmentHitsBox(x0: 0.1, y0: 0.1, x1: 0.9, y1: 0.1, cx: 0.5, cy: 0.5, rx: 0.04, ry: 0.04))

        let store = BattleTeamStore(randomUnitFn: { 0.1 }, nowFn: { 10_000 })
        let combat = BattleCombatSimulation(randomUnitFn: { 0.5 })
        store.upsertJoiner(id: "r1", username: "Red1", landed: true, nowMs: 10_000)
        store.upsertJoiner(id: "b1", username: "Blue1", landed: true, nowMs: 10_000)
        _ = store.switchTeam(id: "r1", targetTeam: .red, ignorePause: true, nowMs: 10_000)
        _ = store.switchTeam(id: "b1", targetTeam: .blue, ignorePause: true, nowMs: 10_000)

        // Step active combat -> spawns soldiers in outside corridors & fires tracer bullets
        var shotCuesCount = 0
        for _ in 0..<25 {
            let cues = combat.step(dtSec: 0.04, isPaused: false, teamStore: store, nowMs: 10_500)
            shotCuesCount += cues.filter { if case .bulletShot = $0 { return true }; return false }.count
        }
        #expect(combat.soldiers.count == 2)
        let redSoldier = combat.soldiers.first { $0.team == .red }!
        let blueSoldier = combat.soldiers.first { $0.team == .blue }!
        #expect(redSoldier.x > 0.34 && redSoldier.x < 0.44)
        #expect(blueSoldier.x > 0.56 && blueSoldier.x < 0.66)
        #expect(shotCuesCount > 0)
        let bulletCountBeforePause = combat.bullets.count
        let firstBulletBefore = combat.bullets.first

        // While paused, bullets and positions freeze completely
        let pausedCues = combat.step(dtSec: 0.04, isPaused: true, teamStore: store, nowMs: 10_600)
        #expect(pausedCues.isEmpty)
        #expect(combat.bullets.count == bulletCountBeforePause)
        #expect(combat.bullets.first?.x == firstBulletBefore?.x)

        // Trigger Airstrike spawns 12 aerial bombs
        let airCues = combat.triggerGiftAttack(attack: .airstrike, team: .red, senderId: "r1", senderName: "Red1")
        #expect(airCues == [.specialLaunch(attack: .airstrike)])
        #expect(combat.bombs.count == 12)
    }

    @Test func offScreenPlayersBeyondVisibleSpritesStillEarnStarterPoints() {
        let store = BattleTeamStore(randomUnitFn: { 0.1 }, nowFn: { 10_000 })
        let combat = BattleCombatSimulation(randomUnitFn: { 0.2 })

        // Add 18 Red players (only top 14 get visible sprites) + 1 Blue opponent
        for i in 1...18 {
            store.upsertJoiner(id: "r\(i)", username: "Red\(i)", landed: true, nowMs: 10_000)
            _ = store.switchTeam(id: "r\(i)", targetTeam: .red, ignorePause: true, nowMs: 10_000)
        }
        store.upsertJoiner(id: "b1", username: "Blue1", landed: true, nowMs: 10_000)
        _ = store.switchTeam(id: "b1", targetTeam: .blue, ignorePause: true, nowMs: 10_000)

        // Advance combat for ~3 seconds so every active player fires multiple shots
        for stepIdx in 0..<80 {
            _ = combat.step(dtSec: 0.04, isPaused: false, teamStore: store, nowMs: 10_000 + Int64(stepIdx) * 40)
        }

        // Only 14 Red sprites are rendered on screen, plus 1 Blue sprite = 15 total
        let visibleRedIds = Set(combat.soldiers.filter { $0.team == .red }.map(\.id))
        #expect(visibleRedIds.count <= 14)

        // Off-screen players (#15..#18) must STILL have earned starter points (> 0)
        let allRed = store.getVisibleTeamEntries(.red, nowMs: 13_200)
        #expect(allRed.count == 18)
        for hiddenId in ["r15", "r16", "r17", "r18"] {
            let entry = allRed.first { $0.id == hiddenId }
            #expect(entry != nil)
            #expect((entry?.starterPointsEarned ?? 0) > 0)
            #expect((entry?.points ?? 0) > 0)
        }
    }

    @Test func battleJoinBalancesTeamsAndSyncsAiDefender() {
        let engine = LiveScrollEngine(nowMs: 1_000)
        engine.setBattleMode(true, nowMs: 1_000)

        // First human joins -> AI Defender spawns on the opposite empty team immediately
        _ = engine.handleEvent(.join(viewer: LiveViewer(id: "u1", uniqueId: "u1", username: "Alice")), nowMs: 1_100)
        let firstTeam = engine.battleStore.getTeam("u1")
        #expect(firstTeam != nil)
        #expect(engine.battleAi.activeTeam == firstTeam?.opposite)

        // Second human joins -> balanced onto opposite team -> AI Defender retires
        _ = engine.handleEvent(.join(viewer: LiveViewer(id: "u2", uniqueId: "u2", username: "Bob")), nowMs: 1_200)
        let secondTeam = engine.battleStore.getTeam("u2")
        #expect(secondTeam == firstTeam?.opposite)
        #expect(engine.battleAi.activeTeam == nil)

        // Pause and move all players onto Blue -> Red is empty -> AI Defender immediately fills Red even while paused
        engine.setPaused(true, nowMs: 1_300)
        if engine.battleStore.getTeam("u1") == .red {
            _ = engine.moveBattlePlayer(userId: "u1", targetTeam: .blue, nowMs: 1_310)
        }
        if engine.battleStore.getTeam("u2") == .red {
            _ = engine.moveBattlePlayer(userId: "u2", targetTeam: .blue, nowMs: 1_320)
        }
        var firedWhilePaused = false
        engine.battleAi.tick(
            dtSec: 0.5,
            teamStore: engine.battleStore,
            remainingSec: 120,
            isPaused: true,
            isFinalPush: false,
            nowMs: 1_400,
            onBotShot: { _ in firedWhilePaused = true }
        )
        #expect(engine.battleAi.activeTeam == .red)
        #expect(engine.battleStore.getVisibleTeamEntries(.red, nowMs: 1_400).contains(where: { $0.isBot }))
        #expect(!firedWhilePaused)
    }

    @Test func liveScrollEngineBattleGiftAndPausedDragMove() {
        let engine = LiveScrollEngine(nowMs: 1_000)
        engine.setBattleMode(true, nowMs: 1_000)
        let viewer = LiveViewer(id: "u1", username: "Warrior")
        let giftEffects = engine.handleEvent(
            .gift(viewer: viewer, giftName: "Baby Dino", coins: 10, quantity: 1),
            nowMs: 1_100
        )
        #expect(giftEffects.contains { effect in
            if case .battleGiftAttack(let atk, _, _) = effect { return atk == .kamikaze }
            return false
        })

        // Active move blocked; paused move succeeds freely (including emptying a team 1 -> 0)
        let currentTeam = engine.battleStore.getTeam("u1")!
        let targetTeam = currentTeam.opposite
        #expect(!engine.moveBattlePlayer(userId: "u1", targetTeam: targetTeam, nowMs: 1_200).switched)

        engine.setPaused(true, nowMs: 1_300)
        let moved = engine.moveBattlePlayer(userId: "u1", targetTeam: targetTeam, nowMs: 1_400)
        #expect(moved.switched)
        #expect(moved.toTeam == targetTeam)
    }

    private func XCTAssertTrue_Sync(_ value: Bool) {
        #expect(value)
    }
}
