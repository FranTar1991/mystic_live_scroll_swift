import Foundation
import MysticCore

public enum TikTokConnectionPhase: String, Codable, Sendable {
    case disconnected
    case connecting
    case connected
    case error
}

public struct TikTokStatus: Equatable, Codable, Sendable {
    public var status: TikTokConnectionPhase
    public var connected: Bool
    public var username: String
    public var roomId: String?
    public var message: String

    public init(
        status: TikTokConnectionPhase = .disconnected,
        connected: Bool = false,
        username: String = "",
        roomId: String? = nil,
        message: String = "Disconnected until you click Connect"
    ) {
        self.status = status
        self.connected = connected
        self.username = username
        self.roomId = roomId
        self.message = message
    }
}

public protocol TikTokEventSource: AnyObject {
    var onStatus: (@Sendable (TikTokStatus) -> Void)? { get set }
    var onEvent: (@Sendable (LiveInputEvent) -> Void)? { get set }
    func connect(username: String, eulerApiKey: String)
    func disconnect()
    func shutdown()
}

/// Bridges TikTok LIVE WebCast events over a lightweight headless Node worker
/// (`bridge/tiktok-worker.mjs`) with zero Electron/Chromium memory overhead.
public final class TikTokBridgeClient: TikTokEventSource, @unchecked Sendable {
    public var onStatus: (@Sendable (TikTokStatus) -> Void)?
    public var onEvent: (@Sendable (LiveInputEvent) -> Void)?

    private let lock = NSLock()
    private var process: Process?
    private var stdinPipe: Pipe?
    private var stdoutBuffer = Data()
    private let workerScriptUrl: URL?

    public init(workerScriptUrl: URL? = TikTokBridgeClient.discoverWorkerScript()) {
        self.workerScriptUrl = workerScriptUrl
    }

    deinit {
        disconnectAndTerminate()
    }

    public static func discoverWorkerScript() -> URL? {
        var candidates: [URL] = []
        if let bundleRes = Bundle.main.resourceURL {
            candidates.append(bundleRes.appendingPathComponent("bridge/tiktok-worker.mjs"))
        }
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        candidates.append(cwd.appendingPathComponent("bridge/tiktok-worker.mjs"))
        candidates.append(
            FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Desktop/mystic_live_scroll_swift/bridge/tiktok-worker.mjs")
        )
        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    public func connect(username: String, eulerApiKey: String) {
        let cleanUser = TikTokAccountProfile.normalizeUsername(username)
        guard !cleanUser.isEmpty else {
            onStatus?(TikTokStatus(status: .error, connected: false, username: "", message: "Enter a TikTok @username first."))
            return
        }
        guard ensureWorkerRunning() else { return }
        sendCommand([
            "action": "connect",
            "username": cleanUser,
            "eulerApiKey": eulerApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        ])
    }

    public func disconnect() {
        sendCommand(["action": "disconnect"])
    }

    public func shutdown() {
        sendCommand(["action": "quit"])
        disconnectAndTerminate()
    }

    private func ensureWorkerRunning() -> Bool {
        lock.lock()
        defer { lock.unlock() }

        if let proc = process, proc.isRunning {
            return true
        }
        guard let scriptUrl = workerScriptUrl else {
            onStatus?(TikTokStatus(status: .error, connected: false, username: "", message: "bridge/tiktok-worker.mjs not found."))
            return false
        }
        guard let nodePath = resolveNodeBinary() else {
            onStatus?(TikTokStatus(status: .error, connected: false, username: "", message: "Node.js binary not found on PATH."))
            return false
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: nodePath)
        proc.arguments = [scriptUrl.path]

        let inPipe = Pipe()
        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardInput = inPipe
        proc.standardOutput = outPipe
        proc.standardError = errPipe
        stdoutBuffer.removeAll()

        outPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let chunk = handle.availableData
            guard !chunk.isEmpty else { return }
            self?.consumeStdoutChunk(chunk)
        }
        errPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let chunk = handle.availableData
            guard !chunk.isEmpty,
                  let text = String(data: chunk, encoding: .utf8)?
                      .trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else {
                return
            }
            self?.onStatus?(TikTokStatus(
                status: .error,
                connected: false,
                username: "",
                message: "Bridge worker error: \(text.prefix(180))"
            ))
        }
        proc.terminationHandler = { [weak self] _ in
            outPipe.fileHandleForReading.readabilityHandler = nil
            errPipe.fileHandleForReading.readabilityHandler = nil
            self?.lock.lock()
            self?.process = nil
            self?.stdinPipe = nil
            self?.lock.unlock()
        }

