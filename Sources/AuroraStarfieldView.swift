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

    private let background = NSColor(srgbRed: 0.014, green: 0.022, blue: 0.054, alpha: 1)
    private let palette = [
        NSColor(srgbRed: 0.73, green: 0.84, blue: 1, alpha: 1),
        NSColor(srgbRed: 0.41, green: 0.66, blue: 1, alpha: 1),
        NSColor(srgbRed: 1, green: 0.73, blue: 0.46, alpha: 1)
    ]
    private var stars: [Star] = []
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
        super.startAnimation()
    }

    override func stopAnimation() {
        super.stopAnimation()
        lastFrame = nil
    }

    override func animateOneFrame() {
        let now = ProcessInfo.processInfo.systemUptime
        let delta = min(now - (lastFrame ?? now), 0.05)
        lastFrame = now
        guard !reduceMotion else { return }
        let distance = CGFloat(delta) * 0.29
        for index in stars.indices {
            stars[index].depth -= distance
            if stars[index].depth < 0.12 {
                stars[index] = Star(depth: 1)
            }
        }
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

        for star in stars {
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
            color.withAlphaComponent(0.25 + proximity * 0.75).setFill()
            NSBezierPath(ovalIn: NSRect(x: point.x - radius, y: point.y - radius,
                                       width: radius * 2, height: radius * 2)).fill()
        }
    }

    private func project(_ star: Star, depth: CGFloat, center: NSPoint, focalLength: CGFloat) -> NSPoint {
        NSPoint(x: center.x + star.x * focalLength / depth,
                y: center.y + star.y * focalLength / depth)
    }
}
