import Foundation

public enum PlotterLaserStyle: String, CaseIterable, Codable, Sendable {
    case velvet
    case crisp
    case laser
    case silent
}

public enum PlotterLayoutTier: String, Codable, Sendable {
    case small
    case big
    case page
}

public struct PlotterStampSpec: Equatable, Sendable {
    public let category: GiftCategory
    public let label: String
    public let icon: String
}

public struct PlotterClassification: Equatable, Sendable {
    public let layoutTier: PlotterLayoutTier
    public let category: GiftCategory
    public let isVip: Bool
}

public struct PlotterRect: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var w: Double
    public var h: Double

    public init(x: Double, y: Double, w: Double, h: Double) {
        self.x = x
        self.y = y
        self.w = w
        self.h = h
    }

    public func overlaps(_ other: PlotterRect, minGap: Double) -> Bool {
        !(x >= other.x + other.w + minGap ||
          x + w + minGap <= other.x ||
          y >= other.y + other.h + minGap ||
          y + h + minGap <= other.y)
    }
}

public struct PlotterCardSizePreset: Equatable, Sendable {
    public let w: Double
    public let h: Double
    public let portrait: Double
    public let padTop: Double
}

public struct PlotterJob: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let userKey: String
    public var uniqueId: String
    public var nickname: String
    public var avatarUrl: String
    public var isGifter: Bool
    public var isVip: Bool
    public var layoutTier: PlotterLayoutTier
    public var isFake: Bool
    public var giftName: String
    public var giftPictureUrl: String
    public var giftQuantity: Int
    public var coins: Int
    public var category: GiftCategory
    public let enqueuedAtMs: Int64
    public let enqueueSeq: Int

    public var priorityBand: Int {
        if !isFake && isGifter { return 3 }
        if !isFake { return 2 }
        return 1
    }
}

public enum PlotterDomain {
    public static let canvasWidth: Double = 1024
    public static let canvasHeight: Double = 1792
    public static let pageTopY: Double = 58
    public static let pageBottomY: Double = 1730
    public static let vipWidth: Double = 540
    public static let vipHeight: Double = 540
    public static let vipPortrait: Double = 360
    public static let pageGiftSize: Double = 920
    public static let pageGiftPortrait: Double = 620

    public static let defaultVolume: Double = 0.35
    public static let defaultLaserVolume: Double = 1.0
    public static let defaultLaserToneHz: Double = 820

    public static let normalSizePresets: [PlotterCardSizePreset] = [
        PlotterCardSizePreset(w: 244, h: 244, portrait: 164, padTop: 18),
        PlotterCardSizePreset(w: 294, h: 294, portrait: 204, padTop: 20),
        PlotterCardSizePreset(w: 348, h: 348, portrait: 246, padTop: 22)
    ]

    /// Plotter coin-to-category classifier (isolated from Standard/War category labels):
    ///  - 1..10 coins  -> 'small' (FANS), compact square, 2s hold
    ///  - 11..30 coins -> 'medium' (STARS), 540x540 VIP square + stamp, 3s hold
    ///  - > 30 coins   -> 'super_big' (LEGENDS), dedicated full-page 920x920 + stamp, 4s hold
    public static func classifyCoins(_ totalCoins: Int) -> PlotterClassification {
        let c = max(1, totalCoins)
        if c <= 10 {
            return PlotterClassification(layoutTier: .small, category: .small, isVip: false)
        }
        if c <= 30 {
            return PlotterClassification(layoutTier: .big, category: .medium, isVip: true)
        }
        return PlotterClassification(layoutTier: .page, category: .superBig, isVip: true)
    }

    public static func gifterHoldSeconds(for category: GiftCategory) -> Double {
        switch category {
        case .small: return 2.0
        case .superBig: return 4.0
        default: return 3.0
        }
    }

    public static func stampSpec(for category: GiftCategory, language: String = "es") -> PlotterStampSpec {
        let isEs = language.lowercased().hasPrefix("es")
        switch category {
        case .small, .viewer:
            return PlotterStampSpec(category: .small, label: "FANS", icon: "★")
        case .medium:
            return PlotterStampSpec(category: .medium, label: isEs ? "ESTRELLAS" : "STARS", icon: "★")
        case .big:
            return PlotterStampSpec(category: .big, label: isEs ? "MAESTROS" : "MASTERS", icon: "★")
        case .superBig:
            return PlotterStampSpec(category: .superBig, label: isEs ? "LEYENDAS" : "LEGENDS", icon: "👑")
        }
    }

    public static func thanksLine(for category: GiftCategory, handle: String, language: String = "es") -> String {
        let isEs = language.lowercased().hasPrefix("es")
        let phrase: String
        switch category {
        case .small, .viewer: phrase = isEs ? "GRACIAS" : "THANK YOU"
        case .medium: phrase = isEs ? "ERES GENIAL" : "YOU ROCK"
        case .big: phrase = isEs ? "QUÉ MAESTRO" : "WHAT A MASTER"
        case .superBig: phrase = isEs ? "APOYO LEGENDARIO" : "LEGENDARY SUPPORT"
        }
        let sym = category == .superBig ? "♛" : "★"
        return "\(sym) \(phrase) \(String(handle.prefix(16)))! \(sym)"
    }

    public static func busySpeedMultiplier(queueLength: Int, isVip: Bool) -> Double {
        var mult = 1.0
        if queueLength >= 11 { mult = 2.7 }
        else if queueLength >= 7 { mult = 2.2 }
        else if queueLength >= 4 { mult = 1.75 }
        else if queueLength >= 2 { mult = 1.35 }
        return isVip ? min(1.45, mult) : mult
    }

