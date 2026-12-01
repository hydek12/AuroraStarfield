import AppKit
import ScreenSaver

@objc(AuroraStarfieldView)
final class AuroraStarfieldView: ScreenSaverView {
    private struct Star {
        let x: CGFloat
        let y: CGFloat
        var depth: CGFloat
        let color: Int

        init(depth: CGFloat, x: CGFloat = .random(in: -1...1), y: CGFloat = .random(in: -1...1),
             color: Int = .random(in: 0..<12)) {
            self.x = x
            self.y = y
            self.depth = depth
            self.color = color
        }
    }

    private struct StarTwinkle {
        let index: Int
        let start: TimeInterval
        let duration: TimeInterval

        var end: TimeInterval { start + duration }

        func intensity(at now: TimeInterval) -> CGFloat {
            let progress = CGFloat(max(0, min(1, (now - start) / duration)))
            let phase = progress < 0.3 ? progress / 0.3 : (1 - progress) / 0.7
            return phase * phase * (3 - 2 * phase)
        }
    }

    private static let constellations: [[[CGFloat]]] = {
        let bundle = Bundle(for: AuroraStarfieldView.self)
        guard let url = bundle.url(forResource: "Constellations", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder().decode([String: [[CGFloat]]].self, from: data) else { return [] }
        return Array(catalog.values)
    }()

    private struct Constellation {
        let members: Set<Int>
        let clearing: NSRect

        func backgroundOpacity(for star: Star, at index: Int) -> CGFloat {
            let position = NSPoint(x: star.x / star.depth, y: star.y / star.depth)
            return !members.contains(index) && clearing.contains(position) ? 0 : 1
        }
    }

    private struct FieldTransition {
        static let duration: TimeInterval = 4
        let replacements: [Int: Star]
        let constellation: Constellation?
        let start: TimeInterval

        func progress(at now: TimeInterval) -> CGFloat {
            let t = CGFloat(max(0, min(1, (now - start) / Self.duration)))
            return t * t * (3 - 2 * t)
        }
    }

    private let background = NSColor(srgbRed: 0.014, green: 0.022, blue: 0.054, alpha: 1)
    private let palette = [
        NSColor(srgbRed: 0.73, green: 0.84, blue: 1, alpha: 1),
        NSColor(srgbRed: 0.41, green: 0.66, blue: 1, alpha: 1),
        NSColor(srgbRed: 1, green: 0.73, blue: 0.46, alpha: 1)
    ]
    private var stars: [Star] = []
    private var twinkleBounds: NSRect?
    private var twinkleCandidates: [Int] = []
    private var remainingTwinkleTurns: [Int] = []
    private var twinkle: StarTwinkle?
    private var previousTwinkleIndex: Int?
    private var nextTwinkleTime: TimeInterval?
    private var nextFieldTime: TimeInterval?
    private var fieldTransition: FieldTransition?
    private var constellation: Constellation?
    private var lastFrame: TimeInterval?
    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        animationTimeInterval = 1.0 / 60
        stars = makeField(count: isPreview ? 240 : 700)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        animationTimeInterval = 1.0 / 60
        stars = makeField(count: 700)
    }

    override var isOpaque: Bool { true }

    override func startAnimation() {
        lastFrame = nil
        resetReducedMotion()
        super.startAnimation()
    }

    override func stopAnimation() {
        super.stopAnimation()
        lastFrame = nil
        resetReducedMotion()
    }

    override func animateOneFrame() {
        let now = ProcessInfo.processInfo.systemUptime
        let delta = min(now - (lastFrame ?? now), 0.05)
        lastFrame = now
        if reduceMotion {
            advanceReducedMotion(at: now)
            return
        }
        if nextFieldTime != nil { resetReducedMotion() }
        constellation = nil
        let distance = CGFloat(delta) * 0.29
        for index in stars.indices {
            stars[index].depth -= distance
            if stars[index].depth < 0.12 {
                stars[index] = Star(depth: 1)
            }
        }
        needsDisplay = true
    }

    private func makeField(count: Int) -> [Star] {
        (0..<count).map { _ in Star(depth: .random(in: 0.15...1)) }
    }