        do {
            try proc.run()
            process = proc
            stdinPipe = inPipe
            return true
        } catch {
            onStatus?(TikTokStatus(status: .error, connected: false, username: "", message: "Could not start TikTok worker: \(error.localizedDescription)"))
            return false
        }
    }

    private func disconnectAndTerminate() {
        lock.lock()
        let proc = process
        process = nil
        stdinPipe = nil
        lock.unlock()
        if let proc, proc.isRunning {
            proc.terminate()
        }
    }

    private func sendCommand(_ dict: [String: String]) {
        lock.lock()
        let handle = stdinPipe?.fileHandleForWriting
        lock.unlock()
        guard let handle,
              let data = try? JSONSerialization.data(withJSONObject: dict),
              var line = String(data: data, encoding: .utf8) else {
            return
        }
        line.append("\n")
        if let bytes = line.data(using: .utf8) {
            handle.write(bytes)
        }
    }

    private func consumeStdoutChunk(_ chunk: Data) {
        lock.lock()
        stdoutBuffer.append(chunk)
        var lines: [Data] = []
        let newline = UInt8(ascii: "\n")
        while let idx = stdoutBuffer.firstIndex(of: newline) {
            let lineData = stdoutBuffer.subdata(in: 0..<idx)
            stdoutBuffer.removeSubrange(0...idx)
            if !lineData.isEmpty { lines.append(lineData) }
        }
        lock.unlock()

        for lineData in lines {
            handleWorkerLine(lineData)
        }
    }

    private func handleWorkerLine(_ lineData: Data) {
        guard let rawObj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
              let type = rawObj["type"] as? String,
              let payload = rawObj["payload"] as? [String: Any] else {
            return
        }

        if type == "status" {
            let phase = TikTokConnectionPhase(rawValue: (payload["status"] as? String) ?? "disconnected") ?? .disconnected
            let status = TikTokStatus(
                status: phase,
                connected: (payload["connected"] as? Bool) ?? false,
                username: (payload["username"] as? String) ?? "",
                roomId: payload["roomId"] as? String,
                message: (payload["message"] as? String) ?? ""
            )
            onStatus?(status)
            return
        }

        guard let viewerDict = payload["viewer"] as? [String: Any] else { return }
        let parsedId: String = {
            if let s = viewerDict["id"] as? String { return s }
            if let n = viewerDict["id"] as? NSNumber { return n.stringValue }
            return "guest"
        }()
        let parsedUniqueId: String = {
            let raw = (viewerDict["uniqueId"] as? String) ?? ""
            return raw.trimmingCharacters(in: CharacterSet(charactersIn: "@ ")).lowercased()
        }()
        let viewer = LiveViewer(
            id: parsedId,
            uniqueId: parsedUniqueId,
            username: (viewerDict["username"] as? String) ?? "Invitado",
            avatarUrl: viewerDict["avatarUrl"] as? String
        )

        func parseInt(_ value: Any?, default fallback: Int) -> Int {
            if let i = value as? Int { return i }
            if let n = value as? NSNumber { return n.intValue }
            return fallback
        }

        switch type {
        case "join":
            onEvent?(.join(viewer: viewer, isFake: false))
        case "like":
            let count = parseInt(payload["count"], default: 1)
            onEvent?(.like(viewer: viewer, count: count, isFake: false))
        case "chat":
            let comment = (payload["comment"] as? String) ?? ""
            onEvent?(.chat(viewer: viewer, comment: comment, isFake: false))
        case "gift":
            let giftName = (payload["giftName"] as? String) ?? "Gift"
            let coins = parseInt(payload["coins"], default: 1)
            let quantity = parseInt(payload["quantity"], default: 1)
            let pictureUrl = payload["pictureUrl"] as? String
            onEvent?(.gift(viewer: viewer, giftName: giftName, coins: coins, quantity: quantity, pictureUrl: pictureUrl, isFake: false))
        case "share":
            onEvent?(.share(viewer: viewer))
        default:
            break
        }
    }

    private func resolveNodeBinary() -> String? {
        var candidates = [
            "/opt/homebrew/bin/node",
            "/opt/homebrew/opt/node/bin/node",
            "/usr/local/bin/node",
            "/usr/bin/node"
        ]
        // Support nvm-installed Node versions when launched from Finder/Dock with minimal PATH
        let nvmRoot = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".nvm/versions/node", isDirectory: true)
        if let versions = try? FileManager.default.contentsOfDirectory(atPath: nvmRoot.path) {
            for version in versions.sorted().reversed() {
                candidates.append(nvmRoot.appendingPathComponent("\(version)/bin/node").path)
            }
        }
        for path in candidates where FileManager.default.isExecutableFile(atPath: path) {
            return path
        }
        if let envPath = ProcessInfo.processInfo.environment["PATH"] {
            for dir in envPath.split(separator: ":") {
                let candidate = String(dir) + "/node"
                if FileManager.default.isExecutableFile(atPath: candidate) {
                    return candidate
                }
            }
        }
        return nil
    }
}
