import Foundation
import Testing
@testable import MysticCore

@Suite("LiveScrollEngine & TikTokProfilesStore")
struct LiveScrollEngineTests {
    @Test func standardRoundScoringAndCountryBonusThroughEngine() {
        let engine = LiveScrollEngine(durationMs: 180_000, nowMs: 10_000)
        let alice = LiveViewer(id: "u1", username: "Alice")

        engine.handleEvent(.join(viewer: alice), nowMs: 10_100)
        engine.handleEvent(.like(viewer: alice, count: 5), nowMs: 10_200)
        let chatEffects = engine.handleEvent(.chat(viewer: alice, comment: "Hola Mexico!"), nowMs: 10_300)
        engine.handleEvent(.gift(viewer: alice, giftName: "Doughnut", coins: 30, quantity: 1), nowMs: 10_400)

        let entry = engine.sortedLeaderboardEntries().first
        // 1 (join) + 10 (5 likes * 2) + 30 (country comment) + 1975 (30c gift) = 2016
        #expect(entry?.points == 2016)
        #expect(chatEffects.contains { effect in
            if case .countryBubble(_, let country) = effect { return country.flag == "🇲🇽" }
            return false
        })
    }

    @Test func battleModePausedChatSwitchAndWarToStandardTransfer() {
        let engine = LiveScrollEngine(durationMs: 180_000, nowMs: 20_000)
        let p1 = LiveViewer(id: "p1", username: "PlayerOne")
        engine.handleEvent(.like(viewer: p1, count: 10), nowMs: 20_100)

        engine.setBattleMode(true, nowMs: 20_200)
        engine.setPaused(true, nowMs: 20_300)

        let switchEffects = engine.handleEvent(.chat(viewer: LiveViewer(id: "newbie", username: "Newbie"), comment: "rojo"), nowMs: 20_400)
        let switchedToRed = switchEffects.contains { effect in
            if case let .battleTeamSwitch(res) = effect {
                return res.switched && res.toTeam == .red
            }
            return false
        }
        #expect(switchedToRed)

        // Switching War -> Normal unpauses clock and preserves players
        engine.setBattleMode(false, nowMs: 20_500)
        #expect(!engine.clock.isPaused)
        #expect(engine.sortedLeaderboardEntries().contains { $0.id == "newbie" })
    }

    @Test func profilesStorePersistsAndMasksApiKeys() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("mystic_profiles_test_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let fileUrl = tmpDir.appendingPathComponent("tiktok-profiles.json")

        let store = TikTokProfilesStore(storeUrl: fileUrl)
        store.upsertProfile(username: "@FranTardencilla", eulerApiKey: "secret_12345678", setActive: true)

        let reloaded = TikTokProfilesStore(storeUrl: fileUrl)
        #expect(reloaded.activeUsername == "FranTardencilla")
        #expect(reloaded.activeProfile()?.keyHint == "secr••••5678")
    }

    @Test func viewerIdentityConsolidatesLikesAndCommentsAcrossSplitTikTokPayloads() {
        let engine = LiveScrollEngine(durationMs: 180_000, nowMs: 10_000)

        // 1. Join carries numeric TikTok userId + uniqueId
        let joinViewer = LiveViewer(id: "7123456", uniqueId: "Maria_Art", username: "María 🎨", avatarUrl: "https://example.com/m.jpg")
        engine.handleEvent(.join(viewer: joinViewer), nowMs: 10_100)

        // 2. Like carries handle as id + empty/generic name
        let likeViewer = LiveViewer(id: "maria_art", uniqueId: "@Maria_Art", username: "Invitado")
        engine.handleEvent(.like(viewer: likeViewer, count: 15), nowMs: 10_200)

        // 3. Chat carries "guest" id + handle
        let chatViewer = LiveViewer(id: "guest", uniqueId: "maria_art", username: "María 🎨")
        engine.handleEvent(.chat(viewer: chatViewer, comment: "Hola!"), nowMs: 10_300)

        let entries = engine.sortedLeaderboardEntries()
        #expect(entries.count == 1)
        #expect(entries.first?.id == "7123456")
        #expect(entries.first?.username == "María 🎨")
        #expect(entries.first?.points == 46) // 1 join + 30 likes + 15 comment
        #expect(entries.first?.likes == 15)
        #expect(entries.first?.comments == 1)
    }

    @Test func viewerIdentityConsolidatesReverseOrderInBattleMode() {
        let engine = LiveScrollEngine(durationMs: 180_000, nowMs: 30_000)
        engine.setBattleMode(true, nowMs: 30_000)

        // Comment arrives first with handle-only id
        let chatFirst = LiveViewer(id: "carlos_99", uniqueId: "carlos_99", username: "Carlos")
        engine.handleEvent(.chat(viewer: chatFirst, comment: "Vamos!"), nowMs: 30_100)

        // Like arrives later with numeric userId + same uniqueId
        let likeLater = LiveViewer(id: "888888", uniqueId: "Carlos_99", username: "Carlos")
        engine.handleEvent(.like(viewer: likeLater, count: 10), nowMs: 30_200)

        let entries = engine.sortedLeaderboardEntries()
        #expect(entries.count == 1)
        #expect(entries.first?.points == 35) // 15 comment + 20 likes
        let redHumans = engine.battleStore.getVisibleTeamEntries(.red, nowMs: 30_300).filter { !$0.isBot }.count
        let blueHumans = engine.battleStore.getVisibleTeamEntries(.blue, nowMs: 30_300).filter { !$0.isBot }.count
        #expect(redHumans + blueHumans == 1)
        #expect(engine.battleAi.activeTeam != nil)
    }
}
