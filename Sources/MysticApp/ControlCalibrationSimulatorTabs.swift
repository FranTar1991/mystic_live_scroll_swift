import AppKit
import MysticCore
import MysticPlatform
import SwiftUI

extension ControlPanelView {
    // MARK: - TAB 2: Calibration

    func calibrationTab(isNarrow: Bool) -> some View {
        let handCard = StudioCard {
            StudioEyebrowTitle(eyebrow: "HAND POSITIONING", title: "Drawing & Signature Hand")

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    labeledSlider("Drawing Speed", valueText: String(format: "%.2fx", store.speedMultiplier), value: $store.speedMultiplier, range: 0.4...3.0)
                    labeledSlider("Sound Volume", valueText: "\(Int(store.masterVolume * 100))%", value: $store.masterVolume, range: 0...1)
                    labeledSlider("Ranking Carousel Speed", valueText: String(format: "%.1fx", store.carouselSpeedMultiplier), value: $store.carouselSpeedMultiplier, range: 0.4...4.0)
                }
                Button(store.soundEnabled ? "ASMR: On" : "ASMR: Off") {
                    store.soundEnabled.toggle()
                }
                .buttonStyle(SecondaryStudioButtonStyle(activeGlow: store.soundEnabled))
            }

            Divider().overlay(Color.white.opacity(0.08))

            HStack {
                Text("Drawing hand position").font(.system(size: 13, weight: .semibold)).foregroundStyle(StudioColors.textPrimary)
                Spacer()
                Button("Reset") {
                    store.handOffsetX = 0; store.handOffsetY = 0; store.handScalePct = 100; store.handRotateDeg = 0
                }
                .buttonStyle(GhostStudioButtonStyle())
            }
            HStack(spacing: 12) {
                labeledSlider("Move X", valueText: "\(Int(store.handOffsetX))px", value: $store.handOffsetX, range: -250...250)
                labeledSlider("Move Y", valueText: "\(Int(store.handOffsetY))px", value: $store.handOffsetY, range: -250...250)
            }
            HStack(spacing: 12) {
                labeledSlider("Size", valueText: "\(Int(store.handScalePct))%", value: $store.handScalePct, range: 40...160)
                labeledSlider("Rotate", valueText: "\(Int(store.handRotateDeg))°", value: $store.handRotateDeg, range: -60...60)
            }

            Divider().overlay(Color.white.opacity(0.08))

