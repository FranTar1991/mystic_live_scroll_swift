import Foundation

public struct ArenaSoldierState: Identifiable, Equatable, Sendable {
    public let id: String
    public let username: String
    public let team: BattleTeam
    public let isBot: Bool
    public var x: Double
    public var y: Double
    public var patrolPhase: Double
    public var frameIndex: Int
    public var isFiringVisual: Bool
    public var isKnockedDown: Bool
    public var hitFlashRemainingSec: Double
}

public struct ArenaMuzzleFlash: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let x: Double
    public let y: Double
    public let team: BattleTeam
    public var ttlSec: Double
    public let maxTtlSec: Double
}

public struct ArenaBullet: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let team: BattleTeam
    public var x: Double
    public var y: Double
    public var prevX: Double
    public var prevY: Double
    public let vx: Double
    public let vy: Double
}

public struct ArenaBloodParticle: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double
    public var radius: Double
    public var lifeSec: Double
    public var maxLifeSec: Double
}

public struct ArenaBloodStain: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let x: Double
    public let y: Double
    public let radius: Double
    public var alpha: Double
}

public enum SpecialUnitPhase: Equatable, Sendable {
    case emerge
    case aim
    case fire
    case charge
    case done
}

public struct ArenaSpecialUnit: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let ownerId: String
    public let attack: BattleGiftAttackType
    public let team: BattleTeam
    public let senderName: String
    public let startX: Double
    public let launchX: Double
    public var x: Double
    public var y: Double
    public let vx: Double
    public let targetX: Double
    public let targetY: Double
    public var phase: SpecialUnitPhase
    public var phaseTimer: Double
    public var ageSec: Double
    public var animProgress: Double
    public var projectileX: Double?
    public var projectileY: Double?
    public var projectileVx: Double
    public var projectileVy: Double
    public var exploded: Bool
}

public struct ArenaExplosion: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let x: Double
    public let y: Double
    public let attack: BattleGiftAttackType
    public var lifeSec: Double
    public let maxLifeSec: Double
}

public struct ArenaBomb: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let team: BattleTeam
    public var x: Double
    public var y: Double
    public let targetY: Double
    public var vy: Double
    public var delaySec: Double
}

public struct ArenaSpotlightSpark: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public let vx: Double
    public let vy: Double
    public let size: Double
}

public struct ArenaPowerUpSpotlight: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let x: Double
    public let y: Double
    public let team: BattleTeam
    public let attack: BattleGiftAttackType
    public var lifeSec: Double
    public let maxLifeSec: Double
    public var sparks: [ArenaSpotlightSpark]
}

public enum CombatSoundCue: Equatable, Sendable {
    case bulletShot(team: BattleTeam)
    case specialLaunch(attack: BattleGiftAttackType)
    case explosion(attack: BattleGiftAttackType)
    case enemyPanelShake(targetTeam: BattleTeam)
}

/// Deterministic 2D normalized `[0..1]` full-stage combat simulation for War / Battle Mode.
/// Positions soldiers directly outside their owners' Red (left) and Blue (right) ranking panels,
/// drives shot-synced tracer fire, swept hit detection, muzzle flashes, gravity blood bursts,
/// and special gift attack waves (`bazooka`, `kamikaze`, `tank`, `airstrike`).
public final class BattleCombatSimulation {
    public static let shotIntervalSec = 0.38
    public static let bulletSpeedNormPerSec = 0.96
    public static let maxBullets = 220
    public static let maxParticles = 240
    public static let maxStains = 80
    public static let hitRadiusX = 0.032
    public static let hitRadiusY = 0.022

    // Full-stage normalized coordinates aligned to OverlayWindowView.battleModeStage (450x800):
    // Red panel occupies x = 0.022...0.337; Blue panel occupies x = 0.663...0.978;
    // Panels span y = 0.18...0.84, with rows starting below the panel header at y ≈ 0.232.
    public static let redCorridorBaseX = 0.377
    public static let blueCorridorBaseX = 0.623
    public static let panelFirstRowCenterY = 0.232
    public static let panelRowPitchY = 0.043
    public static let panelMinSoldierY = 0.220
    public static let panelMaxSoldierY = 0.818

