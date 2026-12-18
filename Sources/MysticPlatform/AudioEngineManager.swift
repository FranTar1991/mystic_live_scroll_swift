import AVFoundation
import Foundation
import MysticCore

public final class AudioEngineManager: @unchecked Sendable {
    public var soundEnabled: Bool = true
    public var masterVolume: Float = 0.75
    public var countdownVolume: Float = 0.75

    private let lock = NSLock()
    private var sfxPools: [String: [AVAudioPlayer]] = [:]
    private var activeNamedPlayers: [String: AVAudioPlayer] = [:]
    private var activeSketchPlayer: AVAudioPlayer?
    private let synthEngine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private var synthConfigured: Bool = false
    private var synthIdleStopWorkItem: DispatchWorkItem?
    private var sampleRate: Double = 44_100
    private var tickPhase: Double = 0
    private var subPhase: Double = 0
    private var tickEnv: Float = 0
    private var tickStartFreq: Double = 520
    private var subStartFreq: Double = 95
    private var tickSamplesElapsed: Int = 0
    private var tickDurationSamples: Int = 0
    private var isTicking: Bool = false

    private var popPhase: Double = 0
    private var popEnv: Float = 0
    private var popSamplesElapsed: Int = 0
    private var popDurationSamples: Int = 0
    private var isPopping: Bool = false

    private let speechSynth = AVSpeechSynthesizer()
    private var lastTickSecond: Int?

    public init() {}

    deinit {
        stopAll()
    }

