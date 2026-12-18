import MysticCore
import SwiftUI

enum ControlStudioTab: String, CaseIterable, Identifiable {
    case tiktok
    case calibration
    case assets
    case simulator
    case battle
    case livefx
    case monitor
    case plotter

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .tiktok: return "📡"
        case .calibration: return "🎯"
        case .assets: return "🎨"
        case .simulator: return "🧪"
        case .battle: return "⚔️"
        case .livefx: return "🎥"
        case .monitor: return "📊"
        case .plotter: return "🖨️"
        }
    }

    func title(spanish: Bool) -> String {
        switch self {
        case .tiktok: return spanish ? "TikTok y Live" : "TikTok & Live"
        case .calibration: return spanish ? "Calibración" : "Calibration"
        case .assets: return spanish ? "Assets y Audio" : "Assets & Audio"
        case .simulator: return spanish ? "Simulador" : "Simulator"
        case .battle: return spanish ? "Modo Guerra" : "Battle Mode"
        case .livefx: return spanish ? "Cámara y FX" : "LiveFX Camera"
        case .monitor: return spanish ? "Datos en Vivo" : "Live Data & Feed"
        case .plotter: return spanish ? "Plotter 3D" : "Portrait Plotter"
        }
    }
}

enum StudioColors {
    static let bodyBg = Color(hex: 0x0C0D16)
    static let topbarTop = Color(hex: 0x191529)
    static let topbarBottom = Color(hex: 0x10111B)
    static let topbarBorder = Color(hex: 0x75603A)
    static let tabBarBg = Color(hex: 0x0F101A)
    static let tabBorder = Color(hex: 0x2E293D)
    static let cardBg = Color(hex: 0x151622)
    static let cardBorder = Color(hex: 0x383044)
    static let tiktokCardTop = Color(hex: 0x1B1829)
    static let tiktokCardBottom = Color(hex: 0x141521)
    static let tiktokCardBorder = Color(hex: 0x6B5634)
    static let inputBg = Color(hex: 0x0E1019)
    static let inputBorder = Color(hex: 0x2E2B39)
    static let goldHeading = Color(hex: 0xE7CA86)
    static let goldTitle = Color(hex: 0xE5C77E)
    static let goldKicker = Color(hex: 0xC5A666)
    static let textPrimary = Color(hex: 0xE9E3D6)
    static let textMuted = Color(hex: 0xAAA39A)
    static let pillBg = Color(hex: 0x171825)
    static let amberStart = Color(hex: 0xF59E0B)
    static let amberEnd = Color(hex: 0xD97706)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

struct StudioCard<Content: View>: View {
    var accentBorder: Color = StudioColors.cardBorder
    var backgroundGradient: LinearGradient? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(
                    backgroundGradient ?? LinearGradient(
                        colors: [StudioColors.cardBg, StudioColors.cardBg],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(accentBorder, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.32), radius: 14, y: 6)
    }
}

struct StudioEyebrowTitle: View {
    let eyebrow: String
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(eyebrow.uppercased())
                .font(.system(size: 10, weight: .bold))
                .tracking(2.0)
                .foregroundStyle(StudioColors.goldKicker)
            Text(title)
                .font(.custom("Georgia", size: 19).weight(.semibold))
                .foregroundStyle(StudioColors.goldHeading)
        }
    }
}

struct PrimaryGoldButtonStyle: ButtonStyle {
    var fullWidth: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .bold))
            .foregroundStyle(Color(hex: 0x1C1004))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(
                LinearGradient(
                    colors: [StudioColors.amberStart, StudioColors.amberEnd],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color(hex: 0xFDE68A).opacity(0.4), lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
    }
}

struct SecondaryStudioButtonStyle: ButtonStyle {
    var fullWidth: Bool = false
    var activeGlow: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(activeGlow ? Color(hex: 0xA5F3FC) : StudioColors.goldHeading)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(
                        activeGlow
                            ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x102438), Color(hex: 0x2A1044)], startPoint: .topLeading, endPoint: .bottomTrailing))
                            : AnyShapeStyle(Color(hex: 0x1D1B29))
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(activeGlow ? Color(hex: 0x22E5FF) : Color(hex: 0x4C415C), lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.82 : 1.0)
    }
}

