import AppKit
import Foundation
import MysticCore
import MysticPlatform
import SwiftUI

extension MysticAppStore {
    public func testPlotterLaser() {
        plotterAudio.previewLaser()
    }

    public func resetPlotterAudio() {
        plotterAudio.resetDefaults()
        plotterVolume = PlotterDomain.defaultVolume
        plotterLaserVolume = PlotterDomain.defaultLaserVolume
        plotterLaserToneHz = PlotterDomain.defaultLaserToneHz
        plotterLaserStyle = .velvet
    }

    public func showPlotterHostMessage(_ message: String, durationSec: Double = 6.0) {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        plotterBannerText = trimmed
        guard durationSec > 0 else { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(Int(durationSec * 1000)))
            if self?.plotterBannerText == trimmed {
                self?.plotterBannerText = nil
            }
        }
    }

    public func hidePlotterHostMessage() {
        plotterBannerText = nil
    }

    public func sendPlotterFakePortrait() {
        enqueuePlotterFakePortrait()
        ensurePlotterLoopRunning()
    }

    public func testPlotterJoin(username: String) {
        simCounter += 1
        let clean = username.trimmingCharacters(in: CharacterSet(charactersIn: "@ ")).isEmpty ? "sofia_live" : username.trimmingCharacters(in: CharacterSet(charactersIn: "@ "))
        plotterQueue.enqueue(
            userId: "plot_join_\(clean.lowercased())_\(simCounter)",
            uniqueId: clean.lowercased(),
            nickname: clean,
            avatarUrl: nextSamplePortraitUrl(forIndex: simCounter) ?? "",
            isGifter: false,
            isFake: false,
            activeJobUserKey: activePlotterUserKey,
            nowMs: currentNowMs()
        )
        plotterQueueCount = plotterQueue.count
        ensurePlotterLoopRunning()
    }

    public func testPlotterGift(username: String, coins: Int) {
        simCounter += 1
        let clean = username.trimmingCharacters(in: CharacterSet(charactersIn: "@ ")).isEmpty ? "sofia_live" : username.trimmingCharacters(in: CharacterSet(charactersIn: "@ "))
        let gName = coins > 30 ? "Crown" : (coins > 10 ? "Doughnut" : "Rose")
        plotterQueue.enqueue(
            userId: "plot_gift_\(clean.lowercased())_\(simCounter)",
            uniqueId: clean.lowercased(),
            nickname: clean,
            avatarUrl: nextSamplePortraitUrl(forIndex: simCounter) ?? "",
            isGifter: true,
            isFake: false,
            giftName: gName,
            coins: coins,
            activeJobUserKey: activePlotterUserKey,
            nowMs: currentNowMs()
        )
        plotterQueueCount = plotterQueue.count
        ensurePlotterLoopRunning()
    }

    public func simulatePlotterBurst() {
        for _ in 0..<5 {
            testPlotterGift(username: samplePortraits.randomElement()?.displayName ?? "RoseFan", coins: 1)
        }
    }

    public func feedPlotterPaper() {
        plotterRenderer.advanceToFreshPage()
        plotterSceneState.currentPageImage = plotterRenderer.currentPageImage
        plotterSceneState.previousPageImage = plotterRenderer.previousPageImage
        plotterAudio.setPaperActive(true)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            self?.plotterAudio.setPaperActive(false)
        }
    }

    public func clearPlotterPaper() {
        plotterQueue.clear()
        plotterQueueCount = 0
        plotterRenderer.advanceToFreshPage()
        plotterSceneState.currentPageImage = plotterRenderer.currentPageImage
        plotterSceneState.previousPageImage = nil
        plotterStatusText = "Paper Cleared"
    }

    public func activatePlotterOnOpen() {
        plotterWindowOpen = true
        if !plotterAutoFakeEnabled {
            plotterAutoFakeEnabled = true
        } else {
            ensurePlotterFakeQueued()
            ensurePlotterLoopRunning()
        }
    }

    public func deactivatePlotterOnClose() {
        plotterWindowOpen = false
        plotterBox.cancel()
        isProcessingPlotter = false
        plotterAudio.stopAll()
        plotterSceneState.laserActive = false
        plotterSceneState.stampDescending = false
    }

    // MARK: - 3D Plotter Queue & Loop

    func loadPlotterFakePortraits() {
        var dirCandidates: [URL] = []
        if let res = Bundle.main.resourceURL {
            dirCandidates.append(res.appendingPathComponent("assets/plotter-portraits"))
        }
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        dirCandidates.append(cwd.appendingPathComponent("Resources/assets/plotter-portraits"))
        dirCandidates.append(
            FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Desktop/mystic_live_scroll_swift/Resources/assets/plotter-portraits")
        )
        for dir in dirCandidates where FileManager.default.fileExists(atPath: dir.path) {
            if let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
                let imgs = files.filter { ["jpg", "jpeg", "png", "webp"].contains($0.pathExtension.lowercased()) }
                if !imgs.isEmpty {
                    fakePortraitFiles = imgs.sorted { $0.lastPathComponent < $1.lastPathComponent }
                    allSamplePortraits = fakePortraitFiles.map { url in
                        let stem = url.deletingPathExtension().lastPathComponent
                        let clean = stem.replacingOccurrences(of: "celebrity-", with: "")
                        let display = clean.replacingOccurrences(of: "_", with: " ").capitalized
                        return SamplePortraitOption(id: stem, username: clean, displayName: display, fileUrl: url)
                    }
                    samplePortraits = Array(allSamplePortraits.prefix(12))
                    return
                }
            }
        }
    }

    private func enqueuePlotterFakePortrait() {
        let fileUrl = fakePortraitFiles.isEmpty ? nil : fakePortraitFiles[fakePortraitIdx % fakePortraitFiles.count]
        fakePortraitIdx += 1
        let rawStem = fileUrl?.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: "celebrity-", with: "")
            .replacingOccurrences(of: "_", with: " ")
            .capitalized ?? "Guest Artist"
        plotterQueue.enqueue(
            userId: "fake_\(fakePortraitIdx)_\(rawStem.lowercased())",
            uniqueId: rawStem.lowercased().replacingOccurrences(of: " ", with: "_"),
            nickname: rawStem,
            avatarUrl: fileUrl?.absoluteString ?? "",
            isGifter: false,
            isFake: true,
            activeJobUserKey: activePlotterUserKey,
            nowMs: currentNowMs()
        )
        plotterQueueCount = plotterQueue.count
    }

    func ensurePlotterFakeQueued() {
        guard plotterWindowOpen, plotterAutoFakeEnabled, !plotterQueue.hasRealPending, !plotterQueue.hasFakePending else { return }
        enqueuePlotterFakePortrait()
        ensurePlotterLoopRunning()
    }

    func ensurePlotterLoopRunning() {
        guard plotterWindowOpen, !isProcessingPlotter else { return }
        if plotterQueue.isEmpty && plotterAutoFakeEnabled {
            enqueuePlotterFakePortrait()
        }
        guard !plotterQueue.isEmpty else { return }
        isProcessingPlotter = true
        plotterBox.task = Task { @MainActor [weak self] in
            await self?.runPlotterLoop()
        }
    }

    private func runPlotterLoop() async {
        defer {
            isProcessingPlotter = false
            activePlotterUserKey = nil
            plotterAudio.setPenActive(false)
            plotterAudio.setPaperActive(false)
            plotterSceneState.laserActive = false
            plotterSceneState.stampDescending = false
            plotterStatusText = "Plotter Ready"
        }

        while !Task.isCancelled {
            if plotterQueue.isEmpty && plotterAutoFakeEnabled {
                enqueuePlotterFakePortrait()
            }
            guard let job = plotterQueue.dequeueNext() else { break }
            plotterQueueCount = plotterQueue.count
            activePlotterUserKey = job.userKey

            let prevBoxCount = plotterRenderer.placedBoxes.count
            let slot = plotterRenderer.allocateSlot(for: job)
            if plotterRenderer.placedBoxes.count == 1 && prevBoxCount > 0 {
                plotterStatusText = "Rolling fresh paper…"
                plotterAudio.setPaperActive(true)
                try? await Task.sleep(for: .milliseconds(700))
                plotterAudio.setPaperActive(false)
            }

            let avatarImg = await loadPlotterImage(urlString: job.avatarUrl, uniqueId: job.uniqueId)
                ?? PortraitSketchProcessor.makeFallbackPortrait(username: job.nickname, size: 320)
            let giftData = await avatarLoader.loadAvatarData(urlString: job.giftPictureUrl, uniqueId: "")
            let giftCG = giftData.flatMap { NSImage(data: $0)?.cgImage(forProposedRect: nil, context: nil, hints: nil) }
                ?? (job.isGifter ? GiftArtwork.cgImage(forGiftName: job.giftName) : nil)

            let speedMult = PlotterDomain.busySpeedMultiplier(queueLength: plotterQueue.count, isVip: job.isVip)
            let drawDurationMs = Int((job.isVip ? 2600.0 : 1850.0) / speedMult)

            plotterStatusText = "Plotting @\(job.uniqueId)…"
            plotterSceneState.laserActive = true
            plotterSceneState.laserColor = laserColorForJob(job)
            plotterAudio.setPenActive(true)

            var elapsed = 0
            let stepMs = 24
            while elapsed < drawDurationMs {
                if Task.isCancelled { return }
                let p = min(1.0, Double(elapsed) / Double(max(1, drawDurationMs)))
                plotterRenderer.drawCard(in: slot, portraitImage: avatarImg, giftImage: giftCG, job: job, progress: p)

                let normX = (slot.x + slot.w * (0.25 + 0.5 * (0.5 + 0.5 * sin(p * 18.0)))) / PlotterDomain.canvasWidth
                let normY = (slot.y + slot.h * (0.14 + 0.58 * p)) / PlotterDomain.canvasHeight
                plotterSceneState.currentPageImage = plotterRenderer.currentPageImage
                plotterSceneState.previousPageImage = plotterRenderer.previousPageImage
                plotterSceneState.gantryNormalizedX = normX
                plotterSceneState.gantryNormalizedY = normY

                try? await Task.sleep(for: .milliseconds(stepMs))
                elapsed += stepMs
            }

            plotterAudio.setPenActive(false)
            plotterSceneState.laserActive = false
            plotterSceneState.gantryNormalizedY = max(0.06, (slot.y - 36) / PlotterDomain.canvasHeight)

            if job.isGifter {
                plotterSceneState.stampNormalizedX = (slot.x + slot.w * 0.25) / PlotterDomain.canvasWidth
                plotterSceneState.stampNormalizedY = (slot.y + slot.h * 0.12) / PlotterDomain.canvasHeight
                plotterSceneState.stampColor = laserColorForJob(job)
                plotterSceneState.stampDescending = true
                plotterAudio.triggerStampThump()
                plotterRenderer.drawCard(in: slot, portraitImage: avatarImg, giftImage: giftCG, job: job, progress: 1.0, stampVisible: true)
                plotterSceneState.currentPageImage = plotterRenderer.currentPageImage
                showPlotterHostMessage("Follow @\(job.uniqueId)!", durationSec: PlotterDomain.gifterHoldSeconds(for: job.category))
                let holdMs = Int(PlotterDomain.gifterHoldSeconds(for: job.category) * 1000)
                try? await Task.sleep(for: .milliseconds(max(400, holdMs)))
                plotterSceneState.stampDescending = false
            } else {
                plotterRenderer.drawCard(in: slot, portraitImage: avatarImg, giftImage: giftCG, job: job, progress: 1.0, stampVisible: false)
                plotterSceneState.currentPageImage = plotterRenderer.currentPageImage
            }

            activePlotterUserKey = nil
        }
    }

    private func loadPlotterImage(urlString: String, uniqueId: String) async -> CGImage? {
        if urlString.hasPrefix("file://"), let url = URL(string: urlString),
           let nsImg = NSImage(contentsOf: url),
           let cg = nsImg.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            return cg
        }
        if let data = await avatarLoader.loadAvatarData(urlString: urlString, uniqueId: uniqueId),
           let nsImg = NSImage(data: data),
           let cg = nsImg.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            return cg
        }
        return nil
    }

    private func laserColorForJob(_ job: PlotterJob) -> NSColor {
        guard job.isGifter else { return .systemCyan }
        switch job.category {
        case .viewer, .small: return NSColor(red: 0.0, green: 0.96, blue: 0.83, alpha: 1)
        case .medium: return NSColor(red: 1.0, green: 0.17, blue: 0.43, alpha: 1)
        case .big: return NSColor(red: 0.85, green: 0.27, blue: 0.94, alpha: 1)
        case .superBig: return NSColor(red: 0.99, green: 0.88, blue: 0.28, alpha: 1)
        }
    }
}
