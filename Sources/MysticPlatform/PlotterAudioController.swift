import AVFoundation
import Foundation
import MysticCore

public final class PlotterAudioController: @unchecked Sendable {
    public var volume: Double = PlotterDomain.defaultVolume
    public var laserVolume: Double = PlotterDomain.defaultLaserVolume
    public var laserToneHz: Double = PlotterDomain.defaultLaserToneHz
    public var laserStyle: PlotterLaserStyle = .velvet

    private let lock = NSLock()
    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private var engineConfigured: Bool = false
    private var idleStopWorkItem: DispatchWorkItem?
    private var sampleRate: Double = 44_100

    private var penTarget: Double = 0
    private var paperTarget: Double = 0
    private var penEnv: Double = 0
    private var paperEnv: Double = 0
    private var stampEnv: Double = 0
    private var primaryPhase: Double = 0
    private var subPhase: Double = 0
    private var paperPhase: Double = 0
    private var stampPhase: Double = 0
    private var noiseState: UInt32 = 0x12345678

    public init() {}

    deinit {
        stopAll()
    }

    public func stopAll() {
        idleStopWorkItem?.cancel()
        idleStopWorkItem = nil
        lock.lock()
        penTarget = 0
        paperTarget = 0
        penEnv = 0
        paperEnv = 0
        stampEnv = 0
        lock.unlock()
        if engine.isRunning {
            engine.stop()
        }
        if engineConfigured {
            engine.reset()
        }
    }

    private func ensureEngineRunning() {
        if !engineConfigured {
            setupEngine()
            engineConfigured = true
        }
        if !engine.isRunning {
            try? engine.start()
        }
    }

    private func scheduleIdleStopIfQuiet() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.idleStopWorkItem?.cancel()
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.lock.lock()
                let quiet = self.penTarget <= 0.001 && self.paperTarget <= 0.001 && self.penEnv < 0.002 && self.paperEnv < 0.002 && self.stampEnv < 0.002
                self.lock.unlock()
                if quiet && self.engine.isRunning {
                    self.engine.pause()
                }
            }
            self.idleStopWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.85, execute: work)
        }
    }

    public func setPenActive(_ active: Bool) {
        if active {
            ensureEngineRunning()
            DispatchQueue.main.async { [weak self] in
                self?.idleStopWorkItem?.cancel()
            }
        }
        lock.lock()
        penTarget = active ? 1.0 : 0.0
        lock.unlock()
        if !active {
            scheduleIdleStopIfQuiet()
        }
    }

    public func setPaperActive(_ active: Bool) {
        if active {
            ensureEngineRunning()
            DispatchQueue.main.async { [weak self] in
                self?.idleStopWorkItem?.cancel()
            }
        }
        lock.lock()
        paperTarget = active ? 1.0 : 0.0
        lock.unlock()
        if !active {
            scheduleIdleStopIfQuiet()
        }
    }

    public func triggerStampThump() {
        ensureEngineRunning()
        lock.lock()
        stampEnv = 1.0
        stampPhase = 0
        lock.unlock()
        scheduleIdleStopIfQuiet()
    }

    public func resetDefaults() {
        lock.lock()
        volume = PlotterDomain.defaultVolume
        laserVolume = PlotterDomain.defaultLaserVolume
        laserToneHz = PlotterDomain.defaultLaserToneHz
        laserStyle = .velvet
        lock.unlock()
    }

    public func previewLaser(durationMs: Int = 900) {
        setPenActive(true)
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(durationMs)) { [weak self] in
            self?.setPenActive(false)
        }
    }

    private func setupEngine() {
        let outFormat = engine.outputNode.inputFormat(forBus: 0)
        sampleRate = outFormat.sampleRate > 0 ? outFormat.sampleRate : 44_100
        let channels = max(1, outFormat.channelCount)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: channels) else {
            return
        }

        let node = AVAudioSourceNode { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let frames = Int(frameCount)

            self.lock.lock()
            let masterVol = max(0.0, min(1.0, self.volume))
            let lVol = max(0.0, min(2.0, self.laserVolume))
            let toneHz = max(300.0, min(2200.0, self.laserToneHz))
            let style = self.laserStyle
            let pTarget = self.penTarget
            let rTarget = self.paperTarget
            var pEnv = self.penEnv
            var rEnv = self.paperEnv
            var sEnv = self.stampEnv
            var ph1 = self.primaryPhase
            var ph2 = self.subPhase
            var phPaper = self.paperPhase
            var phStamp = self.stampPhase
            var rng = self.noiseState
            let sr = self.sampleRate
            self.lock.unlock()

            let attackCoef = 1.0 - exp(-1.0 / max(1.0, sr * 0.04))
            let stampDecay = exp(-1.0 / max(1.0, sr * 0.09))

            for frame in 0..<frames {
                pEnv += (pTarget - pEnv) * attackCoef
                rEnv += (rTarget - rEnv) * attackCoef
                sEnv *= stampDecay

                // Deterministic soft white noise for parchment friction
                rng = rng &* 1664525 &+ 1013904223
                let white = (Double(rng) / Double(UInt32.max)) * 2.0 - 1.0

                var laserSample = 0.0
                if pEnv > 0.001 && style != .silent && masterVol > 0.001 {
                    let vib = 1.0 + 0.015 * sin(ph2 * 0.25)
                    ph1 += (2.0 * Double.pi * toneHz * vib) / sr
                    ph2 += (2.0 * Double.pi * (toneHz * 0.25)) / sr

                    let baseWave: Double
                    switch style {
                    case .velvet:
                        baseWave = sin(ph1) * 0.55 + sin(ph2) * 0.28 + white * 0.04
                    case .crisp:
                        baseWave = (sin(ph1) + 0.35 * sin(ph1 * 2.0)) * 0.45 + white * 0.07
                    case .laser:
                        let tri = 2.0 * abs(2.0 * ((ph1 / (2.0 * Double.pi)).truncatingRemainder(dividingBy: 1.0)) - 1.0) - 1.0
                        baseWave = tri * 0.42 + sin(ph2) * 0.25
                    case .silent:
                        baseWave = 0
                    }
                    laserSample = baseWave * pEnv * 0.16 * lVol
                }

                var paperSample = 0.0
                if rEnv > 0.001 && masterVol > 0.001 {
                    phPaper += (2.0 * Double.pi * 68.0) / sr
                    paperSample = (sin(phPaper) * 0.22 + white * 0.08) * rEnv * 0.24
                }

                var stampSample = 0.0
                if sEnv > 0.002 && masterVol > 0.001 {
                    phStamp += (2.0 * Double.pi * 92.0 * (0.45 + 0.55 * sEnv)) / sr
                    stampSample = sin(phStamp) * sEnv * 0.32
                }

                let out = Float((laserSample + paperSample + stampSample) * masterVol)
                for buf in abl {
                    if let ptr = buf.mData?.assumingMemoryBound(to: Float.self) {
                        ptr[frame] = out
                    }
                }
            }

            self.lock.lock()
            self.penEnv = pEnv
            self.paperEnv = rEnv
            self.stampEnv = sEnv
            self.primaryPhase = ph1.truncatingRemainder(dividingBy: 2.0 * Double.pi)
            self.subPhase = ph2.truncatingRemainder(dividingBy: 2.0 * Double.pi)
            self.paperPhase = phPaper.truncatingRemainder(dividingBy: 2.0 * Double.pi)
            self.stampPhase = phStamp.truncatingRemainder(dividingBy: 2.0 * Double.pi)
            self.noiseState = rng
            self.lock.unlock()
            return noErr
        }

        sourceNode = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
    }
}
