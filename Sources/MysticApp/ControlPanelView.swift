import AppKit
import MysticCore
import MysticPlatform
import SwiftUI

struct ControlPanelView: View {
    @Bindable var store: MysticAppStore
    @Environment(\.openWindow) var openWindow

    @State private var selectedTab: ControlStudioTab = .tiktok
    @State private var didAutoOpenOverlay: Bool = false
    @State private var showEulerKey: Bool = false

    // Simulator & calibration state shared with ControlCalibrationSimulatorTabs
    @State var selectedSampleUrl: String = ""
    @State var simUsername: String = "@Fran_tardencilla"
    @State var simCategory: GiftCategory = .viewer
    @State var simGiftId: String = "rose"
    @State var simGiftQty: Int = 1
    @State var simBatchTier: String = "all_tiers"
    @State var simBatchCount: Int = 5
    @State var timerInput: String = "00:15"
    @State var countryInput: String = "Saludos desde Nicaragua!"

    var isEs: Bool { store.language == "es" }
    var selectedGiftOption: SimulatedGiftOption {
        SimulatedGiftOption.all.first { $0.id == simGiftId } ?? SimulatedGiftOption.all[0]
    }

    var body: some View {
        GeometryReader { proxy in
            let isNarrow = proxy.size.width < 780
            VStack(spacing: 0) {
                topbar(isNarrow: isNarrow)
                tabsBar

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        switch selectedTab {
                        case .tiktok:
                            tikTokTab(isNarrow: isNarrow)
                        case .calibration:
                            calibrationTab(isNarrow: isNarrow)
                        case .assets:
                            assetsAndAudioTab(isNarrow: isNarrow)
                        case .simulator:
                            simulatorTab(isNarrow: isNarrow)
                        case .battle:
                            BattleControlTabView(store: store, isNarrow: isNarrow)
                        case .livefx:
                            ControlLiveFxTabView(
                                store: store,
                                isNarrow: isNarrow,
                                openOverlayWindow: { openWindow(id: "overlay") }
                            )
                        case .monitor:
                            monitorTab(isNarrow: isNarrow)
                        case .plotter:
                            PlotterControlTabView(
                                store: store,
                                openPlotterWindow: { openWindow(id: "plotter") },
                                openOverlayWindow: { openWindow(id: "overlay") }
                            )
                        }
                    }
                    .padding(.horizontal, isNarrow ? 12 : 20)
                    .padding(.vertical, 18)
                    .frame(maxWidth: 1240)
                    .frame(maxWidth: .infinity)
                }
                .background(StudioColors.bodyBg)
            }
        }
        .background(StudioColors.bodyBg)
        .preferredColorScheme(.dark)
        .frame(minWidth: 440, idealWidth: 960, minHeight: 520, idealHeight: 740)
        .onAppear {
            if !didAutoOpenOverlay {
                didAutoOpenOverlay = true
                openWindow(id: "overlay")
            }
            if selectedSampleUrl.isEmpty, let first = store.samplePortraits.first {
                selectedSampleUrl = first.fileUrl.absoluteString
                simUsername = "@\(first.username)"
            }
        }
    }

    // MARK: - Top Header Bar

    private func topbar(isNarrow: Bool) -> some View {
        let titleBlock = VStack(alignment: .leading, spacing: 3) {
            Text("TIKTOK LIVE · PORTRAIT DRAWING STUDIO")
                .font(.system(size: 10, weight: .bold))
                .tracking(2.2)
                .foregroundStyle(StudioColors.goldKicker)

            HStack(spacing: 6) {
                Text("Mystic Live Scroll")
                    .font(.custom("Georgia", size: isNarrow ? 19 : 23).weight(.semibold))
                    .foregroundStyle(StudioColors.goldTitle)
                Text(isEs ? "Panel de Control" : "Control Panel")
                    .font(.custom("Georgia", size: isNarrow ? 19 : 23))
                    .foregroundStyle(Color(hex: 0xF3EAD4))
            }

            Text(
                isEs
                    ? "Conéctate a TikTok LIVE: los espectadores se dibujan en Blanco y Negro; los regalos a color."
                    : "Connect to TikTok LIVE on demand: viewer joins draw in B&W charcoal, gifts draw in color pencil."
            )
            .font(.system(size: 12))
            .foregroundStyle(StudioColors.textMuted)
        }

        let actionBlock = VStack(alignment: isNarrow ? .leading : .trailing, spacing: 8) {
            StudioWrapLayout(spacing: 8, lineSpacing: 6) {
                StudioBadgePill(
                    text: isEs ? "Motor Nativo: Listo" : "Engine: Ready",
                    dotColor: Color(hex: 0x67D45F),
                    borderColor: Color(hex: 0x4B7C4D),
                    fillColor: Color(hex: 0x162619),
                    textColor: Color(hex: 0xA9E0A0)
                )
                tikTokStatusPill
            }

            StudioWrapLayout(spacing: 8, lineSpacing: 6) {
                HStack(spacing: 2) {
                    langButton("EN", code: "en")
                    langButton("ES", code: "es")
                }
                .padding(2)
                .background(StudioColors.pillBg, in: Capsule())
                .overlay(Capsule().stroke(Color(hex: 0x3C384A), lineWidth: 1))

                Button(isEs ? "Ver overlay ↗" : "Show overlay ↗") {
                    openWindow(id: "overlay")
                }
                .buttonStyle(GhostStudioButtonStyle())

                Button("Plotter 3D ↗") {
                    store.activatePlotterOnOpen()
                    openWindow(id: "plotter")
                }
                .buttonStyle(SecondaryStudioButtonStyle(activeGlow: true))
            }
        }

        return Group {
            if isNarrow {
                VStack(alignment: .leading, spacing: 12) {
                    titleBlock
                    actionBlock
                }
            } else {
                HStack(alignment: .center, spacing: 16) {
                    titleBlock
                    Spacer()
                    actionBlock
                }
            }
        }
        .padding(.horizontal, isNarrow ? 14 : 22)
        .padding(.vertical, isNarrow ? 12 : 15)
        .background(
            LinearGradient(
                colors: [StudioColors.topbarTop, StudioColors.topbarBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(StudioColors.topbarBorder)
                .frame(height: 1)
        }
    }

    private func langButton(_ label: String, code: String) -> some View {
        let active = store.language == code
        return Button {
            store.language = code
        } label: {
            Text(label)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(active ? Color(hex: 0x1C1004) : Color(hex: 0xA9A295))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background {
                    if active {
                        Capsule().fill(
                            LinearGradient(colors: [StudioColors.amberStart, StudioColors.amberEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                    }
                }
        }
        .buttonStyle(.plain)
    }

    private var tikTokStatusPill: some View {
        let dot: Color
        let border: Color
        let fill: Color
        let text: Color
        let msg: String
        switch store.tikTokStatus.status {
        case .connected:
            dot = Color(hex: 0x67D45F); border = Color(hex: 0x4B7C4D); fill = Color(hex: 0x162619); text = Color(hex: 0xA9E0A0)
            msg = "TikTok: @\(store.tikTokStatus.username)"
        case .connecting:
            dot = Color(hex: 0xF0BE4A); border = Color(hex: 0x9E7D34); fill = Color(hex: 0x272013); text = Color(hex: 0xF2D282)
            msg = isEs ? "TikTok: conectando…" : "TikTok: connecting…"
        case .error:
            dot = Color(hex: 0xF05D5D); border = Color(hex: 0x8B3C3C); fill = Color(hex: 0x2B161A); text = Color(hex: 0xF4A4A4)
            msg = "TikTok: error"
        case .disconnected:
            dot = Color(hex: 0x7D798B); border = Color(hex: 0x3C384A); fill = StudioColors.pillBg; text = Color(hex: 0xCBC4B6)
            msg = isEs ? "TikTok: desconectado" : "TikTok: disconnected"
        }
        return StudioBadgePill(text: msg, dotColor: dot, borderColor: border, fillColor: fill, textColor: text)
    }

    // MARK: - Tab Navigation Bar

    private var tabsBar: some View {
        StudioWrapLayout(spacing: 8, lineSpacing: 8) {
            ForEach(ControlStudioTab.allCases) { tab in
                let isSelected = selectedTab == tab
                Button {
                    selectedTab = tab
                } label: {
                    HStack(spacing: 7) {
                        Text(tab.icon)
                            .font(.system(size: 14))
                        Text(tab.title(spanish: isEs))
                            .font(.system(size: 12.5, weight: .semibold))
                        if tab == .monitor && store.queueCount > 0 {
                            Text("\(store.queueCount)")
                                .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                                .foregroundStyle(Color(hex: 0x1C1004))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(StudioColors.amberStart, in: Capsule())
                        }
                    }
                    .foregroundStyle(isSelected ? Color(hex: 0xFDE68A) : Color(hex: 0xBFB7A8))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7.5)
                    .background(
                        Capsule()
                            .fill(
                                isSelected
                                    ? LinearGradient(colors: [Color(hex: 0xF59E0B).opacity(0.22), Color(hex: 0xD97706).opacity(0.12)], startPoint: .topLeading, endPoint: .bottomTrailing)
                                    : LinearGradient(colors: [Color(hex: 0x171826), Color(hex: 0x171826)], startPoint: .top, endPoint: .bottom)
                            )
                    )
                    .overlay(
                        Capsule()
                            .stroke(isSelected ? Color(hex: 0xD99B26) : Color(hex: 0x322D42), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(StudioColors.tabBarBg.opacity(0.95))
        .overlay(alignment: .bottom) {
            Rectangle().fill(StudioColors.tabBorder).frame(height: 1)
        }
    }

    // MARK: - TAB 1: TikTok & Live

    private func tikTokTab(isNarrow: Bool) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            StudioCard(
                accentBorder: StudioColors.tiktokCardBorder,
                backgroundGradient: LinearGradient(
                    colors: [StudioColors.tiktokCardTop, StudioColors.tiktokCardBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
            ) {
                HStack {
                    StudioEyebrowTitle(eyebrow: "1 · TIKTOK LIVE", title: "TikTok LIVE Connector")
                    Spacer()
                    if let room = store.tikTokStatus.roomId, !room.isEmpty {
                        StudioBadgePill(text: "Room \(room)", borderColor: Color(hex: 0x486B45), fillColor: Color(hex: 0x212B1F), textColor: Color(hex: 0xB4E2A8))
                    }
                }

                Text(store.tikTokStatus.message)
                    .font(.system(size: 13))
                    .foregroundStyle(Color(hex: 0xDDD4C3))

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(isEs ? "CUENTAS GUARDADAS" : "SAVED ACCOUNTS")
                            .font(.system(size: 11, weight: .bold))
                            .tracking(1.0)
                            .foregroundStyle(Color(hex: 0xB7AA93))
                        Spacer()
                        Button(isEs ? "+ Nueva" : "+ New") {
                            store.profileUsernameInput = ""
                            store.profileApiKeyInput = ""
                        }
                        .buttonStyle(SecondaryStudioButtonStyle())
                    }

                    if store.profiles.isEmpty {
                        Text(isEs ? "No hay cuentas guardadas aún." : "No saved accounts yet. Enter @username and click Connect or Save.")
                            .font(.system(size: 12))
                            .foregroundStyle(Color(hex: 0x8F8676))
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(store.profiles) { profile in
                                    let isActive = profile.username == store.activeProfileName
                                    HStack(spacing: 6) {
                                        Button {
                                            store.selectProfile(profile.username)
                                        } label: {
                                            HStack(spacing: 6) {
                                                Text("@\(profile.username)")
                                                    .font(.system(size: 12, weight: .bold))
                                                    .foregroundStyle(Color(hex: 0xF3E4C3))
                                                Text(profile.eulerApiKey.isEmpty ? "no key" : "key")
                                                    .font(.system(size: 10, design: .monospaced))
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 1)
                                                    .background(Color(hex: 0xD6B267).opacity(0.14), in: Capsule())
                                                    .foregroundStyle(Color(hex: 0xDFC07C))
                                            }
                                        }
                                        .buttonStyle(.plain)

                                        Button("×") {
                                            store.deleteProfile(profile.username)
                                        }
                                        .buttonStyle(.plain)
                                        .foregroundStyle(Color(hex: 0x9F9482))
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(isActive ? Color(hex: 0x2A241B) : Color(hex: 0x181927), in: Capsule())
                                    .overlay(Capsule().stroke(isActive ? Color(hex: 0xD6B267) : Color(hex: 0x3C3649), lineWidth: 1))
                                }
                            }
                        }
                    }
                }
                .padding(12)
                .background(StudioColors.inputBg, in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(StudioColors.inputBorder, lineWidth: 1))

                HStack(alignment: .bottom, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(isEs ? "TikTok @usuario" : "TikTok @username")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(StudioColors.textPrimary)
                        TextField("@username", text: $store.profileUsernameInput)
                            .textFieldStyle(StudioTextFieldStyle())
                    }

                    Button(isEs ? "Conectar" : "Connect") {
                        store.saveProfileAndConnect()
                    }
                    .buttonStyle(PrimaryGoldButtonStyle())

                    Button(isEs ? "Desconectar" : "Disconnect") {
                        store.disconnectTikTok()
                    }
                    .buttonStyle(SecondaryStudioButtonStyle())
                    .disabled(!store.tikTokStatus.connected && store.tikTokStatus.status != .connecting)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(isEs ? "EulerStream API key (opcional)" : "EulerStream API key (optional)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(StudioColors.textPrimary)
                    HStack(spacing: 8) {
                        Group {
                            if showEulerKey {
                                TextField("Enter EulerStream API key", text: $store.profileApiKeyInput)
                            } else {
                                SecureField("Enter EulerStream API key (or leave blank)", text: $store.profileApiKeyInput)
                            }
                        }
                        .textFieldStyle(StudioTextFieldStyle())

                        Button(showEulerKey ? (isEs ? "Ocultar" : "Hide") : (isEs ? "Mostrar" : "Show")) {
                            showEulerKey.toggle()
                        }
                        .buttonStyle(SecondaryStudioButtonStyle())

                        Button(isEs ? "Guardar" : "Save") {
                            let clean = TikTokAccountProfile.normalizeUsername(store.profileUsernameInput)
                            guard !clean.isEmpty else { return }
                            store.profilesStore.upsertProfile(username: clean, eulerApiKey: store.profileApiKeyInput, setActive: true)
                            store.selectProfile(clean)
                        }
                        .buttonStyle(SecondaryStudioButtonStyle())
                    }
                }

                Text(
                    isEs
                        ? "TikTok inicia desconectado. Entradas se dibujan en Blanco y Negro; regalos a color."
                        : "TikTok stays disconnected on startup. Joins draw in B&W; gifts draw in Color."
                )
                .font(.system(size: 12))
                .foregroundStyle(StudioColors.textMuted)
            }

            StudioCard {
                StudioWrapLayout(spacing: 12, lineSpacing: 8) {
                    Text(store.countdownText)
                        .font(.system(size: 22, weight: .bold, design: .monospaced))
                        .foregroundStyle(store.isPaused ? .orange : StudioColors.goldHeading)

                    Button(store.isPaused ? (isEs ? "Reanudar" : "Resume") : (isEs ? "Pausar Live" : "Pause Live")) {
                        store.togglePause()
                    }
                    .buttonStyle(SecondaryStudioButtonStyle())

                    Toggle(isEs ? "Modo Guerra" : "War Mode", isOn: Binding(
                        get: { store.battleModeActive },
                        set: { store.setBattleMode($0) }
                    ))
                    .toggleStyle(.switch)

                    Picker("Layout", selection: Binding(
                        get: { store.layoutMode },
                        set: { store.setLayoutMode($0) }
                    )) {
                        Text("Standard").tag(LayoutMode.standard)
                        Text("Split").tag(LayoutMode.split)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 150)
                    .disabled(store.battleModeActive)

                    Button(
                        store.language == "es"
                            ? (store.neonThemeEnabled ? "Modo Gaming: On" : "Modo Gaming: Off")
                            : (store.neonThemeEnabled ? "Gaming Mode: On" : "Gaming Mode: Off")
                    ) {
                        store.setNeonTheme(!store.neonThemeEnabled)
                    }
                    .buttonStyle(SecondaryStudioButtonStyle(activeGlow: store.neonThemeEnabled))
                }
            }
        }
        .frame(maxWidth: 760)
        .frame(maxWidth: .infinity)
    }

    // MARK: - TAB 6: Live Data & Feed

    private func monitorTab(isNarrow: Bool) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            StudioCard {
                HStack {
                    StudioEyebrowTitle(eyebrow: "LIVE PLAYBACK", title: "Drawing Controls")
                    Spacer()
                    StudioBadgePill(text: "Queue: \(store.queueCount)", borderColor: Color(hex: 0x8A6A2E), fillColor: Color(hex: 0x282012), textColor: Color(hex: 0xF4CF7A))
                }

                HStack(spacing: 10) {
                    Circle()
                        .fill(store.isPaused ? Color.orange : Color(hex: 0x67D45F))
                        .frame(width: 9, height: 9)
                    Text(store.statusText)
                        .font(.system(size: 13))
                        .foregroundStyle(StudioColors.textPrimary)
                    Spacer()
                    Button(store.isPaused ? "Resume live" : "Pause live") { store.togglePause() }
                        .buttonStyle(SecondaryStudioButtonStyle())
                    Button("Clear queue") { store.clearQueue() }
                        .buttonStyle(GhostStudioButtonStyle())
                }

                Divider().overlay(Color.white.opacity(0.08))

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(isEs ? "Banner Superior (Sin Gifters)" : "Top Podium Banner (No Gifters Yet)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(StudioColors.textPrimary)
                        Spacer()
                        Button(isEs ? "Ocultar" : "Clear") {
                            store.podiumEmptyBannerText = ""
                        }
                        .buttonStyle(GhostStudioButtonStyle())
                        Button(isEs ? "Restablecer" : "Reset") {
                            store.podiumEmptyBannerText = "🎁 ENVÍA UN REGALO PARA APARECER EN EL PODIO · ¡TU RETRATO A COLOR EN VIVO!"
                            store.podiumBannerLayout = .defaultConfig
                        }
                        .buttonStyle(SecondaryStudioButtonStyle())
                    }
                    TextField(
                        isEs ? "Texto del banner futurista (déjalo vacío para ocultarlo)…" : "Futuristic marquee banner text (leave empty to hide)…",
                        text: $store.podiumEmptyBannerText
                    )
                    .textFieldStyle(StudioTextFieldStyle())

                    HStack(spacing: 14) {
                        bannerSlider(
                            title: isEs ? "Posición X" : "X",
                            valueText: "\(Int(store.podiumBannerLayout.xPct.rounded()))%",
                            value: $store.podiumBannerLayout.xPct,
                            range: 10...90,
                            step: 0.5
                        )
                        bannerSlider(
                            title: isEs ? "Posición Y" : "Y",
                            valueText: "\(Int(store.podiumBannerLayout.yPct.rounded()))%",
                            value: $store.podiumBannerLayout.yPct,
                            range: 2...92,
                            step: 0.5
                        )
                    }
                    HStack(spacing: 14) {
                        bannerSlider(
                            title: isEs ? "Ancho" : "Width",
                            valueText: "\(Int(store.podiumBannerLayout.widthPct.rounded()))%",
                            value: $store.podiumBannerLayout.widthPct,
                            range: 35...100,
                            step: 1.0
                        )
                        bannerSlider(
                            title: isEs ? "Alto" : "Height",
                            valueText: "\(Int(store.podiumBannerLayout.heightPt.rounded()))pt",
                            value: $store.podiumBannerLayout.heightPt,
                            range: 24...90,
                            step: 1.0
                        )
                    }
                }
            }

            let joinsCard = StudioCard {
                HStack {
                    StudioEyebrowTitle(eyebrow: "4 · LIVE DATA", title: "Joins & Gifters")
                    Spacer()
                    Button("Reset data") { store.resetAllLiveData() }
                        .buttonStyle(DangerStudioButtonStyle())
                }

                HStack(spacing: 12) {
                    statBox("\(store.totalViewersSeen)", label: "viewers seen")
                    statBox("\(store.recentJoins.count)", label: "recent joins")
                    statBox("\(store.recentGifters.count)", label: "gifters")
                }

                Text("Recent Joins (B&W)").font(.custom("Georgia", size: 14)).foregroundStyle(Color(hex: 0xD5B875))
                miniList(store.recentJoins, empty: "No joins yet.")

                Text("Top Gifters (Color)").font(.custom("Georgia", size: 14)).foregroundStyle(Color(hex: 0xD5B875))
                miniList(store.recentGifters, empty: "No gifts yet.")
            }

            let feedCard = StudioCard {
                StudioEyebrowTitle(eyebrow: "5 · EVENT MONITOR", title: "Live Event Feed")
                if store.eventFeed.isEmpty {
                    Text("No events yet.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(StudioColors.textMuted)
                        .frame(maxWidth: .infinity, minHeight: 240, alignment: .center)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 6) {
                            ForEach(store.eventFeed.prefix(40)) { item in
                                Text(item.message)
                                    .font(.system(size: 12))
                                    .foregroundStyle(StudioColors.textPrimary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(StudioColors.inputBg, in: RoundedRectangle(cornerRadius: 7))
                            }
                        }
                    }
                    .frame(height: 260)
                }
            }

            if isNarrow {
                VStack(alignment: .leading, spacing: 18) {
                    joinsCard
                    feedCard
                }
            } else {
                HStack(alignment: .top, spacing: 18) {
                    joinsCard
                    feedCard
                }
            }
        }
    }

    private func statBox(_ value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .monospaced))
                .foregroundStyle(StudioColors.goldHeading)
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(StudioColors.textMuted)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(StudioColors.inputBg, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(StudioColors.inputBorder, lineWidth: 1))
    }

    private func miniList(_ items: [String], empty: String) -> some View {
        Group {
            if items.isEmpty {
                Text(empty)
                    .font(.system(size: 12))
                    .foregroundStyle(StudioColors.textMuted)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(StudioColors.inputBg, in: RoundedRectangle(cornerRadius: 8))
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(items, id: \.self) { row in
                            Text(row)
                                .font(.system(size: 12))
                                .foregroundStyle(StudioColors.textPrimary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                    .padding(6)
                }
                .frame(height: 92)
                .background(StudioColors.inputBg, in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    private func bannerSlider(
        title: String,
        valueText: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(title).font(.system(size: 11)).foregroundStyle(StudioColors.textMuted)
                Spacer()
                Text(valueText).font(.system(size: 11, weight: .bold, design: .monospaced)).foregroundStyle(StudioColors.goldHeading)
            }
            Slider(value: value, in: range, step: step)
                .tint(StudioColors.amberStart)
        }
    }

    func labeledSlider(_ title: String, valueText: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(title).font(.system(size: 11.5)).foregroundStyle(StudioColors.textPrimary)
                Spacer()
                Text(valueText).font(.system(size: 11, weight: .bold)).foregroundStyle(StudioColors.goldHeading)
            }
            Slider(value: value, in: range).tint(StudioColors.amberStart)
        }
    }

    func pickImageFile() -> URL? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        return panel.runModal() == .OK ? panel.url : nil
    }
}