    public static func pickRandomClearSpot(
        placedBoxes: [PlotterRect],
        width w: Double,
        height h: Double,
        canvasW: Double = canvasWidth,
        topY: Double = pageTopY,
        bottomY: Double = pageBottomY,
        marginX: Double = 40,
        minGap: Double = 28,
        randomUnitFn: () -> Double = { Double.random(in: 0..<1) }
    ) -> PlotterRect? {
        let minX = marginX
        let maxX = canvasW - marginX - w
        let minY = topY
        let maxY = bottomY - h
        guard maxX >= minX, maxY >= minY else { return nil }

        func isClear(_ candidate: PlotterRect) -> Bool {
            placedBoxes.allSatisfy { !candidate.overlaps($0, minGap: minGap) }
        }

        for _ in 0..<320 {
            let x = (minX + randomUnitFn() * (maxX - minX)).rounded()
            let y = (minY + randomUnitFn() * (maxY - minY)).rounded()
            let candidate = PlotterRect(x: x, y: y, w: w, h: h)
            if isClear(candidate) {
                return candidate
            }
        }

        let step = 16.0
        var y = minY
        while y <= maxY {
            var x = minX
            while x <= maxX {
                let candidate = PlotterRect(x: x, y: y, w: w, h: h)
                if isClear(candidate) {
                    return candidate
                }
                x += step
            }
            y += step
        }

        return nil
    }
}

public final class PlotterPriorityQueue {
    public private(set) var items: [PlotterJob] = []
    private var enqueueSeq = 0

    public init() {}

    public var count: Int { items.count }
    public var isEmpty: Bool { items.isEmpty }
    public var hasRealPending: Bool { items.contains { !$0.isFake } }
    public var hasFakePending: Bool { items.contains { $0.isFake } }

    @discardableResult
    public func enqueue(
        userId: String = "",
        uniqueId: String = "viewer",
        nickname: String = "",
        avatarUrl: String = "",
        isGifter: Bool,
        isFake: Bool = false,
        giftName: String = "",
        giftPictureUrl: String = "",
        giftQuantity: Int = 1,
        coins: Int = 0,
        activeJobUserKey: String? = nil,
        nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) -> PlotterJob? {
        var cleanId = uniqueId.trimmingCharacters(in: .whitespacesAndNewlines)
        while cleanId.hasPrefix("@") { cleanId.removeFirst() }
        if cleanId.isEmpty {
            cleanId = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if cleanId.isEmpty { cleanId = "viewer" }

        let rawKeySource = userId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? cleanId : userId
        let userKey = rawKeySource.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let addedQty = isGifter ? max(1, giftQuantity) : 0
        let addedCoins = isGifter ? max(1, coins) : 0

        if !isFake && !isGifter {
            let alreadyQueued = items.contains { !$0.isFake && $0.userKey == userKey }
            let alreadyActive = activeJobUserKey?.lowercased() == userKey
            if alreadyQueued || alreadyActive {
                return nil
            }
        }

        if !isFake && isGifter {
            items.removeAll { !$0.isFake && !$0.isGifter && $0.userKey == userKey }
            if let idx = items.firstIndex(where: { !$0.isFake && $0.isGifter && $0.userKey == userKey }) {
                var existing = items[idx]
                existing.coins += addedCoins
                existing.giftQuantity += addedQty
                let tier = PlotterDomain.classifyCoins(existing.coins)
                existing.layoutTier = tier.layoutTier
                existing.category = tier.category
                existing.isVip = tier.isVip
                if !giftName.isEmpty { existing.giftName = giftName }
                if !giftPictureUrl.isEmpty { existing.giftPictureUrl = giftPictureUrl }
                if !avatarUrl.isEmpty { existing.avatarUrl = avatarUrl }
                if !cleanId.isEmpty { existing.uniqueId = cleanId }
                items[idx] = existing
                return existing
            }
        }

        enqueueSeq += 1
        let tier: PlotterClassification? = isGifter ? PlotterDomain.classifyCoins(addedCoins) : nil
        let entry = PlotterJob(
            id: UUID(),
            userKey: userKey,
            uniqueId: cleanId,
            nickname: nickname.isEmpty ? cleanId : nickname,
            avatarUrl: avatarUrl,
            isGifter: isGifter,
            isVip: tier?.isVip ?? false,
            layoutTier: tier?.layoutTier ?? .small,
            isFake: isFake,
            giftName: isGifter ? giftName : "",
            giftPictureUrl: isGifter ? giftPictureUrl : "",
            giftQuantity: addedQty,
            coins: addedCoins,
            category: tier?.category ?? .viewer,
            enqueuedAtMs: nowMs,
            enqueueSeq: enqueueSeq
        )
        items.append(entry)
        return entry
    }

    public func dequeueNext() -> PlotterJob? {
        guard !items.isEmpty else { return nil }
        var bestIdx = 0
        for i in 1..<items.count {
            if comesBefore(items[i], items[bestIdx]) {
                bestIdx = i
            }
        }
        return items.remove(at: bestIdx)
    }

    public func requeuePreempted(_ item: PlotterJob) {
        if !items.contains(where: { $0.id == item.id }) {
            items.append(item)
        }
    }

    public func clear() {
        items.removeAll()
    }

    private func comesBefore(_ a: PlotterJob, _ b: PlotterJob) -> Bool {
        if a.priorityBand != b.priorityBand {
            return a.priorityBand > b.priorityBand
        }
        if a.isGifter && b.isGifter && a.coins != b.coins {
            return a.coins > b.coins
        }
        if a.enqueuedAtMs != b.enqueuedAtMs {
            return a.enqueuedAtMs < b.enqueuedAtMs
        }
        return a.enqueueSeq < b.enqueueSeq
    }
}
