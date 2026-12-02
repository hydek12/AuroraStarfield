import AppKit
import ScreenSaver

struct StillFieldRevealOdds {
    enum Reveal { case miss, constellation, object }

    // Basis points give exact quarter-percent increments with a single draw.
    private(set) var constellation = 100
    private(set) var object = 50

    func reveal(for roll: Int) -> Reveal {
        if roll < constellation { return .constellation }
        if roll < constellation + object { return .object }
        return .miss
    }

    mutating func record(_ outcome: Reveal) {
        constellation = outcome == .constellation ? 100 : min(constellation + 50, 500)
        object = outcome == .object ? 50 : min(object + 25, 250)
    }
}

enum StarColor: Int {
    case paleBlue, blue, amber, softGreen

    init(roll: Int) {
        switch roll {
        case 0..<74: self = .paleBlue
        case 74..<102: self = .blue
        case 102..<112: self = .amber
        default: self = .softGreen
        }
    }
}

enum TwinkleShape {
    case halo, diagonal, cross

    var axes: [CGFloat] {
        switch self {
        case .halo: return []
        case .diagonal: return [.pi / 4, 3 * .pi / 4]
        case .cross: return [0, .pi / 2]
        }
    }
}

struct ShapedTwinkleOdds {
    private(set) var chance = 2
    private var previousShape: TwinkleShape?
    private var repeatCount = 0

    mutating func next(roll: Int, preferCross: Bool) -> TwinkleShape {
        guard roll < chance else {
            chance = min(chance + 1, 8)
            return .halo
        }

        chance = 2
        let shape: TwinkleShape
        if repeatCount >= 2, let previousShape {
            shape = previousShape == .cross ? .diagonal : .cross
        } else {
            shape = preferCross ? .cross : .diagonal
        }
        repeatCount = previousShape == shape ? repeatCount + 1 : 1
        previousShape = shape
        return shape
    }
}

struct RedStarPulse {
    let shape: TwinkleShape
    let period: TimeInterval
    let phase: Double
    let strength: CGFloat

    static func rare() -> Self? {
        guard Int.random(in: 0..<200) == 0 else { return nil }
        let roll = Int.random(in: 0..<4)
        let shape: TwinkleShape = roll < 2 ? .halo : (roll == 2 ? .diagonal : .cross)
        return Self(shape: shape, period: .random(in: 2.8...6.5),
                    phase: .random(in: 0..<1), strength: .random(in: 0.55...0.8))
    }

    func intensity(at now: TimeInterval) -> CGFloat {
        let cycle = (now / period + phase).truncatingRemainder(dividingBy: 1)
        let wave = (1 - cos(2 * .pi * cycle)) / 2
        return 0.16 + (strength - 0.16) * CGFloat(wave)
    }
}

@objc(AuroraStarfieldView)
final class AuroraStarfieldView: ScreenSaverView {
    private struct Star {
        let x: CGFloat
        let y: CGFloat
        var depth: CGFloat
        let color: StarColor
        let redPulse: RedStarPulse?

        init(depth: CGFloat, x: CGFloat = .random(in: -1...1), y: CGFloat = .random(in: -1...1),
             color: StarColor = StarColor(roll: Int.random(in: 0..<120)),
             redPulse: RedStarPulse? = RedStarPulse.rare()) {
            self.x = x
            self.y = y
            self.depth = depth
            self.color = color
            self.redPulse = redPulse
        }
    }

    private struct StarTwinkle {
        let index: Int
        let start: TimeInterval
        let duration: TimeInterval
        let shape: TwinkleShape

        var end: TimeInterval { start + duration }

        func intensity(at now: TimeInterval) -> CGFloat {
            let progress = CGFloat(max(0, min(1, (now - start) / duration)))
            let phase = progress < 0.3 ? progress / 0.3 : (1 - progress) / 0.7
            return phase * phase * (3 - 2 * phase)
        }
    }

    private struct ConstellationFigure: Decodable {
        let name: String
        let points: [[CGFloat]]
        let paths: [[Int]]
    }