    public private(set) var soldiers: [ArenaSoldierState] = []
    public private(set) var muzzleFlashes: [ArenaMuzzleFlash] = []
    public private(set) var bullets: [ArenaBullet] = []
    public private(set) var particles: [ArenaBloodParticle] = []
    public private(set) var stains: [ArenaBloodStain] = []
    public private(set) var specialUnits: [ArenaSpecialUnit] = []
    public private(set) var spotlights: [ArenaPowerUpSpotlight] = []
    public private(set) var bombs: [ArenaBomb] = []
    public private(set) var explosions: [ArenaExplosion] = []

    /// Owner IDs currently transformed into a special attack sprite (Bazooka, Kamikaze, or Tank).
    public var transformedOwnerIds: Set<String> {
        var ids = Set<String>()
        for u in specialUnits where !u.ownerId.isEmpty {
            ids.insert(u.ownerId)
        }
        return ids
    }

    private var elapsedSec: Double = 0
    private var nextShotAtSecByUser: [String: Double] = [:]
    private var firingVisualUntilSecByUser: [String: Double] = [:]
    private var hitFlashUntilSecByUser: [String: Double] = [:]
    private var knockdownUntilSecByUser: [String: Double] = [:]

    private let randomUnitFn: () -> Double

    public init(randomUnitFn: @escaping () -> Double = { Double.random(in: 0..<1) }) {
        self.randomUnitFn = randomUnitFn
    }

    public static func segmentHitsBox(
        x0: Double, y0: Double, x1: Double, y1: Double,
        cx: Double, cy: Double, rx: Double, ry: Double
    ) -> Bool {
        let minX = cx - rx
        let maxX = cx + rx
        let minY = cy - ry
        let maxY = cy + ry
        let dx = x1 - x0
        let dy = y1 - y0
        var tMin = 0.0
        var tMax = 1.0

        if abs(dx) < 1e-6 {
            if x0 < minX || x0 > maxX { return false }
        } else {
            var t1 = (minX - x0) / dx
            var t2 = (maxX - x0) / dx
            if t1 > t2 { swap(&t1, &t2) }
            tMin = max(tMin, t1)
            tMax = min(tMax, t2)
            if tMin > tMax { return false }
        }

        if abs(dy) < 1e-6 {
            if y0 < minY || y0 > maxY { return false }
        } else {
            var t1 = (minY - y0) / dy
            var t2 = (maxY - y0) / dy
            if t1 > t2 { swap(&t1, &t2) }
            tMin = max(tMin, t1)
            tMax = min(tMax, t2)
            if tMin > tMax { return false }
        }

        return true
    }

    public func reset() {
        soldiers.removeAll()
        muzzleFlashes.removeAll()
        bullets.removeAll()
        particles.removeAll()
        stains.removeAll()
        specialUnits.removeAll()
        spotlights.removeAll()
        bombs.removeAll()
        explosions.removeAll()
        nextShotAtSecByUser.removeAll()
        firingVisualUntilSecByUser.removeAll()
        hitFlashUntilSecByUser.removeAll()
        knockdownUntilSecByUser.removeAll()
        elapsedSec = 0
    }

    public func fireBotShot(botId: String = BattleAiDefender.aiDefenderId) {
        guard let bot = soldiers.first(where: { $0.id == botId && !$0.isKnockedDown }) else { return }
        spawnTracerBullet(from: bot)
        firingVisualUntilSecByUser[botId] = elapsedSec + 0.34
    }