struct GhostStudioButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(StudioColors.textPrimary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.78 : 1.0)
    }
}

struct DangerStudioButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(Color(hex: 0xFCA5A5))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Color(hex: 0x2B161A), in: RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color(hex: 0x8B3C3C), lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.8 : 1.0)
    }
}

struct StudioBadgePill: View {
    let text: String
    var dotColor: Color? = nil
    var borderColor: Color = Color(hex: 0x3C384A)
    var fillColor: Color = StudioColors.pillBg
    var textColor: Color = Color(hex: 0xCBC4B6)

    var body: some View {
        HStack(spacing: 6) {
            if let dotColor {
                Circle()
                    .fill(dotColor)
                    .frame(width: 7, height: 7)
            }
            Text(text)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(textColor)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 5)
        .background(fillColor, in: Capsule())
        .overlay(Capsule().stroke(borderColor, lineWidth: 1))
    }
}

struct StudioTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .foregroundStyle(StudioColors.textPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(StudioColors.inputBg, in: RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(StudioColors.inputBorder, lineWidth: 1)
            )
    }
}

func tierDisplayName(for category: GiftCategory) -> String {
    switch category {
    case .viewer: return "VIEWER"
    case .small: return "FANÁTICO"
    case .medium: return "VIP"
    case .big: return "SUPER VIP"
    case .superBig: return "LEYENDA"
    }
}

func tierBadgeColors(for category: GiftCategory) -> (bgTop: Color, bgBottom: Color, border: Color, text: Color, ringGlow: Color) {
    switch category {
    case .viewer:
        return (Color(hex: 0x292524), Color(hex: 0x1C1917), Color(hex: 0x78716C), .white, Color.white.opacity(0.25))
    case .small:
        return (Color(hex: 0x06B6D4), Color(hex: 0x0891B2), Color(hex: 0x67E8F9), Color(hex: 0xECFEFF), Color(hex: 0x00F5D4))
    case .medium:
        return (Color(hex: 0xFF1E56), Color(hex: 0xE11D48), Color(hex: 0xFDE047), Color(hex: 0xFFFBEB), Color(hex: 0xFF1E56))
    case .big:
        return (Color(hex: 0xD946EF), Color(hex: 0x7E22CE), Color(hex: 0xFDE047), Color(hex: 0xFEF08A), Color(hex: 0xD946EF))
    case .superBig:
        return (Color(hex: 0x4F46E5), Color(hex: 0xF59E0B), Color(hex: 0xFEF08A), Color(hex: 0xFEF08A), Color(hex: 0xFDE047))
    }
}

struct StudioWrapLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var curX: CGFloat = 0
        var curY: CGFloat = 0
        var lineH: CGFloat = 0
        var usedW: CGFloat = 0

        for view in subviews {
            let sz = view.sizeThatFits(ProposedViewSize(width: maxW.isFinite ? maxW : nil, height: nil))
            if curX > 0 && curX + sz.width > maxW {
                curY += lineH + lineSpacing
                curX = 0
                lineH = 0
            }
            usedW = max(usedW, curX + sz.width)
            curX += sz.width + spacing
            lineH = max(lineH, sz.height)
        }
        return CGSize(width: maxW.isFinite ? maxW : usedW, height: curY + lineH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var curX = bounds.minX
        var curY = bounds.minY
        var lineH: CGFloat = 0

        for view in subviews {
            let sz = view.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if curX > bounds.minX && curX + sz.width > bounds.maxX {
                curY += lineH + lineSpacing
                curX = bounds.minX
                lineH = 0
            }
            view.place(at: CGPoint(x: curX, y: curY), proposal: ProposedViewSize(sz))
            curX += sz.width + spacing
            lineH = max(lineH, sz.height)
        }
    }
}
