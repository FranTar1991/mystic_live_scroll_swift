import Foundation

public struct TikTokAccountProfile: Codable, Equatable, Identifiable, Sendable {
    public var id: String { username.lowercased() }
    public var username: String
    public var eulerApiKey: String
    public var updatedAtMs: Int64

    public var hasKey: Bool { !eulerApiKey.isEmpty }

    public var keyHint: String {
        let clean = eulerApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return "" }
        if clean.count <= 6 { return "••••" }
        return "\(clean.prefix(4))••••\(clean.suffix(4))"
    }

    public init(username: String, eulerApiKey: String = "", updatedAtMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) {
        self.username = Self.normalizeUsername(username)
        self.eulerApiKey = Self.normalizeApiKey(eulerApiKey)
        self.updatedAtMs = updatedAtMs
    }

    public static func normalizeUsername(_ raw: String) -> String {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasPrefix("@") {
            trimmed.removeFirst()
        }
        return String(trimmed.prefix(64))
    }

    public static func normalizeApiKey(_ raw: String) -> String {
        String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(256))
    }
}

public struct TikTokProfilesSnapshot: Codable, Equatable, Sendable {
    public var activeUsername: String
    public var profiles: [TikTokAccountProfile]

    public init(activeUsername: String = "", profiles: [TikTokAccountProfile] = []) {
        self.activeUsername = activeUsername
        self.profiles = profiles
    }
}

public protocol TikTokProfilesStoring: AnyObject {
    var activeUsername: String { get }
    var profiles: [TikTokAccountProfile] { get }
    func activeProfile() -> TikTokAccountProfile?
    @discardableResult
    func upsertProfile(username: String, eulerApiKey: String?, setActive: Bool) -> TikTokProfilesSnapshot
    @discardableResult
    func selectProfile(username: String) -> TikTokProfilesSnapshot
    @discardableResult
    func deleteProfile(username: String) -> TikTokProfilesSnapshot
}

public final class TikTokProfilesStore: TikTokProfilesStoring {
    public static let maxProfiles = 25

    private let storeUrl: URL
    private var snapshot: TikTokProfilesSnapshot

    public static var defaultStoreUrl: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return appSupport
            .appendingPathComponent("mystic-live-scroll-swift", isDirectory: true)
            .appendingPathComponent("tiktok-profiles.json", isDirectory: false)
    }

    public init(storeUrl: URL = TikTokProfilesStore.defaultStoreUrl) {
        self.storeUrl = storeUrl
        self.snapshot = TikTokProfilesSnapshot()
        load()
    }

    public var activeUsername: String { snapshot.activeUsername }
    public var profiles: [TikTokAccountProfile] { snapshot.profiles }

    public func activeProfile() -> TikTokAccountProfile? {
        if !snapshot.activeUsername.isEmpty,
           let match = snapshot.profiles.first(where: { $0.username.caseInsensitiveCompare(snapshot.activeUsername) == .orderedSame }) {
            return match
        }
        return snapshot.profiles.first
    }

    public func load() {
        guard FileManager.default.fileExists(atPath: storeUrl.path),
              let data = try? Data(contentsOf: storeUrl),
              let decoded = try? JSONDecoder().decode(TikTokProfilesSnapshot.self, from: data) else {
            return
        }
        var seen = Set<String>()
        var cleanProfiles: [TikTokAccountProfile] = []
        for item in decoded.profiles {
            let user = TikTokAccountProfile.normalizeUsername(item.username)
            guard !user.isEmpty else { continue }
            let key = user.lowercased()
            if seen.insert(key).inserted {
                cleanProfiles.append(
                    TikTokAccountProfile(
                        username: user,
                        eulerApiKey: item.eulerApiKey,
                        updatedAtMs: item.updatedAtMs
                    )
                )
            }
            if cleanProfiles.count >= Self.maxProfiles { break }
        }
        let activeMatch = cleanProfiles.first {
            $0.username.caseInsensitiveCompare(TikTokAccountProfile.normalizeUsername(decoded.activeUsername)) == .orderedSame
        }
        snapshot = TikTokProfilesSnapshot(
            activeUsername: activeMatch?.username ?? cleanProfiles.first?.username ?? "",
            profiles: cleanProfiles
        )
    }

    @discardableResult
    public func upsertProfile(username: String, eulerApiKey: String? = nil, setActive: Bool = true) -> TikTokProfilesSnapshot {
        let cleanUser = TikTokAccountProfile.normalizeUsername(username)
        guard !cleanUser.isEmpty else { return snapshot }

        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        if let idx = snapshot.profiles.firstIndex(where: { $0.username.caseInsensitiveCompare(cleanUser) == .orderedSame }) {
            let existing = snapshot.profiles[idx]
            let nextKey = eulerApiKey.map(TikTokAccountProfile.normalizeApiKey) ?? existing.eulerApiKey
            let updated = TikTokAccountProfile(username: cleanUser, eulerApiKey: nextKey, updatedAtMs: nowMs)
            snapshot.profiles.remove(at: idx)
            snapshot.profiles.insert(updated, at: 0)
        } else {
            let created = TikTokAccountProfile(
                username: cleanUser,
                eulerApiKey: eulerApiKey ?? "",
                updatedAtMs: nowMs
            )
            snapshot.profiles.insert(created, at: 0)
            if snapshot.profiles.count > Self.maxProfiles {
                snapshot.profiles = Array(snapshot.profiles.prefix(Self.maxProfiles))
            }
        }
        if setActive || snapshot.activeUsername.isEmpty {
            snapshot.activeUsername = cleanUser
        }
        persist()
        return snapshot
    }

    @discardableResult
    public func selectProfile(username: String) -> TikTokProfilesSnapshot {
        let clean = TikTokAccountProfile.normalizeUsername(username)
        if let match = snapshot.profiles.first(where: { $0.username.caseInsensitiveCompare(clean) == .orderedSame }) {
            snapshot.activeUsername = match.username
            persist()
        }
        return snapshot
    }

    @discardableResult
    public func deleteProfile(username: String) -> TikTokProfilesSnapshot {
        let clean = TikTokAccountProfile.normalizeUsername(username)
        snapshot.profiles.removeAll { $0.username.caseInsensitiveCompare(clean) == .orderedSame }
        if snapshot.activeUsername.caseInsensitiveCompare(clean) == .orderedSame {
            snapshot.activeUsername = snapshot.profiles.first?.username ?? ""
        }
        persist()
        return snapshot
    }

    private func persist() {
        do {
            let dir = storeUrl.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(snapshot)
            try data.write(to: storeUrl, options: [.atomic])
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: storeUrl.path)
        } catch {
            // Keep running cleanly if disk write is restricted
        }
    }
}
