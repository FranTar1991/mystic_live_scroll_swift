import Foundation
import Testing
@testable import MysticCore

@Suite("CountryBubblePlanner")
struct CountryBubblePlannerTests {
    @Test func standardAndBattleLeftCorridorSpawnAndTargets() {
        for _ in 0..<25 {
            let plan = CountryBubblePlanner.planTrajectory(isRightSide: false, existingTargets: [])
            #expect(!plan.isRightSide)
            #expect(plan.startX < 0.0)
            #expect(plan.startY >= 0.12 && plan.startY <= 0.90)
            #expect(plan.targetX >= 0.11 && plan.targetX <= 0.29)
            #expect(plan.targetY >= 0.16 && plan.targetY <= 0.84)
            #expect(plan.travelDurationSec >= 1.85 && plan.travelDurationSec <= 2.55)
        }
    }

    @Test func battleBlueRightCorridorSpawnAndTargets() {
        for _ in 0..<25 {
            let plan = CountryBubblePlanner.planTrajectory(isRightSide: true, existingTargets: [])
            #expect(plan.isRightSide)
            #expect(plan.startX > 1.0)
            #expect(plan.startY >= 0.12 && plan.startY <= 0.90)
            #expect(plan.targetX >= 0.71 && plan.targetX <= 0.89)
            #expect(plan.targetY >= 0.16 && plan.targetY <= 0.84)
        }
    }

    @Test func distinctTargetRespectsSeparationWhenPossible() {
        let existing = [
            CountryBubblePoint(x: 0.20, y: 0.50),
            CountryBubblePoint(x: 0.20, y: 0.30)
        ]
        for _ in 0..<20 {
            let picked = CountryBubblePlanner.pickDistinctTarget(isRightSide: false, existingTargets: existing)
            let minDist = existing.map { hypot(picked.x - $0.x, picked.y - $0.y) }.min() ?? 1.0
            #expect(minDist >= 0.09)
        }
    }
}
