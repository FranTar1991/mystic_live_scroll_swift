import AppKit
import MysticCore
import SwiftUI

/// Configures the macOS Overlay NSWindow as a clean borderless-titlebar 9:16 stage with hover-only window controls and persistent size.
struct OverlayWindowConfigurator: NSViewRepresentable {
    let savedSize: CGSize
    let allowBackgroundWindowDrag: Bool
    let onSaveSize: (CGSize) -> Void

    func makeNSView(context: Context) -> ConfiguratorNSView {
        let view = ConfiguratorNSView()
        view.savedSize = savedSize
        view.allowBackgroundWindowDrag = allowBackgroundWindowDrag
        view.onSaveSize = onSaveSize
        return view
    }

    func updateNSView(_ nsView: ConfiguratorNSView, context: Context) {
        nsView.savedSize = savedSize
        nsView.allowBackgroundWindowDrag = allowBackgroundWindowDrag
        nsView.onSaveSize = onSaveSize
        nsView.applyBackgroundDragSetting()
    }

    final class ConfiguratorNSView: NSView {
        var savedSize = CGSize(
            width: OverlayWindowSizeRules.canonicalWidth,
            height: OverlayWindowSizeRules.canonicalHeight
        )
        var allowBackgroundWindowDrag: Bool = true
        var onSaveSize: ((CGSize) -> Void)?

        private weak var configuredWindow: NSWindow?
        nonisolated(unsafe) private var resizeObserver: NSObjectProtocol?
        nonisolated(unsafe) private var endResizeObserver: NSObjectProtocol?
        nonisolated(unsafe) private var mouseMoveMonitor: Any?
        private var isApplyingInitialSize = false
        private var controlsVisible = false

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            if configuredWindow === window { return }

            removeObservers()
            configuredWindow = window

            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.styleMask.insert(.fullSizeContentView)
            window.isMovableByWindowBackground = allowBackgroundWindowDrag
            setTrafficLightsVisible(false, animated: false)

            window.contentAspectRatio = NSSize(width: 9, height: 16)
            window.contentMinSize = NSSize(
                width: OverlayWindowSizeRules.minWidth,
                height: OverlayWindowSizeRules.minWidth / OverlayWindowSizeRules.aspectRatio
            )
            window.contentMaxSize = NSSize(
                width: OverlayWindowSizeRules.maxWidth,
                height: OverlayWindowSizeRules.maxWidth / OverlayWindowSizeRules.aspectRatio
            )

            let visible = window.screen?.visibleFrame
            let clamped = OverlayWindowSizeRules.clamp9x16(
                width: Double(savedSize.width),
                height: Double(savedSize.height),
                maxVisibleWidth: visible.map { Double($0.width) },
                maxVisibleHeight: visible.map { Double($0.height) }
            )
            let target = NSSize(width: clamped.width, height: clamped.height)

            isApplyingInitialSize = true
            window.setContentSize(target)
            DispatchQueue.main.async { [weak self] in
                self?.isApplyingInitialSize = false
            }

            resizeObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didResizeNotification,
                object: window,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.persistCurrentWindowSize()
                }
            }

            endResizeObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didEndLiveResizeNotification,
                object: window,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.persistCurrentWindowSize()
                }
            }

            mouseMoveMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .mouseEntered, .mouseExited]) { [weak self] event in
                guard let self, let win = self.window else { return event }
                if event.window === win {
                    let pt = event.locationInWindow
                    let h = win.contentView?.bounds.height ?? win.frame.height
                    let inTopLeftCorner = pt.x >= 0 && pt.x <= 84 && pt.y >= h - 34 && pt.y <= h
                    self.setTrafficLightsVisible(inTopLeftCorner, animated: true)
                } else {
                    self.setTrafficLightsVisible(false, animated: true)
                }
                return event
            }
        }

        func applyBackgroundDragSetting() {
            if let window = configuredWindow, window.isMovableByWindowBackground != allowBackgroundWindowDrag {
                window.isMovableByWindowBackground = allowBackgroundWindowDrag
            }
        }

        private func setTrafficLightsVisible(_ visible: Bool, animated: Bool) {
            guard visible != controlsVisible || !animated, let window = configuredWindow else { return }
            controlsVisible = visible
            let alpha: CGFloat = visible ? 1.0 : 0.0
            let types: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
            if animated {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.16
                    for type in types {
                        window.standardWindowButton(type)?.animator().alphaValue = alpha
                    }
                }
            } else {
                for type in types {
                    window.standardWindowButton(type)?.alphaValue = alpha
                }
            }
        }

        private func persistCurrentWindowSize() {
            guard !isApplyingInitialSize, let window else { return }
            let size = window.contentView?.bounds.size ?? window.contentLayoutRect.size
            guard size.width >= OverlayWindowSizeRules.minWidth - 2 else { return }
            onSaveSize?(size)
        }

        nonisolated private func removeObservers() {
            if let resizeObserver {
                NotificationCenter.default.removeObserver(resizeObserver)
                self.resizeObserver = nil
            }
            if let endResizeObserver {
                NotificationCenter.default.removeObserver(endResizeObserver)
                self.endResizeObserver = nil
            }
            if let mouseMoveMonitor {
                NSEvent.removeMonitor(mouseMoveMonitor)
                self.mouseMoveMonitor = nil
            }
        }

        deinit {
            removeObservers()
        }
    }
}
