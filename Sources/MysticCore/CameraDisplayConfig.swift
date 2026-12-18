import Foundation

/// Color-grading & clarity preset applied live to the camera feed.
public enum CameraFilterPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case proGaming = "pro_gaming"
    case cyberNeon = "cyber_neon"
    case studioCrisp = "studio_crisp"
    case natural = "natural"

    public var id: String { rawValue }

    public func title(spanish: Bool) -> String {
        switch self {
        case .proGaming:
            return "Pro Gaming"
        case .cyberNeon:
            return "Cyber Neon"
        case .studioCrisp:
            return spanish ? "Estudio HD" : "Studio Crisp"
        case .natural:
            return spanish ? "Natural (Sin Filtro)" : "Natural (Off)"
        }
    }
}

/// Pure 9:16 aspect-locked window bounds calculation for the Overlay window.
public enum OverlayWindowSizeRules {
    public static let canonicalWidth: Double = 450.0
    public static let canonicalHeight: Double = 800.0
    public static let aspectRatio: Double = 9.0 / 16.0
    public static let minWidth: Double = 270.0
    public static let maxWidth: Double = 1080.0

    public static func clamp9x16(
        width: Double,
        height: Double? = nil,
        maxVisibleWidth: Double? = nil,
        maxVisibleHeight: Double? = nil
    ) -> (width: Double, height: Double) {
        let baseW: Double
        if let height, height > 0, width <= 0 {
            baseW = height * aspectRatio
        } else if let height, height > 0 {
            baseW = min(width, height * aspectRatio)
        } else {
            baseW = width > 0 ? width : canonicalWidth
        }

        var effectiveMaxW = maxWidth
        if let maxVisibleWidth, maxVisibleWidth >= minWidth {
            effectiveMaxW = min(effectiveMaxW, maxVisibleWidth)
        }
        if let maxVisibleHeight, maxVisibleHeight >= (minWidth / aspectRatio) {
            effectiveMaxW = min(effectiveMaxW, maxVisibleHeight * aspectRatio)
        }

        let clampedW = max(minWidth, min(effectiveMaxW, baseW)).rounded()
        let clampedH = (clampedW / aspectRatio).rounded()
        return (clampedW, clampedH)
    }
}

/// Persistent placement, size, opacity, and visibility configuration for the Split Mode Expanded Camera Ranking HUD.
public struct FullscreenRankingHudConfig: Codable, Equatable, Sendable {
    public var visible: Bool
    public var xPct: Double
    public var yPct: Double
    public var widthPct: Double
    public var heightPct: Double
    public var opacity: Double

    public static let defaultConfig = FullscreenRankingHudConfig(
        visible: true,
        xPct: 76.5,
        yPct: 44.5,
        widthPct: 34.0,
        heightPct: 56.0,
        opacity: 0.55
    )

    public init(
        visible: Bool = true,
        xPct: Double = 76.5,
        yPct: Double = 44.5,
        widthPct: Double = 34.0,
        heightPct: Double = 56.0,
        opacity: Double = 0.55
    ) {
        self.visible = visible
        self.xPct = xPct
        self.yPct = yPct
        self.widthPct = widthPct
        self.heightPct = heightPct
        self.opacity = opacity
    }

    /// Minimum width percentage at which the fullscreen ranking HUD automatically switches to the 2-column Split Mode layout.
    public static let wideLayoutWidthThresholdPct: Double = 60.0

    public var usesWideSplitLayout: Bool {
        widthPct >= Self.wideLayoutWidthThresholdPct
    }

    public func clamped() -> FullscreenRankingHudConfig {
        FullscreenRankingHudConfig(
            visible: visible,
            xPct: min(92.0, max(10.0, xPct)),
            yPct: min(85.0, max(15.0, yPct)),
            widthPct: min(96.0, max(24.0, widthPct)),
            heightPct: min(74.0, max(28.0, heightPct)),
            opacity: min(1.0, max(0.15, opacity))
        )
    }
}

/// Persistent placement, size, opacity, and visibility configuration for the Split Mode Expanded Camera Canvas HUD.
public struct FullscreenCanvasHudConfig: Codable, Equatable, Sendable {
    public var visible: Bool
    public var xPct: Double
    public var yPct: Double
    public var widthPct: Double
    public var heightPct: Double
    public var opacity: Double

    public static let defaultConfig = FullscreenCanvasHudConfig(
        visible: true,
        xPct: 26.0,
        yPct: 68.0,
        widthPct: 40.0,
        heightPct: 36.0,
        opacity: 0.92
    )

    public init(
        visible: Bool = true,
        xPct: Double = 26.0,
        yPct: Double = 68.0,
        widthPct: Double = 40.0,
        heightPct: Double = 36.0,
        opacity: Double = 0.92
    ) {
        self.visible = visible
        self.xPct = xPct
        self.yPct = yPct
        self.widthPct = widthPct
        self.heightPct = heightPct
        self.opacity = opacity
    }

    public func clamped() -> FullscreenCanvasHudConfig {
        FullscreenCanvasHudConfig(
            visible: visible,
            xPct: min(88.0, max(12.0, xPct)),
            yPct: min(85.0, max(18.0, yPct)),
            widthPct: min(65.0, max(24.0, widthPct)),
            heightPct: min(62.0, max(24.0, heightPct)),
            opacity: min(1.0, max(0.25, opacity))
        )
    }
}

/// Persistent placement and size configuration for the Top Podium empty-state marquee banner.
public struct PodiumBannerLayoutConfig: Codable, Equatable, Sendable {
    public var xPct: Double
    public var yPct: Double
    public var widthPct: Double
    public var heightPt: Double

    public static let defaultConfig = PodiumBannerLayoutConfig(
        xPct: 50.0,
        yPct: 6.5,
        widthPct: 97.0,
        heightPt: 38.0
    )

    public init(
        xPct: Double = 50.0,
        yPct: Double = 6.5,
        widthPct: Double = 97.0,
        heightPt: Double = 38.0
    ) {
        self.xPct = xPct
        self.yPct = yPct
        self.widthPct = widthPct
        self.heightPt = heightPt
    }

    public func clamped() -> PodiumBannerLayoutConfig {
        PodiumBannerLayoutConfig(
            xPct: min(90.0, max(10.0, xPct)),
            yPct: min(92.0, max(2.0, yPct)),
            widthPct: min(100.0, max(35.0, widthPct)),
            heightPt: min(90.0, max(24.0, heightPt))
        )
    }
}