            HStack {
                Text("Writing name hand position").font(.system(size: 13, weight: .semibold)).foregroundStyle(StudioColors.goldHeading)
                Spacer()
                Button("Reset") {
                    store.nameHandOffsetX = 0; store.nameHandOffsetY = 0; store.nameHandScalePct = 100; store.nameHandRotateDeg = 0
                }
                .buttonStyle(GhostStudioButtonStyle())
            }
            HStack(spacing: 12) {
                labeledSlider("Name X", valueText: "\(Int(store.nameHandOffsetX))px", value: $store.nameHandOffsetX, range: -250...250)
                labeledSlider("Name Y", valueText: "\(Int(store.nameHandOffsetY))px", value: $store.nameHandOffsetY, range: -250...250)
            }
            HStack(spacing: 12) {
                labeledSlider("Name size", valueText: "\(Int(store.nameHandScalePct))%", value: $store.nameHandScalePct, range: 40...160)
                labeledSlider("Name rotate", valueText: "\(Int(store.nameHandRotateDeg))°", value: $store.nameHandRotateDeg, range: -60...60)
            }
        }

        let rightCol = VStack(spacing: 18) {
            StudioCard {
                let editingVip = store.captionEditTargetVip || store.vipSpotlightActive || store.battleRewardShowcaseActive
                HStack(alignment: .top) {
                    StudioEyebrowTitle(eyebrow: "BANNER OVERLAY", title: "Shout-Out Caption Box")
                    Spacer()
                    Button(store.captionEditMode ? "Drag Mode: On" : "Drag Mode: Off") {
                        store.captionEditMode.toggle()
                    }
                    .buttonStyle(SecondaryStudioButtonStyle(activeGlow: store.captionEditMode))
                    Button("Reset") {
                        if editingVip {
                            store.vipCaptionBox = .defaultVip
                        } else {
                            store.captionBox = .defaultNormal
                        }
                    }
                    .buttonStyle(GhostStudioButtonStyle())
                }

                HStack(spacing: 8) {
                    Button("Normal") { store.captionEditTargetVip = false }
                        .buttonStyle(SecondaryStudioButtonStyle(activeGlow: !editingVip))
                    Button("VIP Fullscreen") { store.captionEditTargetVip = true }
                        .buttonStyle(SecondaryStudioButtonStyle(activeGlow: editingVip))
                }

                let boxBinding = Binding<CaptionBoxLayout>(
                    get: { editingVip ? store.vipCaptionBox : store.captionBox },
                    set: { next in
                        if editingVip {
                            store.vipCaptionBox = next
                        } else {
                            store.captionBox = next
                        }
                    }
                )

                HStack(spacing: 12) {
                    labeledSlider("Caption X", valueText: "\(Int(boxBinding.wrappedValue.xPct))%", value: boxBinding.xPct, range: 0...95)
                    labeledSlider("Caption Y", valueText: "\(Int(boxBinding.wrappedValue.yPct))%", value: boxBinding.yPct, range: 0...95)
                }
                HStack(spacing: 12) {
                    labeledSlider("Caption width", valueText: "\(Int(boxBinding.wrappedValue.widthPct))%", value: boxBinding.widthPct, range: 28...96)
                    labeledSlider("Caption scale", valueText: "\(Int(boxBinding.wrappedValue.scalePct))%", value: boxBinding.scalePct, range: 60...160)
                }
                Text("Turn on Drag Mode to preview and drag the shout-out banner directly on the 9:16 Overlay window.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(StudioColors.textMuted)
            }

            StudioCard {
                StudioEyebrowTitle(eyebrow: "QUEUE & TIMER", title: "Queue & Stage Controls")
                Text("Adjust round timer, split layout, or clear pending queue from one place.")
                    .font(.system(size: 12))
                    .foregroundStyle(StudioColors.textMuted)
                HStack(spacing: 8) {
                    TextField("00:15", text: $timerInput)
                        .textFieldStyle(StudioTextFieldStyle())
                        .frame(width: 90)
                    Button("Set Timer") {
                        store.applyTimerInput(timerInput)
                    }
                    .buttonStyle(SecondaryStudioButtonStyle())
                    Button("Clear Queue (\(store.queueCount))") {
                        store.clearQueue()
                    }
                    .buttonStyle(GhostStudioButtonStyle())
                    .disabled(store.queueCount == 0)
                }
            }
        }

        return Group {
            if isNarrow {
                VStack(alignment: .leading, spacing: 18) {
                    handCard
                    rightCol
                }
            } else {
                HStack(alignment: .top, spacing: 18) {
                    handCard
                    rightCol
                }
            }
        }
    }

    // MARK: - TAB 3: Assets & Audio

    func assetsAndAudioTab(isNarrow: Bool) -> some View {
        let visualsCard = StudioCard {
            let isEs = store.language == "es"
            HStack(alignment: .top) {
                StudioEyebrowTitle(eyebrow: isEs ? "VISUALES DEL ESCENARIO" : "WORKSPACE VISUALS", title: isEs ? "Fondo y Mano Artística" : "Background & Artist Hand")
                Spacer()
                Button(
                    isEs
                        ? (store.neonThemeEnabled ? "Modo Gaming: Activo" : "Modo Gaming: Apagado")
                        : (store.neonThemeEnabled ? "Gaming Mode: On" : "Gaming Mode: Off")
                ) {
                    store.setNeonTheme(!store.neonThemeEnabled)
                }
                .buttonStyle(SecondaryStudioButtonStyle(activeGlow: store.neonThemeEnabled))
            }

            Text(
                isEs
                    ? "Escenario gamer oscuro con rejilla cyber RGB, luz de estudio sobre el papel, ranking HUD gaming y podio neón."
                    : "Esports gaming studio backdrop with glowing cyber grid, overhead paper key-light, gaming HUD ranking, and neon podium."
            )
            .font(.system(size: 12))
            .foregroundStyle(StudioColors.textMuted)

            HStack(spacing: 8) {
                Button("Change background image") {
                    if let url = pickImageFile() {
                        store.deskBackgroundImage = NSImage(contentsOf: url)
                    }
                }
                .buttonStyle(SecondaryStudioButtonStyle())
                Button("Reset") {
                    store.deskBackgroundImage = AudioEngineManager.resolveAssetUrl(named: "desk-bg.jpg").flatMap { NSImage(contentsOf: $0) }
                }
                .buttonStyle(GhostStudioButtonStyle())
            }

            HStack(spacing: 8) {
                Button("Custom Hand PNG") {
                    if let url = pickImageFile() {
                        store.artistHandImage = NSImage(contentsOf: url)
                    }
                }
                .buttonStyle(SecondaryStudioButtonStyle())
                Button("Default Hand") {
                    store.artistHandImage = AudioEngineManager.resolveAssetUrl(named: "artist-hand.png").flatMap { NSImage(contentsOf: $0) }
                }
                .buttonStyle(GhostStudioButtonStyle())
            }
        }

        let audioCard = StudioCard {
            StudioEyebrowTitle(eyebrow: "ASMR AUDIO TRACKS", title: "Pencil, Writing, Countdown & Callouts")

            StudioWrapLayout(spacing: 8, lineSpacing: 8) {
                Button("Test Pencil") { store.testAudio(named: "pencil-asmr.wav") }.buttonStyle(SecondaryStudioButtonStyle())
                Button("Test Writing") { store.testAudio(named: "writing-name-asmr.wav") }.buttonStyle(SecondaryStudioButtonStyle())
                Button("Test Paper") { store.testAudio(named: "paper-remove.mp3") }.buttonStyle(SecondaryStudioButtonStyle())
                Button("Test 10s Tick") { store.testCountdownTick() }.buttonStyle(SecondaryStudioButtonStyle())
                Button("Test TTS") { store.testSpeech() }.buttonStyle(SecondaryStudioButtonStyle())
            }

            labeledSlider("Countdown Sound Volume", valueText: "\(Int(store.countdownVolume * 100))%", value: $store.countdownVolume, range: 0...1)
            HStack(spacing: 8) {
                labeledSlider("Gift Explosion Volume", valueText: "\(Int(store.explosionVolume * 100))%", value: $store.explosionVolume, range: 0...1)
                Button("Test Explosion") {
                    openWindow(id: "overlay")
                    store.triggerGiftImpact(coins: 30, category: .big, triggerScramble: true)
                }
                .buttonStyle(GhostStudioButtonStyle())
            }
            labeledSlider("High-Tier Fanfare Volume", valueText: "\(Int(store.fanfareVolume * 100))%", value: $store.fanfareVolume, range: 0...1)

            Divider().overlay(Color.white.opacity(0.08))

            calloutRow("Fanático Voice (\"Tenemos un fanático\")", value: $store.fanCalloutVolume, file: "callout-fan.m4a")
            calloutRow("VIP Voice (\"VIP my friend\")", value: $store.vipCalloutVolume, file: "callout-vip.m4a")
            calloutRow("Super VIP Voice (\"Super VIP in the house\")", value: $store.superVipCalloutVolume, file: "callout-super-vip.m4a")
            calloutRow("Leyenda Voice (\"Súper leyenda\")", value: $store.legendCalloutVolume, file: "callout-legend.m4a")
        }

        return Group {
            if isNarrow {
                VStack(alignment: .leading, spacing: 18) {
                    visualsCard
                    audioCard
                }
            } else {
                HStack(alignment: .top, spacing: 18) {
                    visualsCard
                    audioCard
                }
            }
        }
    }

    private func calloutRow(_ label: String, value: Binding<Double>, file: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label).font(.system(size: 11.5)).foregroundStyle(StudioColors.textPrimary)
                Spacer()
                Text("\(Int(value.wrappedValue * 100))%").font(.system(size: 11, weight: .bold)).foregroundStyle(StudioColors.goldHeading)
                Button("Test") { store.testAudio(named: file) }
                    .buttonStyle(GhostStudioButtonStyle())
            }
            Slider(value: value, in: 0...1).tint(StudioColors.amberStart)
        }
    }

    // MARK: - TAB 4: Simulator

    func simulatorTab(isNarrow: Bool) -> some View {
        let singleCard = StudioCard {
            StudioEyebrowTitle(
                eyebrow: isEs ? "RETRATO Y CATEGORÍA" : "PORTRAIT & TIER",
                title: isEs ? "Probador de Retrato Individual" : "Single Portrait Tester"
            )

            Text(isEs ? "Seleccionar Foto de Ejemplo" : "Select Sample Viewer Photo")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(StudioColors.textMuted)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 68), spacing: 8)], spacing: 8) {
                ForEach(store.samplePortraits) { sample in
                    let isSelected = selectedSampleUrl == sample.fileUrl.absoluteString
                    Button {
                        selectedSampleUrl = sample.fileUrl.absoluteString
                        simUsername = "@\(sample.username)"
                    } label: {
                        VStack(spacing: 4) {
                            if let nsImg = NSImage(contentsOf: sample.fileUrl) {
                                Image(nsImage: nsImg)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 52, height: 52)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            } else {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color.white.opacity(0.08))
                                    .frame(width: 52, height: 52)
                            }
                            Text(sample.displayName)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(StudioColors.textPrimary)
                                .lineLimit(1)
                        }
                        .padding(5)
                        .frame(maxWidth: .infinity)
                        .background(StudioColors.inputBg, in: RoundedRectangle(cornerRadius: 9))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9)
                                .stroke(isSelected ? StudioColors.amberStart : StudioColors.inputBorder, lineWidth: isSelected ? 1.8 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(isEs ? "@Usuario Espectador" : "Viewer @Username").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(StudioColors.textMuted)
                    TextField("@adele", text: $simUsername)
                        .textFieldStyle(StudioTextFieldStyle())
                        .onChange(of: simUsername) { _, newValue in
                            let clean = newValue.trimmingCharacters(in: CharacterSet(charactersIn: "@ ")).lowercased()
                            if let matched = store.allSamplePortraits.first(where: {
                                $0.username.lowercased() == clean || $0.displayName.lowercased() == clean
                            }) {
                                selectedSampleUrl = matched.fileUrl.absoluteString
                            } else {
                                selectedSampleUrl = ""
                            }
                        }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(isEs ? "Categoría / Regalo" : "Gift Category / Tier").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(StudioColors.textMuted)
                    Picker("Tier", selection: $simCategory) {
                        Text(isEs ? "Espectador · 0 Monedas (B&W)" : "Viewer · 0 Coins (B&W)").tag(GiftCategory.viewer)
                        Text(isEs ? "Fanático · 1–5 Monedas" : "Fanático · 1–5 Coins").tag(GiftCategory.small)
                        Text(isEs ? "VIP · 6–15 Monedas" : "VIP · 6–15 Coins").tag(GiftCategory.medium)
                        Text(isEs ? "Super VIP · 16–30 Monedas" : "Super VIP · 16–30 Coins").tag(GiftCategory.big)
                        Text(isEs ? "Leyenda · 31+ Monedas" : "Leyenda · 31+ Coins").tag(GiftCategory.superBig)
                    }
                    .labelsHidden()
                }
            }

            Button(isEs ? "Dibujar Retrato y Cambiar Hoja" : "Draw Portrait & Swap Paper") {
                openWindow(id: "overlay")
                store.drawSimulatedPortrait(username: simUsername, category: simCategory, customAvatarUrl: selectedSampleUrl)
            }
            .buttonStyle(PrimaryGoldButtonStyle(fullWidth: true))
        }

        let simRightCol = VStack(spacing: 18) {
            StudioCard {
                HStack {
                    StudioEyebrowTitle(
                        eyebrow: isEs ? "REGALOS Y COMBOS" : "GIFTS & STACKING",
                        title: isEs ? "Simulador de Regalos" : "Gift & Combo Simulator"
                    )
                    Spacer()
                    Text("\(simGiftQty) × \(selectedGiftOption.giftName) = \(simGiftQty * selectedGiftOption.coins) coins → \(RankingRules.classifyGiftCategory(coins: simGiftQty * selectedGiftOption.coins).label)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(StudioColors.goldHeading)
                }

                HStack(spacing: 8) {
                    Picker("Gift", selection: $simGiftId) {
                        ForEach(SimulatedGiftOption.all) { opt in
                            Text(opt.label).tag(opt.id)
                        }
                    }
                    .labelsHidden()

                    Stepper("\(simGiftQty)x", value: $simGiftQty, in: 1...999)
                        .fixedSize()

                    Button(isEs ? "Enviar Regalo" : "Send Gift") {
                        openWindow(id: "overlay")
                        store.sendSimulatedGiftOption(selectedGiftOption, quantity: simGiftQty, username: simUsername, avatarUrl: selectedSampleUrl)
                    }
                    .buttonStyle(PrimaryGoldButtonStyle())
                }

                Button(isEs ? "Probar Combo (Rosa ×8 + Dona ×7 → Leyenda)" : "Test Stacked Gifts (Rose ×8 + Doughnut ×7 → Leyenda)") {
                    openWindow(id: "overlay")
                    store.testStackedGifts()
                }
                .buttonStyle(SecondaryStudioButtonStyle(fullWidth: true))
            }

            StudioCard {
                StudioEyebrowTitle(
                    eyebrow: isEs ? "COLA Y RANKING" : "QUEUE & RANKING",
                    title: isEs ? "Cola en Vivo e Interacción" : "Live Queue & Engagement"
                )

                Button(isEs ? "Simular Cola en Vivo (Espectador + Fanático + Super VIP)" : "Simulate Live Queue (Viewer + Fanático + Super VIP)") {
                    openWindow(id: "overlay")
                    store.simulateBurstQueue()
                }
                .buttonStyle(SecondaryStudioButtonStyle(fullWidth: true))

                HStack(spacing: 8) {
                    Picker("Batch Tier", selection: $simBatchTier) {
                        Text(isEs ? "Todos los 5 Niveles" : "All 5 Tiers").tag("all_tiers")
                        Text(isEs ? "Espectadores · B&W (0)" : "Viewers · B&W (0)").tag("viewer")
                        Text("Fanático (1–5)").tag("small")
                        Text("VIP (6–15)").tag("medium")
                        Text("Super VIP (16–30)").tag("big")
                        Text("Leyenda (31+)").tag("super_big")
                    }
                    .labelsHidden()

                    Stepper("\(simBatchCount)", value: $simBatchCount, in: 1...50).fixedSize()

                    Button(isEs ? "Agregar \(simBatchCount) Usuarios" : "Add \(simBatchCount) Users") {
                        openWindow(id: "overlay")
                        store.simulateBatchUsers(tier: simBatchTier, count: simBatchCount)
                    }
                    .buttonStyle(SecondaryStudioButtonStyle())
                }

                HStack(spacing: 8) {
                    Button("+15 Likes (+30)") {
                        store.simulateLikesAction(username: simUsername, avatarUrl: selectedSampleUrl)
                    }
                    .buttonStyle(SecondaryStudioButtonStyle(fullWidth: true))
                    Button(isEs ? "Comentario (+15)" : "Comment (+15)") {
                        store.simulateChat("¡Qué increíble el dibujo! 🔥", username: simUsername, avatarUrl: selectedSampleUrl)
                    }
                    .buttonStyle(SecondaryStudioButtonStyle(fullWidth: true))
                    Button(isEs ? "Compartir (0 pts)" : "Share (0 pts)") {
                        store.simulateShareAction(username: simUsername, avatarUrl: selectedSampleUrl)
                    }
                    .buttonStyle(SecondaryStudioButtonStyle(fullWidth: true))
                }

                HStack(spacing: 8) {
                    Button(isEs ? "Finalizar Ronda y Premiar Top 3" : "End Round & Award Top 3") {
                        openWindow(id: "overlay")
                        store.resetLeaderboard(awardTop3: true)
                    }
                    .buttonStyle(PrimaryGoldButtonStyle(fullWidth: true))

                    Button(isEs ? "Sonido Top 3" : "Top 3 Sound") { store.testAudio(named: "tier-fanfare.mp3") }
                        .buttonStyle(GhostStudioButtonStyle())
                    Button(isEs ? "Limpiar Top 10" : "Clear Top 10") { store.resetLeaderboard(awardTop3: false) }
                        .buttonStyle(GhostStudioButtonStyle())
                }

                HStack(spacing: 8) {
                    TextField("00:15", text: $timerInput)
                        .textFieldStyle(StudioTextFieldStyle())
                        .frame(width: 160)
                    Button(isEs ? "Fijar Temporizador" : "Set Timer") { store.applyTimerInput(timerInput) }
                        .buttonStyle(SecondaryStudioButtonStyle(fullWidth: true))
                }
            }

            StudioCard {
                HStack {
                    StudioEyebrowTitle(
                        eyebrow: isEs ? "INTERACCIÓN EN CHAT" : "CHAT INTERACTION",
                        title: isEs ? "Burbujas de Banderas" : "Country Flag Bubbles"
                    )
                    Spacer()
                    Button(store.flagBubblesEnabled ? (isEs ? "Burbujas: Activas" : "Flag Bubbles: On") : (isEs ? "Burbujas: Apagadas" : "Flag Bubbles: Off")) {
                        store.flagBubblesEnabled.toggle()
                    }
                    .buttonStyle(SecondaryStudioButtonStyle(activeGlow: store.flagBubblesEnabled))
                }

                HStack(spacing: 8) {
                    TextField("Saludos desde Nicaragua!", text: $countryInput)
                        .textFieldStyle(StudioTextFieldStyle())
                    Button(isEs ? "Probar País" : "Test Country") {
                        openWindow(id: "overlay")
                        store.simulateChat(countryInput, username: simUsername, avatarUrl: selectedSampleUrl)
                    }
                    .buttonStyle(SecondaryStudioButtonStyle())
                }

                Button(isEs ? "Probar Ráfaga de 5 Países (NI, MX, CO, US, ES)" : "Test 5 Countries Burst (NI, MX, CO, US, ES)") {
                    openWindow(id: "overlay")
                    store.simulateCountryBurst()
                }
                .buttonStyle(SecondaryStudioButtonStyle(fullWidth: true))
            }
        }

        return Group {
            if isNarrow {
                VStack(alignment: .leading, spacing: 18) {
                    singleCard
                    simRightCol
                }
            } else {
                HStack(alignment: .top, spacing: 18) {
                    singleCard
                    simRightCol
                }
            }
        }
    }
}