    private func makeTransition(at now: TimeInterval) -> FieldTransition? {
        let interior = bounds.insetBy(dx: 7, dy: 7)
        guard interior.width > 0, interior.height > 0 else { return nil }
        let center = NSPoint(x: bounds.midX, y: bounds.midY)
        let focalLength = min(bounds.width, bounds.height) * 0.47
        let visible = stars.indices.filter { index in
            let star = stars[index]
            return interior.contains(project(star, depth: star.depth, center: center, focalLength: focalLength))
        }
        guard !visible.isEmpty else { return nil }
        let figure = Int.random(in: 0..<100) == 0 ? Self.constellations.randomElement() ?? [] : []
        let pattern = figure.count <= visible.count ? figure : []
        let outgoingMembers = constellation?.members ?? []
        let count = max(outgoingMembers.count, pattern.count, 1, Int((Double(visible.count) * 0.1).rounded()))
        let additional = visible.filter { !outgoingMembers.contains($0) }.shuffled()
        let selected = Array(outgoingMembers.shuffled() + additional.prefix(count - outgoingMembers.count))
        let scale = min(interior.width, interior.height) * 0.7 / focalLength
        let replacements = Dictionary(uniqueKeysWithValues: selected.enumerated().map { offset, index in
            if offset < pattern.count {
                let point = pattern[offset]
                return (index, Star(depth: 0.25, x: point[0] * scale * 0.25, y: point[1] * scale * 0.25, color: 0))
            }
            let depth = CGFloat.random(in: 0.15...1)
            let horizontal = min(1, interior.width * 0.5 * depth / focalLength)
            let vertical = min(1, interior.height * 0.5 * depth / focalLength)
            return (index, Star(depth: depth, x: .random(in: -horizontal...horizontal),
                                y: .random(in: -vertical...vertical)))
        })

        var incoming: Constellation?
        if !pattern.isEmpty {
            let x = pattern.map { $0[0] * scale }
            let y = pattern.map { $0[1] * scale }
            let left = x.min()!, bottom = y.min()!
            let footprint = NSRect(x: left, y: bottom, width: x.max()! - left, height: y.max()! - bottom)
            let margin = max(22 / focalLength, 0.12)
            incoming = Constellation(members: Set(selected.prefix(pattern.count)),
                                     clearing: footprint.insetBy(dx: -margin, dy: -margin))
        }
        return FieldTransition(replacements: replacements, constellation: incoming, start: now)
    }

    private func resetReducedMotion() {
        if twinkle != nil || fieldTransition != nil { needsDisplay = true }
        twinkle = nil
        nextTwinkleTime = nil
        twinkleBounds = nil
        twinkleCandidates.removeAll()
        remainingTwinkleTurns.removeAll()
        previousTwinkleIndex = nil
        nextFieldTime = nil
        fieldTransition = nil
    }

    private func advanceReducedMotion(at now: TimeInterval) {
        if nextFieldTime == nil {
            nextFieldTime = now + .random(in: 25...45)
        }
        if let transition = fieldTransition {
            if now >= transition.start + FieldTransition.duration {
                for (index, star) in transition.replacements {
                    stars[index] = star
                }
                resetReducedMotion()
                constellation = transition.constellation
                nextFieldTime = transition.start + .random(in: 25...45)
            }
            needsDisplay = true
            return
        }
        guard let nextFieldTime else { return }
        if now >= nextFieldTime {
            guard let transition = makeTransition(at: now) else {
                self.nextFieldTime = now + .random(in: 25...45)
                return
            }
            twinkle = nil
            fieldTransition = transition
            needsDisplay = true
            return
        }
        advanceTwinkle(at: now, before: nextFieldTime)
    }