    public func triggerGiftAttack(
        attack: BattleGiftAttackType,
        team: BattleTeam,
        senderId: String,
        senderName: String
    ) -> [CombatSoundCue] {
        let cues: [CombatSoundCue] = [.specialLaunch(attack: attack)]
        let sender = soldiers.first { $0.id == senderId }
        let enemies = soldiers.filter { $0.team != team }
        let startY = sender?.y ?? (0.28 + randomUnitFn() * 0.42)

        let startX = team == .red ? 0.337 : 0.663
        let launchX = team == .red ? 0.388 : 0.612
        spawnPowerUpSpotlight(x: launchX, y: startY, team: team, attack: attack)

        if attack == .airstrike {
            let enemyMinX = team == .red ? 0.58 : 0.08
            let enemyMaxX = team == .red ? 0.92 : 0.42
            for i in 0..<12 {
                let bx = enemyMinX + randomUnitFn() * (enemyMaxX - enemyMinX)
                let targetY = 0.24 + randomUnitFn() * 0.54
                let bomb = ArenaBomb(
                    id: UUID(),
                    team: team,
                    x: bx,
                    y: -0.06,
                    targetY: targetY,
                    vy: 0.72 + randomUnitFn() * 0.28,
                    delaySec: 0.45 + Double(i) * 0.11
                )
                bombs.append(bomb)
            }
            return cues
        }

        let targetX = team == .red ? 0.642 : 0.358
        let targetY: Double = {
            guard !enemies.isEmpty else { return startY }
            let ys = enemies.map(\.y)
            return ((ys.min() ?? startY) + (ys.max() ?? startY)) * 0.5
        }()

        let speed = attack == .kamikaze ? 0.46 : 0.0
        let unit = ArenaSpecialUnit(
            id: UUID(),
            ownerId: senderId,
            attack: attack,
            team: team,
            senderName: senderName,
            startX: startX,
            launchX: launchX,
            x: startX,
            y: startY,
            vx: team == .red ? speed : -speed,
            targetX: targetX,
            targetY: targetY,
            phase: .emerge,
            phaseTimer: 0,
            ageSec: 0,
            animProgress: 0,
            projectileX: nil,
            projectileY: nil,
            projectileVx: 0,
            projectileVy: 0,
            exploded: false
        )
        specialUnits.append(unit)
        if specialUnits.count > 16 {
            specialUnits.removeFirst(specialUnits.count - 16)
        }
        return cues
    }

