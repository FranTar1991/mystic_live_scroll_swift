import AppKit
import Foundation
import MysticCore

public struct SamplePortraitOption: Identifiable, Equatable {
    public let id: String
    public let username: String
    public let displayName: String
    public let fileUrl: URL
}

public struct SimulatedGiftOption: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let giftName: String
    public let coins: Int
    public let battleAttackLabel: String

    public static let all: [SimulatedGiftOption] = [
        .init(id: "rose", label: "🌹 Rose (1 coin)", giftName: "Rose", coins: 1, battleAttackLabel: "🚀 Bazooka"),
        .init(id: "finger_heart", label: "🫰 Finger Heart (5 coins)", giftName: "Finger Heart", coins: 5, battleAttackLabel: "🚀 Bazooka"),
        .init(id: "confetti", label: "🎉 Confetti (10 coins)", giftName: "Confetti", coins: 10, battleAttackLabel: "💣 Kamikaze"),
        .init(id: "perfume", label: "💐 Perfume (20 coins)", giftName: "Perfume", coins: 20, battleAttackLabel: "🛡️ Tank"),
        .init(id: "doughnut", label: "🍩 Doughnut (30 coins)", giftName: "Doughnut", coins: 30, battleAttackLabel: "🛡️ Tank"),
        .init(id: "paper_crane", label: "🦢 Paper Crane (99 coins)", giftName: "Paper Crane", coins: 99, battleAttackLabel: "✈️ Airstrike"),
        .init(id: "hand_hearts", label: "🫶 Hand Hearts (100 coins)", giftName: "Hand Hearts", coins: 100, battleAttackLabel: "✈️ Airstrike"),
        .init(id: "sunglasses", label: "🕶️ Sunglasses (199 coins)", giftName: "Sunglasses", coins: 199, battleAttackLabel: "✈️ Airstrike"),
        .init(id: "corgi", label: "🐶 Corgi (299 coins)", giftName: "Corgi", coins: 299, battleAttackLabel: "✈️ Airstrike"),
        .init(id: "money_gun", label: "💵 Money Gun (500 coins)", giftName: "Money Gun", coins: 500, battleAttackLabel: "✈️ Airstrike"),
        .init(id: "galaxy", label: "🌌 Galaxy (1,000 coins)", giftName: "Galaxy", coins: 1000, battleAttackLabel: "✈️ Airstrike")
    ]
}

public struct CountryBubbleItem: Identifiable, Equatable {
    public let id = UUID()
    public let flag: String
    public let countryName: String
    public let username: String
    public let team: BattleTeam?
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
    public let spawnedAt: Date

    public init(
        flag: String,
        countryName: String,
        username: String,
        team: BattleTeam?,
        trajectory: CountryBubbleTrajectory,
        spawnedAt: Date
    ) {
        self.flag = flag
        self.countryName = countryName
        self.username = username
        self.team = team
        self.isRightSide = trajectory.isRightSide
        self.diameter = trajectory.diameter
        self.startX = trajectory.startX
        self.startY = trajectory.startY
        self.ctrlX = trajectory.ctrlX
        self.ctrlY = trajectory.ctrlY
        self.targetX = trajectory.targetX
        self.targetY = trajectory.targetY
        self.travelDurationSec = trajectory.travelDurationSec
        self.wobblePhase = trajectory.wobblePhase
        self.spawnedAt = spawnedAt
    }
}

struct QueuedCountryBubble {
    let flag: String
    let countryName: String
    let username: String
    let team: BattleTeam?
}

public struct ShoutoutBannerState: Identifiable, Equatable {
    public let id = UUID()
    public let username: String
    public let category: GiftCategory
    public let categoryLabel: String
}

public struct CaptionBoxLayout: Equatable, Sendable {
    public var xPct: Double
    public var yPct: Double
    public var widthPct: Double
    public var scalePct: Double

    public static let defaultNormal = CaptionBoxLayout(xPct: 36.5, yPct: 74.5, widthPct: 60.0, scalePct: 92.0)
    public static let defaultVip = CaptionBoxLayout(xPct: 14.0, yPct: 79.0, widthPct: 72.0, scalePct: 86.0)
}