    private static let constellations: [ConstellationFigure] = {
        let bundle = Bundle(for: AuroraStarfieldView.self)
        guard let url = bundle.url(forResource: "Constellations", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder().decode([String: ConstellationFigure].self, from: data) else { return [] }
        return Array(catalog.values)
    }()

    private struct SkyFeature {
        let id = UUID()
        let members: Set<Int>
        let neighbors: Set<Int>
        let core: NSRect
        let clearing: NSRect
        let name: String
        let paths: [[NSPoint]]
        let labelPosition: NSPoint
        var object: (body: AstronomicalObject, center: NSPoint, radius: CGFloat)?

        func backgroundOpacity(for star: Star, at index: Int) -> CGFloat {
            let position = NSPoint(x: star.x / star.depth, y: star.y / star.depth)
            if members.contains(index) || !clearing.contains(position) { return 1 }
            return star.redPulse == nil && neighbors.contains(index) && !core.contains(position) ? 1 : 0
        }
    }

    private struct FieldTransition {
        static let duration: TimeInterval = 4
        let replacements: [Int: Star]
        let skyFeatures: [SkyFeature]
        let revealOutcome: StillFieldRevealOdds.Reveal
        let start: TimeInterval

        func progress(at now: TimeInterval) -> CGFloat {
            let t = CGFloat(max(0, min(1, (now - start) / Self.duration)))
            return t * t * (3 - 2 * t)
        }
    }

    private let background = NSColor(srgbRed: 0.014, green: 0.022, blue: 0.054, alpha: 1)
    private let stillRed = NSColor(srgbRed: 0.91, green: 0.40, blue: 0.43, alpha: 1)
    private let palette = [
        NSColor(srgbRed: 0.73, green: 0.84, blue: 1, alpha: 1),
        NSColor(srgbRed: 0.41, green: 0.66, blue: 1, alpha: 1),
        NSColor(srgbRed: 1, green: 0.73, blue: 0.46, alpha: 1),
        NSColor(srgbRed: 0.56, green: 0.86, blue: 0.68, alpha: 1)
    ]
    private var stars: [Star] = []
    private lazy var previewFlightStars = makeField(count: 200)
    private var twinkleBounds: NSRect?
    private var twinkleCandidates: [Int] = []
    private var remainingTwinkleTurns: [Int] = []
    private var twinkle: StarTwinkle?
    private var previousTwinkleIndex: Int?
    private var nextTwinkleTime: TimeInterval?
    private var nextFieldTime: TimeInterval?
    private var fieldTransition: FieldTransition?
    private var skyFeatures: [SkyFeature] = []
    private var lastFrame: TimeInterval?
    private static let tourKey = "RunStillFieldTour"
    private var revealOdds = StillFieldRevealOdds()
    private var shapedTwinkleOdds = ShapedTwinkleOdds()
    private var tourActive = false
    private var tourTurn = 0
    private var tourConstellationIndex = 0
    private var tourObjectIndex = 0
    private lazy var tourConstellations = Self.constellations.shuffled()
    private lazy var tourObjects = AstronomicalObject.catalog.shuffled()
    private var tourEnabled: Bool { preferences?.bool(forKey: Self.tourKey) == true }
    private static let reduceMotionOverrideKey = "AlwaysUseReducedMotion"
    private let preferences = Bundle(for: AuroraStarfieldView.self).bundleIdentifier
        .flatMap { ScreenSaverDefaults(forModuleWithName: $0) }
    private var reduceMotion: Bool {
        tourEnabled || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ||
            preferences?.bool(forKey: Self.reduceMotionOverrideKey) == true
    }

    private lazy var reduceMotionCheckbox = NSButton(
        checkboxWithTitle: "Always use Reduce Motion in Aurora Starfield", target: nil, action: nil)
    private lazy var tourCheckbox = NSButton(
        checkboxWithTitle: "Run Still Field Tour", target: nil, action: nil)
    private lazy var optionsWindow = makeOptionsWindow()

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

    override var hasConfigureSheet: Bool { true }

    override var configureSheet: NSWindow? {
        if !optionsWindow.isVisible {
            reduceMotionCheckbox.isEnabled = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            tourCheckbox.state = tourEnabled ? .on : .off
            reduceMotionCheckbox.state = preferences?.bool(forKey: Self.reduceMotionOverrideKey) == true ? .on : .off
        }
        return optionsWindow
    }

    private func makeOptionsWindow() -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 226),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.title = "Aurora Starfield Options"
        window.isReleasedWhenClosed = false

