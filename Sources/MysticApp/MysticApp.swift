import AppKit
import MysticCore
import SwiftUI

@MainActor
final class AppLifecycleDelegate: NSObject, NSApplicationDelegate {
    var onTerminate: (@MainActor () -> Void)?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        onTerminate?()
    }
}

@main
struct MysticLiveScrollApp: App {
    @NSApplicationDelegateAdaptor(AppLifecycleDelegate.self) private var appDelegate
    @State private var store = MysticAppStore()

    var body: some Scene {
        Window("Mystic Live Scroll · Control", id: "control") {
            ControlPanelView(store: store)
                .onAppear {
                    appDelegate.onTerminate = { [store] in
                        store.shutdownAllResources()
                    }
                }
        }

        Window("Mystic Live Scroll · Overlay 9:16", id: "overlay") {
            OverlayWindowView(store: store)
                .onAppear {
                    appDelegate.onTerminate = { [store] in
                        store.shutdownAllResources()
                    }
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(
            width: store.savedOverlayWindowSize.width,
            height: store.savedOverlayWindowSize.height
        )

        Window("Mystic Live Scroll · Plotter 3D", id: "plotter") {
            PlotterWindowView(store: store)
        }
        .windowResizability(.contentSize)
    }
}