    @discardableResult
    public func step(
        dtSec: Double,
        isPaused: Bool,
        teamStore: BattleTeamStore,
        nowMs: Int64
    ) -> [CombatSoundCue] {
        let redEntries = teamStore.getVisibleTeamEntries(.red, nowMs: nowMs)
        let blueEntries = teamStore.getVisibleTeamEntries(.blue, nowMs: nowMs)
        syncSoldiers(red: redEntries, blue: blueEntries, nowMs: nowMs)

        guard !isPaused else { return [] }
        let dt = max(0.0, min(dtSec, 0.08))
        guard dt > 0 else { return [] }
        elapsedSec += dt

        var cues: [CombatSoundCue] = []
        let transformed = transformedOwnerIds
        let visibleById = Dictionary(uniqueKeysWithValues: soldiers.map { ($0.id, $0) })
        let allActiveEntries = redEntries + blueEntries

        // 1. Automatic firing & starter points for ALL active team members (including off-screen
        // players beyond the 14 visible sprites). Uses precomputed `entry.isFiring` / `entry.ammo`
        // for O(N) performance and skips off-screen players once their starter points are complete.
        for entry in allActiveEntries where !entry.isBot {
            let userId = entry.id
            let visibleSoldier = visibleById[userId]
            let needsStarterPoints = !entry.hasInteracted && entry.ammo > 0
            guard visibleSoldier != nil || needsStarterPoints else {
                nextShotAtSecByUser.removeValue(forKey: userId)
                continue
            }

            let isKnocked = (knockdownUntilSecByUser[userId] ?? 0) > elapsedSec
            if isKnocked || transformed.contains(userId) || !entry.isFiring {
                nextShotAtSecByUser.removeValue(forKey: userId)
                continue
            }

            let nextAt: Double
            if let existing = nextShotAtSecByUser[userId] {
                nextAt = existing
            } else {
                let initial = elapsedSec + randomUnitFn() * 0.22
                nextShotAtSecByUser[userId] = initial
                nextAt = initial
            }

            if elapsedSec >= nextAt {
                nextShotAtSecByUser[userId] = elapsedSec + Self.shotIntervalSec * (0.9 + randomUnitFn() * 0.2)
                if let shot = teamStore.consumeVisualShot(userId: userId, nowMs: nowMs),
                   let visibleSoldier {
                    spawnTracerBullet(from: visibleSoldier)
                    firingVisualUntilSecByUser[userId] = elapsedSec + 0.34
                    cues.append(.bulletShot(team: shot.team))
                }
            }
        }

        // 2. Advance muzzle flashes
        muzzleFlashes = muzzleFlashes.compactMap { f in
            var copy = f
            copy.ttlSec -= dt
            return copy.ttlSec > 0 ? copy : nil
        }

        // 3. Advance bullets + swept collision detection
        var remainingBullets: [ArenaBullet] = []
        for var b in bullets {
            b.prevX = b.x
            b.prevY = b.y
            b.x += b.vx * dt
            b.y += b.vy * dt
            guard b.x >= -0.05 && b.x <= 1.05 && b.y >= -0.05 && b.y <= 1.05 else {
                continue
            }

            if let hitIdx = soldiers.firstIndex(where: { s in
                s.team != b.team && !s.isKnockedDown &&
                    Self.segmentHitsBox(
                        x0: b.prevX, y0: b.prevY, x1: b.x, y1: b.y,
                        cx: s.x, cy: s.y, rx: Self.hitRadiusX, ry: Self.hitRadiusY
                    )
            }) {
                let target = soldiers[hitIdx]
                hitFlashUntilSecByUser[target.id] = elapsedSec + 0.14
                spawnBloodBurst(x: target.x, y: target.y, impactVx: b.vx, count: 8)
                continue
            }
            remainingBullets.append(b)
        }
        bullets = remainingBullets

        // 4. Advance special gift attack units (Bazooka, Kamikaze, Tank)
        var nextUnits: [ArenaSpecialUnit] = []
        for var unit in specialUnits {
            unit.ageSec += dt
            unit.phaseTimer += dt
            let dir: Double = unit.team == .red ? 1.0 : -1.0

            switch unit.attack {
            case .bazooka, .tank:
                let emergeDur = unit.attack == .tank ? 0.55 : 0.45
                let aimDur = unit.attack == .tank ? 0.65 : 0.55
                let projSpeed = unit.attack == .tank ? 0.90 : 0.82
                unit.animProgress += dt * (unit.attack == .tank ? 10.0 : 8.0)

                switch unit.phase {
                case .emerge:
                    let p = min(1.0, unit.phaseTimer / emergeDur)
                    let eased = 1.0 - pow(1.0 - p, 3.0)
                    unit.x = unit.startX + (unit.launchX - unit.startX) * eased
                    if p >= 1.0 {
                        unit.x = unit.launchX
                        unit.phase = .aim
                        unit.phaseTimer = 0
                    }
                case .aim:
                    if unit.phaseTimer >= aimDur {
                        unit.phase = .fire
                        unit.phaseTimer = 0
                        let px = unit.x + dir * 0.045
                        let py = unit.y - 0.004
                        let dx = unit.targetX - px
                        let dy = unit.targetY - py
                        let dist = max(0.001, hypot(dx, dy))
                        unit.projectileX = px
                        unit.projectileY = py
                        unit.projectileVx = (dx / dist) * projSpeed
                        unit.projectileVy = (dy / dist) * projSpeed
                    }
                case .fire:
                    if let px = unit.projectileX, let py = unit.projectileY {
                        let nx = px + unit.projectileVx * dt
                        let ny = py + unit.projectileVy * dt
                        unit.projectileX = nx
                        unit.projectileY = ny
                        let reached = dir > 0 ? (nx >= unit.targetX) : (nx <= unit.targetX)
                        if reached {
                            unit.projectileX = nil
                            unit.projectileY = nil
                            unit.exploded = true
                            unit.phase = .done
                            unit.phaseTimer = 0
                            triggerImpactAt(x: unit.targetX, y: unit.targetY, team: unit.team, attack: unit.attack, impactVx: unit.projectileVx)
                            cues.append(.explosion(attack: unit.attack))
                            cues.append(.enemyPanelShake(targetTeam: unit.team.opposite))
                        }
                    } else if unit.phaseTimer >= 0.35 {
                        continue
                    }
                case .charge, .done:
                    if unit.phaseTimer >= 0.35 {
                        continue
                    }
                }
                nextUnits.append(unit)

            case .kamikaze:
                unit.animProgress += dt * 14.0
                switch unit.phase {
                case .emerge:
                    let p = min(1.0, unit.phaseTimer / 0.45)
                    let eased = 1.0 - pow(1.0 - p, 3.0)
                    unit.x = unit.startX + (unit.launchX - unit.startX) * eased
                    if p >= 1.0 {
                        unit.x = unit.launchX
                        unit.phase = .aim
                        unit.phaseTimer = 0
                    }
                case .aim:
                    if unit.phaseTimer >= 0.55 {
                        unit.phase = .charge
                        unit.phaseTimer = 0
                    }
                case .charge:
                    let dx = unit.targetX - unit.x
                    let dy = unit.targetY - unit.y
                    let dist = hypot(dx, dy)
                    let stepDist = 0.52 * dt
                    if dist <= max(0.02, stepDist) || unit.ageSec > 5.0 {
                        unit.exploded = true
                        triggerImpactAt(x: unit.targetX, y: unit.targetY, team: unit.team, attack: .kamikaze, impactVx: dir * 0.4)
                        cues.append(.explosion(attack: .kamikaze))
                        cues.append(.enemyPanelShake(targetTeam: unit.team.opposite))
                        continue
                    }
                    unit.x += (dx / dist) * stepDist
                    unit.y += (dy / dist) * stepDist
                case .fire, .done:
                    continue
                }
                nextUnits.append(unit)

            case .airstrike:
                continue
            }
        }
        specialUnits = nextUnits

        // 5. Advance airstrike bombs
        var nextBombs: [ArenaBomb] = []
        for var bomb in bombs {
            if bomb.delaySec > 0 {
                bomb.delaySec -= dt
                nextBombs.append(bomb)
                continue
            }
            bomb.y += bomb.vy * dt
            if bomb.y >= bomb.targetY {
                triggerImpactAt(x: bomb.x, y: bomb.targetY, team: bomb.team, attack: .airstrike, impactVx: bomb.team == .red ? 0.3 : -0.3)
                cues.append(.explosion(attack: .airstrike))
                cues.append(.enemyPanelShake(targetTeam: bomb.team.opposite))
                continue
            }
            nextBombs.append(bomb)
        }
        bombs = nextBombs

        // 6. Update power-up spotlights, gravity blood particles, stains & explosions
        spotlights = spotlights.compactMap { sp in
            var copy = sp
            copy.lifeSec -= dt
            guard copy.lifeSec > 0 else { return nil }
            for idx in copy.sparks.indices {
                copy.sparks[idx].x += copy.sparks[idx].vx * dt
                copy.sparks[idx].y += copy.sparks[idx].vy * dt
            }
            return copy
        }
        particles = particles.compactMap { p in
            var copy = p
            copy.lifeSec += dt
            guard copy.lifeSec < copy.maxLifeSec else { return nil }
            copy.x += copy.vx * dt
            copy.y += copy.vy * dt
            copy.vy += 0.42 * dt
            copy.vx *= 0.97
            return copy
        }
        explosions = explosions.compactMap { ex in
            var copy = ex
            copy.lifeSec += dt
            return copy.lifeSec < copy.maxLifeSec ? copy : nil
        }
        stains = stains.compactMap { st in
            var copy = st
            copy.alpha -= dt * 0.22
            return copy.alpha > 0.04 ? copy : nil
        }

        // Refresh visual states after updates
        for i in soldiers.indices {
            let sid = soldiers[i].id
            let isFiring = (firingVisualUntilSecByUser[sid] ?? 0) > elapsedSec
            let isKnocked = (knockdownUntilSecByUser[sid] ?? 0) > elapsedSec
            soldiers[i].isFiringVisual = isFiring && !isKnocked
            soldiers[i].isKnockedDown = isKnocked
            soldiers[i].hitFlashRemainingSec = max(0, (hitFlashUntilSecByUser[sid] ?? 0) - elapsedSec)
        }

        return cues
    }

