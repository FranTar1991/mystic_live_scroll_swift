import MysticCore
import MysticPlatform
import SwiftUI

/// Chamfered octagonal cyber rectangle used for the gaming camera bezel and viewport clip.
struct CyberBevelShape: InsettableShape {
    var cut: CGFloat = 12
    var insetAmount: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        guard r.width > 4, r.height > 4 else { return Path(r) }
        let c = min(cut, min(r.width, r.height) * 0.22)

        var path = Path()
        path.move(to: CGPoint(x: r.minX + c, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX - c, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.minY + c))
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - c))
        path.addLine(to: CGPoint(x: r.maxX - c, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX + c, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX, y: r.maxY - c))
        path.addLine(to: CGPoint(x: r.minX, y: r.minY + c))
        path.closeSubpath()
        return path
    }

    func inset(by amount: CGFloat) -> CyberBevelShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }
}

/// Gaming-style animated neon bezel, corner cyber brackets, heart sign overlay, and fullscreen HUD toggle.
struct GamingCameraFrameView<Content: View>: View {
    var cameraActive: Bool
    var neonEnabled: Bool
    var isSpanish: Bool
    var statusText: String
    var showHudBadge: Bool = true
    var videoAspectRatio: Double = 16.0 / 9.0
    var cameraZoom: Double = 1.0
    var isFullscreen: Bool = false
    var transitionTrigger: Int = 0
    var onToggleFullscreen: (() -> Void)? = nil
    var cleanViewActive: Bool = false
    var onToggleCleanView: (() -> Void)? = nil
    var cameraDevices: [CameraDeviceInfo] = []
    var selectedCameraId: String = ""
    var onActivateCamera: ((String) -> Void)? = nil
    var onStopCamera: (() -> Void)? = nil
    var onRefreshCameras: (() -> Void)? = nil
    @ViewBuilder var content: () -> Content

    @State private var flareAmount: Double = 0
    @State private var sheenProgress: CGFloat = -0.45

    private let outerCut: CGFloat = 13
    private let innerInset: CGFloat = 3.5

