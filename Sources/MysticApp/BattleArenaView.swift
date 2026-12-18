import AppKit
import MysticCore
import MysticPlatform
import SwiftUI

public struct BattleVictorySnapshot: Equatable {
    public let winner: BattleWinnerTeam
    public let redPoints: Int
    public let bluePoints: Int
}

public struct BattleSwitchCueBanner: Identifiable, Equatable {
    public let id = UUID()
    public let username: String
    public let targetTeam: BattleTeam
}

public struct BattleAttackToastState: Identifiable, Equatable {
    public let id = UUID()
    public let senderId: String
    public let senderName: String
    public let team: BattleTeam
    public let attack: BattleGiftAttackType

    public var badgeText: String {
        switch attack {
        case .bazooka: return "🚀 BAZOOKA"
        case .kamikaze: return "💣 KAMIKAZE"
        case .tank: return "🛡️ TANK"
        case .airstrike: return "✈️ AIRSTRIKE"
        }
    }
}

struct BattleArenaView: View {
    var store: MysticAppStore

    private let soldierDrawSize: CGFloat = 32
    private let bazookaWidth: CGFloat = 50
    private let bazookaHeight: CGFloat = 52
    private let kamikazeSize: CGFloat = 46
    private let tankWidth: CGFloat = 68

    var body: some View {
        ZStack {
            Canvas { context, size in
                let _ = store.combatFrameTick
                let w = size.width
                let h = size.height
                let sim = store.engine.battleCombat
                let atlas = BattleSpriteAtlas.shared
                let transformedOwners = sim.transformedOwnerIds

                // 1. Ground blood stains beneath soldiers
                for stain in sim.stains {
                    let cx = stain.x * w
                    let cy = stain.y * h
                    let r = stain.radius * min(w, h)
                    let rect = CGRect(x: cx - r * 1.45, y: cy - r * 0.55, width: r * 2.9, height: r * 1.1)
                    context.fill(
                        Path(ellipseIn: rect),
                        with: .color(Color(hex: 0x8E101D).opacity(stain.alpha))
                    )
                }

                // 2. Animated Soldiers standing outside their Red / Blue ranking boxes
                for soldier in sim.soldiers where !transformedOwners.contains(soldier.id) {
                    let sx = soldier.x * w
                    let sy = soldier.y * h
                    drawSoldier(context: &context, atlas: atlas, soldier: soldier, x: sx, y: sy)
                }

                // 3. Muzzle flashes at gun barrels
                for flash in sim.muzzleFlashes {
                    let alpha = max(0, min(1, flash.ttlSec / max(0.001, flash.maxTtlSec)))
                    let radius = 4.2 + (1.0 - alpha) * 4.0
                    let fx = flash.x * w
                    let fy = flash.y * h
                    let glowColor: Color = flash.team == .red ? Color(hex: 0xF97316) : Color(hex: 0x38BDF8)
                    let coreColor: Color = flash.team == .red ? Color(hex: 0xFDE047) : Color(hex: 0xBAE6FD)
                    let outerRect = CGRect(x: fx - radius * 1.6, y: fy - radius * 1.6, width: radius * 3.2, height: radius * 3.2)
                    context.fill(Path(ellipseIn: outerRect), with: .color(glowColor.opacity(alpha * 0.45)))
                    let coreRect = CGRect(x: fx - radius, y: fy - radius, width: radius * 2, height: radius * 2)
                    context.fill(Path(ellipseIn: coreRect), with: .color(coreColor.opacity(alpha * 0.95)))
                }

                // 4. Multi-direction tapered tracer bullets
                for b in sim.bullets {
                    let bx = b.x * w
                    let by = b.y * h
                    let vxPx = b.vx * w
                    let vyPx = b.vy * h
                    let speed = max(1.0, hypot(vxPx, vyPx))
                    let tailLen: CGFloat = 15.0
                    let tx = bx - (vxPx / speed) * tailLen
                    let ty = by - (vyPx / speed) * tailLen

                    var path = Path()
                    path.move(to: CGPoint(x: tx, y: ty))
                    path.addLine(to: CGPoint(x: bx, y: by))

                    let tailStops: [Gradient.Stop] = b.team == .red
                        ? [
                            .init(color: Color(hex: 0xEF4444).opacity(0.0), location: 0.0),
                            .init(color: Color(hex: 0xFB923C).opacity(0.88), location: 0.55),
                            .init(color: Color(hex: 0xFEF08A), location: 1.0)
                        ]
                        : [
                            .init(color: Color(hex: 0x3B82F6).opacity(0.0), location: 0.0),
                            .init(color: Color(hex: 0x38BDF8).opacity(0.88), location: 0.55),
                            .init(color: Color(hex: 0xE0F2FE), location: 1.0)
                        ]
                    context.stroke(
                        path,
                        with: .linearGradient(
                            Gradient(stops: tailStops),
                            startPoint: CGPoint(x: tx, y: ty),
                            endPoint: CGPoint(x: bx, y: by)
                        ),
                        style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                    )
                    context.fill(
                        Path(ellipseIn: CGRect(x: bx - 1.7, y: by - 1.7, width: 3.4, height: 3.4)),
                        with: .color(.white)
                    )
                }

                // 4.5 Power-up spawn spotlight beams, dual shockwave rings & rising golden sparks
                for sp in sim.spotlights {
                    drawPowerUpSpotlight(context: &context, spotlight: sp, stageW: w, stageH: h)
                }

                // 5. Special Gift Attack Units (Bazooka Commando, Kamikaze, Tank) + projectiles
                for unit in sim.specialUnits {
                    drawSpecialUnit(context: &context, atlas: atlas, unit: unit, stageW: w, stageH: h)
                }

                // 6. Airstrike falling bombs
                for bomb in sim.bombs where bomb.delaySec <= 0 {
                    drawAirstrikeBomb(context: &context, bomb: bomb, x: bomb.x * w, y: bomb.y * h)
                }

                // 7. Crimson gravity blood droplets
                for p in sim.particles {
                    let alpha = max(0, min(1, 1.0 - (p.lifeSec / max(0.01, p.maxLifeSec))))
                    let px = p.x * w
                    let py = p.y * h
                    let pr = p.radius * min(w, h)
                    let rect = CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)
                    let dropColor = pr > 2.4 ? Color(hex: 0x991B1B) : Color(hex: 0xDC2626)
                    context.fill(Path(ellipseIn: rect), with: .color(dropColor.opacity(alpha)))
                }

                // 8. Shockwave explosions
                for ex in sim.explosions {
                    drawExplosion(context: &context, ex: ex, x: ex.x * w, y: ex.y * h)
                }
            }
            .allowsHitTesting(false)

            // Switch cue badge
            if let switchCue = store.latestSwitchCue {
                HStack(spacing: 6) {
                    Text("@\(switchCue.username)")
                        .font(.caption.bold())
                    Text("→ \(switchCue.targetTeam == .red ? "ROJO" : "AZUL")")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(switchCue.targetTeam == .red ? .red : .cyan)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.black.opacity(0.82), in: Capsule())
                .overlay(Capsule().stroke(switchCue.targetTeam == .red ? Color.red : Color.cyan, lineWidth: 1.5))
                .transition(.scale.combined(with: .opacity))
            }

            // Victory Banner Overlay
            if let victory = store.victoryBanner {
                victoryBannerView(victory)
            }
        }
    }

    // MARK: - Sprite Drawing Helpers

    private func drawSoldier(
        context: inout GraphicsContext,
        atlas: BattleSpriteAtlas,
        soldier: ArenaSoldierState,
        x: CGFloat,
        y: CGFloat
    ) {
        let isRed = soldier.team == .red
        let size = soldierDrawSize

        // Ground shadow ellipse
        let shadowW: CGFloat = soldier.isKnockedDown ? 26 : 18
        let shadowRect = CGRect(x: x - shadowW * 0.5, y: y + 9, width: shadowW, height: 6)
        context.fill(Path(ellipseIn: shadowRect), with: .color(.black.opacity(0.42)))

        if soldier.isKnockedDown {
            context.drawLayer { ctx in
                ctx.opacity = 0.86
                ctx.translateBy(x: x, y: y + 4)
                ctx.rotate(by: .radians(isRed ? Double.pi * 0.48 : -Double.pi * 0.48))
                let dest = CGRect(x: -size * 0.5, y: -size * 0.52, width: size, height: size)
                if let sprite = atlas.soldierFrame(team: soldier.team, isFiring: false, frame: 0) {
                    ctx.draw(sprite, in: dest)
                } else {
                    ctx.fill(Path(roundedRect: CGRect(x: -10, y: -4, width: 20, height: 8), cornerRadius: 3), with: .color(isRed ? Color(hex: 0xEF4444) : Color(hex: 0x3B82F6)))
                }
            }
            return
        }

        // Subtle status glow behind sprite (hit / firing / AI boss)
        if soldier.hitFlashRemainingSec > 0 {
            let glowRect = CGRect(x: x - 14, y: y - 14, width: 28, height: 28)
            context.fill(Path(ellipseIn: glowRect), with: .color(Color(hex: 0xEF4444).opacity(0.55)))
        } else if soldier.isBot {
            let glowRect = CGRect(x: x - 15, y: y - 15, width: 30, height: 30)
            context.fill(Path(ellipseIn: glowRect), with: .color(Color(hex: 0xFACC15).opacity(0.32)))
        } else if soldier.isFiringVisual {
            let glowColor = isRed ? Color(hex: 0xFB923C) : Color(hex: 0x38BDF8)
            let glowRect = CGRect(x: x - 13, y: y - 13, width: 26, height: 26)
            context.fill(Path(ellipseIn: glowRect), with: .color(glowColor.opacity(0.24)))
        }

        let dest = CGRect(x: x - size * 0.5, y: y - size * 0.52, width: size, height: size)
        if let sprite = atlas.soldierFrame(
            team: soldier.team,
            isFiring: soldier.isFiringVisual,
            frame: store.isPaused ? 0 : soldier.frameIndex
        ) {
            context.draw(sprite, in: dest)
        } else {
            let fallbackRect = CGRect(x: x - 8, y: y - 8, width: 16, height: 16)
            context.fill(Path(ellipseIn: fallbackRect), with: .color(isRed ? Color(hex: 0xEF4444) : Color(hex: 0x3B82F6)))
        }
    }

    private func drawSpecialUnit(
        context: inout GraphicsContext,
        atlas: BattleSpriteAtlas,
        unit: ArenaSpecialUnit,
        stageW: CGFloat,
        stageH: CGFloat
    ) {
        let ux = unit.x * stageW
        let uy = unit.y * stageH
        let popScale = computePopScale(ageSec: unit.ageSec)
        let dir: CGFloat = unit.team == .red ? 1.0 : -1.0
        let frameIdx = Int(floor(unit.animProgress)) & 3

        switch unit.attack {
        case .bazooka:
            context.drawLayer { ctx in
                ctx.translateBy(x: ux, y: uy)
                ctx.scaleBy(x: dir < 0 ? -popScale : popScale, y: popScale)
                let dest = CGRect(x: -bazookaWidth * 0.5, y: -bazookaHeight * 0.62, width: bazookaWidth, height: bazookaHeight)
                if let img = atlas.bazookaFrame(team: unit.team, frame: unit.phase == .emerge ? frameIdx : 1) {
                    ctx.draw(img, in: dest)
                }
                if unit.phase == .fire && unit.phaseTimer < 0.16 {
                    ctx.fill(Path(ellipseIn: CGRect(x: 13, y: -11, width: 18, height: 10)), with: .color(Color(hex: 0xFDE047)))
                }
            }
            if let px = unit.projectileX, let py = unit.projectileY {
                let rx = px * stageW
                let ry = py * stageH
                let angle = atan2(unit.projectileVy * stageH, unit.projectileVx * stageW)
                context.drawLayer { ctx in
                    ctx.translateBy(x: rx, y: ry)
                    ctx.rotate(by: .radians(angle))
                    ctx.fill(Path(ellipseIn: CGRect(x: -31, y: -5, width: 30, height: 10)), with: .color(Color(hex: 0xFF7D19).opacity(0.55)))
                    var rocket = Path()
                    rocket.move(to: CGPoint(x: -12, y: -4.5))
                    rocket.addLine(to: CGPoint(x: 7, y: -4.5))
                    rocket.addLine(to: CGPoint(x: 13, y: 0))
                    rocket.addLine(to: CGPoint(x: 7, y: 4.5))
                    rocket.addLine(to: CGPoint(x: -12, y: 4.5))
                    rocket.closeSubpath()
                    ctx.fill(rocket, with: .color(Color(hex: 0x536B35)))
                    ctx.stroke(rocket, with: .color(Color(hex: 0x1A2315)), lineWidth: 1.5)
                    ctx.fill(Path(ellipseIn: CGRect(x: -2, y: -3, width: 6, height: 6)), with: .color(Color(hex: 0xFACC15)))
                }
            }

        case .kamikaze:
            context.drawLayer { ctx in
                ctx.translateBy(x: ux, y: uy)
                ctx.scaleBy(x: popScale, y: popScale)
                let dest = CGRect(x: -kamikazeSize * 0.5, y: -kamikazeSize * 0.62, width: kamikazeSize, height: kamikazeSize)
                if let img = atlas.kamikazeFrame(team: unit.team, frame: frameIdx) {
                    ctx.draw(img, in: dest)
                }
                let pulse = 5.0 + sin(unit.animProgress * 1.4) * 2.0
                let ringRect = CGRect(x: -pulse * 2.1, y: 10 - pulse * 0.55, width: pulse * 4.2, height: pulse * 1.1)
                let ringColor = unit.team == .red ? Color(hex: 0xFF657C) : Color(hex: 0x70A9FF)
                ctx.stroke(Path(ellipseIn: ringRect), with: .color(ringColor.opacity(0.72)), lineWidth: 2)
            }

        case .tank:
            context.drawLayer { ctx in
                ctx.translateBy(x: ux, y: uy)
                ctx.scaleBy(x: dir < 0 ? -popScale : popScale, y: popScale)
                if let tank = atlas.tankFrame(frame: frameIdx) {
                    let dh = tankWidth * tank.aspectRatio
                    let dest = CGRect(x: -tankWidth * 0.5, y: -dh * 0.62, width: tankWidth, height: dh)
                    ctx.draw(tank.image, in: dest)
                }
            }
            if let px = unit.projectileX, let py = unit.projectileY {
                let sx = px * stageW
                let sy = py * stageH
                let vxPx = unit.projectileVx * stageW
                let vyPx = unit.projectileVy * stageH
                let mag = max(1.0, hypot(vxPx, vyPx))
                let tx = sx - (vxPx / mag) * 22
                let ty = sy - (vyPx / mag) * 22
                var path = Path()
                path.move(to: CGPoint(x: tx, y: ty))
                path.addLine(to: CGPoint(x: sx, y: sy))
                context.stroke(
                    path,
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: Color(hex: 0xF97316).opacity(0.0), location: 0.0),
                            .init(color: Color(hex: 0xFB923C).opacity(0.9), location: 0.5),
                            .init(color: Color(hex: 0xFEF08A), location: 1.0)
                        ]),
                        startPoint: CGPoint(x: tx, y: ty),
                        endPoint: CGPoint(x: sx, y: sy)
                    ),
                    style: StrokeStyle(lineWidth: 4.5, lineCap: .round)
                )
                context.fill(Path(ellipseIn: CGRect(x: sx - 4, y: sy - 4, width: 8, height: 8)), with: .color(.white))
            }

        case .airstrike:
            break
        }
    }

    private func drawAirstrikeBomb(context: inout GraphicsContext, bomb: ArenaBomb, x: CGFloat, y: CGFloat) {
        context.drawLayer { ctx in
            ctx.translateBy(x: x, y: y)
            var flame = Path()
            flame.move(to: CGPoint(x: -4, y: -10))
            flame.addLine(to: CGPoint(x: 4, y: -10))
            flame.addLine(to: CGPoint(x: 0, y: -24))
            flame.closeSubpath()
            ctx.fill(flame, with: .color(Color(hex: 0xFB923C).opacity(0.60)))

            let bodyRect = CGRect(x: -5.5, y: -10, width: 11, height: 20)
            ctx.fill(Path(ellipseIn: bodyRect), with: .color(Color(hex: 0x1F2937)))
            ctx.stroke(
                Path(ellipseIn: bodyRect),
                with: .color(bomb.team == .red ? Color(hex: 0xF87171) : Color(hex: 0x60A5FA)),
                lineWidth: 1.6
            )
        }
    }

    private func drawExplosion(context: inout GraphicsContext, ex: ArenaExplosion, x: CGFloat, y: CGFloat) {
        let progress = max(0, min(1, ex.lifeSec / max(0.01, ex.maxLifeSec)))
        let alpha = max(0, 1.0 - progress)
        let baseR: CGFloat = ex.attack == .tank ? 74 : (ex.attack == .kamikaze ? 64 : 56)
        let curR = baseR * (0.35 + progress * 0.95)
        let rect = CGRect(x: x - curR, y: y - curR, width: curR * 2, height: curR * 2)

        let stops: [Gradient.Stop] = ex.attack == .bazooka
            ? [
                .init(color: .white.opacity(alpha * 0.9), location: 0.0),
                .init(color: Color(hex: 0xBEF264).opacity(alpha * 0.85), location: 0.32),
                .init(color: Color(hex: 0xFACC15).opacity(alpha * 0.72), location: 0.68),
                .init(color: Color(hex: 0xEA580C).opacity(0.0), location: 1.0)
            ]
            : [
                .init(color: Color(hex: 0xFEF9C3).opacity(alpha * 0.9), location: 0.0),
                .init(color: Color(hex: 0xF97316).opacity(alpha * 0.8), location: 0.42),
                .init(color: Color(hex: 0xEF4444).opacity(0.0), location: 1.0)
            ]

        context.fill(
            Path(ellipseIn: rect),
            with: .radialGradient(Gradient(stops: stops), center: CGPoint(x: x, y: y), startRadius: 2, endRadius: curR)
        )

        let ringR = curR * 1.15
        let ringRect = CGRect(x: x - ringR, y: y - ringR, width: ringR * 2, height: ringR * 2)
        let ringColor = ex.attack == .bazooka ? Color(hex: 0xBEF264) : Color(hex: 0xFDE047)
        context.stroke(Path(ellipseIn: ringRect), with: .color(ringColor.opacity(alpha * 0.85)), lineWidth: 2.4 * alpha)
    }

    private func drawPowerUpSpotlight(
        context: inout GraphicsContext,
        spotlight sp: ArenaPowerUpSpotlight,
        stageW: CGFloat,
        stageH: CGFloat
    ) {
        let elapsed = sp.maxLifeSec - sp.lifeSec
        let sx = sp.x * stageW
        let sy = sp.y * stageH
        let teamColor: Color = sp.team == .red ? Color(hex: 0xEF4444) : Color(hex: 0x3B82F6)

        // 1. Vertical spotlight beam from top of stage down to the emerging power-up (0s -> 1.45s)
        if elapsed < 1.45 {
            let bt = elapsed / 1.45
            let fadeIn = min(1.0, elapsed / 0.16)
            let fadeOut = min(1.0, (1.45 - elapsed) / 0.42)
            let pulse = 0.84 + 0.16 * sin(elapsed * 14.0)
            let beamAlpha = min(fadeIn, fadeOut) * pulse
            let beamW = CGFloat(38.0 * (1.0 - bt * 0.22))
            let beamRect = CGRect(x: sx - beamW * 0.5, y: 0, width: beamW, height: sy + 22)
            context.fill(
                Path(beamRect),
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: teamColor.opacity(0.0), location: 0.0),
                        .init(color: teamColor.opacity(0.38 * beamAlpha), location: 0.50),
                        .init(color: Color(hex: 0xFDE047).opacity(0.58 * beamAlpha), location: 0.86),
                        .init(color: .white.opacity(0.0), location: 1.0)
                    ]),
                    startPoint: CGPoint(x: sx, y: 0),
                    endPoint: CGPoint(x: sx, y: sy + 22)
                )
            )
            // Bright gold core beam
            let coreRect = CGRect(x: sx - 4.5, y: 0, width: 9, height: sy + 12)
            context.fill(Path(coreRect), with: .color(Color(hex: 0xFEF9C3).opacity(0.64 * beamAlpha)))
        }

        // 2. Dual expanding shockwave rings (wave 1 at 0s, wave 2 at 0.42s)
        for waveDelay in [0.0, 0.42] {
            let wElapsed = elapsed - waveDelay
            if wElapsed >= 0 && wElapsed < 0.78 {
                let rt = wElapsed / 0.78
                let rAlpha = max(0.0, 1.0 - rt)
                let outerR = CGFloat(12.0 + rt * 56.0)
                let outerRect = CGRect(x: sx - outerR, y: sy - outerR, width: outerR * 2, height: outerR * 2)
                context.stroke(Path(ellipseIn: outerRect), with: .color(teamColor.opacity(rAlpha * 0.92)), lineWidth: CGFloat(3.2 * rAlpha + 0.7))

                let innerR = CGFloat(6.0 + rt * 38.0)
                let innerRect = CGRect(x: sx - innerR, y: sy - innerR, width: innerR * 2, height: innerR * 2)
                context.stroke(Path(ellipseIn: innerRect), with: .color(Color(hex: 0xFDE047).opacity(rAlpha * 0.95)), lineWidth: CGFloat(2.4 * rAlpha + 0.6))

                if rt < 0.32 {
                    let flashAlpha = 1.0 - rt / 0.32
                    let flashR = CGFloat(18.0 * (1.0 - rt))
                    let flashRect = CGRect(x: sx - flashR, y: sy - flashR, width: flashR * 2, height: flashR * 2)
                    context.fill(Path(ellipseIn: flashRect), with: .color(Color(hex: 0xFEF9C3).opacity(flashAlpha * 0.85)))
                }
            }
        }

        // 3. Persistent pulsing radial halo while unit emerges & aims (0s -> 1.55s)
        if elapsed < 1.55 {
            let haloAlpha = min(1.0, elapsed / 0.15) * min(1.0, (1.55 - elapsed) / 0.40)
            let haloR = CGFloat(26.0 + sin(elapsed * 10.0) * 4.0)
            let haloRect = CGRect(x: sx - haloR, y: sy - haloR, width: haloR * 2, height: haloR * 2)
            context.fill(
                Path(ellipseIn: haloRect),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: Color(hex: 0xFEF9C3).opacity(0.52 * haloAlpha), location: 0.0),
                        .init(color: teamColor.opacity(0.28 * haloAlpha), location: 0.55),
                        .init(color: .clear, location: 1.0)
                    ]),
                    center: CGPoint(x: sx, y: sy),
                    startRadius: 2,
                    endRadius: haloR
                )
            )
        }

        // 4. Rising golden sparks (0s -> 1.35s)
        if elapsed < 1.35 {
            let sAlpha = max(0.0, 1.0 - elapsed / 1.35)
            for pk in sp.sparks {
                let px = pk.x * stageW
                let py = pk.y * stageH
                let pr = CGFloat(pk.size * (0.4 + 0.6 * sAlpha))
                let sparkRect = CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)
                context.fill(Path(ellipseIn: sparkRect), with: .color(Color(hex: 0xFEF08A).opacity(sAlpha)))
            }
        }
    }

    private func computePopScale(ageSec: Double) -> CGFloat {
        let dur = 0.34
        guard ageSec < dur else { return 1.0 }
        let t = max(0.0, min(1.0, ageSec / dur))
        let c1 = 1.70158
        let c3 = c1 + 1.0
        let eased = 1.0 + c3 * pow(t - 1.0, 3.0) + c1 * pow(t - 1.0, 2.0)
        return CGFloat(0.28 + 0.72 * eased)
    }

    private func victoryBannerView(_ snapshot: BattleVictorySnapshot) -> some View {
        let title: String
        let accent: Color
        switch snapshot.winner {
        case .red:
            title = "RED TEAM WINS!"
            accent = .red
        case .blue:
            title = "BLUE TEAM WINS!"
            accent = .cyan
        case .draw:
            title = "DRAW · 5v5 TOP 10"
            accent = .yellow
        }

        return VStack(spacing: 8) {
            Text("🏆 VICTORY")
                .font(.caption.weight(.heavy))
                .tracking(2)
                .foregroundStyle(accent)
            Text(title)
                .font(.title3.weight(.black))
                .foregroundStyle(.white)
            Text("RED \(snapshot.redPoints)  ·  BLUE \(snapshot.bluePoints)")
                .font(.caption.bold().monospacedDigit())
                .foregroundStyle(.white.opacity(0.85))
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.black.opacity(0.88))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(accent, lineWidth: 2))
        )
        .shadow(color: accent.opacity(0.6), radius: 18)
    }
}