        let description = NSTextField(wrappingLabelWithString:
            "Use the still starfield even when Reduce Motion is off in System Settings. When macOS Reduce Motion is on, Aurora Starfield always follows it.")
        description.textColor = .secondaryLabelColor
        let tourDescription = NSTextField(wrappingLabelWithString:
            "Use the still field and show a rotating selection of constellations, planets, and deep-field objects while the saver runs.")
        tourDescription.textColor = .secondaryLabelColor
        let cancel = NSButton(title: "Cancel", target: self, action: #selector(cancelOptions(_:)))
        cancel.keyEquivalent = "\u{1b}"
        let done = NSButton(title: "Done", target: self, action: #selector(saveOptions(_:)))
        done.keyEquivalent = "\r"
        let buttons = NSStackView(views: [cancel, done])
        buttons.spacing = 8

        guard let content = window.contentView else { return window }
        for control in [reduceMotionCheckbox, description, tourCheckbox, tourDescription, buttons] as [NSView] {
            control.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(control)
        }
        NSLayoutConstraint.activate([
            reduceMotionCheckbox.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 22),
            reduceMotionCheckbox.topAnchor.constraint(equalTo: content.topAnchor, constant: 22),
            description.leadingAnchor.constraint(equalTo: reduceMotionCheckbox.leadingAnchor),
            description.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -22),
            description.topAnchor.constraint(equalTo: reduceMotionCheckbox.bottomAnchor, constant: 9),
            tourCheckbox.leadingAnchor.constraint(equalTo: reduceMotionCheckbox.leadingAnchor),
            tourCheckbox.topAnchor.constraint(equalTo: description.bottomAnchor, constant: 15),
            tourDescription.leadingAnchor.constraint(equalTo: description.leadingAnchor),
            tourDescription.trailingAnchor.constraint(equalTo: description.trailingAnchor),
            tourDescription.topAnchor.constraint(equalTo: tourCheckbox.bottomAnchor, constant: 9),
            buttons.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -22),
            buttons.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -17)
        ])
        return window
    }

    @objc private func cancelOptions(_ sender: NSButton) {
        closeOptions()
    }

    @objc private func saveOptions(_ sender: NSButton) {
        if reduceMotionCheckbox.isEnabled {
            preferences?.set(reduceMotionCheckbox.state == .on, forKey: Self.reduceMotionOverrideKey)
        }
        preferences?.set(tourCheckbox.state == .on, forKey: Self.tourKey)
        _ = preferences?.synchronize()
        needsDisplay = true
        closeOptions()
    }

    private func closeOptions() {
        if let parent = optionsWindow.sheetParent {
            parent.endSheet(optionsWindow)
        } else {
            optionsWindow.orderOut(nil)
        }
    }

    override func startAnimation() {
        lastFrame = nil
        revealOdds = StillFieldRevealOdds()
        shapedTwinkleOdds = ShapedTwinkleOdds()
        resetReducedMotion()
        tourActive = tourEnabled
        resetTour()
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
        if isPreview {
            if !reduceMotion {
                advanceFlight(&previewFlightStars, by: CGFloat(delta) * 0.29)
                needsDisplay = true
            }
            return
        }
        if tourActive != tourEnabled {
            tourActive = tourEnabled
            resetTour()
            resetReducedMotion()
        }
        if reduceMotion {
            advanceReducedMotion(at: now)
            if stars.contains(where: { $0.redPulse != nil }) { needsDisplay = true }
            return
        }
        if nextFieldTime != nil { resetReducedMotion() }
        if !skyFeatures.isEmpty { skyFeatures.removeAll() }
        advanceFlight(&stars, by: CGFloat(delta) * 0.29)
        needsDisplay = true
    }

    private func advanceFlight(_ field: inout [Star], by distance: CGFloat) {
        for index in field.indices {
            field[index].depth -= distance
            if field[index].depth < 0.12 {
                field[index] = Star(depth: 1)
            }
        }
    }

    private func makeField(count: Int) -> [Star] {
        (0..<count).map { _ in Star(depth: .random(in: 0.15...1)) }
    }

    private func constellationLabelFont(focalLength: CGFloat) -> NSFont {
        NSFont.systemFont(ofSize: max(12, min(19, focalLength * 0.042)), weight: .medium)
    }

    private func placeFigure(_ figure: ConstellationFigure, in interior: NSRect,
                                    focalLength: CGFloat, sizeFraction: CGFloat, avoiding: [SkyFeature],
                                    includesLabel: Bool = true)
        -> (points: [NSPoint], clearing: NSRect, core: NSRect, label: NSPoint)? {
        let scale = min(interior.width, interior.height) * sizeFraction / focalLength
        let points = figure.points.map { NSPoint(x: $0[0] * scale, y: $0[1] * scale) }
        guard !points.isEmpty else { return nil }
        let x = points.map(\.x)
        let y = points.map(\.y)
        let footprint = NSRect(x: x.min()!, y: y.min()!, width: x.max()! - x.min()!, height: y.max()! - y.min()!)
        let label = NSPoint(x: footprint.midX, y: footprint.minY)
        var occupied = footprint
        if includesLabel {
            let labelSize = (figure.name as NSString).size(withAttributes: [.font: constellationLabelFont(focalLength: focalLength)])
            let labelFrame = NSRect(x: label.x - labelSize.width / (2 * focalLength),
                                    y: label.y - (labelSize.height + 9) / focalLength,
                                    width: labelSize.width / focalLength, height: labelSize.height / focalLength)
            occupied = occupied.union(labelFrame)
        }
        let padding: CGFloat = (includesLabel ? 7 : 4) / focalLength
        let core = occupied.insetBy(dx: -padding, dy: -padding)
        let margin = includesLabel ? max(18 / focalLength, 0.07) : 5 / focalLength
        let clearing = core.insetBy(dx: -margin, dy: -margin)
        let halfWidth = interior.width / (2 * focalLength)
        let halfHeight = interior.height / (2 * focalLength)
        let minX = -halfWidth - clearing.minX, maxX = halfWidth - clearing.maxX
        let minY = -halfHeight - clearing.minY, maxY = halfHeight - clearing.maxY
        guard minX <= maxX, minY <= maxY else { return nil }
        for _ in 0..<24 {
            let dx = CGFloat.random(in: minX...maxX), dy = CGFloat.random(in: minY...maxY)
            let candidate = clearing.offsetBy(dx: dx, dy: dy)
            guard !avoiding.contains(where: { $0.clearing.intersects(candidate) }) else { continue }
            return (points.map { NSPoint(x: $0.x + dx, y: $0.y + dy) },
                    candidate, core.offsetBy(dx: dx, dy: dy), NSPoint(x: label.x + dx, y: label.y + dy))
        }
        return nil
    }

    private func resetTour() {
        tourTurn = 0
        tourConstellationIndex = 0
        tourObjectIndex = 0
        tourConstellations.shuffle()
        tourObjects.shuffle()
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
        let lingering = skyFeatures.filter { feature in
            if tourActive { return feature.object != nil && tourTurn % 3 == 2 }
            let lingerChance = feature.object == nil ? 5 : 25
            return Int.random(in: 0..<100) < lingerChance
        }
        let retainedMembers = Set(lingering.flatMap { $0.members })
        let outgoingMembers = Set(skyFeatures.flatMap { $0.members }).subtracting(retainedMembers)
        let additional = visible.filter { !outgoingMembers.contains($0) && !retainedMembers.contains($0) }.shuffled()
        let reveal: StillFieldRevealOdds.Reveal = tourActive
            ? (tourTurn % 3 == 0 && !tourConstellations.isEmpty ? .constellation : .object)
            : revealOdds.reveal(for: Int.random(in: 0..<10_000))
        let figure: ConstellationFigure?
        let object: AstronomicalObject?
        if skyFeatures.count < 3 && reveal == .constellation {
            figure = tourActive ? tourConstellations[tourConstellationIndex] : Self.constellations.randomElement()
            object = nil
        } else if skyFeatures.count < 3 && reveal == .object {
            figure = nil
            object = tourActive ? tourObjects[tourObjectIndex] : AstronomicalObject.catalog.randomElement()
        } else {
            figure = nil
            object = nil
        }
        let placement = figure.flatMap {
            $0.points.count <= outgoingMembers.count + additional.count
                ? placeFigure($0, in: interior, focalLength: focalLength,
                              sizeFraction: .random(in: 0.1683...0.2079), avoiding: skyFeatures) : nil
        }
        let pattern = placement?.points ?? []
        let count = max(outgoingMembers.count, pattern.count, 1, Int((Double(visible.count) * 0.1).rounded()))
        let selected = Array(outgoingMembers.shuffled() + additional.prefix(count - outgoingMembers.count))
        let replacements = Dictionary(uniqueKeysWithValues: selected.enumerated().map { offset, index in
            if offset < pattern.count {
                let point = pattern[offset]
                return (index, Star(depth: 0.25, x: point.x * 0.25, y: point.y * 0.25,
                                    color: .paleBlue, redPulse: nil))
            }
            let depth = CGFloat.random(in: 0.15...1)
            let horizontal = min(1, interior.width * 0.5 * depth / focalLength)
            let vertical = min(1, interior.height * 0.5 * depth / focalLength)
            return (index, Star(depth: depth, x: .random(in: -horizontal...horizontal),
                                y: .random(in: -vertical...vertical)))
        })

        var nextFeatures = lingering
        if let figure, let placement {
            let neighbors = additional.lazy.filter { index in
                guard replacements[index] == nil else { return false }
                let star = self.stars[index]
                let point = NSPoint(x: star.x / star.depth, y: star.y / star.depth)
                return placement.clearing.contains(point) && !placement.core.contains(point)
            }.prefix(3)
            nextFeatures.append(SkyFeature(members: Set(selected.prefix(pattern.count)),
                                                   neighbors: Set(neighbors), core: placement.core,
                                                   clearing: placement.clearing, name: figure.name,
                                                   paths: figure.paths.map { path in path.map { pattern[$0] } },
                                                   labelPosition: placement.label))
        }
        if let object {
            let footprint = ConstellationFigure(name: object.name, points: [[-0.5, -0.5], [0.5, 0.5]], paths: [])
            if let position = placeFigure(footprint, in: interior, focalLength: focalLength,
                                          sizeFraction: 0.0575, avoiding: skyFeatures, includesLabel: false) {
                let low = position.points[0], high = position.points[1]
                let center = NSPoint(x: (low.x + high.x) / 2, y: (low.y + high.y) / 2)
                nextFeatures.append(SkyFeature(members: [], neighbors: [], core: position.core,
                                               clearing: position.clearing, name: object.name, paths: [],
                                               labelPosition: position.label,
                                               object: (object, center, (high.x - low.x) * 0.30)))
            }
        }
        if tourActive, nextFeatures.count > lingering.count {
            tourTurn += 1
            if figure != nil {
                tourConstellationIndex = (tourConstellationIndex + 1) % tourConstellations.count
            } else {
                tourObjectIndex = (tourObjectIndex + 1) % tourObjects.count
            }
        }
        let outcome: StillFieldRevealOdds.Reveal = nextFeatures.count > lingering.count ? reveal : .miss
        return FieldTransition(replacements: replacements, skyFeatures: nextFeatures, revealOutcome: outcome, start: now)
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
            nextFieldTime = now + (tourActive ? 1 : .random(in: 25...45))
        }
        if let transition = fieldTransition {
            if now >= transition.start + FieldTransition.duration {
                for (index, star) in transition.replacements {
                    stars[index] = star
                }
                resetReducedMotion()
                skyFeatures = transition.skyFeatures
                if !tourActive { revealOdds.record(transition.revealOutcome) }
                nextFieldTime = transition.start + (tourActive ? 8 : .random(in: 25...45))
            }
            needsDisplay = true
            return
        }
        guard let nextFieldTime else { return }
        if now >= nextFieldTime {
            guard let transition = makeTransition(at: now) else {
                self.nextFieldTime = now + (tourActive ? 8 : .random(in: 25...45))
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
                guard star.redPulse == nil else { return nil }
                let position = NSPoint(x: star.x / star.depth, y: star.y / star.depth)
                let haloMargin = 8 / focalLength
                if self.skyFeatures.contains(where: { $0.members.contains(index) ||
                    $0.clearing.insetBy(dx: -haloMargin, dy: -haloMargin).contains(position) }) { return nil }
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
        twinkle = StarTwinkle(index: index, start: now, duration: duration,
                              shape: shapedTwinkleOdds.next(roll: Int.random(in: 0..<100),
                                                          preferCross: Bool.random()))
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        background.setFill()
        dirtyRect.fill()
        guard bounds.width > 0, bounds.height > 0 else { return }
        if isPreview {
            drawSplitPreview()
            return
        }

        let showTrails = !reduceMotion
        let now = lastFrame ?? 0
        let transition = showTrails ? nil : fieldTransition
        let progress = transition?.progress(at: now) ?? 0
        let activeTwinkle = showTrails || transition != nil ? nil : twinkle
        let intensity = activeTwinkle?.intensity(at: now) ?? 0
        let center = NSPoint(x: bounds.midX, y: bounds.midY)
        let focalLength = min(bounds.width, bounds.height) * 0.47
        let visible = bounds.insetBy(dx: -8, dy: -8)

        if !showTrails {
            for figure in skyFeatures {
                let stays = transition?.skyFeatures.contains { $0.id == figure.id } ?? true
                drawSkyFeature(figure, center: center, focalLength: focalLength, opacity: stays ? 1 : 1 - progress)
            }
            for figure in transition?.skyFeatures ?? [] where !skyFeatures.contains(where: { $0.id == figure.id }) {
                drawSkyFeature(figure, center: center, focalLength: focalLength, opacity: progress)
            }
        }

        for (index, star) in stars.enumerated() {
            let oldOpacity: CGFloat = !showTrails && skyFeatures.contains {
                $0.backgroundOpacity(for: star, at: index) == 0
            } ? 0 : 1
            if let transition {
                let incoming = transition.replacements[index] ?? star
                let newOpacity: CGFloat = transition.skyFeatures.contains {
                    $0.backgroundOpacity(for: incoming, at: index) == 0
                } ? 0 : 1
                if transition.replacements[index] != nil {
                    drawStar(star, center: center, focalLength: focalLength, visible: visible,
                             opacity: oldOpacity * (1 - progress), showTrails: false, pulse: 0, redPulseTime: now)
                    drawStar(incoming, center: center, focalLength: focalLength, visible: visible,
                             opacity: newOpacity * progress, showTrails: false, pulse: 0, redPulseTime: now)
                } else {
                    drawStar(star, center: center, focalLength: focalLength, visible: visible,
                             opacity: oldOpacity * (1 - progress) + newOpacity * progress,
                             showTrails: false, pulse: 0, redPulseTime: now)
                }
            } else {
                drawStar(star, center: center, focalLength: focalLength, visible: visible,
                         opacity: oldOpacity, showTrails: showTrails,
                         pulse: index == activeTwinkle?.index ? intensity : 0,
                         shape: index == activeTwinkle?.index ? activeTwinkle?.shape ?? .halo : .halo,
                         redPulseTime: showTrails ? nil : now)
            }
        }
    }

    private func drawSplitPreview() {
        let lowerLeft = NSPoint(x: bounds.minX, y: bounds.minY)
        let upperRight = NSPoint(x: bounds.maxX, y: bounds.maxY)
        let center = NSPoint(x: bounds.midX, y: bounds.midY)
        let focalLength = min(bounds.width, bounds.height) * 0.47
        let visible = bounds.insetBy(dx: -8, dy: -8)

        NSGraphicsContext.saveGraphicsState()
        let flightClip = NSBezierPath()
        flightClip.move(to: lowerLeft)
        flightClip.line(to: NSPoint(x: bounds.minX, y: bounds.maxY))
        flightClip.line(to: upperRight)
        flightClip.close()
        flightClip.addClip()
        for star in previewFlightStars {
            drawStar(star, center: center, focalLength: focalLength, visible: visible,
                     opacity: 1, showTrails: true, pulse: 0, trailDepth: 0.095)
        }
        NSGraphicsContext.restoreGraphicsState()

        NSGraphicsContext.saveGraphicsState()
        let stillClip = NSBezierPath()
        stillClip.move(to: lowerLeft)
        stillClip.line(to: NSPoint(x: bounds.maxX, y: bounds.minY))
        stillClip.line(to: upperRight)
        stillClip.close()
        stillClip.addClip()
        for star in stars {
            drawStar(star, center: center, focalLength: focalLength, visible: visible,
                     opacity: 1, showTrails: false, pulse: 0)
        }
        NSGraphicsContext.restoreGraphicsState()

        let divider = NSBezierPath()
        divider.move(to: lowerLeft)
        divider.line(to: upperRight)
        divider.lineWidth = 1.65
        palette[0].withAlphaComponent(0.9).setStroke()
        divider.stroke()
    }

    private func drawSkyFeature(_ figure: SkyFeature, center: NSPoint,
                                   focalLength: CGFloat, opacity: CGFloat) {
        guard opacity > 0 else { return }
        if let object = figure.object {
            object.body.draw(center: NSPoint(x: center.x + object.center.x * focalLength,
                                             y: center.y + object.center.y * focalLength),
                             radius: object.radius * focalLength, opacity: opacity)
            return
        }

        let path = NSBezierPath()
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        for trace in figure.paths {
            guard let first = trace.first else { continue }
            path.move(to: NSPoint(x: center.x + first.x * focalLength, y: center.y + first.y * focalLength))
            for point in trace.dropFirst() {
                path.line(to: NSPoint(x: center.x + point.x * focalLength, y: center.y + point.y * focalLength))
            }
        }
        let ink = NSColor(srgbRed: 0.52, green: 0.73, blue: 1, alpha: 1)
        path.lineWidth = 4
        ink.withAlphaComponent(0.10 * opacity).setStroke()
        path.stroke()
        path.lineWidth = 1.2
        ink.withAlphaComponent(0.58 * opacity).setStroke()
        path.stroke()

        let label = figure.name as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: constellationLabelFont(focalLength: focalLength),
            .foregroundColor: ink.withAlphaComponent(0.8 * opacity)
        ]
        let size = label.size(withAttributes: attributes)
        let x = center.x + figure.labelPosition.x * focalLength - size.width / 2
        let y = center.y + figure.labelPosition.y * focalLength - size.height - 9
        label.draw(at: NSPoint(x: x, y: y), withAttributes: attributes)
    }

    private func drawStar(_ star: Star, center: NSPoint, focalLength: CGFloat, visible: NSRect,
                          opacity: CGFloat, showTrails: Bool, pulse: CGFloat,
                          shape: TwinkleShape = .halo, trailDepth: CGFloat = 0.035, redPulseTime: TimeInterval? = nil) {
        guard opacity > 0 else { return }
        let point = project(star, depth: star.depth, center: center, focalLength: focalLength)
        guard visible.contains(point) else { return }
        let proximity = 1 - star.depth
        let radius = (0.4 + proximity * 1.65) * (isPreview ? 1.45 : 1)
        let redPulse = showTrails ? nil : star.redPulse
        let color = redPulse != nil ? stillRed : palette[star.color.rawValue]
        let pulse = redPulseTime.flatMap { redPulse?.intensity(at: $0) } ?? pulse
        let shape = redPulse?.shape ?? shape
        if showTrails {
            let tail = project(star, depth: star.depth + trailDepth, center: center, focalLength: focalLength)
            let trail = NSBezierPath()
            trail.move(to: tail)
            trail.line(to: point)
            trail.lineWidth = radius
            trail.lineCapStyle = .round
            let trailAlpha = isPreview ? 0.22 + proximity * 0.65 : 0.08 + proximity * 0.4
            color.withAlphaComponent(trailAlpha).setStroke()
            trail.stroke()
        }
        if pulse > 0 {
            for ring in [1.0, 0.7, 0.45] {
                let glowRadius = radius + 5 * ring * pulse
                color.withAlphaComponent(0.23 * pulse * opacity).setFill()
                NSBezierPath(ovalIn: NSRect(x: point.x - glowRadius, y: point.y - glowRadius,
                                           width: 2 * glowRadius, height: 2 * glowRadius)).fill()
            }
        }
        if pulse > 0 && shape != .halo {
            let rays = NSBezierPath()
            for (index, axis) in shape.axes.enumerated() {
                let length = (index == 0 ? 7.0 : 6.0) * pulse
                let dx = cos(axis) * length
                let dy = sin(axis) * length
                rays.move(to: NSPoint(x: point.x - dx, y: point.y - dy))
                rays.line(to: NSPoint(x: point.x + dx, y: point.y + dy))
            }
            rays.lineCapStyle = .round
            rays.lineWidth = 2
            color.withAlphaComponent(0.28 * pulse * opacity).setStroke()
            rays.stroke()
            rays.lineWidth = 0.8
            color.withAlphaComponent(0.82 * pulse * opacity).setStroke()
            rays.stroke()
        }
        let alpha = isPreview ? 0.55 + proximity * 0.45 : 0.25 + proximity * 0.75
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