    // MARK: - Private helpers

    private func syncSoldiers(red: [BattlePublicEntry], blue: [BattlePublicEntry], nowMs: Int64) {
        var next: [ArenaSoldierState] = []
        next.reserveCapacity(min(14, red.count) + min(14, blue.count))

        func layout(entries: [BattlePublicEntry], team: BattleTeam) {
            let visible = Array(entries.prefix(14))
            let baseX = team == .red ? Self.redCorridorBaseX : Self.blueCorridorBaseX
            let patrolDir: Double = team == .red ? 1.0 : -1.0

            for (idx, e) in visible.enumerated() {
                let h = Self.stableHash("\(team.rawValue):\(e.id)")
                let phase = Double(h % 628) / 100.0
                let speedX = 1.9 + Double((h >> 4) % 9) * 0.14
                let speedY = 2.6 + Double((h >> 8) % 7) * 0.18

                let isKnocked = (knockdownUntilSecByUser[e.id] ?? 0) > elapsedSec
                let isFiring = !isKnocked && (firingVisualUntilSecByUser[e.id] ?? 0) > elapsedSec

                // Freeze patrol while knocked down on the ground
                let patrolX = isKnocked ? 0.0 : patrolDir * (sin(elapsedSec * speedX + phase) * 0.014 + 0.002)
                let patrolY = isKnocked ? 0.0 : sin(elapsedSec * speedY + phase * 1.37) * 0.004

                let rawY = Self.panelFirstRowCenterY + Double(idx) * Self.panelRowPitchY
                guard rawY <= Self.panelMaxSoldierY + 0.015 else { continue }
                let yPos = min(Self.panelMaxSoldierY, max(Self.panelMinSoldierY, rawY + patrolY))

                let walkFps = isFiring ? 11.0 : 7.0
                let frame = isKnocked ? 0 : (Int(floor(elapsedSec * walkFps + Double(h % 4))) & 3)

                next.append(
                    ArenaSoldierState(
                        id: e.id,
                        username: e.username,
                        team: team,
                        isBot: e.isBot,
                        x: baseX + patrolX,
                        y: yPos,
                        patrolPhase: elapsedSec * walkFps + phase,
                        frameIndex: frame,
                        isFiringVisual: isFiring,
                        isKnockedDown: isKnocked,
                        hitFlashRemainingSec: max(0, (hitFlashUntilSecByUser[e.id] ?? 0) - elapsedSec)
                    )
                )
            }
        }

        layout(entries: red, team: .red)
        layout(entries: blue, team: .blue)
        soldiers = next
    }

