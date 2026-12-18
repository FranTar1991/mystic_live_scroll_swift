import Foundation
import MysticCore
import MysticPlatform

extension MysticAppStore {
    public func sendSimulated(_ event: LiveInputEvent) {
        let nowMs = currentNowMs()
        let effects = engine.handleEvent(event, nowMs: nowMs)
        applyEffects(effects, nowMs: nowMs)
        syncSnapshot(nowMs: nowMs)
    }

    public func nextSampleOption(forIndex idx: Int? = nil) -> SamplePortraitOption? {
        guard !allSamplePortraits.isEmpty else { return nil }
        let pickIdx = idx ?? simCounter
        return allSamplePortraits[abs(pickIdx) % allSamplePortraits.count]
    }

    public func nextSamplePortraitUrl(forIndex idx: Int? = nil) -> String? {
        nextSampleOption(forIndex: idx)?.fileUrl.absoluteString
    }

    private func resolveAvatarForTypedUsername(_ cleanUsername: String, explicitUrl: String?) -> String? {
        if let explicitUrl, !explicitUrl.isEmpty {
            return explicitUrl
        }
        let normalized = cleanUsername.lowercased()
            .replacingOccurrences(of: " ", with: "_")
            .replacingOccurrences(of: "@", with: "")
        if let matched = allSamplePortraits.first(where: {
            $0.username.lowercased() == normalized ||
            $0.displayName.lowercased() == cleanUsername.lowercased()
        }) {
            return matched.fileUrl.absoluteString
        }
        return AudioEngineManager.resolveAssetUrl(named: "default-portrait.jpg")?.absoluteString
    }

