import AppKit
import CoreGraphics
import MysticCore
import MysticPlatform
import SwiftUI

/// Single-responsibility sprite atlas that loads and pre-slices the bundled War Mode
/// spritesheets once into cached `Image` frames for zero-allocation 60fps `Canvas` rendering.
@MainActor
public final class BattleSpriteAtlas {
    public static let shared = BattleSpriteAtlas()

    private var soldierFrames: [[Image]] = []
    private var bazookaFrames: [[Image]] = []
    private var kamikazeFrames: [[Image]] = []
    private var tankFrames: [Image] = []
    private var tankAspectRatio: CGFloat = 0.62
    private var loaded = false

    private init() {}

    public func ensureLoaded() {
        guard !loaded else { return }
        loaded = true

        soldierFrames = sliceGrid(assetName: "battle-game/soldier-sprites.png", columns: 4, rows: 4).frames
        bazookaFrames = sliceGrid(assetName: "battle-game/nuke-soldier-sprites.png", columns: 4, rows: 2).frames
        kamikazeFrames = sliceGrid(assetName: "battle-game/kamikaze-soldier.png", columns: 4, rows: 2).frames

        let tankResult = sliceGrid(assetName: "battle-game/tank-spritesheet.png", columns: 4, rows: 1)
        tankFrames = tankResult.frames.first ?? []
        if tankResult.cellWidth > 0 && tankResult.cellHeight > 0 {
            tankAspectRatio = tankResult.cellHeight / tankResult.cellWidth
        }
    }

    public func soldierFrame(team: BattleTeam, isFiring: Bool, frame: Int) -> Image? {
        ensureLoaded()
        let teamRow = team == .red ? 0 : 2
        let row = teamRow + (isFiring ? 1 : 0)
        guard row < soldierFrames.count, !soldierFrames[row].isEmpty else { return nil }
        return soldierFrames[row][abs(frame) % soldierFrames[row].count]
    }

    public func bazookaFrame(team: BattleTeam, frame: Int) -> Image? {
        ensureLoaded()
        let row = team == .red ? 0 : 1
        guard row < bazookaFrames.count, !bazookaFrames[row].isEmpty else { return nil }
        return bazookaFrames[row][abs(frame) % bazookaFrames[row].count]
    }

    public func kamikazeFrame(team: BattleTeam, frame: Int) -> Image? {
        ensureLoaded()
        let row = team == .red ? 0 : 1
        guard row < kamikazeFrames.count, !kamikazeFrames[row].isEmpty else { return nil }
        return kamikazeFrames[row][abs(frame) % kamikazeFrames[row].count]
    }

    public func tankFrame(frame: Int) -> (image: Image, aspectRatio: CGFloat)? {
        ensureLoaded()
        guard !tankFrames.isEmpty else { return nil }
        return (tankFrames[abs(frame) % tankFrames.count], tankAspectRatio)
    }

    // MARK: - Private Slicing

    private func sliceGrid(
        assetName: String,
        columns: Int,
        rows: Int
    ) -> (frames: [[Image]], cellWidth: CGFloat, cellHeight: CGFloat) {
        guard columns > 0, rows > 0,
              let url = AudioEngineManager.resolveAssetUrl(named: assetName),
              let nsImage = NSImage(contentsOf: url),
              let cgImage = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return ([], 0, 0)
        }

        let cellW = cgImage.width / columns
        let cellH = cgImage.height / rows
        guard cellW > 0, cellH > 0 else { return ([], 0, 0) }

        var grid: [[Image]] = []
        grid.reserveCapacity(rows)
        for r in 0..<rows {
            var rowFrames: [Image] = []
            rowFrames.reserveCapacity(columns)
            for c in 0..<columns {
                let rect = CGRect(x: c * cellW, y: r * cellH, width: cellW, height: cellH)
                if let cropped = cgImage.cropping(to: rect) {
                    rowFrames.append(Image(decorative: cropped, scale: 1.0))
                }
            }
            grid.append(rowFrames)
        }
        return (grid, CGFloat(cellW), CGFloat(cellH))
    }
}
