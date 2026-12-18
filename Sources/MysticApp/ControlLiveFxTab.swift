import MysticCore
import MysticPlatform
import SwiftUI

struct ControlLiveFxTabView: View {
    @Bindable var store: MysticAppStore
    var isNarrow: Bool
    var openOverlayWindow: () -> Void

    private var isEs: Bool { store.language == "es" }

    var body: some View {
        let controlsCard = StudioCard {
            HStack(alignment: .top) {
                StudioEyebrowTitle(
                    eyebrow: isEs ? "CÁMARA Y EFECTOS EN VIVO" : "LIVEFX CAMERA & FX",
                    title: isEs ? "Fuente de Cámara (Split Mode)" : "Camera Source (Split Mode)"
                )
                Spacer()
                StudioBadgePill(
                    text: store.cameraActive
                        ? (isEs ? "Cámara Activa" : "Camera Live")
                        : (isEs ? "En Espera" : "Standby"),
                    dotColor: store.cameraActive ? Color(hex: 0x67D45F) : Color(hex: 0x7D798B),
                    borderColor: store.cameraActive ? Color(hex: 0x4B7C4D) : Color(hex: 0x3C384A),
                    fillColor: store.cameraActive ? Color(hex: 0x162619) : StudioColors.pillBg,
                    textColor: store.cameraActive ? Color(hex: 0xA9E0A0) : Color(hex: 0xCBC4B6)
                )
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(isEs ? "Seleccionar Cámara" : "Camera Input")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(StudioColors.textPrimary)
                    Spacer()
                    Button(isEs ? "Actualizar" : "Refresh") {
                        store.refreshCameraDevices()
                    }
                    .buttonStyle(GhostStudioButtonStyle())
                }

                Picker(
                    isEs ? "Cámara" : "Camera",
                    selection: Binding(
                        get: { store.selectedCameraId },
                        set: { store.selectCameraDevice($0) }
                    )
                ) {
                    Text(isEs ? "Cámara predeterminada del sistema" : "System default camera").tag("")
                    if !store.selectedCameraId.isEmpty,
                       !store.cameraDevices.contains(where: { $0.id == store.selectedCameraId }) {
                        Text(isEs ? "Cámara guardada (no conectada)" : "Previously selected camera (not detected)")
                            .tag(store.selectedCameraId)
                    }
                    ForEach(store.cameraDevices) { device in
                        Text(device.displayLabel).tag(device.id)
                    }
                }
                .labelsHidden()
            }

            HStack(spacing: 10) {
                Button(store.cameraActive ? (isEs ? "Detener Cámara" : "Stop Camera") : (isEs ? "Activar Cámara" : "Start Camera")) {
                    if store.cameraActive {
                        store.stopCamera(userInitiated: true)
                    } else {
                        store.startCamera(userInitiated: true)
                    }
                }
                .buttonStyle(PrimaryGoldButtonStyle(fullWidth: true))

                Button(store.cameraMirrored ? (isEs ? "Espejo: Activado" : "Mirror: On") : (isEs ? "Espejo: Apagado" : "Mirror: Off")) {
                    store.cameraMirrored.toggle()
                }
                .buttonStyle(SecondaryStudioButtonStyle(activeGlow: store.cameraMirrored))

                Button(store.cameraFocusLocked ? (isEs ? "Enfoque: Fijo" : "Focus: Locked") : (isEs ? "Enfoque: Auto" : "Focus: Auto")) {
                    store.cameraFocusLocked.toggle()
                }
                .buttonStyle(SecondaryStudioButtonStyle(activeGlow: store.cameraFocusLocked))
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(isEs ? "Zoom de Encuadre" : "Camera Framing Zoom")
                        .font(.system(size: 11.5))
                        .foregroundStyle(StudioColors.textPrimary)
                    Spacer()
                    Text("\(Int((store.cameraZoom * 100).rounded()))%")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(StudioColors.goldHeading)
                }
                Slider(value: $store.cameraZoom, in: 0.5...1.5, step: 0.05)
                    .tint(StudioColors.amberStart)
            }

