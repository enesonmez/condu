// The three bars beside a song that plays, on the closed island. They move
// for as long as the song does, and the island draws nothing for that: each
// bar is a layer with an animation that repeats by itself, and macOS' window
// server plays it. Condu only says when it starts and when it stops.

import AppKit
import ConduCore
import QuartzCore

final class RhythmBars {
    /// Holds the bars; goes above the island's canvas. Not a view, so it takes no clicks.
    let layer = CALayer()
    private let bars = (0..<3).map { _ in CALayer() }
    private(set) var shown: RhythmRequest?
    private static let key = "rhythm"

    init() {
        layer.zPosition = 10
        layer.isHidden = true
        for bar in bars {
            // They grow upwards from where they stand (layers count from the bottom).
            bar.anchorPoint = CGPoint(x: 0.5, y: 0)
            layer.addSublayer(bar)
        }
    }

    /// Puts the bars where the island's last draw wants them, or takes them
    /// away and stops them with nil. `origin` is the island's top left in a
    /// view `height` tall that counts from its bottom. Asked for what is
    /// already there it changes nothing, so a redraw doesn't make them jump.
    func show(_ wanted: RhythmRequest?, origin: CGPoint, height: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        guard let w = wanted else {
            guard shown != nil else { return }
            shown = nil
            layer.isHidden = true
            bars.forEach { $0.removeAnimation(forKey: RhythmBars.key) }
            return
        }
        let same = shown?.rect.h == w.rect.h
        shown = w
        layer.isHidden = false
        for (i, bar) in bars.enumerated() {
            let place = w.bar(i, height: 1)
            bar.position = CGPoint(x: origin.x + CGFloat(place.midX), y: height - origin.y - CGFloat(place.maxY))
            bar.bounds = CGRect(x: 0, y: 0, width: place.w, height: place.h)
            bar.cornerRadius = CGFloat(place.w / 2)
            bar.backgroundColor = w.color.cg
            if !same || bar.animation(forKey: RhythmBars.key) == nil {
                bar.add(RhythmBars.animation(i, height: place.h), forKey: RhythmBars.key)
            }
        }
    }

    /// One round of bar `i`, over and over. It begins where the clock is, so
    /// it goes on from the bars the island drew while it was still closing.
    /// They go in steps, fifteen a second: every step the window server puts
    /// the screen together again, and moving them smoothly cost it more than
    /// twice as much (docs/footprint.md). They move slowly enough for each
    /// step to be small, so the steps hardly show.
    private static func animation(_ i: Int, height: Double) -> CAAnimation {
        let steps = 54, round = MusicLogic.barsRound
        let a = CAKeyframeAnimation(keyPath: "bounds.size.height")
        a.calculationMode = .discrete
        a.values = (0..<steps).map { height * MusicLogic.bars(at: round * Double($0) / Double(steps))[i] }
        // (Steps need one time more than there are heights: when the last one ends.)
        a.keyTimes = (0...steps).map { NSNumber(value: Double($0) / Double(steps)) }
        a.duration = round
        a.repeatCount = .infinity
        a.isRemovedOnCompletion = false
        a.timeOffset = CACurrentMediaTime().truncatingRemainder(dividingBy: round)
        if #available(macOS 12.0, *) { a.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 15, preferred: 15) }
        return a
    }

    /// Whether they move by themselves now.
    var moving: Bool { shown != nil && bars.allSatisfy { $0.animation(forKey: RhythmBars.key) != nil } }
    /// How tall each bar is on the screen at this moment.
    var heights: [Double] { shown == nil ? [] : bars.map { Double(($0.presentation() ?? $0).bounds.height) } }
}
