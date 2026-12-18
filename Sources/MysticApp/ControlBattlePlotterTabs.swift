import MysticCore
import SwiftUI

struct BattleControlTabView: View {
    @Bindable var store: MysticAppStore
    var isNarrow: Bool = false
    @State private var addCount: Int = 5
    @State private var selectedPlayerId: String = ""
    @State private var selectedGiftId: String = "rose"
    @State private var giftQty: Int = 1
    @State private var batchTarget: String = "all"
    @State private var batchCount: Int = 5

    private var isEs: Bool { store.language == "es" }
    private var allPlayers: [BattlePublicEntry] {
        (store.redTeam + store.blueTeam).filter { !$0.isBot }
    }
    private var selectedGift: SimulatedGiftOption {
        SimulatedGiftOption.all.first { $0.id == selectedGiftId } ?? SimulatedGiftOption.all[0]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Battle Activation & Settings Header
            StudioCard {
                HStack(alignment: .top) {
                    StudioEyebrowTitle(
                        eyebrow: "BATTLE MODE · RED VS. BLUE",
                        title: isEs ? "Control de Arena de Batalla" : "Battle Arena Control"
                    )
                    Spacer()
                    StudioBadgePill(
                        text: store.battleModeActive ? (isEs ? "Activo" : "Active") : (isEs ? "Inactivo" : "Inactive"),
                        dotColor: store.battleModeActive ? Color(hex: 0x67D45F) : Color(hex: 0x7D798B),
                        borderColor: store.battleModeActive ? Color(hex: 0x4B7C4D) : Color(hex: 0x3C384A),
                        fillColor: store.battleModeActive ? Color(hex: 0x162619) : StudioColors.pillBg,
                        textColor: store.battleModeActive ? Color(hex: 0xA9E0A0) : Color(hex: 0xCBC4B6)
                    )
                }

                HStack(spacing: 10) {
                    Text(
                        isEs
                            ? "Divide los espectadores en equipos Rojo (izquierda) y Azul (derecha) con combate en vivo."
                            : "Splits viewers into Red (left) and Blue (right) teams with real-time battlefield combat."
                    )
                    .font(.system(size: 12.5))
                    .foregroundStyle(StudioColors.textMuted)
                    Spacer()
                    Button(store.isPaused ? (isEs ? "Reanudar" : "Resume") : (isEs ? "Pausar" : "Pause")) {
                        store.togglePause()
                    }
                    .buttonStyle(SecondaryStudioButtonStyle())

                    Button(store.battleModeActive
                        ? (isEs ? "Desactivar Modo Guerra" : "Disable Battle Mode")
                        : (isEs ? "Activar Modo Guerra" : "Enable Battle Mode")) {
                        store.setBattleMode(!store.battleModeActive)
                    }
                    .buttonStyle(PrimaryGoldButtonStyle())
                }

                Divider().overlay(Color.white.opacity(0.08))

                HStack(spacing: 18) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isEs ? "Inactividad del Soldado" : "Soldier Inactivity Timeout")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(StudioColors.textPrimary)
                        Text(isEs ? "Oculta soldados inactivos sin quitar puntos." : "Hide inactive soldiers after timeout (points stay).")
                            .font(.system(size: 11))
                            .foregroundStyle(StudioColors.textMuted)
                    }
                    Spacer()
                    Stepper(value: $store.battleInactivitySec, in: 5...600, step: 5) {
                        Text("\(store.battleInactivitySec)s")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color(hex: 0xF4CF7A))
                    }
                    .fixedSize()
                }

                HStack(spacing: 18) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isEs ? "Puntos Iniciales por Jugador" : "Starter Points per New Player")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(StudioColors.textPrimary)
                        Text(isEs ? "Disparan automáticamente hasta llegar a este límite." : "New soldiers auto-fire up to this limit.")
                            .font(.system(size: 11))
                            .foregroundStyle(StudioColors.textMuted)
                    }
                    Spacer()
                    Stepper(value: $store.battleStarterPoints, in: 0...500, step: 5) {
                        Text("\(store.battleStarterPoints) pts")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color(hex: 0xF4CF7A))
                    }
                    .fixedSize()
                }

                HStack(spacing: 10) {
                    Text(isEs ? "Banner de Llamada" : "Callout Banner Label")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(StudioColors.textPrimary)
                    Spacer()
                    TextField("Tap tap para disparar", text: $store.battleCtaLabel)
                        .textFieldStyle(StudioTextFieldStyle())
                        .frame(maxWidth: 280)
                    Button(isEs ? "Restablecer" : "Reset") {
                        store.battleCtaLabel = "Tap tap para disparar"
                    }
                    .buttonStyle(GhostStudioButtonStyle())
                }
            }

            // Two columns: Add Players + Send Gift as Live Player
            let playersCard = StudioCard {
                    HStack {
                        StudioEyebrowTitle(eyebrow: "PLAYERS", title: isEs ? "Agregar Jugadores" : "Add Players to Live")
                        Spacer()
                        StudioBadgePill(text: "\(allPlayers.count) in live", borderColor: Color(hex: 0x8A6A2E), fillColor: Color(hex: 0x282012), textColor: Color(hex: 0xF4CF7A))
                    }
                    Text(isEs ? "Cada jugador entra con su avatar y se asigna a Rojo o Azul." : "Each player joins with a portrait avatar and joins Red or Blue.")
                        .font(.system(size: 12))
                        .foregroundStyle(StudioColors.textMuted)

                    HStack(spacing: 8) {
                        Stepper("\(addCount)", value: $addCount, in: 1...50)
                            .fixedSize()
                            .foregroundStyle(StudioColors.textPrimary)
                        Button(isEs ? "Agregar \(addCount) Jugadores" : "Add \(addCount) Players") {
                            if !store.battleModeActive { store.setBattleMode(true) }
                            store.addBattlePlayers(count: addCount)
                            if selectedPlayerId.isEmpty, let first = allPlayers.first {
                                selectedPlayerId = first.id
                            }
                        }
                        .buttonStyle(PrimaryGoldButtonStyle(fullWidth: true))
                    }

                    Text("🤖 AI Defender: \(store.engine.battleAi.activeTeam.map { "Active (\($0.rawValue.uppercased()))" } ?? "waiting for imbalance")")
                        .font(.system(size: 11.5))
                        .foregroundStyle(StudioColors.textMuted)
                }

            let giftCard = StudioCard {
                    HStack {
                        StudioEyebrowTitle(eyebrow: "LIVE PLAYERS & GIFTS", title: isEs ? "Enviar Regalo / Ataque" : "Send Gift as Live Player")
                        Spacer()
                        Text("\(giftQty) × \(selectedGift.giftName) = \(giftQty * selectedGift.coins)c")
                            .font(.system(size: 11))
                            .foregroundStyle(StudioColors.textMuted)
                    }

                    Picker(isEs ? "Jugador" : "Player in Live", selection: $selectedPlayerId) {
                        if allPlayers.isEmpty {
                            Text(isEs ? "Sin jugadores aún" : "No players yet").tag("")
                        } else {
                            ForEach(allPlayers, id: \.id) { p in
                                Text("\(p.team == .red ? "🔴" : "🔵") @\(p.username) (\(p.points) pts)").tag(p.id)
                            }
                        }
                    }
                    .onChange(of: allPlayers.count) { _, _ in
                        if !allPlayers.contains(where: { $0.id == selectedPlayerId }) {
                            selectedPlayerId = allPlayers.first?.id ?? ""
                        }
                    }

                    HStack(spacing: 8) {
                        Picker("Gift", selection: $selectedGiftId) {
                            ForEach(SimulatedGiftOption.all) { g in
                                Text("\(g.label) → \(g.battleAttackLabel)").tag(g.id)
                            }
                        }
                        Stepper("\(giftQty)x", value: $giftQty, in: 1...99)
                            .fixedSize()
                        Button(isEs ? "Enviar" : "Send Gift") {
                            let target = selectedPlayerId.isEmpty ? (allPlayers.first?.id ?? "") : selectedPlayerId
                            guard !target.isEmpty else { return }
                            store.sendBattlePlayerGift(playerId: target, option: selectedGift, quantity: giftQty)
                        }
                        .buttonStyle(PrimaryGoldButtonStyle())
                        .disabled(allPlayers.isEmpty)
                    }

                    HStack(spacing: 8) {
                        Button("+15 Likes (+30)") {
                            let target = selectedPlayerId.isEmpty ? (allPlayers.first?.id ?? "") : selectedPlayerId
                            guard !target.isEmpty else { return }
                            store.sendBattlePlayerInteraction(playerId: target, isLike: true)
                        }
                        .buttonStyle(SecondaryStudioButtonStyle(fullWidth: true))
                        .disabled(allPlayers.isEmpty)

                        Button(isEs ? "Comentario (+15)" : "Comment (+15)") {
                            let target = selectedPlayerId.isEmpty ? (allPlayers.first?.id ?? "") : selectedPlayerId
                            guard !target.isEmpty else { return }
                            store.sendBattlePlayerInteraction(playerId: target, isLike: false)
                        }
                        .buttonStyle(SecondaryStudioButtonStyle(fullWidth: true))
                        .disabled(allPlayers.isEmpty)
                    }

                    HStack(spacing: 8) {
                        Button("🔴 Switch → ROJO") {
                            let target = selectedPlayerId.isEmpty ? (allPlayers.first?.id ?? "") : selectedPlayerId
                            guard !target.isEmpty else { return }
                            _ = store.moveBattlePlayer(userId: target, targetTeam: .red)
                        }
                        .buttonStyle(SecondaryStudioButtonStyle(fullWidth: true))
                        .disabled(allPlayers.isEmpty || !store.isPaused)

                        Button("🔵 Switch → AZUL") {
                            let target = selectedPlayerId.isEmpty ? (allPlayers.first?.id ?? "") : selectedPlayerId
                            guard !target.isEmpty else { return }
                            _ = store.moveBattlePlayer(userId: target, targetTeam: .blue)
                        }
                        .buttonStyle(SecondaryStudioButtonStyle(fullWidth: true))
                        .disabled(allPlayers.isEmpty || !store.isPaused)
                    }

                    Divider().overlay(Color.white.opacity(0.08))

                    HStack(spacing: 8) {
                        Picker("Batch", selection: $batchTarget) {
                            Text("All Teams").tag("all")
                            Text("🔴 Red Only").tag("red")
                            Text("🔵 Blue Only").tag("blue")
                        }
                        Stepper("\(batchCount)", value: $batchCount, in: 1...50).fixedSize()
                        Button("❤️ Likes") {
                            store.sendBattleBatch(targetTeam: batchTarget, isLike: true, count: batchCount)
                        }
                        .buttonStyle(SecondaryStudioButtonStyle())
                        .disabled(allPlayers.isEmpty)

                        Button("💬 Chat") {
                            store.sendBattleBatch(targetTeam: batchTarget, isLike: false, count: batchCount)
                        }
                        .buttonStyle(SecondaryStudioButtonStyle())
                        .disabled(allPlayers.isEmpty)
                    }

                    Button(isEs ? "Probar Nuevo Gifter en Ranking" : "Test New Gifter (Join Team Ranking · No Podium)") {
                        if !store.battleModeActive { store.setBattleMode(true) }
                        store.testNewBattleGifter()
                    }
                    .buttonStyle(SecondaryStudioButtonStyle(fullWidth: true))
                }

            if isNarrow {
                VStack(alignment: .leading, spacing: 16) {
                    playersCard
                    giftCard
                }
            } else {
                HStack(alignment: .top, spacing: 16) {
                    playersCard
                    giftCard
                }
            }

            // Roster Drag & Drop Card
            StudioCard {
                HStack {
                    StudioEyebrowTitle(
                        eyebrow: "TEAM ROSTER · DRAG & DROP",
                        title: isEs ? "Mover Jugadores Entre Equipos" : "Move Players Between Teams"
                    )
                    Spacer()
                    StudioBadgePill(
                        text: store.isPaused
                            ? (isEs ? "Pausado: Arrastra o usa ⇄" : "Paused: Drag or click ⇄")
                            : (isEs ? "Pausa para mover" : "Pause Live to Move"),
                        borderColor: store.isPaused ? Color(hex: 0xD99B26) : Color(hex: 0x8A6A2E),
                        fillColor: Color(hex: 0x282012),
                        textColor: Color(hex: 0xF4CF7A)
                    )
                }

                HStack(alignment: .top, spacing: 14) {
                    dndColumn(title: "🔴 ROJO", team: .red, entries: store.redTeam, accent: Color(hex: 0xEF4444))
                    dndColumn(title: "🔵 AZUL", team: .blue, entries: store.blueTeam, accent: Color(hex: 0x3B82F6))
                }
            }
        }
    }

    private func dndColumn(title: String, team: BattleTeam, entries: [BattlePublicEntry], accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(accent)
                Spacer()
                StudioBadgePill(text: "\(entries.count)")
            }
            if entries.isEmpty {
                Text(store.isPaused ? "Drop player here" : "No players yet")
                    .font(.system(size: 12))
                    .foregroundStyle(StudioColors.textMuted)
                    .frame(maxWidth: .infinity, minHeight: 80)
            } else {
                ForEach(entries.prefix(15), id: \.id) { entry in
                    let card = HStack(spacing: 8) {
                        Text(entry.username)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(StudioColors.textPrimary)
                            .lineLimit(1)
                        Spacer()
                        Text(entry.ptsLabel)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(StudioColors.textMuted)
                        if store.isPaused && !entry.isBot {
                            Button("⇄") {
                                _ = store.moveBattlePlayer(userId: entry.id, targetTeam: team.opposite)
                            }
                            .buttonStyle(GhostStudioButtonStyle())
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(accent.opacity(0.35), lineWidth: 1))

                    if store.isPaused && !entry.isBot {
                        card.draggable(entry.id)
                    } else {
                        card
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
        .background(StudioColors.inputBg, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(accent.opacity(0.4), lineWidth: 1))
        .dropDestination(for: String.self) { items, _ in
            guard store.isPaused else { return false }
            var moved = false
            for uid in items {
                if store.moveBattlePlayer(userId: uid, targetTeam: team).switched {
                    moved = true
                }
            }
            return moved
        }
    }
}

struct PlotterControlTabView: View {
    @Bindable var store: MysticAppStore
    var openPlotterWindow: () -> Void
    var openOverlayWindow: () -> Void

    @State private var testUsername: String = "sofia_live"
    @State private var hostMessage: String = ""
    @State private var hostDurationSec: Double = 15

    private var isEs: Bool { store.language == "es" }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StudioCard {
                HStack {
                    StudioEyebrowTitle(
                        eyebrow: "3D PEN-PLOTTER · SILENT · NO RANKING",
                        title: isEs ? "Estudio Plotter 3D" : "Portrait Plotter Studio"
                    )
                    Spacer()
                    StudioBadgePill(
                        text: isEs ? "Silencioso · Sin Ranking" : "Silent · No Ranking",
                        dotColor: Color(hex: 0x67D45F),
                        borderColor: Color(hex: 0x4B7C4D),
                        fillColor: Color(hex: 0x162619),
                        textColor: Color(hex: 0xA9E0A0)
                    )
                }

                Text(
                    isEs
                        ? "Prioridad: Gifters por monedas > Espectadores reales (sin regalo/luz) > Retratos automáticos. 1–10 Fans, 11–30 Stars, >30 Legends en hoja dedicada."
                        : "Livestream joins draw above fake portraits (no gift icon/light). Gifters queue by coins: 1–10 compact, 11–30 Stars, >30 dedicated Legends page."
                )
                .font(.system(size: 12.5))
                .foregroundStyle(StudioColors.textMuted)

                StudioWrapLayout(spacing: 10, lineSpacing: 8) {
                    Button(isEs ? "🖨️ Abrir Vista Plotter 3D" : "🖨️ Open 3D Portrait Plotter") {
                        store.activatePlotterOnOpen()
                        openPlotterWindow()
                    }
                    .buttonStyle(PrimaryGoldButtonStyle())

                    Button(isEs ? "📜 Volver al Overlay 9:16" : "📜 Back to Mystic Scroll Overlay") {
                        openOverlayWindow()
                    }
                    .buttonStyle(SecondaryStudioButtonStyle())
                }

                StudioWrapLayout(spacing: 8, lineSpacing: 8) {
                    TextField("e.g. sofia_live", text: $testUsername)
                        .textFieldStyle(StudioTextFieldStyle())
                        .frame(width: 170)

                    Button("👤 Test Join") { store.testPlotterJoin(username: testUsername) }
                        .buttonStyle(GhostStudioButtonStyle())
                    Button("🌹 1–10 Coins") { store.testPlotterGift(username: testUsername, coins: 1) }
                        .buttonStyle(SecondaryStudioButtonStyle())
                    Button("✨ 11–30 (Stars)") { store.testPlotterGift(username: testUsername, coins: 30) }
                        .buttonStyle(PrimaryGoldButtonStyle())
                    Button("👑 >30 (Legends)") { store.testPlotterGift(username: testUsername, coins: 31) }
                        .buttonStyle(PrimaryGoldButtonStyle())
                }

                StudioWrapLayout(spacing: 8, lineSpacing: 8) {
                    Button("🌹 Simulate 5 Fake Rose Gifts") { store.simulatePlotterBurst() }
                        .buttonStyle(GhostStudioButtonStyle())

                    Button(store.plotterAutoFakeEnabled ? "🔁 Auto Fake Portraits: On" : "🔁 Auto Fake Portraits: Off") {
                        store.plotterAutoFakeEnabled.toggle()
                    }
                    .buttonStyle(SecondaryStudioButtonStyle(activeGlow: store.plotterAutoFakeEnabled))

                    Button("📜 Feed Paper") { store.feedPlotterPaper() }
                        .buttonStyle(GhostStudioButtonStyle())

                    Button("🧼 Clear Paper Roll") { store.clearPlotterPaper() }
                        .buttonStyle(DangerStudioButtonStyle())
                }
            }

            StudioCard {
                StudioEyebrowTitle(
                    eyebrow: "SILENT STREAMING · HOST MESSAGE",
                    title: isEs ? "Mostrar Mensaje en Pantalla" : "Send Message to Screen"
                )
                StudioWrapLayout(spacing: 10, lineSpacing: 8) {
                    TextField(isEs ? "Ej: ¡Gracias por entrar al live! ✨" : "e.g. Thanks for joining! Say hi ✨", text: $hostMessage)
                        .textFieldStyle(StudioTextFieldStyle())
                        .frame(minWidth: 200, maxWidth: 360)

                    Picker("Duration", selection: $hostDurationSec) {
                        Text("8 sec").tag(8.0)
                        Text("15 sec").tag(15.0)
                        Text("30 sec").tag(30.0)
                        Text("Pin").tag(0.0)
                    }
                    .frame(width: 110)

                    Button("💬 Show on Screen") {
                        store.showPlotterHostMessage(hostMessage, durationSec: hostDurationSec)
                    }
                    .buttonStyle(PrimaryGoldButtonStyle())

                    Button("✕ Hide") {
                        store.hidePlotterHostMessage()
                    }
                    .buttonStyle(GhostStudioButtonStyle())
                }
            }

            StudioCard {
                HStack {
                    StudioEyebrowTitle(
                        eyebrow: "AUDIO · PRINTING SOUND",
                        title: isEs ? "Sonido de Impresión y Volumen" : "Printing Sound & Volume"
                    )
                    Spacer()
                    StudioBadgePill(text: "\(Int(store.plotterVolume * 100))%", borderColor: Color(hex: 0x8A6A2E), fillColor: Color(hex: 0x282012), textColor: Color(hex: 0xF4CF7A))
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Printing & Paper Volume").font(.system(size: 12, weight: .semibold)).foregroundStyle(StudioColors.textPrimary)
                        Spacer()
                        Text("\(Int(store.plotterVolume * 100))%").font(.system(size: 12, weight: .bold)).foregroundStyle(StudioColors.goldHeading)
                    }
                    Slider(value: $store.plotterVolume, in: 0...1)
                        .tint(StudioColors.amberStart)
                }

                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Laser Sound").font(.system(size: 12, weight: .semibold)).foregroundStyle(StudioColors.textPrimary)
                        Picker("Laser", selection: $store.plotterLaserStyle) {
                            Text("Soft Parchment Pen").tag(PlotterLaserStyle.velvet)
                            Text("Crisp Mechanical Stylus").tag(PlotterLaserStyle.crisp)
                            Text("Soft CNC Laser Hum").tag(PlotterLaserStyle.laser)
                            Text("Mute Laser Sound Only").tag(PlotterLaserStyle.silent)
                        }
                        .labelsHidden()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Laser Level: \(Int(store.plotterLaserVolume * 100))%").font(.system(size: 12, weight: .semibold)).foregroundStyle(StudioColors.textPrimary)
                        Slider(value: $store.plotterLaserVolume, in: 0...2).tint(StudioColors.amberStart)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Tone: \(Int(store.plotterLaserToneHz)) Hz").font(.system(size: 12, weight: .semibold)).foregroundStyle(StudioColors.textPrimary)
                        Slider(value: $store.plotterLaserToneHz, in: 300...2200, step: 10).tint(StudioColors.amberStart)
                    }
                }

                HStack(spacing: 10) {
                    Button("🔊 Test Laser Sound") { store.testPlotterLaser() }
                        .buttonStyle(PrimaryGoldButtonStyle())
                    Button("↺ Reset Default") { store.resetPlotterAudio() }
                        .buttonStyle(GhostStudioButtonStyle())
                }
            }
        }
        .frame(maxWidth: 820)
        .frame(maxWidth: .infinity)
    }
}