            Divider().overlay(Color.white.opacity(0.08))

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(isEs ? "Filtro Gaming (Calidad Cámara)" : "Gaming Look Filter")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(StudioColors.textPrimary)
                    Spacer()
                    Text(store.cameraFilterPreset.title(spanish: isEs))
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(hex: 0x22E5FF))
                }

                StudioWrapLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(CameraFilterPreset.allCases) { preset in
                        Button(preset.title(spanish: isEs)) {
                            store.cameraFilterPreset = preset
                        }
                        .buttonStyle(SecondaryStudioButtonStyle(activeGlow: store.cameraFilterPreset == preset))
                    }
                }

                if store.cameraFilterPreset != .natural {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(isEs ? "Intensidad y Claridad" : "Filter Clarity & Pop")
                                .font(.system(size: 11))
                                .foregroundStyle(StudioColors.textMuted)
                            Spacer()
                            Text("\(Int((store.cameraFilterIntensity * 100).rounded()))%")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(StudioColors.goldHeading)
                        }
                        Slider(value: $store.cameraFilterIntensity, in: 0.2...1.5, step: 0.05)
                            .tint(Color(hex: 0x22E5FF))
                    }
                }
            }

            Text(store.cameraStatusText)
                .font(.system(size: 11.5))
                .foregroundStyle(StudioColors.textMuted)

        }

        let previewCard = StudioCard {
            HStack {
                StudioEyebrowTitle(
                    eyebrow: isEs ? "MONITOR SPLIT MODE" : "SPLIT MODE MONITOR",
                    title: isEs ? "Vista Previa de Cámara" : "Live Camera Preview"
                )
                Spacer()
                Button(store.layoutMode == .split ? (isEs ? "Split Mode: Activo" : "Split Mode: On") : (isEs ? "Activar Split Mode" : "Switch to Split Mode")) {
                    openOverlayWindow()
                    store.setBattleMode(false)
                    store.setLayoutMode(.split)
                }
                .buttonStyle(SecondaryStudioButtonStyle(activeGlow: store.layoutMode == .split && !store.battleModeActive))
            }

            GamingCameraFrameView(
                cameraActive: store.cameraActive,
                neonEnabled: store.neonThemeEnabled,
                isSpanish: isEs,
                statusText: isEs ? "Presiona Activar Cámara para previsualizar" : "Click Start Camera to preview",
                showHudBadge: true,
                videoAspectRatio: store.cameraVideoAspectRatio,
                cameraZoom: store.cameraZoom
            ) {
                CameraPreviewView(
                    session: store.cameraCaptureSession,
                    frameBufferBox: store.cameraFrameBufferBox,
                    filterPreset: store.cameraFilterPreset,
                    filterIntensity: store.cameraFilterIntensity,
                    zoom: store.cameraZoom,
                    mirrored: store.cameraMirrored,
                    preferredFPS: 15
                )
            }
            .frame(height: 260)
        }

        let rankingHudCard = StudioCard {
            HStack(alignment: .top) {
                StudioEyebrowTitle(
                    eyebrow: isEs ? "RANKING EN CÁMARA EXPANDIDA" : "EXPANDED CAMERA RANKING HUD",
                    title: isEs ? "Posición, Tamaño y Opacidad" : "Position, Size & Opacity"
                )
                Spacer()
                Button(
                    store.fullscreenRankingHud.visible
                        ? (isEs ? "Mostrar: Sí" : "Visible: On")
                        : (isEs ? "Mostrar: No" : "Visible: Off")
                ) {
                    store.fullscreenRankingHud.visible.toggle()
                }
                .buttonStyle(SecondaryStudioButtonStyle(activeGlow: store.fullscreenRankingHud.visible))
            }

            HStack(spacing: 8) {
                Button(
                    store.fullscreenRankingDragMode
                        ? (isEs ? "Modo Arrastre: Activo" : "Drag Mode: On")
                        : (isEs ? "Modo Arrastre: Apagado" : "Drag Mode: Off")
                ) {
                    store.fullscreenRankingDragMode.toggle()
                }
                .buttonStyle(SecondaryStudioButtonStyle(activeGlow: store.fullscreenRankingDragMode))
                .disabled(!store.fullscreenRankingHud.visible)

                Button(isEs ? "Restablecer" : "Reset") {
                    store.fullscreenRankingHud = .defaultConfig
                }
                .buttonStyle(GhostStudioButtonStyle())
            }

            VStack(spacing: 8) {
                hudSliderRow(
                    title: isEs ? "Posición X" : "Position X",
                    valueText: "\(Int(store.fullscreenRankingHud.xPct.rounded()))%",
                    value: $store.fullscreenRankingHud.xPct,
                    range: 10...92,
                    step: 0.5
                )
                hudSliderRow(
                    title: isEs ? "Posición Y" : "Position Y",
                    valueText: "\(Int(store.fullscreenRankingHud.yPct.rounded()))%",
                    value: $store.fullscreenRankingHud.yPct,
                    range: 15...85,
                    step: 0.5
                )
                hudSliderRow(
                    title: isEs ? "Ancho" : "Width",
                    valueText: "\(Int(store.fullscreenRankingHud.widthPct.rounded()))%\(store.fullscreenRankingHud.usesWideSplitLayout ? " · 2 Col" : "")",
                    value: $store.fullscreenRankingHud.widthPct,
                    range: 24...96,
                    step: 1.0
                )
                hudSliderRow(
                    title: isEs ? "Alto" : "Height",
                    valueText: "\(Int(store.fullscreenRankingHud.heightPct.rounded()))%",
                    value: $store.fullscreenRankingHud.heightPct,
                    range: 28...74,
                    step: 1.0
                )
                hudSliderRow(
                    title: isEs ? "Opacidad" : "Opacity",
                    valueText: "\(Int((store.fullscreenRankingHud.opacity * 100).rounded()))%",
                    value: $store.fullscreenRankingHud.opacity,
                    range: 0.15...1.0,
                    step: 0.05
                )
            }
            .disabled(!store.fullscreenRankingHud.visible)
            .opacity(store.fullscreenRankingHud.visible ? 1.0 : 0.45)

            Text(
                isEs
                    ? "Los ajustes se guardan automáticamente para la próxima sesión. Activa Modo Arrastre para moverlo directo en el overlay."
                    : "Settings are saved automatically for your next session. Enable Drag Mode to move it directly on the overlay."
            )
            .font(.system(size: 11))
            .foregroundStyle(StudioColors.textMuted)
        }

        let canvasHudCard = StudioCard {
            HStack(alignment: .top) {
                StudioEyebrowTitle(
                    eyebrow: isEs ? "CANVAS / PAPEL EN CÁMARA EXPANDIDA" : "EXPANDED CAMERA CANVAS HUD",
                    title: isEs ? "Posición, Tamaño y Opacidad del Papel" : "Canvas Position, Size & Opacity"
                )
                Spacer()
                Button(
                    store.fullscreenCanvasHud.visible
                        ? (isEs ? "Mostrar: Sí" : "Visible: On")
                        : (isEs ? "Mostrar: No" : "Visible: Off")
                ) {
                    store.fullscreenCanvasHud.visible.toggle()
                }
                .buttonStyle(SecondaryStudioButtonStyle(activeGlow: store.fullscreenCanvasHud.visible))
            }

            HStack(spacing: 8) {
                Button(
                    store.fullscreenCanvasDragMode
                        ? (isEs ? "Modo Arrastre: Activo" : "Drag Mode: On")
                        : (isEs ? "Modo Arrastre: Apagado" : "Drag Mode: Off")
                ) {
                    store.fullscreenCanvasDragMode.toggle()
                }
                .buttonStyle(SecondaryStudioButtonStyle(activeGlow: store.fullscreenCanvasDragMode))
                .disabled(!store.fullscreenCanvasHud.visible)

                Button(isEs ? "Restablecer" : "Reset") {
                    store.fullscreenCanvasHud = .defaultConfig
                }
                .buttonStyle(GhostStudioButtonStyle())
            }

            VStack(spacing: 8) {
                hudSliderRow(
                    title: isEs ? "Posición X" : "Position X",
                    valueText: "\(Int(store.fullscreenCanvasHud.xPct.rounded()))%",
                    value: $store.fullscreenCanvasHud.xPct,
                    range: 12...88,
                    step: 0.5
                )
                hudSliderRow(
                    title: isEs ? "Posición Y" : "Position Y",
                    valueText: "\(Int(store.fullscreenCanvasHud.yPct.rounded()))%",
                    value: $store.fullscreenCanvasHud.yPct,
                    range: 18...85,
                    step: 0.5
                )
                hudSliderRow(
                    title: isEs ? "Ancho" : "Width",
                    valueText: "\(Int(store.fullscreenCanvasHud.widthPct.rounded()))%",
                    value: $store.fullscreenCanvasHud.widthPct,
                    range: 24...65,
                    step: 1.0
                )
                hudSliderRow(
                    title: isEs ? "Alto" : "Height",
                    valueText: "\(Int(store.fullscreenCanvasHud.heightPct.rounded()))%",
                    value: $store.fullscreenCanvasHud.heightPct,
                    range: 24...62,
                    step: 1.0
                )
                hudSliderRow(
                    title: isEs ? "Opacidad" : "Opacity",
                    valueText: "\(Int((store.fullscreenCanvasHud.opacity * 100).rounded()))%",
                    value: $store.fullscreenCanvasHud.opacity,
                    range: 0.25...1.0,
                    step: 0.05
                )
            }
            .disabled(!store.fullscreenCanvasHud.visible)
            .opacity(store.fullscreenCanvasHud.visible ? 1.0 : 0.45)

            Text(
                isEs
                    ? "Se guarda automáticamente. El juego y el reloj continúan activos mientras dibujas sobre el video."
                    : "Saved automatically. Game and countdown keep running while drawing over the expanded camera."
            )
            .font(.system(size: 11))
            .foregroundStyle(StudioColors.textMuted)
        }

        let rightColumn = VStack(alignment: .leading, spacing: 18) {
            previewCard
            rankingHudCard
            canvasHudCard
        }

        return Group {
            if isNarrow {
                VStack(alignment: .leading, spacing: 18) {
                    controlsCard
                    rightColumn
                }
            } else {
                HStack(alignment: .top, spacing: 18) {
                    controlsCard
                    rightColumn
                }
            }
        }
        .onAppear {
            store.refreshCameraDevices()
            store.setLiveFxTabPreviewVisible(true)
        }
        .onDisappear {
            store.setLiveFxTabPreviewVisible(false)
        }
    }

    private func hudSliderRow(
        title: String,
        valueText: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                    .font(.system(size: 11))
                    .foregroundStyle(StudioColors.textPrimary)
                Spacer()
                Text(valueText)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color(hex: 0x22E5FF))
            }
            Slider(value: value, in: range, step: step)
                .tint(Color(hex: 0x22E5FF))
        }
    }
}
