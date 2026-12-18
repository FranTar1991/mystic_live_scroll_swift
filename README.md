# Mystic Live Scroll (Native macOS SwiftUI / AppKit App)

Native macOS port of **Mystic Live Scroll** built with **Swift 6.1**, **SwiftUI**, **SceneKit**, **CoreGraphics**, and **AVFoundation**, using a lightweight headless Node worker solely for TikTok LIVE WebCast events (`tiktok-live-connector`).

## Architecture (Clean Architecture & SOLID)

The Swift package is organized into three strictly layered targets in [`Package.swift`](Package.swift):

1. **`Sources/MysticCore/` (Domain Layer — pure `Foundation`, zero UI/IO coupling)**
   - Rules & classifiers: `RankingRules.swift`, `CountryMatcher.swift`, `CountryBubblePlanner.swift`, `PlotterDomain.swift`
   - Engines & state machines: `LiveScrollEngine.swift`, `PortraitQueue.swift`, `LeaderboardClock.swift`, `BattleTeamStore.swift`, `BattleCombatSimulation.swift`, `BattleAiDefender.swift`
   - Persistence abstraction & store: `TikTokProfilesStore.swift` (`TikTokProfilesStoring`)

2. **`Sources/MysticPlatform/` (Infrastructure / Adapters)**
   - Narrow protocol interfaces (`PlatformProtocols.swift`): `StageAudioManaging`, `PlotterAudioControlling`, `AvatarDataLoading`, `CameraCaptureManaging`
   - Native media/audio/graphics/IPC/camera implementations: `AudioEngineManager.swift`, `PlotterAudioController.swift`, `CameraCaptureService.swift`, `PortraitSketchProcessor.swift`, `PlotterPageCanvasRenderer.swift`, `GiftArtwork.swift`, `AvatarCache.swift`, `TikTokBridgeClient.swift`

3. **`Sources/MysticApp/` (Presentation & Composition Root)**
   - Observable state & injected coordinators: `MysticAppStore.swift`, `AppStateModels.swift`, `MysticAppStore+Choreography.swift`, `MysticAppStore+LiveFX.swift`, `MysticAppStore+Simulator.swift`, `MysticAppStore+Plotter.swift`
   - Desktop windows & decomposed UI components:
     - `MysticApp.swift` (`control`, `overlay`, `plotter` scenes)
     - `ControlPanelView.swift`, `ControlCalibrationSimulatorTabs.swift`, `ControlBattlePlotterTabs.swift`, `ControlLiveFxTab.swift`, `StudioTheme.swift`
     - `OverlayWindowView.swift`, `OverlayLeaderboardViews.swift`, `OverlayPodiumAndFXViews.swift`, `CameraPreviewView.swift`, `PaperStageView.swift`, `BattleArenaView.swift`
     - `PlotterSceneView.swift`

4. **`bridge/`**
   - `bridge/tiktok-worker.mjs`: Headless NDJSON TikTok LIVE WebCast bridge (`join`, `like`, `chat`, `gift`, `share`, EulerStream key support).

## Key Features
- **On-Demand TikTok LIVE Connection**: Starts disconnected (`language = "es"` default), supports saved `@username` profiles & optional EulerStream API keys, and consolidates viewer IDs/`uniqueId`s across joins, likes, comments, and gifts.
- **Standard, Split, War (Battle), and 3D Plotter Modes**:
  - **Standard Mode**: Top 5+ auto-scrolling podium (Leyenda crowns only, `>5` seamless carousel), sticky Top 3 ranking + interactive wheel/drag/auto-scroll list, HD B&W viewers & color/gold paid tiers, VIP spotlight zoom, gift explosion impact & scramble, and 10s countdown finale.
  - **Split Mode**: Live macOS / Continuity Camera feed (configurable from the **Cámara y FX / LiveFX Camera** tab with device picker, mirror, and framing zoom) paired with the Paper Sheet, full-width bottom 2-column ranking (static Top 3 with `1🥇/2🥈/3🥉`, left-column first places, right-column rest, interactive/auto-scroll), and synchronized gift scramble.
  - **War / Battle Mode**: Balanced Red vs. Blue teams, starter points, paused team-switching & drag-and-drop roster movement, AI Solo Defender, Final Push `2×`, live projectiles/special attacks, and round podium showcase.
  - **3D Portrait Plotter**: SceneKit CNC laser gantry, velocity-modulated laser synth, shared/dedicated parchment pages, and category stamps.
- **Country Flag Soap Bubbles**: Comment country detection spawns iridescent bubbles from randomized positions along the left edge (or right edge for Battle Blue) above panels, with pop shockwave/droplets/label and synthesized pop audio.

## Commands
```bash
swift test
./scripts/build-app.sh
open build/MysticLiveScroll.app
```