    private func advanceTwinkle(at now: TimeInterval, before deadline: TimeInterval) {
        if let twinkle {
            if now >= twinkle.end {
                self.twinkle = nil
                nextTwinkleTime = now + .random(in: 0.05...3.0)
            }
            needsDisplay = true
            return
        }
        guard let nextTwinkleTime else {
            self.nextTwinkleTime = now + .random(in: 0.7...1.6)
            needsDisplay = true
            return
        }
        guard now >= nextTwinkleTime else { return }
        let duration = TimeInterval.random(in: 0.9...1.35)
        guard now + duration <= deadline else {
            self.nextTwinkleTime = deadline
            return
        }

        let center = NSPoint(x: bounds.midX, y: bounds.midY)
        let focalLength = min(bounds.width, bounds.height) * 0.47
        let interior = bounds.insetBy(dx: 7, dy: 7)
        guard interior.width > 0, interior.height > 0 else { return }
        if twinkleBounds != bounds {
            let visible = stars.indices.compactMap { index -> (Int, NSPoint)? in
                let star = stars[index]
                if let constellation {
                    let position = NSPoint(x: star.x / star.depth, y: star.y / star.depth)
                    let haloMargin = 8 / focalLength
                    if constellation.members.contains(index) ||
                        constellation.clearing.insetBy(dx: -haloMargin, dy: -haloMargin).contains(position) {
                        return nil
                    }
                }
                let point = project(star, depth: star.depth, center: center, focalLength: focalLength)
                return interior.contains(point) ? (index, point) : nil
            }
            let minimumSpacing = max(24, min(bounds.width, bounds.height) * 0.04)
            let minimumDistanceSquared = minimumSpacing * minimumSpacing
            let limit = max(1, visible.count / 4)
            var selected: [(Int, NSPoint)] = []
            for candidate in visible.shuffled() {
                let hasNeighbor = selected.contains { _, point in
                    let dx = candidate.1.x - point.x
                    let dy = candidate.1.y - point.y
                    return dx * dx + dy * dy < minimumDistanceSquared
                }
                if !hasNeighbor { selected.append(candidate) }
                if selected.count == limit { break }
            }
            twinkleCandidates = selected.map { $0.0 }
            remainingTwinkleTurns.removeAll()
            twinkleBounds = bounds
        }

        if remainingTwinkleTurns.isEmpty {
            remainingTwinkleTurns = twinkleCandidates.shuffled()
            if remainingTwinkleTurns.count > 1, remainingTwinkleTurns.first == previousTwinkleIndex {
                remainingTwinkleTurns.swapAt(0, 1)
            }
        }
        guard let nextTurn = remainingTwinkleTurns.indices.first else {
            self.nextTwinkleTime = now + 1
            return
        }
        let index = remainingTwinkleTurns.remove(at: nextTurn)
        previousTwinkleIndex = index
        twinkle = StarTwinkle(index: index, start: now, duration: duration)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        background.setFill()
        dirtyRect.fill()
        guard bounds.width > 0, bounds.height > 0 else { return }

        let showTrails = !reduceMotion
        let now = lastFrame ?? 0
        let transition = showTrails ? nil : fieldTransition
        let progress = transition?.progress(at: now) ?? 0
        let activeTwinkle = showTrails || transition != nil ? nil : twinkle
        let intensity = activeTwinkle?.intensity(at: now) ?? 0
        let center = NSPoint(x: bounds.midX, y: bounds.midY)
        let focalLength = min(bounds.width, bounds.height) * 0.47
        let visible = bounds.insetBy(dx: -8, dy: -8)

        for (index, star) in stars.enumerated() {
            let oldOpacity = showTrails ? 1 : constellation?.backgroundOpacity(for: star, at: index) ?? 1
            if let transition {
                let incoming = transition.replacements[index] ?? star
                let newOpacity = transition.constellation?.backgroundOpacity(for: incoming, at: index) ?? 1
                if transition.replacements[index] != nil {
                    drawStar(star, center: center, focalLength: focalLength, visible: visible,
                             opacity: oldOpacity * (1 - progress), showTrails: false, pulse: 0)
                    drawStar(incoming, center: center, focalLength: focalLength, visible: visible,
                             opacity: newOpacity * progress, showTrails: false, pulse: 0)
                } else {
                    drawStar(star, center: center, focalLength: focalLength, visible: visible,
                             opacity: oldOpacity * (1 - progress) + newOpacity * progress,
                             showTrails: false, pulse: 0)
                }
            } else {
                drawStar(star, center: center, focalLength: focalLength, visible: visible,
                         opacity: oldOpacity, showTrails: showTrails,
                         pulse: index == activeTwinkle?.index ? intensity : 0)
            }
        }
    }

    private func drawStar(_ star: Star, center: NSPoint, focalLength: CGFloat, visible: NSRect,
                          opacity: CGFloat, showTrails: Bool, pulse: CGFloat) {
        guard opacity > 0 else { return }
        let point = project(star, depth: star.depth, center: center, focalLength: focalLength)
        guard visible.contains(point) else { return }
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
        if pulse > 0 {
            for ring in [1.0, 0.7, 0.45] {
                let glowRadius = radius + 5 * ring * pulse
                color.withAlphaComponent(0.23 * pulse).setFill()
                NSBezierPath(ovalIn: NSRect(x: point.x - glowRadius, y: point.y - glowRadius,
                                           width: 2 * glowRadius, height: 2 * glowRadius)).fill()
            }
        }
        let alpha = 0.25 + proximity * 0.75
        let coreRadius = radius + 1.15 * pulse
        color.withAlphaComponent((alpha + (1 - alpha) * pulse) * opacity).setFill()
        NSBezierPath(ovalIn: NSRect(x: point.x - coreRadius, y: point.y - coreRadius,
                                   width: coreRadius * 2, height: coreRadius * 2)).fill()
    }

    private func project(_ star: Star, depth: CGFloat, center: NSPoint, focalLength: CGFloat) -> NSPoint {
        NSPoint(x: center.x + star.x * focalLength / depth,
                y: center.y + star.y * focalLength / depth)
    }
}