    private func spawnTracerBullet(from soldier: ArenaSoldierState) {
        let enemies = soldiers.filter { $0.team != soldier.team && !$0.isKnockedDown }
        let dir: Double = soldier.team == .red ? 1.0 : -1.0
        let barrelX = soldier.x + dir * 0.028
        let barrelY = soldier.y - 0.002

        var angle = dir > 0 ? 0.0 : Double.pi
        if !enemies.isEmpty && randomUnitFn() < 0.72 {
            let picked = enemies[Int(randomUnitFn() * Double(enemies.count)) % enemies.count]
            let aimAngle = atan2(picked.y - barrelY, picked.x - barrelX)
            angle = aimAngle + (randomUnitFn() - 0.5) * 0.22
        } else {
            angle += (randomUnitFn() - 0.5) * 0.78
        }

        let bullet = ArenaBullet(
            id: UUID(),
            team: soldier.team,
            x: barrelX,
            y: barrelY,
            prevX: barrelX,
            prevY: barrelY,
            vx: cos(angle) * Self.bulletSpeedNormPerSec,
            vy: sin(angle) * Self.bulletSpeedNormPerSec
        )
        bullets.append(bullet)
        if bullets.count > Self.maxBullets {
            bullets.removeFirst(bullets.count - Self.maxBullets)
        }

        muzzleFlashes.append(
            ArenaMuzzleFlash(id: UUID(), x: barrelX, y: barrelY, team: soldier.team, ttlSec: 0.085, maxTtlSec: 0.085)
        )
        if muzzleFlashes.count > 40 {
            muzzleFlashes.removeFirst(muzzleFlashes.count - 40)
        }
    }

