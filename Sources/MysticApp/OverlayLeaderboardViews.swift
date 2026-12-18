import MysticCore
import MysticPlatform
import SwiftUI

struct LeaderboardRowModel: Identifiable {
    let id: String
    let username: String
    let ptsText: String
    let isBot: Bool
    let canDragSwap: Bool
}

struct LeaderboardPanelConfig {
    let title: String
    var team: BattleTeam? = nil
    var teamAccent: Color? = nil
    let width: CGFloat
    let height: CGFloat
    var twoColumns: Bool = false
    var translucentHud: Bool = false
    var hudOpacity: Double = 0.55
    var showTimerInHeader: Bool = true
    var showLegendFooter: Bool = true
    var maxEntries: Int = 200
    var isScrollActive: Bool = true
    var allowDragScroll: Bool = true
    var isAutoScrollPaused: Bool = false
}

extension OverlayWindowView {
    /// Unified, configurable ranking panel shared across Standard Mode, Split Mode,
    /// Fullscreen Camera HUD, and War Mode (Red & Blue teams).
    func leaderboardPanel(
        entries: [LeaderboardRowModel],
        config: LeaderboardPanelConfig
    ) -> some View {
        let isBattleTeam = config.team != nil
        let isRed = config.team == .red
        let isNeon = (store.neonThemeEnabled || config.translucentHud) && config.teamAccent == nil
        let clampedHudAlpha = max(0.15, min(1.0, config.hudOpacity))
        let cappedEntries = Array(entries.prefix(config.maxEntries))
        let topEntries = Array(cappedEntries.prefix(3))
        let rest = Array(cappedEntries.dropFirst(3))
        let accent = config.teamAccent ?? Color(hex: 0x22E5FF)
        let secondaryBattleAccent = isRed ? Color(hex: 0xFB923C) : Color(hex: 0x22E5FF)

        return VStack(spacing: 6) {
            // Header
            Group {
                if isBattleTeam {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(accent)
                            .frame(width: 7, height: 7)
                            .shadow(color: accent.opacity(0.9), radius: 4)
                        Text(config.title)
                            .font(.system(size: 10.5, weight: .black, design: .monospaced))
                            .tracking(1.1)
                            .foregroundStyle(isRed ? Color(hex: 0xFEE2E2) : Color(hex: 0xE0F2FE))
                            .shadow(color: accent.opacity(0.7), radius: 4)
                            .lineLimit(1)
                        if store.isPaused {
                            Spacer(minLength: 2)
                            Text("✥")
                                .font(.system(size: 9, weight: .black))
                                .foregroundStyle(Color(hex: 0xFDE047))
                        }
                    }
                } else if config.twoColumns {
                    HStack(spacing: 8) {
                        leaderboardTitleHeader(title: config.title, isNeon: isNeon)
                        Spacer()
                        if config.showTimerInHeader {
                            timerPill(compact: true)
                        }
                    }
                } else {
                    VStack(spacing: 4) {
                        leaderboardTitleHeader(title: config.title, isNeon: isNeon)
                        if config.showTimerInHeader {
                            timerPill(compact: false)
                        }
                    }
                }
            }
            .padding(.bottom, isBattleTeam ? 5 : 6)
            .overlay(alignment: .bottom) {
                if isBattleTeam {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [accent.opacity(0.85), secondaryBattleAccent.opacity(0.35), .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(height: 1.2)
                } else {
                    Rectangle()
                        .fill(isNeon ? Color(hex: 0x22E5FF).opacity(0.42) : Color(hex: 0xFBBF24).opacity(0.24))
                        .frame(height: 1)
                }
            }

            if cappedEntries.isEmpty {
                Spacer()
                Text(store.language == "es" ? "Sin puntos aún" : "Waiting for points…")
                    .font(.system(size: 10.5))
                    .foregroundStyle(isNeon ? Color(hex: 0xA5F3FC).opacity(0.75) : .white.opacity(0.5))
                Spacer()
            } else {
                // Static Top 3 (#1, #2, #3): #1 full-width on top of #2 | #3 in 2-col mode; stacked in 1-col & War Mode
                Group {
                    if config.twoColumns {
                        VStack(spacing: 4) {
                            if let first = topEntries.first {
                                unifiedLeaderboardRow(
                                    entry: first,
                                    rank: 1,
                                    config: config,
                                    showNumericTop3: true,
                                    clampedHudAlpha: clampedHudAlpha
                                )
                                .frame(maxWidth: .infinity)
                            }
                            if topEntries.count > 1 {
                                HStack(spacing: 6) {
                                    unifiedLeaderboardRow(
                                        entry: topEntries[1],
                                        rank: 2,
                                        config: config,
                                        showNumericTop3: true,
                                        clampedHudAlpha: clampedHudAlpha
                                    )
                                    .frame(maxWidth: .infinity)

                                    if topEntries.count > 2 {
                                        unifiedLeaderboardRow(
                                            entry: topEntries[2],
                                            rank: 3,
                                            config: config,
                                            showNumericTop3: true,
                                            clampedHudAlpha: clampedHudAlpha
                                        )
                                        .frame(maxWidth: .infinity)
                                    } else {
                                        Color.clear
                                            .frame(maxWidth: .infinity, maxHeight: 1)
                                    }
                                }
                            }
                        }
                    } else {
                        VStack(spacing: 4) {
                            ForEach(Array(topEntries.enumerated()), id: \.element.id) { idx, entry in
                                unifiedLeaderboardRow(
                                    entry: entry,
                                    rank: idx + 1,
                                    config: config,
                                    showNumericTop3: config.translucentHud,
                                    clampedHudAlpha: clampedHudAlpha
                                )
                            }
                        }
                    }
                }
                .padding(.bottom, rest.isEmpty ? 0 : 4)
                .overlay(alignment: .bottom) {
                    if !rest.isEmpty {
                        Rectangle()
                            .fill(
                                isBattleTeam
                                    ? accent.opacity(0.32)
                                    : (isNeon ? Color(hex: 0x22E5FF).opacity(0.28) : Color(hex: 0xFBBF24).opacity(0.24))
                            )
                            .frame(height: 1)
                    }
                }

                if rest.isEmpty {
                    Spacer(minLength: 0)
                } else {
                    LeaderboardAutoScrollViewport(
                        speedMultiplier: store.carouselSpeedMultiplier,
                        isScrollActive: config.isScrollActive,
                        allowDragScroll: config.allowDragScroll,
                        isAutoScrollPaused: config.isAutoScrollPaused
                    ) {
                        if config.twoColumns {
                            // Ranks #4+: Row-major horizontal pairs (#4 | #5, #6 | #7, #8 | #9, ...)
                            let rowCount = (rest.count + 1) / 2
                            VStack(spacing: 4) {
                                ForEach(0..<rowCount, id: \.self) { rowIdx in
                                    let leftIdx = rowIdx * 2
                                    let rightIdx = leftIdx + 1
                                    HStack(spacing: 6) {
                                        unifiedLeaderboardRow(
                                            entry: rest[leftIdx],
                                            rank: 4 + leftIdx,
                                            config: config,
                                            showNumericTop3: false,
                                            clampedHudAlpha: clampedHudAlpha
                                        )
                                        .frame(maxWidth: .infinity)

                                        if rightIdx < rest.count {
                                            unifiedLeaderboardRow(
                                                entry: rest[rightIdx],
                                                rank: 4 + rightIdx,
                                                config: config,
                                                showNumericTop3: false,
                                                clampedHudAlpha: clampedHudAlpha
                                            )
                                            .frame(maxWidth: .infinity)
                                        } else {
                                            Color.clear
                                                .frame(maxWidth: .infinity, maxHeight: 1)
                                        }
                                    }
                                }
                            }
                        } else {
                            VStack(spacing: 4) {
                                ForEach(Array(rest.enumerated()), id: \.element.id) { offset, entry in
                                    unifiedLeaderboardRow(
                                        entry: entry,
                                        rank: offset + 4,
                                        config: config,
                                        showNumericTop3: false,
                                        clampedHudAlpha: clampedHudAlpha
                                    )
                                }
                            }
                        }
                    }
                }
            }

            if config.showLegendFooter {
                Text("🎁 · ❤️ · 💬 · 🌍")
                    .font(.system(size: 9))
                    .foregroundStyle(isNeon ? Color(hex: 0xA5F3FC).opacity(0.82) : .white.opacity(0.62))
                    .padding(.top, 2)
            }
        }
        .padding(.horizontal, isBattleTeam ? 6 : 7)
        .padding(.vertical, 8)
        .frame(width: config.width, height: config.height)
        .background {
            if isBattleTeam {
                CyberBevelShape(cut: 11)
                    .fill(
                        LinearGradient(
                            colors: isRed
                                ? [Color(hex: 0x19090D).opacity(0.88), Color(hex: 0x09060D).opacity(0.94)]
                                : [Color(hex: 0x081122).opacity(0.88), Color(hex: 0x060812).opacity(0.94)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            } else if isNeon {
                CyberBevelShape(cut: 11)
                    .fill(
                        LinearGradient(
                            colors: config.translucentHud
                                ? [Color(hex: 0x060918).opacity(clampedHudAlpha * 0.85), Color(hex: 0x040610).opacity(min(0.95, clampedHudAlpha * 0.98))]
                                : [Color(hex: 0x070917).opacity(0.93), Color(hex: 0x04050D).opacity(0.97)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            } else {
                RoundedRectangle(cornerRadius: 14)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0x1E130D).opacity(0.86), Color(hex: 0x120B08).opacity(0.90)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
        }
        .overlay {
            if isBattleTeam {
                CyberBevelShape(cut: 11)
                    .strokeBorder(
                        LinearGradient(
                            colors: [accent.opacity(0.92), secondaryBattleAccent.opacity(0.55), accent.opacity(0.75)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.35
                    )
            } else if isNeon {
                CyberBevelShape(cut: 11)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color(hex: 0x22E5FF).opacity(config.translucentHud ? 0.78 : 0.88),
                                Color(hex: 0x8B5CF6).opacity(config.translucentHud ? 0.65 : 0.75),
                                Color(hex: 0xFF2BD6).opacity(config.translucentHud ? 0.76 : 0.85)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: config.translucentHud ? 1.35 : 1.5
                    )
            } else {
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color(hex: 0xEAB308).opacity(0.42), lineWidth: 1)
            }
        }
        .shadow(
            color: isBattleTeam
                ? accent.opacity(0.30)
                : (isNeon ? Color(hex: 0x22E5FF).opacity(config.translucentHud ? 0.28 : 0.36) : .clear),
            radius: isBattleTeam ? 10 : (config.translucentHud ? 10 : 13)
        )
        .shadow(
            color: (!isBattleTeam && isNeon) ? Color(hex: 0xFF2BD6).opacity(config.translucentHud ? 0.20 : 0.24) : .clear,
            radius: config.translucentHud ? 16 : 20
        )
        .dropDestination(for: String.self) { items, _ in
            guard let targetTeam = config.team, store.isPaused else { return false }
            var moved = false
            for uid in items {
                if store.moveBattlePlayer(userId: uid, targetTeam: targetTeam).switched {
                    moved = true
                }
            }
            return moved
        }
    }

    @ViewBuilder
    private func unifiedLeaderboardRow(
        entry: LeaderboardRowModel,
        rank: Int,
        config: LeaderboardPanelConfig,
        showNumericTop3: Bool,
        clampedHudAlpha: Double
    ) -> some View {
        let row = leaderboardRow(
            rank: rank,
            id: entry.id,
            username: entry.username,
            ptsText: entry.ptsText,
            isBot: entry.isBot,
            teamAccent: config.teamAccent,
            showNumericTop3: showNumericTop3,
            translucentHud: config.translucentHud,
            hudOpacity: clampedHudAlpha
        )
        if entry.canDragSwap {
            row
                .contentShape(Rectangle())
                .draggable(entry.id)
        } else {
            row
        }
    }

    /// Convenience adapter for Standard, Split, and Fullscreen Camera HUD leaderboards.
    func leaderboardPanel(
        title: String,
        entries: [LeaderboardEntry],
        teamAccent: Color?,
        width: CGFloat,
        height: CGFloat,
        twoColumns: Bool = false,
        translucentHud: Bool = false,
        hudOpacity: Double = 0.55,
        isScrollActive: Bool = true
    ) -> some View {
        let rows = entries.map {
            LeaderboardRowModel(
                id: $0.id,
                username: $0.username,
                ptsText: "\($0.points)",
                isBot: false,
                canDragSwap: false
            )
        }
        return leaderboardPanel(
            entries: rows,
            config: LeaderboardPanelConfig(
                title: title,
                team: nil,
                teamAccent: teamAccent,
                width: width,
                height: height,
                twoColumns: twoColumns,
                translucentHud: translucentHud,
                hudOpacity: hudOpacity,
                showTimerInHeader: true,
                showLegendFooter: true,
                maxEntries: 200,
                isScrollActive: isScrollActive,
                allowDragScroll: true,
                isAutoScrollPaused: false
            )
        )
    }

    /// Convenience adapter for War Mode Red & Blue team rankings (reuses the exact same panel & auto-scroll engine).
    func battleLeaderboardPanel(
        title: String,
        team: BattleTeam,
        entries: [BattlePublicEntry],
        accent: Color,
        width: CGFloat,
        height: CGFloat
    ) -> some View {
        let rows = entries.map {
            LeaderboardRowModel(
                id: $0.id,
                username: $0.username,
                ptsText: $0.ptsLabel,
                isBot: $0.isBot,
                canDragSwap: store.isPaused && !$0.isBot
            )
        }
        return leaderboardPanel(
            entries: rows,
            config: LeaderboardPanelConfig(
                title: title,
                team: team,
                teamAccent: accent,
                width: width,
                height: height,
                twoColumns: false,
                translucentHud: false,
                hudOpacity: 1.0,
                showTimerInHeader: false,
                showLegendFooter: false,
                maxEntries: 200,
                isScrollActive: true,
                allowDragScroll: !store.isPaused,
                isAutoScrollPaused: store.isPaused
            )
        )
    }

    private func leaderboardTitleHeader(title: String, isNeon: Bool) -> some View {
        HStack(spacing: 4) {
            Text(isNeon ? "⚡" : "✦")
                .font(.system(size: 9))
                .foregroundStyle(isNeon ? Color(hex: 0xFF2BD6) : Color(hex: 0xF59E0B))
                .shadow(color: isNeon ? Color(hex: 0xFF2BD6).opacity(0.9) : .clear, radius: 4)
            Text(title)
                .font(isNeon ? .system(size: 13, weight: .black, design: .monospaced) : .custom("Georgia", size: 13).weight(.bold))
                .tracking(isNeon ? 2.0 : 1.6)
                .foregroundStyle(isNeon ? Color(hex: 0xECFEFF) : Color(hex: 0xFEF3C7))
                .shadow(color: isNeon ? Color(hex: 0x22E5FF).opacity(0.85) : .clear, radius: 6)
            Text(isNeon ? "⚡" : "✦")
                .font(.system(size: 9))
                .foregroundStyle(isNeon ? Color(hex: 0xFF2BD6) : Color(hex: 0xF59E0B))
                .shadow(color: isNeon ? Color(hex: 0xFF2BD6).opacity(0.9) : .clear, radius: 4)
        }
    }

    func leaderboardRow(
        rank: Int,
        id: String,
        username: String,
        ptsText: String,
        isBot: Bool,
        teamAccent: Color?,
        showNumericTop3: Bool = false,
        translucentHud: Bool = false,
        hudOpacity: Double = 0.55
    ) -> some View {
        let isNeon = (store.neonThemeEnabled || translucentHud) && teamAccent == nil
        let bgMul: Double = translucentHud ? max(0.22, min(1.0, hudOpacity * 1.02)) : 1.0
        let rowColors: [Color]
        let border: Color
        let glow: Color
        let ptsColor: Color
        if let teamAccent {
            rowColors = [teamAccent.opacity(rank <= 3 ? 0.24 : 0.12)]
            border = teamAccent.opacity(rank == 1 ? 0.65 : 0.25)
            glow = .clear
            ptsColor = rank <= 10 ? Color(hex: 0xFDE68A) : .white.opacity(0.82)
        } else if isNeon {
            switch rank {
            case 1:
                rowColors = [Color(hex: 0xFACC15).opacity(0.36 * bgMul), Color(hex: 0x1E1B4B).opacity(0.78 * bgMul)]
                border = Color(hex: 0xFDE047).opacity(0.92)
                glow = Color(hex: 0xFACC15).opacity(translucentHud ? 0.35 : 0.55)
                ptsColor = Color(hex: 0xFEF08A)
            case 2:
                rowColors = [Color(hex: 0x22E5FF).opacity(0.28 * bgMul), Color(hex: 0x0F172A).opacity(0.78 * bgMul)]
                border = Color(hex: 0x22E5FF).opacity(0.84)
                glow = Color(hex: 0x22E5FF).opacity(translucentHud ? 0.30 : 0.46)
                ptsColor = Color(hex: 0xA5F3FC)
            case 3:
                rowColors = [Color(hex: 0xFF2BD6).opacity(0.28 * bgMul), Color(hex: 0x2E1065).opacity(0.75 * bgMul)]
                border = Color(hex: 0xF472B6).opacity(0.84)
                glow = Color(hex: 0xFF2BD6).opacity(translucentHud ? 0.28 : 0.44)
                ptsColor = Color(hex: 0xF5D0FE)
            case 4...10:
                rowColors = [Color(hex: 0x2DD4BF).opacity(0.22 * bgMul), Color(hex: 0x0F172A).opacity(0.74 * bgMul)]
                border = Color(hex: 0x5EEAD4).opacity(0.65)
                glow = Color(hex: 0x2DD4BF).opacity(translucentHud ? 0.18 : 0.28)
                ptsColor = Color(hex: 0x99F6E4)
            default:
                rowColors = [Color(hex: 0x0F172A).opacity(0.66 * bgMul)]
                border = Color(hex: 0x38BDF8).opacity(0.28)
                glow = .clear
                ptsColor = .white.opacity(0.88)
            }
        } else {
            switch rank {
            case 1: rowColors = [Color(hex: 0xF59E0B).opacity(0.28)]; border = Color(hex: 0xFDE047).opacity(0.72)
            case 2: rowColors = [Color(hex: 0xCBD5E1).opacity(0.20)]; border = Color(hex: 0xE2E8F0).opacity(0.56)
            case 3: rowColors = [Color(hex: 0xD97706).opacity(0.24)]; border = Color(hex: 0xFB923C).opacity(0.56)
            case 4...10: rowColors = [Color(hex: 0x10B981).opacity(0.20)]; border = Color(hex: 0x34D399).opacity(0.45)
            default: rowColors = [Color.white.opacity(0.055)]; border = Color.white.opacity(0.08)
            }
            glow = .clear
            ptsColor = rank <= 10 ? Color(hex: 0xFDE68A) : .white.opacity(0.82)
        }

        return HStack(spacing: 4) {
            if rank <= 3 && teamAccent == nil && showNumericTop3 {
                HStack(spacing: 1) {
                    Text("\(rank)")
                        .font(.system(size: 9.5, weight: .black, design: .monospaced))
                        .foregroundStyle(ptsColor)
                    Text(["🥇", "🥈", "🥉"][rank - 1])
                        .font(.system(size: 10))
                }
                .frame(width: 22, alignment: .leading)
            } else {
                Text(rank <= 3 && teamAccent == nil ? ["🥇", "🥈", "🥉"][rank - 1] : "\(rank)")
                    .font(.system(size: rank <= 3 && teamAccent == nil ? 11 : 9.5, weight: .heavy, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(width: 15, alignment: .leading)
            }

            if let img = store.cachedAvatars[id.lowercased()] {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 18, height: 18)
                    .clipShape(Circle())
                    .overlay(
                        Circle().stroke(
                            isNeon ? (rank == 2 ? Color(hex: 0x22E5FF) : (rank == 3 ? Color(hex: 0xFF2BD6) : (rank == 1 ? Color(hex: 0xFDE047) : Color(hex: 0x38BDF8).opacity(0.5)))) : .clear,
                            lineWidth: 1
                        )
                    )
            } else {
                Text(isBot ? "🤖" : String(username.prefix(1)).uppercased())
                    .font(.system(size: 8.5, weight: .bold))
                    .frame(width: 18, height: 18)
                    .background(Color.black.opacity(0.45), in: Circle())
            }

            Text(username)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)

            Spacer(minLength: 2)

            Text(ptsText)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(ptsColor)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 4)
        .background(
            LinearGradient(
                colors: rowColors.count > 1 ? rowColors : [rowColors[0], rowColors[0]],
                startPoint: .leading,
                endPoint: .trailing
            ),
            in: RoundedRectangle(cornerRadius: isNeon ? 5 : 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: isNeon ? 5 : 8)
                .stroke(isBot ? Color(hex: 0xFACC15) : border, lineWidth: isBot ? 1.3 : (isNeon && rank <= 10 ? 1.0 : 0.8))
        )
        .shadow(color: glow, radius: 5)
    }

    func timerPill(compact: Bool) -> some View {
        let isFinale = store.countdownFinaleActive
        let isUrgent = store.countdownFinaleUrgent
        let isNeon = store.neonThemeEnabled && !compact && !isFinale && !store.isPaused
        let dotColor: Color = store.isPaused
            ? Color(hex: 0x94A3B8)
            : (isFinale || store.remainingSeconds <= 15
                ? Color(hex: 0xF87171)
                : (isNeon ? Color(hex: 0x22E5FF) : Color(hex: 0xFBBF24)))
        return HStack(spacing: 5) {
            Circle()
                .fill(dotColor)
                .frame(width: isUrgent ? 7.5 : 6, height: isUrgent ? 7.5 : 6)
                .shadow(color: isFinale ? Color(hex: 0xEF4444).opacity(0.9) : (isNeon ? Color(hex: 0x22E5FF).opacity(0.95) : .clear), radius: 5)
            Text(store.countdownText)
                .font(.system(size: compact ? 13 : 11, weight: .black, design: .monospaced))
                .foregroundStyle(isUrgent ? Color(hex: 0xFECACA) : (isNeon ? Color(hex: 0xA5F3FC) : Color(hex: 0xFDE68A)))
            if store.isFinalPushActive && compact {
                Text("⚡2×")
                    .font(.system(size: 9.5, weight: .black))
                    .foregroundStyle(Color(hex: 0x290B00))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Color(hex: 0xFDE047), in: Capsule())
            }
        }
        .padding(.horizontal, compact ? 11 : 8)
        .padding(.vertical, compact ? 5 : 2.5)
        .background((isFinale ? Color(hex: 0x450A0A) : (isNeon ? Color(hex: 0x22E5FF).opacity(0.15) : Color(hex: 0x0F172A))).opacity(0.88), in: Capsule())
        .overlay(
            Capsule().stroke(
                isFinale ? Color(hex: 0xF87171).opacity(0.85) : (isNeon ? Color(hex: 0x22E5FF).opacity(0.75) : Color(hex: 0xFBBF24).opacity(0.45)),
                lineWidth: isFinale ? 1.5 : 1
            )
        )
        .shadow(color: isFinale ? Color(hex: 0xEF4444).opacity(0.55) : (isNeon ? Color(hex: 0x22E5FF).opacity(0.35) : .clear), radius: 6)
    }
}

struct LeaderboardAutoScrollViewport<Content: View>: View {
    let speedMultiplier: Double
    var isScrollActive: Bool = true
    var allowDragScroll: Bool = true
    var isAutoScrollPaused: Bool = false
    let content: Content

    init(
        speedMultiplier: Double,
        isScrollActive: Bool = true,
        allowDragScroll: Bool = true,
        isAutoScrollPaused: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.speedMultiplier = speedMultiplier
        self.isScrollActive = isScrollActive
        self.allowDragScroll = allowDragScroll
        self.isAutoScrollPaused = isAutoScrollPaused
        self.content = content()
    }

    @State private var contentHeight: CGFloat = 0
    @State private var scrollPos: CGFloat = 0
    @State private var autoScrollDir: CGFloat = 1
    @State private var lastTickDate: Date?
    @State private var edgeHoldUntil: Date?
    @State private var userPauseUntil: Date?
    @State private var dragStartScrollPos: CGFloat?

    private let userScrollPauseSec: TimeInterval = 2.0
    private let edgeHoldSec: TimeInterval = 0.9

    var body: some View {
        GeometryReader { geo in
            let viewportH = max(1, geo.size.height)
            let maxScroll = max(0, contentHeight - viewportH)
            let canScroll = maxScroll > 4
            let clampedPos = canScroll ? max(0, min(maxScroll, scrollPos)) : 0
            let isUserPaused = userPauseUntil.map { Date() < $0 } ?? false
            let shouldAutoTick = canScroll && !isAutoScrollPaused && isScrollActive

            ZStack(alignment: .topTrailing) {
                content
                    .frame(width: geo.size.width, alignment: .topLeading)
                    .background(
                        GeometryReader { cGeo in
                            Color.clear
                                .onAppear { contentHeight = cGeo.size.height }
                                .onChange(of: cGeo.size.height) { _, nextH in
                                    contentHeight = nextH
                                    let nextMax = max(0, nextH - viewportH)
                                    if scrollPos > nextMax { scrollPos = nextMax }
                                }
                        }
                    )
                    .offset(y: -clampedPos)
                    .frame(width: geo.size.width, height: viewportH, alignment: .top)
                    .clipped()
                    .mask {
                        if canScroll {
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: 0.0),
                                    .init(color: .black, location: 0.05),
                                    .init(color: .black, location: 0.92),
                                    .init(color: .clear, location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        } else {
                            Color.black
                        }
                    }

                if canScroll && isUserPaused {
                    let thumbFrac = max(0.18, min(1.0, viewportH / max(1, contentHeight)))
                    let thumbH = viewportH * thumbFrac
                    let thumbTravel = max(1, viewportH - thumbH)
                    let thumbY = (clampedPos / max(1, maxScroll)) * thumbTravel
                    Capsule()
                        .fill(Color.white.opacity(0.42))
                        .frame(width: 2.5, height: thumbH)
                        .offset(y: thumbY)
                        .padding(.trailing, 1)
                        .allowsHitTesting(false)
                }

                ScrollWheelCaptureOverlay(isActive: isScrollActive) { deltaY in
                    guard maxScroll > 4 else { return }
                    scrollPos = max(0, min(maxScroll, scrollPos - deltaY))
                    userPauseUntil = Date().addingTimeInterval(userScrollPauseSec)
                    edgeHoldUntil = nil
                }
                .allowsHitTesting(false)

                if shouldAutoTick {
                    TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { timeline in
                        Color.clear
                            .frame(width: 0, height: 0)
                            .onChange(of: timeline.date) { _, nextNow in
                                advanceAutoScroll(to: nextNow, maxScroll: maxScroll)
                            }
                    }
                    .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { value in
                        guard allowDragScroll, maxScroll > 4 else { return }
                        if dragStartScrollPos == nil {
                            dragStartScrollPos = scrollPos
                        }
                        let proposed = (dragStartScrollPos ?? scrollPos) - value.translation.height
                        scrollPos = max(0, min(maxScroll, proposed))
                        userPauseUntil = Date().addingTimeInterval(userScrollPauseSec)
                        edgeHoldUntil = nil
                    }
                    .onEnded { _ in
                        dragStartScrollPos = nil
                        if allowDragScroll, maxScroll > 4 {
                            userPauseUntil = Date().addingTimeInterval(userScrollPauseSec)
                        }
                    },
                including: allowDragScroll ? .all : .subviews
            )
            .onChange(of: shouldAutoTick) { _, active in
                if !active {
                    lastTickDate = nil
                }
            }
        }
        .frame(minHeight: 0, maxHeight: .infinity)
    }

    private func advanceAutoScroll(to nextNow: Date, maxScroll: CGFloat) {
        guard maxScroll > 4 else {
            if scrollPos != 0 { scrollPos = 0 }
            autoScrollDir = 1
            lastTickDate = nextNow
            edgeHoldUntil = nil
            return
        }

        let dt: Double
        if let prev = lastTickDate {
            dt = min(0.1, max(0.0, nextNow.timeIntervalSince(prev)))
        } else {
            dt = 0
        }
        lastTickDate = nextNow

        if let pauseUntil = userPauseUntil, nextNow < pauseUntil {
            scrollPos = max(0, min(maxScroll, scrollPos))
            return
        }
        if let holdUntil = edgeHoldUntil, nextNow < holdUntil {
            scrollPos = max(0, min(maxScroll, scrollPos))
            return
        }

        let speed = 24.0 * max(0.4, min(4.0, speedMultiplier))
        var nextPos = max(0, min(maxScroll, scrollPos)) + autoScrollDir * CGFloat(speed * dt)
        if nextPos >= maxScroll {
            nextPos = maxScroll
            autoScrollDir = -1
            edgeHoldUntil = nextNow.addingTimeInterval(edgeHoldSec)
        } else if nextPos <= 0 {
            nextPos = 0
            autoScrollDir = 1
            edgeHoldUntil = nextNow.addingTimeInterval(edgeHoldSec)
        }
        scrollPos = nextPos
    }
}

struct ScrollWheelCaptureOverlay: NSViewRepresentable {
    var isActive: Bool = true
    var onScrollDelta: (CGFloat) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> ScrollWheelSpyNSView {
        let view = ScrollWheelSpyNSView()
        context.coordinator.isActive = isActive
        context.coordinator.onScrollDelta = onScrollDelta
        view.installMonitor(coordinator: context.coordinator)
        return view
    }

    func updateNSView(_ nsView: ScrollWheelSpyNSView, context: Context) {
        context.coordinator.isActive = isActive
        context.coordinator.onScrollDelta = onScrollDelta
    }

    static func dismantleNSView(_ nsView: ScrollWheelSpyNSView, coordinator: Coordinator) {
        nsView.removeMonitor()
    }

    final class Coordinator {
        var isActive: Bool = true
        var onScrollDelta: ((CGFloat) -> Void)?
    }

    final class ScrollWheelSpyNSView: NSView {
        nonisolated(unsafe) private var monitor: Any?
        weak var coordinator: Coordinator?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func installMonitor(coordinator: Coordinator) {
            self.coordinator = coordinator
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                guard let self,
                      self.coordinator?.isActive == true,
                      let window = self.window,
                      event.window === window else {
                    return event
                }
                let localPt = self.convert(event.locationInWindow, from: nil)
                guard self.bounds.contains(localPt) else {
                    return event
                }
                let delta = event.hasPreciseScrollingDeltas
                    ? event.scrollingDeltaY
                    : event.scrollingDeltaY * 14.0
                if abs(delta) > 0.01 {
                    DispatchQueue.main.async { [weak self] in
                        self?.coordinator?.onScrollDelta?(delta)
                    }
                }
                return nil
            }
        }

        nonisolated func removeMonitor() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }

        deinit {
            removeMonitor()
        }
    }
}