    var body: some View {
        let primaryColor = neonEnabled ? Color(hex: 0x22E5FF) : Color(hex: 0xFBBF24)
        let secondaryColor = neonEnabled ? Color(hex: 0xFF2BD6) : Color(hex: 0xF59E0B)
        let midColor = neonEnabled ? Color(hex: 0x8B5CF6) : Color(hex: 0xD97706)

        // GPU-friendly LinearGradient bezel (avoids CPU-heavy AngularGradient atan2f rasterization every frame)
        let rimGradient = LinearGradient(
            stops: [
                .init(color: primaryColor, location: 0.00),
                .init(color: midColor, location: 0.50),
                .init(color: secondaryColor, location: 1.00)
            ],
            startPoint: isFullscreen ? .topLeading : .bottomLeading,
            endPoint: isFullscreen ? .bottomTrailing : .topTrailing
        )

        let innerShape = CyberBevelShape(cut: max(6, outerCut - innerInset))
        let outerShape = CyberBevelShape(cut: outerCut)
        let animateHud = cameraActive

        ZStack {
            // Dark cyber housing behind the inset viewport
            outerShape
                .fill(
                    LinearGradient(
                        colors: neonEnabled
                            ? [Color(hex: 0x090A16), Color(hex: 0x05050C)]
                            : [Color(hex: 0x16110C), Color(hex: 0x0B0907)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Inset live camera, heart sign layer, or standby monitor
            ZStack {
                if cameraActive {
                    content()
                } else {
                    standbyCyberMonitor(
                        primaryColor: primaryColor,
                        secondaryColor: secondaryColor,
                        pulse: 0.5
                    )
                }

                // Scoped lightweight TimelineView ONLY for live HUD telemetry
                if animateHud || showHudBadge {
                    TimelineView(.animation(minimumInterval: 1.0 / 15.0, paused: !animateHud)) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        let pulse = animateHud ? (0.5 + 0.5 * sin(t * 3.4)) : 0.5

                        ZStack {
                            if showHudBadge {
                                hudOverlay(
                                    primaryColor: primaryColor,
                                    secondaryColor: secondaryColor,
                                    pulse: pulse,
                                    time: t
                                )
                            }
                        }
                    }
                }

                // Diagonal cyber sheen during expand/collapse transitions
                if flareAmount > 0.01 {
                    GeometryReader { geo in
                        LinearGradient(
                            colors: [
                                .clear,
                                (isFullscreen ? primaryColor : secondaryColor).opacity(0.32 * flareAmount),
                                Color.white.opacity(0.28 * flareAmount),
                                (isFullscreen ? secondaryColor : primaryColor).opacity(0.28 * flareAmount),
                                .clear
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .frame(width: geo.size.width * 0.55, height: geo.size.height * 1.6)
                        .rotationEffect(.degrees(22))
                        .offset(x: sheenProgress * geo.size.width)
                    }
                    .allowsHitTesting(false)
                }

                // Faint optical glass specular sheen along top edge for glossy pro-cam feel
                LinearGradient(
                    colors: [
                        Color.white.opacity(cameraActive ? 0.065 : 0.03),
                        .clear
                    ],
                    startPoint: .topLeading,
                    endPoint: UnitPoint(x: 0.55, y: 0.24)
                )
                .allowsHitTesting(false)

                // Crisp micro perimeter shadow (subtle depth without muting brightness)
                innerShape
                    .strokeBorder(Color.black.opacity(0.18), lineWidth: 2.2)
                    .blur(radius: 1.5)
                    .allowsHitTesting(false)
            }
            .clipShape(innerShape)
            .padding(innerInset)

            // Static GPU-cached neon rim layers (unclipped so bloom spills smoothly onto the dark stage)
            outerShape
                .strokeBorder(rimGradient, lineWidth: (neonEnabled ? 2.4 : 1.6) + CGFloat(flareAmount * 3.0))
                .opacity((neonEnabled ? 0.58 : 0.35) + flareAmount * 0.38)
                .blur(radius: (neonEnabled ? 5.5 : 2.5) + CGFloat(flareAmount * 5.0))
                .allowsHitTesting(false)

            outerShape
                .strokeBorder(rimGradient, lineWidth: (neonEnabled ? 1.8 : 1.4) + CGFloat(flareAmount * 1.2))
                .allowsHitTesting(false)

            innerShape
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(neonEnabled ? (0.42 + flareAmount * 0.45) : 0.24),
                            primaryColor.opacity(0.35 + flareAmount * 0.45),
                            secondaryColor.opacity(0.35 + flareAmount * 0.45)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.8 + CGFloat(flareAmount * 0.8)
                )
                .padding(innerInset)
                .allowsHitTesting(false)

            // Crisp glowing corner cyber brackets & bottom energy bar
            cyberCornerBrackets(primaryColor: primaryColor, secondaryColor: secondaryColor)
            bottomCyberNotch(primaryColor: primaryColor, secondaryColor: secondaryColor, pulse: 0.5)
        }
        .shadow(
            color: primaryColor.opacity(neonEnabled ? (0.48 + 0.24 * flareAmount) : (0.22 + 0.20 * flareAmount)),
            radius: (neonEnabled ? (isFullscreen ? 20 : 14) : 6) + CGFloat(flareAmount * 10),
            x: -2,
            y: -2
        )
        .shadow(
            color: secondaryColor.opacity(neonEnabled ? (0.42 + 0.24 * flareAmount) : (0.12 + 0.15 * flareAmount)),
            radius: (neonEnabled ? (isFullscreen ? 22 : 16) : 8) + CGFloat(flareAmount * 10),
            x: 2,
            y: 4
        )
        .onChange(of: transitionTrigger) { _, _ in
            runTransitionFx(expanding: isFullscreen)
        }
    }

    private func runTransitionFx(expanding: Bool) {
        flareAmount = 1.0
        sheenProgress = expanding ? -0.45 : 1.15
        withAnimation(.easeOut(duration: 0.48)) {
            sheenProgress = expanding ? 1.15 : -0.45
        }
        withAnimation(.easeOut(duration: 0.56)) {
            flareAmount = 0.0
        }
    }

    private func standbyCyberMonitor(primaryColor: Color, secondaryColor: Color, pulse: Double) -> some View {
        ZStack {
            Color(hex: 0x05060F)

            RadialGradient(
                colors: [
                    primaryColor.opacity(neonEnabled ? 0.16 : 0.10),
                    secondaryColor.opacity(neonEnabled ? 0.08 : 0.03),
                    .clear
                ],
                center: .center,
                startRadius: 8,
                endRadius: 150
            )

            // Faint cyber grid
            GeometryReader { geo in
                Path { p in
                    let step: CGFloat = 24
                    var x: CGFloat = step
                    while x < geo.size.width {
                        p.move(to: CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x, y: geo.size.height))
                        x += step
                    }
                    var y: CGFloat = step
                    while y < geo.size.height {
                        p.move(to: CGPoint(x: 0, y: y))
                        p.addLine(to: CGPoint(x: geo.size.width, y: y))
                        y += step
                    }
                }
                .stroke(primaryColor.opacity(neonEnabled ? 0.07 : 0.05), lineWidth: 0.6)
            }

            VStack(spacing: 8) {
                let iconBadge = ZStack {
                    Circle()
                        .fill(Color(hex: 0x090C1C).opacity(0.72))
                        .frame(width: 54, height: 54)

                    Circle()
                        .stroke(
                            LinearGradient(
                                colors: [primaryColor.opacity(0.88), secondaryColor.opacity(0.82)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.8
                        )
                        .frame(width: 54, height: 54)
                        .shadow(color: primaryColor.opacity(0.60 + 0.25 * pulse), radius: 9)

                    Image(systemName: "video.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [primaryColor, Color.white.opacity(0.95)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(color: primaryColor.opacity(0.75), radius: 6)
                }

                if let onActivateCamera {
                    GamingCameraPickerMenu(
                        cameraDevices: cameraDevices,
                        selectedCameraId: selectedCameraId,
                        cameraActive: cameraActive,
                        isSpanish: isSpanish,
                        onSelectCamera: onActivateCamera,
                        onStopCamera: onStopCamera,
                        onRefreshCameras: onRefreshCameras
                    ) {
                        iconBadge
                    }
                    .help(isSpanish ? "Elegir cámara (Mac o iPhone)" : "Choose camera (Mac or iPhone)")
                } else {
                    iconBadge
                }

                Text(isSpanish ? "CÁMARA GAMER" : "STUDIO CAM")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .tracking(1.6)
                    .foregroundStyle(Color.white.opacity(0.88))
                    .shadow(color: primaryColor.opacity(0.55), radius: 4)

                Text(onActivateCamera != nil ? (isSpanish ? "Toca la cámara para elegir iPhone o Mac" : "Click camera to select iPhone or Mac") : statusText)
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(primaryColor.opacity(0.78))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .lineLimit(2)
            }
        }
    }

    private func hudOverlay(
        primaryColor: Color,
        secondaryColor: Color,
        pulse: Double,
        time: TimeInterval
    ) -> some View {
        VStack {
            HStack {
                // Top-left live/standby pill
                HStack(spacing: 5) {
                    Circle()
                        .fill(cameraActive ? Color(hex: 0x39FF88) : primaryColor)
                        .frame(width: 6, height: 6)
                        .opacity(cameraActive ? (0.45 + 0.55 * pulse) : 0.75)
                        .shadow(
                            color: (cameraActive ? Color(hex: 0x39FF88) : primaryColor).opacity(0.95),
                            radius: 4
                        )

                    Text(cameraActive ? "LIVE CAM" : (isSpanish ? "ESPERA" : "STANDBY"))
                        .font(.system(size: 8.5, weight: .black, design: .monospaced))
                        .tracking(1.0)
                        .foregroundStyle(Color.white.opacity(0.92))
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3.5)
                .background(Color(hex: 0x070813).opacity(0.78), in: Capsule())
                .overlay(
                    Capsule()
                        .stroke(
                            (cameraActive ? primaryColor : secondaryColor).opacity(0.55),
                            lineWidth: 0.9
                        )
                )

                Spacer()

                // Top-right mini animated cyber equalizer / signal pips
                HStack(spacing: 2.5) {
                    ForEach(0..<4, id: \.self) { idx in
                        let wave = cameraActive
                            ? (0.42 + 0.58 * abs(sin(time * 4.5 + Double(idx) * 0.95)))
                            : 0.35
                        RoundedRectangle(cornerRadius: 1)
                            .fill(idx.isMultiple(of: 2) ? primaryColor : secondaryColor)
                            .frame(width: 2.5, height: 4 + 7 * wave)
                            .shadow(color: primaryColor.opacity(0.7), radius: 2.5)
                    }
                }
                .frame(height: 12, alignment: .bottom)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color(hex: 0x070813).opacity(0.68), in: Capsule())
            }
            .padding(.horizontal, 9)
            .padding(.top, 7)
            .allowsHitTesting(false)

            Spacer()

            if onToggleFullscreen != nil || onActivateCamera != nil {
                HStack(spacing: 6) {
                    Spacer()
                    if let onActivateCamera {
                        GamingCameraPickerMenu(
                            cameraDevices: cameraDevices,
                            selectedCameraId: selectedCameraId,
                            cameraActive: cameraActive,
                            isSpanish: isSpanish,
                            onSelectCamera: onActivateCamera,
                            onStopCamera: onStopCamera,
                            onRefreshCameras: onRefreshCameras
                        ) {
                            GamingMiniHudIconSurface(
                                systemName: cameraActive ? "video.fill" : "video.badge.plus",
                                primaryColor: primaryColor,
                                secondaryColor: secondaryColor,
                                activeAccent: cameraActive
                            )
                        }
                        .help(isSpanish ? "Seleccionar o activar cámara (Mac / iPhone)" : "Select or activate camera (Mac / iPhone)")
                    }
                    if isFullscreen, let onToggleCleanView {
                        Button(action: onToggleCleanView) {
                            GamingMiniHudIconSurface(
                                systemName: cleanViewActive ? "eye.slash.fill" : "eye.fill",
                                primaryColor: primaryColor,
                                secondaryColor: secondaryColor,
                                activeAccent: cleanViewActive
                            )
                        }
                        .buttonStyle(.plain)
                        .help(
                            cleanViewActive
                                ? (isSpanish ? "Mostrar elementos y reanudar" : "Show overlay items & resume")
                                : (isSpanish ? "Ocultar elementos y pausar" : "Hide overlay items & pause")
                        )
                    }
                    if let onToggleFullscreen {
                        GamingCameraExpandButton(
                            isFullscreen: isFullscreen,
                            primaryColor: primaryColor,
                            secondaryColor: secondaryColor,
                            isSpanish: isSpanish,
                            action: onToggleFullscreen
                        )
                    }
                }
                .padding(.horizontal, 9)
                .padding(.bottom, 9)
            }
        }
    }

    private func cyberCornerBrackets(primaryColor: Color, secondaryColor: Color) -> some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let arm: CGFloat = isFullscreen ? 24 : 18
            let c = outerCut

            ZStack {
                // Top-left & bottom-right brackets (Primary Cyan / Gold)
                Path { p in
                    // Top-left
                    p.move(to: CGPoint(x: 0.5, y: c + arm))
                    p.addLine(to: CGPoint(x: 0.5, y: c))
                    p.addLine(to: CGPoint(x: c, y: 0.5))
                    p.addLine(to: CGPoint(x: c + arm, y: 0.5))

                    // Bottom-right
                    p.move(to: CGPoint(x: w - c - arm, y: h - 0.5))
                    p.addLine(to: CGPoint(x: w - c, y: h - 0.5))
                    p.addLine(to: CGPoint(x: w - 0.5, y: h - c))
                    p.addLine(to: CGPoint(x: w - 0.5, y: h - c - arm))
                }
                .stroke(primaryColor, style: StrokeStyle(lineWidth: isFullscreen ? 3.2 : 2.8, lineCap: .round, lineJoin: .round))
                .shadow(color: primaryColor.opacity(0.95), radius: neonEnabled ? 6 : 3)

                // Top-right & bottom-left brackets (Secondary Magenta / Amber)
                Path { p in
                    // Top-right
                    p.move(to: CGPoint(x: w - c - arm, y: 0.5))
                    p.addLine(to: CGPoint(x: w - c, y: 0.5))
                    p.addLine(to: CGPoint(x: w - 0.5, y: c))
                    p.addLine(to: CGPoint(x: w - 0.5, y: c + arm))

                    // Bottom-left
                    p.move(to: CGPoint(x: 0.5, y: h - c - arm))
                    p.addLine(to: CGPoint(x: 0.5, y: h - c))
                    p.addLine(to: CGPoint(x: c, y: h - 0.5))
                    p.addLine(to: CGPoint(x: c + arm, y: h - 0.5))
                }
                .stroke(secondaryColor, style: StrokeStyle(lineWidth: isFullscreen ? 3.2 : 2.8, lineCap: .round, lineJoin: .round))
                .shadow(color: secondaryColor.opacity(0.95), radius: neonEnabled ? 6 : 3)
            }
        }
        .allowsHitTesting(false)
    }

    private func bottomCyberNotch(primaryColor: Color, secondaryColor: Color, pulse: Double) -> some View {
        VStack {
            Spacer()
            HStack(spacing: 4) {
                Rectangle()
                    .fill(primaryColor.opacity(0.55))
                    .frame(width: 14, height: 1.5)

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [primaryColor, Color.white.opacity(0.95), secondaryColor],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: isFullscreen ? 82 : 58, height: 3.5)
                    .shadow(color: primaryColor.opacity(0.85), radius: neonEnabled ? 5 : 2)
                    .shadow(color: secondaryColor.opacity(0.55 + 0.30 * pulse), radius: neonEnabled ? 7 : 3)

                Rectangle()
                    .fill(secondaryColor.opacity(0.55))
                    .frame(width: 14, height: 1.5)
            }
            .offset(y: 1)
        }
        .allowsHitTesting(false)
    }
}

/// Shared minimalist chamfered HUD icon button surface.
private struct GamingMiniHudIconSurface: View {
    let systemName: String
    let primaryColor: Color
    let secondaryColor: Color
    var activeAccent: Bool = false
    var isHovered: Bool = false