/// Attention-grabbing War Mode special attack notification card docked over the attacking team's header.
struct BattleAttackToastCard: View {
    let toast: BattleAttackToastState
    let avatar: NSImage?
    @State private var sheenOffset: CGFloat = -110

    var body: some View {
        let isRed = toast.team == .red
        let bgColors: [Color] = isRed
            ? [Color(hex: 0x7F1D1D).opacity(0.96), Color(hex: 0x2D0A0E).opacity(0.98)]
            : [Color(hex: 0x1E3A8A).opacity(0.96), Color(hex: 0x0A1430).opacity(0.98)]
        let borderColor: Color = isRed ? Color(hex: 0xFCA5A5).opacity(0.94) : Color(hex: 0x93C5FD).opacity(0.94)
        let ringColors: [Color] = isRed
            ? [Color(hex: 0xFECACA), Color(hex: 0xEF4444), Color(hex: 0xFACC15)]
            : [Color(hex: 0xBFDBFE), Color(hex: 0x3B82F6), Color(hex: 0xFACC15)]

        VStack(spacing: 3) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: ringColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 36, height: 36)
                    .shadow(color: Color(hex: 0xFACC15).opacity(0.72), radius: 7)

                if let avatar {
                    Image(nsImage: avatar)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 32, height: 32)
                        .clipShape(Circle())
                } else {
                    Circle()
                        .fill(Color(hex: 0x1C1917))
                        .frame(width: 32, height: 32)
                        .overlay {
                            Text(String(toast.senderName.prefix(1)).uppercased())
                                .font(.system(size: 13, weight: .black))
                                .foregroundStyle(.white)
                        }
                }
            }

            Text("@\(toast.senderName)")
                .font(.system(size: 10.5, weight: .heavy))
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.tail)
                .shadow(color: .black.opacity(0.85), radius: 2, y: 1)

            Text(toast.badgeText)
                .font(.system(size: 8.5, weight: .black, design: .monospaced))
                .tracking(0.6)
                .foregroundStyle(Color(hex: 0xFEF08A))
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Color(hex: 0xFACC15).opacity(0.24), in: Capsule())
                .overlay(Capsule().stroke(Color(hex: 0xFDE047).opacity(0.88), lineWidth: 1))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(width: 140)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(LinearGradient(colors: bgColors, startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay {
            // Diagonal golden foil sheen sweep
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.clear)
                .overlay {
                    LinearGradient(
                        colors: [.clear, Color(hex: 0xFEF9C3).opacity(0.45), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 44, height: 120)
                    .rotationEffect(.degrees(18))
                    .offset(x: sheenOffset)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .allowsHitTesting(false)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(borderColor, lineWidth: 1.6)
        )
        .shadow(color: .black.opacity(0.58), radius: 10, y: 5)
        .onAppear {
            sheenOffset = -110
            withAnimation(.easeOut(duration: 0.85).delay(0.18)) {
                sheenOffset = 135
            }
        }
    }
}
