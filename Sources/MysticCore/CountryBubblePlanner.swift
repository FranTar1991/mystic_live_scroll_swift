import Foundation

public struct CountryBubblePoint: Equatable, Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct CountryBubbleTrajectory: Equatable, Sendable {
    public let isRightSide: Bool
    public let diameter: Double
    public let startX: Double
    public let startY: Double
    public let ctrlX: Double
    public let ctrlY: Double
    public let targetX: Double
    public let targetY: Double
    public let travelDurationSec: Double
    public let wobblePhase: Double

    public init(
        isRightSide: Bool,
        diameter: Double,
        startX: Double,
        startY: Double,
        ctrlX: Double,
        ctrlY: Double,
        targetX: Double,
        targetY: Double,
        travelDurationSec: Double,
        wobblePhase: Double
    ) {
        self.isRightSide = isRightSide
        self.diameter = diameter
        self.startX = startX
        self.startY = startY
        self.ctrlX = ctrlX
        self.ctrlY = ctrlY
        self.targetX = targetX
        self.targetY = targetY
        self.travelDurationSec = travelDurationSec
        self.wobblePhase = wobblePhase
    }
}

/// Pure domain planner for country bubble spawn coordinates, trajectories, and corridor bounds.
public enum CountryBubblePlanner {
    public static let maxConcurrentFlying = 5
    public static let maxQueued = 120

    public static func pickDistinctTarget(
        isRightSide: Bool,
        existingTargets: [CountryBubblePoint]
    ) -> CountryBubblePoint {
        let minX = isRightSide ? 0.71 : 0.11
        let maxX = isRightSide ? 0.89 : 0.29
        let minY = 0.16
        let maxY = 0.84

        var best = CountryBubblePoint(
            x: Double.random(in: minX...maxX),
            y: Double.random(in: minY...maxY)
        )
        if existingTargets.isEmpty { return best }

        var bestDist = -1.0
        for _ in 0..<32 {
            let cx = Double.random(in: minX...maxX)
            let cy = Double.random(in: minY...maxY)
            let minDist = existingTargets.map { hypot(cx - $0.x, cy - $0.y) }.min() ?? 1.0
            if minDist >= 0.09 {
                return CountryBubblePoint(x: cx, y: cy)
            }
            if minDist > bestDist {
                bestDist = minDist
                best = CountryBubblePoint(x: cx, y: cy)
            }
        }
        return best
    }

    public static func planTrajectory(
        isRightSide: Bool,
        existingTargets: [CountryBubblePoint]
    ) -> CountryBubbleTrajectory {
        let target = pickDistinctTarget(isRightSide: isRightSide, existingTargets: existingTargets)
        let startX = isRightSide ? 1.03 : -0.03
        let startY = min(0.90, max(0.12, target.y + Double.random(in: -0.10...0.10)))
        let ctrlX = startX + (target.x - startX) * 0.55
        let ctrlY = min(0.90, max(0.12, (startY + target.y) * 0.5 + Double.random(in: -0.07...0.07)))

        return CountryBubbleTrajectory(
            isRightSide: isRightSide,
            diameter: Double.random(in: 50...62),
            startX: startX,
            startY: startY,
            ctrlX: ctrlX,
            ctrlY: ctrlY,
            targetX: target.x,
            targetY: target.y,
            travelDurationSec: Double.random(in: 1.85...2.55),
            wobblePhase: Double.random(in: 0...(Double.pi * 2.0))
        )
    }
}