    public func stopAll() {
        synthIdleStopWorkItem?.cancel()
        synthIdleStopWorkItem = nil

        lock.lock()
        let sketch = activeSketchPlayer
        activeSketchPlayer = nil
        let pooled = sfxPools.values.flatMap { $0 }
        sfxPools.removeAll()
        let named = Array(activeNamedPlayers.values)
        activeNamedPlayers.removeAll()
        isTicking = false
        isPopping = false
        lock.unlock()

        var retired: [AVAudioPlayer] = []
        if let sketch {
            sketch.stop()
            retired.append(sketch)
        }
        for p in pooled {
            p.stop()
            retired.append(p)
        }
        for p in named {
            p.stop()
            retired.append(p)
        }
        if !retired.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                _ = retired.count
            }
        }
        if speechSynth.isSpeaking {
            speechSynth.stopSpeaking(at: .immediate)
        }
        if synthEngine.isRunning {
            synthEngine.stop()
        }
        if synthConfigured {
            synthEngine.reset()
        }
    }

    public static func resolveAssetUrl(named filename: String) -> URL? {
        var candidates: [URL] = []
        if let res = Bundle.main.resourceURL {
            candidates.append(res.appendingPathComponent("assets").appendingPathComponent(filename))
        }
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        candidates.append(cwd.appendingPathComponent("Resources/assets").appendingPathComponent(filename))
        candidates.append(
            FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Desktop/mystic_live_scroll_swift/Resources/assets")
                .appendingPathComponent(filename)
        )
        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    public func stopSound(named filename: String) {
        let suffix = filename.hasPrefix("/") ? filename : "/\(filename)"
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.lock.lock()
            var toStop: [AVAudioPlayer] = []
            if let named = self.activeNamedPlayers.removeValue(forKey: filename) {
                toStop.append(named)
            }
            for (k, p) in self.activeNamedPlayers where k.hasSuffix(suffix) || k.hasSuffix(filename) {
                toStop.append(p)
                self.activeNamedPlayers.removeValue(forKey: k)
            }
            if let pool = self.sfxPools[filename] {
                toStop.append(contentsOf: pool)
            } else {
                for (k, pool) in self.sfxPools where k.hasSuffix(suffix) || k.hasSuffix(filename) {
                    toStop.append(contentsOf: pool)
                }
            }
            self.lock.unlock()
            for player in toStop {
                player.stop()
            }
            if !toStop.isEmpty {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    _ = toStop.count
                }
            }
        }
    }

    public func playSound(named filename: String, volumeScale: Float = 1.0) {
        guard soundEnabled, let url = Self.resolveAssetUrl(named: filename) else { return }
        let isLongTrack = filename.contains("round-finale")
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let targetVol = max(0, min(1, self.masterVolume * volumeScale))
            if isLongTrack {
                do {
                    let player = try AVAudioPlayer(contentsOf: url)
                    player.volume = targetVol
                    player.prepareToPlay()
                    self.lock.lock()
                    let previous = self.activeNamedPlayers.removeValue(forKey: filename)
                    self.activeNamedPlayers[filename] = player
                    self.lock.unlock()
                    if let previous {
                        previous.stop()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            _ = previous
                        }
                    }
                    player.play()
                } catch {
                    // Skip unreadable audio safely
                }
                return
            }

            // Reuse bounded per-SFX voice pool (max 4 voices/sound) to prevent AVAudioPlayer
            // deallocation races with CoreAudio's queued main-thread performSelector callbacks.
            self.lock.lock()
            let pool = self.sfxPools[filename] ?? []
            if let idle = pool.first(where: { !$0.isPlaying }) {
                self.lock.unlock()
                idle.currentTime = 0
                idle.volume = targetVol
                idle.play()
                return
            }
            let canAllocate = pool.count < 4
            let oldest = pool.first
            self.lock.unlock()

            if canAllocate {
                do {
                    let player = try AVAudioPlayer(contentsOf: url)
                    player.volume = targetVol
                    player.prepareToPlay()
                    player.play()
                    self.lock.lock()
                    var updated = self.sfxPools[filename] ?? []
                    updated.append(player)
                    self.sfxPools[filename] = updated
                    self.lock.unlock()
                } catch {
                    // Skip unreadable audio safely
                }
            } else if let oldest {
                oldest.currentTime = 0
                oldest.volume = targetVol
                oldest.play()
            }
        }
    }

    public func playCallout(for category: GiftCategory, volumeScale: Float = 0.85) {
        switch category {
        case .small:
            playSound(named: "callout-fan.m4a", volumeScale: volumeScale)
        case .medium:
            playSound(named: "callout-vip.m4a", volumeScale: volumeScale)
        case .big:
            playSound(named: "callout-super-vip.m4a", volumeScale: volumeScale)
        case .superBig:
            playSound(named: "callout-legend.m4a", volumeScale: volumeScale)
        case .viewer:
            break
        }
    }

    public func startSketchLoop(named filename: String, rate: Float = 1.0, volumeScale: Float = 0.72) {
        stopSketchLoop()
        guard soundEnabled, let url = Self.resolveAssetUrl(named: filename) else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            do {
                let player = try AVAudioPlayer(contentsOf: url)
                player.numberOfLoops = -1
                let safeRate = max(0.5, min(2.2, rate))
                if abs(safeRate - 1.0) > 0.03 {
                    player.enableRate = true
                    player.rate = safeRate
                } else {
                    player.enableRate = false
                }
                player.volume = max(0, min(1, self.masterVolume * volumeScale))
                player.prepareToPlay()
                player.play()
                self.lock.lock()
                self.activeSketchPlayer = player
                self.lock.unlock()
            } catch {
                // Ignore audio init errors
            }
        }
    }

    public func stopSketchLoop() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.lock.lock()
            let current = self.activeSketchPlayer
            self.activeSketchPlayer = nil
            self.lock.unlock()
            if let current {
                current.stop()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    _ = current
                }
            }
        }
    }

    public func handleCountdownTick(remainingSec: Int, isPaused: Bool) {
        guard soundEnabled, !isPaused, remainingSec > 0, remainingSec <= 10 else {
            lastTickSecond = nil
            return
        }
        guard lastTickSecond != remainingSec else { return }
        lastTickSecond = remainingSec
        triggerSynthesizedTick(sec: remainingSec)
    }

    public func testCountdownTick() {
        triggerSynthesizedTick(sec: 3)
    }

    public func speak(text: String, language: String = "es-ES") {
        guard soundEnabled else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let utterance = AVSpeechUtterance(string: trimmed)
            utterance.voice = AVSpeechSynthesisVoice(language: language) ?? AVSpeechSynthesisVoice(language: "en-US")
            utterance.volume = max(0.1, min(1.0, self.masterVolume))
            utterance.rate = AVSpeechUtteranceDefaultSpeechRate
            self.speechSynth.speak(utterance)
        }
    }

    private func setupSynthEngine() {
        let format = synthEngine.outputNode.inputFormat(forBus: 0)
        sampleRate = format.sampleRate > 0 ? format.sampleRate : 44_100
        let channels = max(1, format.channelCount)
        guard let monoFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: channels) else {
            return
        }

        let node = AVAudioSourceNode { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let frames = Int(frameCount)

            self.lock.lock()
            let active = self.isTicking
            var tPhase = self.tickPhase
            var sPhase = self.subPhase
            var elapsed = self.tickSamplesElapsed
            let duration = max(1, self.tickDurationSamples)
            let baseFreq = self.tickStartFreq
            let subFreq = self.subStartFreq
            let gain = self.tickEnv
            let popActive = self.isPopping
            var pPhase = self.popPhase
            var pElapsed = self.popSamplesElapsed
            let pDuration = max(1, self.popDurationSamples)
            let popGain = self.popEnv
            let sr = self.sampleRate
            self.lock.unlock()

            for frame in 0..<frames {
                var sample: Float = 0
                if active && elapsed < duration {
                    let progress = Double(elapsed) / Double(duration)
                    let attack = min(1.0, Double(elapsed) / max(1.0, sr * 0.012))
                    let decay = pow(1.0 - progress, 2.8)
                    let amp = Float(attack * decay) * gain

                    let f1 = baseFreq * (1.0 - 0.28 * progress)
                    let f2 = subFreq * (1.0 - 0.50 * progress)
                    tPhase += (2.0 * Double.pi * f1) / sr
                    sPhase += (2.0 * Double.pi * f2) / sr

                    let bell = Float(sin(tPhase))
                    let sub = Float(sin(sPhase)) * 0.72
                    sample += (bell + sub) * amp
                    elapsed += 1
                }
                if popActive && pElapsed < pDuration {
                    let pProg = Double(pElapsed) / Double(pDuration)
                    // 340Hz -> 860Hz upward sine blip with crisp exponential decay
                    let pFreq = 340.0 * pow(860.0 / 340.0, pProg)
                    pPhase += (2.0 * Double.pi * pFreq) / sr
                    let pAttack = min(1.0, Double(pElapsed) / max(1.0, sr * 0.004))
                    let pDecay = pow(1.0 - pProg, 2.4)
                    sample += Float(sin(pPhase)) * Float(pAttack * pDecay) * popGain
                    pElapsed += 1
                }
                for buf in ablPointer {
                    if let ptr = buf.mData?.assumingMemoryBound(to: Float.self) {
                        ptr[frame] = sample
                    }
                }
            }

            self.lock.lock()
            self.tickPhase = tPhase
            self.subPhase = sPhase
            self.tickSamplesElapsed = elapsed
            if elapsed >= duration {
                self.isTicking = false
            }
            self.popPhase = pPhase
            self.popSamplesElapsed = pElapsed
            if pElapsed >= pDuration {
                self.isPopping = false
            }
            self.lock.unlock()
            return noErr
        }

        sourceNode = node
        synthEngine.attach(node)
        synthEngine.connect(node, to: synthEngine.mainMixerNode, format: monoFormat)
    }

    private func ensureSynthEngineRunning() {
        if !synthConfigured {
            setupSynthEngine()
            synthConfigured = true
        }
        if !synthEngine.isRunning {
            try? synthEngine.start()
        }
        scheduleSynthIdleStop()
    }

    private func scheduleSynthIdleStop() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.synthIdleStopWorkItem?.cancel()
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.lock.lock()
                let busy = self.isTicking || self.isPopping
                self.lock.unlock()
                if !busy && self.synthEngine.isRunning {
                    self.synthEngine.pause()
                }
            }
            self.synthIdleStopWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: work)
        }
    }

    private func triggerSynthesizedTick(sec: Int) {
        ensureSynthEngineRunning()
        let isUrgent = sec <= 3
        let baseFreq = isUrgent ? Double(780 + (3 - sec) * 110) : Double(520 + (10 - sec) * 18)
        let subFreq = isUrgent ? 125.0 : 95.0
        let vol = max(0.08, min(0.65, countdownVolume * 0.55))

        lock.lock()
        tickStartFreq = baseFreq
        subStartFreq = subFreq
        tickEnv = vol
        tickPhase = 0
        subPhase = 0
        tickSamplesElapsed = 0
        tickDurationSamples = Int(sampleRate * 0.21)
        isTicking = true
        lock.unlock()
    }

    public func playBubblePopSound() {
        guard soundEnabled else { return }
        ensureSynthEngineRunning()
        let vol = max(0.06, min(0.45, masterVolume * 0.22))
        lock.lock()
        popEnv = vol
        popPhase = 0
        popSamplesElapsed = 0
        popDurationSamples = Int(sampleRate * 0.068)
        isPopping = true
        lock.unlock()
    }
}