    private func spawnPowerUpSpotlight(x: Double, y: Double, team: BattleTeam, attack: BattleGiftAttackType) {
        var sparks: [ArenaSpotlightSpark] = []
        sparks.reserveCapacity(14)
        for _ in 0..<14 {
            sparks.append(
                ArenaSpotlightSpark(
                    x: x + (randomUnitFn() - 0.5) * 0.066,
                    y: y + (randomUnitFn() - 0.5) * 0.026,
                    vx: (randomUnitFn() - 0.5) * 0.115,
                    vy: -(0.065 + randomUnitFn() * 0.11),
                    size: 1.8 + randomUnitFn() * 2.4
                )
            )
        }
        spotlights.append(
            ArenaPowerUpSpotlight(
                id: UUID(),
                x: x,
                y: y,
                team: team,
                attack: attack,
                lifeSec: 1.95,
                maxLifeSec: 1.95,
                sparks: sparks
            )
        )
        if spotlights.count > 16 {
            spotlights.removeFirst(spotlights.count - 16)
        }
    }

    private func triggerImpactAt(x: Double, y: Double, team: BattleTeam, attack: BattleGiftAttackType, impactVx: Double) {
        let maxLife = attack == .bazooka ? 0.75 : 0.60
        explosions.append(ArenaExplosion(id: UUID(), x: x, y: y, attack: attack, lifeSec: 0, maxLifeSec: maxLife))
        spawnBloodBurst(x: x, y: y, impactVx: impactVx, count: attack == .airstrike ? 14 : 10)
        let radiusY = attack == .tank ? 0.19 : (attack == .kamikaze ? 0.155 : 0.13)
        let knockdownSec = attack == .tank ? 4.0 : (attack == .kamikaze ? 3.4 : 2.8)
        for soldier in soldiers where soldier.team != team {
            if abs(soldier.y - y) <= radiusY {
                knockdownUntilSecByUser[soldier.id] = elapsedSec + knockdownSec
                hitFlashUntilSecByUser[soldier.id] = elapsedSec + 0.22
            }
        }
    }

    private func spawnBloodBurst(x: Double, y: Double, impactVx: Double, count: Int) {
        stains.append(
            ArenaBloodStain(
                id: UUID(),
                x: x + (randomUnitFn() - 0.5) * 0.02,
                y: y + 0.011 + (randomUnitFn() - 0.5) * 0.005,
                radius: 0.012 + randomUnitFn() * 0.010,
                alpha: 0.62
            )
        )
        if stains.count > Self.maxStains {
            stains.removeFirst(stains.count - Self.maxStains)
        }
        let baseAngle = impactVx >= 0 ? 0.0 : Double.pi
        for _ in 0..<count {
            let spread = (randomUnitFn() - 0.5) * Double.pi * 1.15
            let angle = baseAngle + spread
            let speed = 0.11 + randomUnitFn() * 0.28
            particles.append(
                ArenaBloodParticle(
                    id: UUID(),
                    x: x,
                    y: y + (randomUnitFn() - 0.5) * 0.008,
                    vx: cos(angle) * speed,
                    vy: sin(angle) * speed - 0.06,
                    radius: 0.0035 + randomUnitFn() * 0.005,
                    lifeSec: 0,
                    maxLifeSec: 0.42 + randomUnitFn() * 0.42
                )
            )
        }
        if particles.count > Self.maxParticles {
            particles.removeFirst(particles.count - Self.maxParticles)
        }
    }

    private static func stableHash(_ text: String) -> UInt32 {
        var h: UInt32 = 2166136261
        for byte in text.utf8 {
            h ^= UInt32(byte)
            h = h &* 16777619
        }
        return h
    }
}
