@preconcurrency import AVFoundation
import Foundation
import MysticCore
import MysticPlatform
import SwiftUI

extension MysticAppStore {
    static let overlayWidthKey = "mystic.overlayWindow.width"
    static let overlayHeightKey = "mystic.overlayWindow.height"
    static let cameraFilterPresetKey = "mystic.livefx.cameraFilterPreset"
    static let cameraFilterIntensityKey = "mystic.livefx.cameraFilterIntensity"
    static let cameraFocusLockedKey = "mystic.livefx.cameraFocusLocked"
    static let fullscreenRankingHudKey = "mystic.livefx.fullscreenRankingHud"
    static let fullscreenCanvasHudKey = "mystic.livefx.fullscreenCanvasHud"
    static let podiumEmptyBannerTextKey = "mystic.overlay.podiumEmptyBannerText"
    static let podiumBannerLayoutKey = "mystic.overlay.podiumBannerLayout"

    public var cameraCaptureSession: AVCaptureSession {
        cameraService.captureSession
    }

    public var cameraFrameBufferBox: CameraFrameBufferBox {
        cameraService.frameBufferBox
    }

    func loadLiveFxAndOverlayPreferences() {
        let defaults = UserDefaults.standard
        if let rawPreset = defaults.string(forKey: Self.cameraFilterPresetKey),
           let parsed = CameraFilterPreset(rawValue: rawPreset) {
            cameraFilterPreset = parsed
        }
        if defaults.object(forKey: Self.cameraFilterIntensityKey) != nil {
            cameraFilterIntensity = max(0.0, min(1.5, defaults.double(forKey: Self.cameraFilterIntensityKey)))
        }
        if defaults.object(forKey: Self.cameraFocusLockedKey) != nil {
            cameraFocusLocked = defaults.bool(forKey: Self.cameraFocusLockedKey)
        }
        let storedW = defaults.double(forKey: Self.overlayWidthKey)
        let storedH = defaults.double(forKey: Self.overlayHeightKey)
        if storedW > 0 {
            let clamped = OverlayWindowSizeRules.clamp9x16(
                width: storedW,
                height: storedH > 0 ? storedH : nil
            )
            savedOverlayWindowSize = CGSize(width: clamped.width, height: clamped.height)
        }
        if let rawHud = defaults.data(forKey: Self.fullscreenRankingHudKey),
           let decoded = try? JSONDecoder().decode(FullscreenRankingHudConfig.self, from: rawHud) {
            fullscreenRankingHud = decoded.clamped()
        }
        if let rawCanvas = defaults.data(forKey: Self.fullscreenCanvasHudKey),
           let decoded = try? JSONDecoder().decode(FullscreenCanvasHudConfig.self, from: rawCanvas) {
            fullscreenCanvasHud = decoded.clamped()
        }
        if let savedBanner = defaults.string(forKey: Self.podiumEmptyBannerTextKey) {
            podiumEmptyBannerText = savedBanner
        }
        if let rawBannerLayout = defaults.data(forKey: Self.podiumBannerLayoutKey),
           let decoded = try? JSONDecoder().decode(PodiumBannerLayoutConfig.self, from: rawBannerLayout) {
            podiumBannerLayout = decoded.clamped()
        }
    }

    public func saveOverlayWindowSize(_ size: CGSize) {
        let clamped = OverlayWindowSizeRules.clamp9x16(
            width: Double(size.width),
            height: Double(size.height)
        )
        let next = CGSize(width: clamped.width, height: clamped.height)
        if abs(savedOverlayWindowSize.width - next.width) >= 1
            || abs(savedOverlayWindowSize.height - next.height) >= 1 {
            savedOverlayWindowSize = next
            let defaults = UserDefaults.standard
            defaults.set(clamped.width, forKey: Self.overlayWidthKey)
            defaults.set(clamped.height, forKey: Self.overlayHeightKey)
        }
    }

