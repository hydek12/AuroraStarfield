import AppKit
import ScreenSaver

@objc(AuroraStarfieldView)
final class AuroraStarfieldView: ScreenSaverView {
    private struct Star {
        let x: CGFloat
        let y: CGFloat
        var depth: CGFloat
        let color: Int

        init(depth: CGFloat) {
            x = .random(in: -1...1)
            y = .random(in: -1...1)
            self.depth = depth
            color = Int.random(in: 0..<12)
        }
    }

    private struct StarFade {
        let index: Int
        let start: TimeInterval
        let dimDuration: TimeInterval
        let recoveryDuration: TimeInterval
        let depth: CGFloat

        func brightness(at now: TimeInterval) -> CGFloat {
            let elapsed = now - start
            let progress = elapsed < dimDuration
                ? elapsed / dimDuration
                : 1 - (elapsed - dimDuration) / recoveryDuration
            let t = CGFloat(max(0, min(1, progress)))
            return 1 - depth * t * t * (3 - 2 * t)
        }
    }

    private let background = NSColor(srgbRed: 0.014, green: 0.022, blue: 0.054, alpha: 1)
    private let palette = [
        NSColor(srgbRed: 0.73, green: 0.84, blue: 1, alpha: 1),
        NSColor(srgbRed: 0.41, green: 0.66, blue: 1, alpha: 1),
        NSColor(srgbRed: 1, green: 0.73, blue: 0.46, alpha: 1)
    ]
    private var stars: [Star] = []
    private var fadeCandidates: [Int] = []
    private var remainingFadeTurns: [Int] = []
    private var fade: StarFade?
    private var previousFadeIndex: Int?
    private var nextFadeTime: TimeInterval?
    private var lastFrame: TimeInterval?
    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        animationTimeInterval = 1.0 / 60
        stars = (0..<(isPreview ? 240 : 700)).map { _ in Star(depth: .random(in: 0.15...1)) }
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        animationTimeInterval = 1.0 / 60
        stars = (0..<700).map { _ in Star(depth: .random(in: 0.15...1)) }
    }

    override var isOpaque: Bool { true }

    override func startAnimation() {
        lastFrame = nil
        resetFade()
        super.startAnimation()
    }

    override func stopAnimation() {
        super.stopAnimation()
        lastFrame = nil
        resetFade()
    }

    override func animateOneFrame() {
        let now = ProcessInfo.processInfo.systemUptime
        let delta = min(now - (lastFrame ?? now), 0.05)
        lastFrame = now
        if reduceMotion {
            advanceFade(at: now)
            return
        }
        if !fadeCandidates.isEmpty {
            fadeCandidates.removeAll()
            remainingFadeTurns.removeAll()
        }
        if nextFadeTime != nil { resetFade() }
        let distance = CGFloat(delta) * 0.29
        for index in stars.indices {
            stars[index].depth -= distance
            if stars[index].depth < 0.12 {
                stars[index] = Star(depth: 1)
            }
        }
        needsDisplay = true
    }

    private func resetFade() {
        if fade != nil { needsDisplay = true }
        fade = nil
        nextFadeTime = nil
    }

    private func advanceFade(at now: TimeInterval) {
        if let fade {
            if now >= fade.start + fade.dimDuration + fade.recoveryDuration {
                self.fade = nil
                nextFadeTime = now + .random(in: 1.0...3.2)
            }
            needsDisplay = true
            return
        }
        guard let nextFadeTime else {
            self.nextFadeTime = now + .random(in: 0.7...1.6)
            needsDisplay = true
            return
        }
        guard now >= nextFadeTime else { return }

        let center = NSPoint(x: bounds.midX, y: bounds.midY)
        let focalLength = min(bounds.width, bounds.height) * 0.47
        let interior = bounds.insetBy(dx: 5, dy: 5)
        guard interior.width > 0, interior.height > 0 else { return }
        let isVisible: (Int) -> Bool = { index in
            let star = self.stars[index]
            return interior.contains(self.project(star, depth: star.depth, center: center, focalLength: focalLength))
        }
        if fadeCandidates.isEmpty {
            let visibleStars = stars.indices.filter(isVisible)
            guard !visibleStars.isEmpty else {
                self.nextFadeTime = now + 1
                return
            }
            fadeCandidates = Array(visibleStars.shuffled().prefix(max(1, visibleStars.count / 4)))
        }

        var nextTurn = remainingFadeTurns.firstIndex(where: isVisible)
        if nextTurn == nil {
            remainingFadeTurns = fadeCandidates.filter(isVisible).shuffled()
            if remainingFadeTurns.count > 1, remainingFadeTurns.first == previousFadeIndex {
                remainingFadeTurns.swapAt(0, 1)
            }
            nextTurn = remainingFadeTurns.indices.first
        }
        guard let nextTurn else {
            self.nextFadeTime = now + 1
            return
        }
        let index = remainingFadeTurns.remove(at: nextTurn)
        previousFadeIndex = index
        fade = StarFade(index: index, start: now, dimDuration: .random(in: 0.75...1.25),
                        recoveryDuration: .random(in: 2.2...3.6), depth: .random(in: 0.42...0.65))
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        background.setFill()
        dirtyRect.fill()
        guard bounds.width > 0, bounds.height > 0 else { return }

        let center = NSPoint(x: bounds.midX, y: bounds.midY)
        let focalLength = min(bounds.width, bounds.height) * 0.47
        let visible = bounds.insetBy(dx: -8, dy: -8)
        let showTrails = !reduceMotion

        let activeFade = showTrails ? nil : fade
        let brightness = activeFade?.brightness(at: lastFrame ?? 0) ?? 1

        for (index, star) in stars.enumerated() {
            let point = project(star, depth: star.depth, center: center, focalLength: focalLength)
            guard visible.contains(point) else { continue }
            let proximity = 1 - star.depth
            let radius = 0.4 + proximity * 1.65
            let color = palette[star.color < 8 ? 0 : star.color < 11 ? 1 : 2]
            if showTrails {
                let tail = project(star, depth: star.depth + 0.035, center: center, focalLength: focalLength)
                let trail = NSBezierPath()
                trail.move(to: tail)
                trail.line(to: point)
                trail.lineWidth = radius
                trail.lineCapStyle = .round
                color.withAlphaComponent(0.08 + proximity * 0.4).setStroke()
                trail.stroke()
            }
            let alpha = 0.25 + proximity * 0.75
            color.withAlphaComponent(index == activeFade?.index ? alpha * brightness : alpha).setFill()
            NSBezierPath(ovalIn: NSRect(x: point.x - radius, y: point.y - radius,
                                       width: radius * 2, height: radius * 2)).fill()
        }
    }

    private func project(_ star: Star, depth: CGFloat, center: NSPoint, focalLength: CGFloat) -> NSPoint {
        NSPoint(x: center.x + star.x * focalLength / depth,
                y: center.y + star.y * focalLength / depth)
    }
}