    var body: some View {
        ZStack {
            CyberBevelShape(cut: 5.5)
                .fill(Color(hex: 0x070814).opacity(isHovered ? 0.92 : 0.72))

            CyberBevelShape(cut: 5.5)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            activeAccent ? secondaryColor : primaryColor,
                            activeAccent ? primaryColor : secondaryColor
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: isHovered ? 1.5 : 1.1
                )

            Image(systemName: systemName)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.95))
                .shadow(color: primaryColor.opacity(0.85), radius: 3)
        }
        .frame(width: 26, height: 26)
        .shadow(color: (activeAccent ? secondaryColor : primaryColor).opacity(isHovered ? 0.75 : 0.42), radius: isHovered ? 7 : 4)
    }
}

/// Native camera device picker menu triggered directly by clicking the camera icon on the overlay.
private struct GamingCameraPickerMenu<MenuLabel: View>: View {
    let cameraDevices: [CameraDeviceInfo]
    let selectedCameraId: String
    let cameraActive: Bool
    let isSpanish: Bool
    let onSelectCamera: (String) -> Void
    let onStopCamera: (() -> Void)?
    let onRefreshCameras: (() -> Void)?
    @ViewBuilder let label: () -> MenuLabel

    var body: some View {
        Menu {
            if cameraDevices.isEmpty {
                Button {
                    onSelectCamera("")
                } label: {
                    Label(
                        isSpanish ? "Activar cámara del sistema" : "Activate System Camera",
                        systemImage: "video.fill"
                    )
                }
            } else {
                ForEach(cameraDevices) { dev in
                    let isSelected = cameraActive && (
                        selectedCameraId == dev.id || (selectedCameraId.isEmpty && dev.id == cameraDevices.first?.id)
                    )
                    Button {
                        onSelectCamera(dev.id)
                    } label: {
                        let baseTitle = dev.isContinuityCamera
                            ? dev.displayLabel
                            : "Mac · \(dev.name)"
                        Label(
                            isSelected ? "\(baseTitle) ✓" : baseTitle,
                            systemImage: dev.isContinuityCamera ? "iphone" : "laptopcomputer"
                        )
                    }
                }
            }

            Divider()

            if let onRefreshCameras {
                Button {
                    onRefreshCameras()
                } label: {
                    Label(
                        isSpanish ? "Actualizar cámaras" : "Refresh Cameras",
                        systemImage: "arrow.clockwise"
                    )
                }
            }

            if cameraActive, let onStopCamera {
                Button(role: .destructive) {
                    onStopCamera()
                } label: {
                    Label(
                        isSpanish ? "Detener cámara" : "Stop Camera",
                        systemImage: "video.slash"
                    )
                }
            }
        } label: {
            label()
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

/// Minimalist gaming chamfered HUD button for expanding/restoring the Split Mode camera.
private struct GamingCameraExpandButton: View {
    let isFullscreen: Bool
    let primaryColor: Color
    let secondaryColor: Color
    let isSpanish: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            GamingMiniHudIconSurface(
                systemName: isFullscreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                primaryColor: primaryColor,
                secondaryColor: secondaryColor,
                activeAccent: isFullscreen,
                isHovered: isHovered
            )
            .scaleEffect(isHovered ? 1.08 : 1.0)
            .animation(.easeOut(duration: 0.16), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
        .help(
            isFullscreen
                ? (isSpanish ? "Volver a Split Mode normal" : "Return to normal Split Mode")
                : (isSpanish ? "Expandir cámara (modo gaming)" : "Expand camera (gaming HUD layout)")
        )
        .accessibilityLabel(
            isFullscreen
                ? (isSpanish ? "Salir de cámara expandida" : "Exit expanded camera")
                : (isSpanish ? "Expandir cámara" : "Expand camera")
        )
    }
}
