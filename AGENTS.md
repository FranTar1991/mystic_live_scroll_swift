# AGENTS.md — Mystic Live Scroll (Native Swift)

## Purpose
`mystic_live_scroll_swift` is the native macOS Swift rewrite of Mystic Live Scroll alongside `mystic_live_scroll_v6` (which must stay untouched). Keep this guide updated whenever modules, architectural boundaries, features, or commands change.

---

## Clean Architecture & SOLID Standards

Every change must preserve strict dependency flow (`MysticApp -> MysticPlatform -> MysticCore`):

- **`MysticCore` (Domain — Pure `Foundation` only):**
  - Never import `SwiftUI`, `AppKit`, `SceneKit`, or `AVFoundation`.
  - All scoring rules, priority queues, battle team logic, countdown state, country matching, bubble trajectory planning, and canonical viewer identity aliasing live here so they are deterministically unit-tested.
- **`MysticPlatform` (Infrastructure / Adapters):**
  - Implements platform frameworks (`AVFoundation`, `CoreGraphics`, `AppKit`, `URLSession`, `Process`) behind narrow protocols (`PlatformProtocols.swift`: `StageAudioManaging`, `PlotterAudioControlling`, `AvatarDataLoading`, `CameraCaptureManaging`, `TikTokEventSource`, `TikTokProfilesStoring`).
- **`MysticApp` (Composition Root & Presentation):**
  - `MysticAppStore` uses constructor dependency injection for platform services and is split by Single Responsibility:
    - `AppStateModels.swift` (UI value types)
    - `MysticAppStore.swift` (state, lifecycle, bridge/clock/combat loops, effect dispatch)
    - `MysticAppStore+Choreography.swift` (portrait reveal pipeline, impacts, podium, bubble orchestration)
    - `MysticAppStore+LiveFX.swift` (LiveFX camera selection, framing, and Split Mode lifecycle)
    - `MysticAppStore+Simulator.swift` (simulator & battle test actions)
    - `MysticAppStore+Plotter.swift` (3D plotter queue & gantry animation loop)
  - Overlay & Control Panel views are decomposed by feature:
    - `OverlayWindowView.swift`, `OverlayLeaderboardViews.swift`, `OverlayPodiumAndFXViews.swift`, `CameraPreviewView.swift`, `PaperStageView.swift`, `BattleArenaView.swift`, `PlotterSceneView.swift`
    - `ControlPanelView.swift`, `ControlCalibrationSimulatorTabs.swift`, `ControlBattlePlotterTabs.swift`, `ControlLiveFxTab.swift`, `StudioTheme.swift`

---

## Key Gameplay & UI Invariants

- **Default Language & Simulator Tier:** Startup language defaults to Spanish (`"es"`). Simulator tab's Single Portrait Tester defaults to **Espectador · 0 Monedas (B&W)** (`.viewer`).
- **Viewer Identity & Scoring:**
  - Simulator actions (`drawSimulatedPortrait`, `sendSimulatedGiftOption`, `simulateLikesAction`, `simulateChat`, `simulateShareAction`) credit points to the currently selected `@username` via consistent `sim_<handle>` IDs.
  - `LiveScrollEngine` canonicalizes viewers across numeric `userId` and normalized `@uniqueId` (`viewerIdAliases`, `uniqueIdToViewerId`) so live TikTok joins, likes, comments, and gifts always aggregate into one leaderboard/battle record.
- **Tiers & Podium:**
  - Tiers: `.viewer` (0 coins, HD B&W charcoal; Sepia used for Top 4–10 recap draws), `.small` Fanático (`1–5`), `.medium` VIP (`6–15`), `.big` Super VIP (`16–30`), `.superBig` Leyenda (`31+`).
  - Only **Leyenda** (`.superBig`) podium badges display the `👑` crown; podium capacity is `25` entries, auto-scrolling smoothly in a duplicated marquee whenever `> 5`.
- **Standard & Split Ranking:**
  - Both modes keep **Top 3 static** above the divider and support interactive mouse-wheel / trackpad / drag scrolling with a `2.0s` pause before resuming ping-pong auto-scroll (`24 * carouselSpeedMultiplier` pt/s, `0.9s` edge holds).
  - Split Mode expands the ranking full-width across the bottom with `1🥇`, `2🥈`, `3🥉` horizontally at the top and `#4+` arranged in 2 columns (earlier places on the left, the rest on the right), plus full `giftBombScrambled` destruction animations.
- **Country Soap Bubbles:**
  - `CountryBubblePlanner` spawns bubbles from randomized positions along the left edge (or right edge for Battle `.blue`) toward distinct corridor targets clear of the paper sheet, rendered at `zIndex(35)` above panels with pop droplets, label, and synthesized pop blip.

---

## Build, Test & Verification

- **Run unit tests:** `swift test`
- **Verify bridge syntax:** `node --check bridge/tiktok-worker.mjs`
- **Build & ad-hoc sign `.app`:** `./scripts/build-app.sh` → outputs `build/MysticLiveScroll.app`
- **Launch:** `open build/MysticLiveScroll.app`

---

## File Map

```text
mystic_live_scroll_swift/
├── AGENTS.md
├── README.md
├── Package.swift
├── scripts/
│   └── build-app.sh
├── bridge/
│   └── tiktok-worker.mjs
├── Sources/
│   ├── MysticCore/
│   │   ├── BattleAiDefender.swift
│   │   ├── BattleCombatSimulation.swift
│   │   ├── BattleTeamStore.swift
│   │   ├── CountryBubblePlanner.swift
│   │   ├── CountryMatcher.swift
│   │   ├── LeaderboardClock.swift
│   │   ├── LiveScrollEngine.swift
│   │   ├── PlotterDomain.swift
│   │   ├── PortraitQueue.swift
│   │   ├── RankingRules.swift
│   │   └── TikTokProfilesStore.swift
│   ├── MysticPlatform/
│   │   ├── AudioEngineManager.swift
│   │   ├── AvatarCache.swift
│   │   ├── CameraCaptureService.swift
│   │   ├── GiftArtwork.swift
│   │   ├── PlatformProtocols.swift
│   │   ├── PlotterAudioController.swift
│   │   ├── PlotterPageCanvasRenderer.swift
│   │   ├── PortraitSketchProcessor.swift
│   │   └── TikTokBridgeClient.swift
│   └── MysticApp/
│       ├── AppStateModels.swift
│       ├── BattleArenaView.swift
│       ├── CameraPreviewView.swift
│       ├── ControlBattlePlotterTabs.swift
│       ├── ControlCalibrationSimulatorTabs.swift
│       ├── ControlLiveFxTab.swift
│       ├── ControlPanelView.swift
│       ├── MysticApp.swift
│       ├── MysticAppStore+Choreography.swift
│       ├── MysticAppStore+LiveFX.swift
│       ├── MysticAppStore+Plotter.swift
│       ├── MysticAppStore+Simulator.swift
│       ├── MysticAppStore.swift
│       ├── OverlayLeaderboardViews.swift
│       ├── OverlayPodiumAndFXViews.swift
│       ├── OverlayWindowView.swift
│       ├── PaperStageView.swift
│       ├── PlotterSceneView.swift
│       └── StudioTheme.swift
└── Tests/
    ├── MysticCoreTests/
    └── MysticPlatformTests/
```