    private func resolveSimulatedViewer(username: String?, avatarUrl: String?) -> LiveViewer {
        let trimmed = (username ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "@ "))
        if !trimmed.isEmpty {
            let cleanKey = trimmed.lowercased()
            let resolvedUrl = resolveAvatarForTypedUsername(trimmed, explicitUrl: avatarUrl)
            return LiveViewer(id: "sim_\(cleanKey)", uniqueId: cleanKey, username: trimmed, avatarUrl: resolvedUrl)
        }
        if let sample = nextSampleOption(forIndex: simCounter) {
            let cleanKey = sample.username.lowercased()
            return LiveViewer(id: "sim_\(cleanKey)", uniqueId: cleanKey, username: sample.displayName, avatarUrl: sample.fileUrl.absoluteString)
        }
        return LiveViewer(id: "sim_guest_\(simCounter)", uniqueId: "guest_\(simCounter)", username: "Guest\(simCounter)", avatarUrl: nil)
    }

    public func drawSimulatedPortrait(username: String, category: GiftCategory, customAvatarUrl: String? = nil) {
        simCounter += 1
        let trimmed = username.trimmingCharacters(in: CharacterSet(charactersIn: "@ "))
        let fallbackName = nextSampleOption(forIndex: simCounter)?.username ?? "viewer_\(simCounter)"
        let viewer = resolveSimulatedViewer(username: trimmed.isEmpty ? fallbackName : trimmed, avatarUrl: customAvatarUrl)
        enqueueSimulated(viewer: viewer, category: category)
    }

    private func enqueueSimulated(viewer: LiveViewer, category: GiftCategory) {
        if category == .viewer {
            sendSimulated(.join(viewer: viewer, isFake: true))
        } else {
            let coins: Int
            let giftName: String
            switch category {
            case .small: coins = 1; giftName = "Rose"
            case .medium: coins = 10; giftName = "Baby Dino"
            case .big: coins = 25; giftName = "Perfume"
            case .superBig: coins = 50; giftName = "Doughnut"
            case .viewer: coins = 0; giftName = ""
            }
            sendSimulated(.gift(viewer: viewer, giftName: giftName, coins: coins, quantity: 1, isFake: false))
        }
    }

    public func sendSimulatedGiftOption(_ option: SimulatedGiftOption, quantity: Int, username: String? = nil, avatarUrl: String? = nil) {
        simCounter += 1
        let viewer = resolveSimulatedViewer(username: username, avatarUrl: avatarUrl)
        sendSimulated(.gift(viewer: viewer, giftName: option.giftName, coins: option.coins * max(1, quantity), quantity: max(1, quantity), isFake: false))
    }

    public func testStackedGifts() {
        simCounter += 1
        let sample = nextSampleOption(forIndex: simCounter)
        let name = sample?.username ?? "elena_vip"
        let viewer = LiveViewer(id: "sim_stack_\(name.lowercased())", uniqueId: name.lowercased(), username: sample?.displayName ?? name, avatarUrl: sample?.fileUrl.absoluteString)
        sendSimulated(.gift(viewer: viewer, giftName: "Rose", coins: 8, quantity: 8, isFake: false))
        sendSimulated(.gift(viewer: viewer, giftName: "Doughnut", coins: 210, quantity: 7, isFake: false))
    }

    public func simulateBurstQueue() {
        let tiers: [GiftCategory] = [.viewer, .small, .big]
        for tier in tiers {
            simCounter += 1
            if let sample = nextSampleOption(forIndex: simCounter) {
                let v = LiveViewer(id: "sim_\(sample.username.lowercased())_\(simCounter)", uniqueId: sample.username, username: sample.displayName, avatarUrl: sample.fileUrl.absoluteString)
                enqueueSimulated(viewer: v, category: tier)
            }
        }
    }

    public func simulateBatchUsers(tier: String, count: Int) {
        let clamped = max(1, min(50, count))
        let categories: [GiftCategory] = [.viewer, .small, .medium, .big, .superBig]
        for i in 0..<clamped {
            simCounter += 1
            let picked: GiftCategory
            switch tier {
            case "viewer": picked = .viewer
            case "small": picked = .small
            case "medium": picked = .medium
            case "big": picked = .big
            case "super_big": picked = .superBig
            default: picked = categories[i % categories.count]
            }
            if let sample = nextSampleOption(forIndex: simCounter) {
                let v = LiveViewer(id: "sim_\(sample.username.lowercased())_\(simCounter)", uniqueId: "\(sample.username.lowercased())_\(simCounter)", username: sample.displayName, avatarUrl: sample.fileUrl.absoluteString)
                enqueueSimulated(viewer: v, category: picked)
            } else {
                drawSimulatedPortrait(username: "User\(simCounter)", category: picked)
            }
        }
    }

    public func simulateNextViewerJoin() {
        simCounter += 1
        let sample = nextSampleOption(forIndex: simCounter)
        let name = sample?.displayName ?? "LunaDraw"
        let uid = (sample?.username ?? name).lowercased()
        sendSimulated(.join(viewer: LiveViewer(id: "sim_\(uid)_\(simCounter)", uniqueId: "\(uid)_\(simCounter)", username: name, avatarUrl: sample?.fileUrl.absoluteString), isFake: true))
    }

    public func simulateGift(coins: Int, giftName: String) {
        simCounter += 1
        let sample = nextSampleOption(forIndex: simCounter)
        let name = sample?.displayName ?? "ElenaVIP"
        let uid = sample?.username ?? name.lowercased()
        sendSimulated(.gift(
            viewer: LiveViewer(id: "sim_\(uid)", uniqueId: uid, username: name, avatarUrl: sample?.fileUrl.absoluteString),
            giftName: giftName,
            coins: coins,
            quantity: 1,
            isFake: false
        ))
    }

    public func simulateLikesAction(username: String? = nil, avatarUrl: String? = nil, count: Int = 15) {
        let viewer = resolveSimulatedViewer(username: username, avatarUrl: avatarUrl)
        sendSimulated(.like(viewer: viewer, count: count, isFake: false))
    }

    public func simulateChat(_ comment: String, username: String? = nil, avatarUrl: String? = nil) {
        let viewer = resolveSimulatedViewer(username: username, avatarUrl: avatarUrl)
        sendSimulated(.chat(viewer: viewer, comment: comment, isFake: false))
    }

    public func simulateShareAction(username: String? = nil, avatarUrl: String? = nil) {
        let viewer = resolveSimulatedViewer(username: username, avatarUrl: avatarUrl)
        sendSimulated(.share(viewer: viewer))
    }

    public func simulateCountryBurst() {
        let burst: [(username: String, comment: String)] = [
            ("Carlos_NI", "Saludos desde Nicaragua!"),
            ("Sofia_MX", "Arriba México!"),
            ("Mateo_CO", "Colombia presente!"),
            ("Alex_USA", "Watching from USA!"),
            ("Lucia_ES", "España en la casa!")
        ]
        for (idx, item) in burst.enumerated() {
            let url = nextSamplePortraitUrl(forIndex: idx)
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(idx * 350))
                self?.simulateChat(item.comment, username: item.username, avatarUrl: url)
            }
        }
    }

    // MARK: - Battle Mode Studio Actions

    public func addBattlePlayers(count: Int) {
        let clamped = max(1, min(50, count))
        for _ in 0..<clamped {
            simulateNextViewerJoin()
        }
    }

    public func sendBattlePlayerGift(playerId: String, option: SimulatedGiftOption, quantity: Int) {
        let all = redTeam + blueTeam
        guard let target = all.first(where: { $0.id == playerId }) else { return }
        let viewer = LiveViewer(id: target.id, uniqueId: target.id, username: target.username, avatarUrl: target.avatarUrl)
        sendSimulated(.gift(viewer: viewer, giftName: option.giftName, coins: option.coins * max(1, quantity), quantity: max(1, quantity), isFake: false))
    }

    public func sendBattlePlayerInteraction(playerId: String, isLike: Bool) {
        let all = redTeam + blueTeam
        guard let target = all.first(where: { $0.id == playerId }) else { return }
        let viewer = LiveViewer(id: target.id, uniqueId: target.id, username: target.username, avatarUrl: target.avatarUrl)
        if isLike {
            sendSimulated(.like(viewer: viewer, count: 15, isFake: false))
        } else {
            sendSimulated(.chat(viewer: viewer, comment: "Vamos equipo!", isFake: false))
        }
    }

    public func sendBattleBatch(targetTeam: String, isLike: Bool, count: Int) {
        let pool: [BattlePublicEntry]
        switch targetTeam {
        case "red": pool = redTeam.filter { !$0.isBot }
        case "blue": pool = blueTeam.filter { !$0.isBot }
        default: pool = (redTeam + blueTeam).filter { !$0.isBot }
        }
        for entry in pool.prefix(max(1, count)) {
            sendBattlePlayerInteraction(playerId: entry.id, isLike: isLike)
        }
    }

    public func testNewBattleGifter() {
        simCounter += 1
        let sample = samplePortraits.isEmpty ? nil : samplePortraits[simCounter % samplePortraits.count]
        let name = "\(sample?.displayName ?? "Gifter")\(simCounter)"
        let viewer = LiveViewer(id: "sim_new_gifter_\(simCounter)", uniqueId: name.lowercased(), username: name, avatarUrl: sample?.fileUrl.absoluteString)
        sendSimulated(.gift(viewer: viewer, giftName: "Rose", coins: 5, quantity: 5, isFake: false))
    }

    public func resetAllLiveData() {
        clearQueue()
        resetLeaderboard(awardTop3: false)
        recentJoins.removeAll()
        recentGifters.removeAll()
        topGifters.removeAll()
        totalViewersSeen = 0
        eventFeed.removeAll()
    }

    public func testAudio(named filename: String) {
        audio.playSound(named: filename)
    }

    public func testCountdownTick() {
        audio.testCountdownTick()
    }

    public func testSpeech() {
        audio.speak(text: "Gracias por el apoyo en el live!", language: "es-ES")
    }
}