    func wireCameraCallbacks() {
        cameraService.cameraMirrored = cameraMirrored
        cameraService.cameraFocusLocked = cameraFocusLocked
        cameraService.onStateChange = { [weak self] in
            Task { @MainActor [weak self] in
                self?.syncCameraState()
            }
        }
        syncCameraState()
    }

    public func syncCameraState() {
        cameraDevices = cameraService.availableDevices
        cameraActive = cameraService.cameraActive
        cameraStatusText = cameraService.statusMessage
        cameraVideoAspectRatio = cameraService.videoAspectRatio
    }

    public func refreshCameraDevices() {
        cameraService.refreshDevices()
        syncCameraState()
    }

    public func selectCameraDevice(_ deviceId: String) {
        selectedCameraId = deviceId
        cameraService.selectedDeviceId = deviceId
        if cameraActive {
            cameraService.startSession()
        } else {
            syncCameraState()
        }
    }

    public func activateCameraDevice(_ deviceId: String) {
        selectedCameraId = deviceId
        cameraUserDisabled = false
        cameraService.selectedDeviceId = deviceId
        cameraService.cameraMirrored = cameraMirrored
        cameraService.cameraFocusLocked = cameraFocusLocked
        cameraService.startSession()
        syncCameraState()
    }

    public func startCamera(userInitiated: Bool = true) {
        if userInitiated {
            cameraUserDisabled = false
        }
        cameraService.selectedDeviceId = selectedCameraId
        cameraService.cameraMirrored = cameraMirrored
        cameraService.startSession()
        syncCameraState()
    }

    public func stopCamera(userInitiated: Bool = true) {
        if userInitiated {
            cameraUserDisabled = true
        }
        cameraService.stopSession()
        syncCameraState()
    }

    public func toggleCameraCleanView() {
        if !cameraCleanViewActive {
            wasPausedBeforeCleanView = isPaused
            cameraCleanViewActive = true
            if !isPaused {
                togglePause()
            }
        } else {
            cameraCleanViewActive = false
            if !wasPausedBeforeCleanView && isPaused {
                togglePause()
            }
        }
    }

    public func toggleCameraFullscreen() {
        let next = !cameraFullscreenActive
        if next {
            guard !battleModeActive && layoutMode == .split && !vipSpotlightActive else { return }
            cameraFullscreenActive = true
            cameraFullscreenTransitionId &+= 1
        } else {
            cameraFullscreenActive = false
            if cameraCleanViewActive {
                cameraCleanViewActive = false
                if !wasPausedBeforeCleanView && isPaused {
                    togglePause()
                }
            }
            cameraFullscreenTransitionId &+= 1
        }
    }

    func exitCameraFullscreenIfNeeded() {
        guard cameraFullscreenActive else { return }
        cameraFullscreenActive = false
        if cameraCleanViewActive {
            cameraCleanViewActive = false
            if !wasPausedBeforeCleanView && isPaused {
                togglePause()
            }
        }
        cameraFullscreenTransitionId &+= 1
    }

    public func setOverlayWindowOpen(_ open: Bool) {
        overlayWindowOpen = open
        if open {
            syncCameraForModeTransition()
        } else {
            exitCameraFullscreenIfNeeded()
            stopCameraIfUnused()
        }
    }

    public func setLiveFxTabPreviewVisible(_ visible: Bool) {
        cameraPreviewInControlTab = visible
        if visible {
            if !cameraUserDisabled {
                startCamera(userInitiated: false)
            }
        } else {
            stopCameraIfUnused()
        }
    }

    func syncCameraForModeTransition() {
        if overlayWindowOpen && !battleModeActive && layoutMode == .split {
            if !cameraUserDisabled {
                startCamera(userInitiated: false)
            }
        } else {
            stopCameraIfUnused()
        }
    }

    private func stopCameraIfUnused() {
        let neededForSplit = overlayWindowOpen && !battleModeActive && layoutMode == .split && !cameraUserDisabled
        if !neededForSplit && !cameraPreviewInControlTab {
            cameraService.stopSession()
            syncCameraState()
        }
    }
}
