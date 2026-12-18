import AppKit
import Foundation

public actor AvatarCache {
    public static let shared = AvatarCache()

    private let dataCache = NSCache<NSString, NSData>()
    private var hdUrlCache: [String: (url: URL, cachedAt: Date)] = [:]
    private let session: URLSession
    private let hdSession: URLSession

    public init() {
        let imgConfig = URLSessionConfiguration.default
        imgConfig.timeoutIntervalForRequest = 5.0
        imgConfig.timeoutIntervalForResource = 7.0
        imgConfig.urlCache = URLCache(memoryCapacity: 32 * 1024 * 1024, diskCapacity: 96 * 1024 * 1024)
        self.session = URLSession(configuration: imgConfig)

        let hdConfig = URLSessionConfiguration.default
        hdConfig.timeoutIntervalForRequest = 1.5
        hdConfig.timeoutIntervalForResource = 2.0
        self.hdSession = URLSession(configuration: hdConfig)

        dataCache.countLimit = 200
        dataCache.totalCostLimit = 24 * 1024 * 1024
    }

    public func loadAvatarData(urlString: String?, uniqueId: String = "") async -> Data? {
        if let cached = cachedData(forKey: urlString) {
            return cached
        }

        if let raw = urlString, let parsed = URL(string: raw), parsed.isFileURL {
            if let fileData = try? Data(contentsOf: parsed), NSImage(data: fileData) != nil {
                dataCache.setObject(fileData as NSData, forKey: raw as NSString, cost: fileData.count)
                return fileData
            }
        }

        var candidateUrls: [URL] = []
        if let raw = urlString, let parsed = URL(string: raw), isAllowedUrl(parsed) {
            if let upgraded = buildHighResCandidate(from: parsed) {
                candidateUrls.append(upgraded)
            }
            candidateUrls.append(parsed)
        }

        for url in candidateUrls {
            if let bytes = await fetchImageData(url: url) {
                dataCache.setObject(bytes as NSData, forKey: url.absoluteString as NSString, cost: bytes.count)
                if let urlString {
                    dataCache.setObject(bytes as NSData, forKey: urlString as NSString, cost: bytes.count)
                }
                return bytes
            }
        }

        let handle = uniqueId.trimmingCharacters(in: CharacterSet(charactersIn: "@ "))
        if !handle.isEmpty, let hdUrl = await resolveHdProfileAvatarUrl(uniqueId: handle),
           let hdBytes = await fetchImageData(url: hdUrl) {
            dataCache.setObject(hdBytes as NSData, forKey: hdUrl.absoluteString as NSString, cost: hdBytes.count)
            if let urlString {
                dataCache.setObject(hdBytes as NSData, forKey: urlString as NSString, cost: hdBytes.count)
            }
            return hdBytes
        }

        return nil
    }

    private func cachedData(forKey key: String?) -> Data? {
        guard let key, !key.isEmpty else { return nil }
        return dataCache.object(forKey: key as NSString) as Data?
    }

    private func fetchImageData(url: URL) async -> Data? {
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36", forHTTPHeaderField: "User-Agent")
        req.setValue("image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")
        do {
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode),
                  NSImage(data: data) != nil else {
                return nil
            }
            return data
        } catch {
            return nil
        }
    }

    private func resolveHdProfileAvatarUrl(uniqueId: String) async -> URL? {
        let key = uniqueId.lowercased()
        if let entry = hdUrlCache[key], Date().timeIntervalSince(entry.cachedAt) < 1800 {
            return entry.url
        }
        guard let encoded = uniqueId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let profileUrl = URL(string: "https://www.tiktok.com/@\(encoded)") else {
            return nil
        }
        var req = URLRequest(url: profileUrl)
        req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36", forHTTPHeaderField: "User-Agent")
        req.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")
        do {
            let (data, response) = try await hdSession.data(for: req)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                  let html = String(data: data, encoding: .utf8) else {
                return nil
            }
            let pattern = #""avatar(?:Larger|Medium)"\s*:\s*"(https?:[^"]+)""#
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..<html.endIndex, in: html)),
                  let range = Range(match.range(at: 1), in: html) else {
                return nil
            }
            let unescaped = String(html[range])
                .replacingOccurrences(of: "\\u002F", with: "/")
                .replacingOccurrences(of: "\\/", with: "/")
                .replacingOccurrences(of: "\\u0026", with: "&")
            guard let resolved = URL(string: unescaped), isAllowedUrl(resolved) else { return nil }
            if hdUrlCache.count >= 500, let oldest = hdUrlCache.keys.first {
                hdUrlCache.removeValue(forKey: oldest)
            }
            hdUrlCache[key] = (resolved, Date())
            return resolved
        } catch {
            return nil
        }
    }

    private func buildHighResCandidate(from url: URL) -> URL? {
        guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        if comps.queryItems?.contains(where: { $0.name == "x-signature" }) == true {
            return nil
        }
        let original = url.absoluteString
        let upgraded = original
            .replacingOccurrences(
                of: #"(~[a-z0-9-]+_)(?:72|100)x(?:72|100)(\.[a-z]+)"#,
                with: "$1720x720$2",
                options: [.regularExpression, .caseInsensitive]
            )
            .replacingOccurrences(
                of: #"(:(?:cropcenter|tiktok-shrink):)(?:72|100):(?:72|100)(\.[a-z]+)"#,
                with: "$1720:720$2",
                options: [.regularExpression, .caseInsensitive]
            )
        guard upgraded != original else { return nil }
        return URL(string: upgraded)
    }

    private func isAllowedUrl(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" else {
            return false
        }
        return url.host != nil
    }
}
