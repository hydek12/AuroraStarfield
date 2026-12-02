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
    case paleBlue, blue, amber, softGreen, purple

    init(roll: Int) {
        switch roll {
        case 0..<74: self = .paleBlue
        case 74..<102: self = .blue
        case 102..<112: self = .amber
        default: self = .softGreen
        }
    }
}

enum TwinkleShape: CaseIterable {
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

struct CrimsonStarOdds {
    static let rollCount = 200
    private(set) var winningRolls = 1

    mutating func succeeds(for roll: Int) -> Bool {
        guard roll < winningRolls else { return false }
        winningRolls = 1
        return true
    }

    mutating func recordMissedCrossfade() {
        winningRolls = min(winningRolls + 1, 20)
    }
}

struct RedStarPulse {
    let shape: TwinkleShape
    let period: TimeInterval
    let phase: Double
    let strength: CGFloat

    static func rare() -> Self? {
        guard Int.random(in: 0..<CrimsonStarOdds.rollCount) == 0 else { return nil }
        return random()
    }

    static func random() -> Self {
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

struct PurpleStarGenerator {
    enum Behavior: CaseIterable { case steady, twinkle, pulse }

    struct Event {
        let start: TimeInterval
        let lifetime: TimeInterval
        let position: NSPoint
        let behavior: Behavior
        let shape: TwinkleShape

        func intensity(at now: TimeInterval) -> CGFloat {
            let age = max(0, now - start)
            switch behavior {
            case .steady:
                return 0.32
            case .twinkle:
                let phase = age.truncatingRemainder(dividingBy: 3.2)
                return 0.22 + 0.66 * pow(max(0, 1 - abs(phase - 1.1) / 0.55), 2)
            case .pulse:
                return 0.48 - 0.25 * cos(2 * .pi * age / 3.6)
            }
        }

    }

    private(set) var events: [Event] = []
    private var nextRoll: TimeInterval?
    private var previousBehavior: Behavior?
    private var previousShape: TwinkleShape?

    static func spawns(for roll: Int) -> Bool { roll == 0 }

    mutating func shouldSpawn(at now: TimeInterval) -> Bool {
        guard now >= nextRoll ?? now else { return false }
        nextRoll = now + 0.5
        return Self.spawns(for: Int.random(in: 0..<40))
    }

    static func movingSpawnCount(for roll: Int) -> Int {
        // 45 of the 300 outcomes form a cluster. Its size weights descend from 9 to 1.
        var threshold = 255
        for size in 1...10 {
            if roll < threshold { return size }
            threshold += 10 - size
        }
        return 10
    }

    static func sweepOffset(at now: TimeInterval, fraction: CGFloat, in bounds: NSRect) -> NSPoint {
        let heading = CGFloat(now.truncatingRemainder(dividingBy: 4)) * .pi / 2
        let dx = cos(heading)
        let dy = sin(heading)
        let edge = min(bounds.width / (2 * max(abs(dx), 0.0001)),
                       bounds.height / (2 * max(abs(dy), 0.0001)))
        return NSPoint(x: dx * edge * fraction, y: dy * edge * fraction)
    }

    mutating func advanceStill(at now: TimeInterval) {
        events.removeAll { now >= $0.start + $0.lifetime }
        if shouldSpawn(at: now) { events.append(makeStillEvent(at: now)) }
    }

    mutating func makeStillEvent(at now: TimeInterval) -> Event {
        let behavior = Behavior.allCases.filter { $0 != previousBehavior }.randomElement()!
        let shape = TwinkleShape.allCases.filter { $0 != previousShape }.randomElement()!
        previousBehavior = behavior
        previousShape = shape
        return Event(start: now, lifetime: .random(in: 7.5...35),
                     position: NSPoint(x: .random(in: -0.88...0.88), y: .random(in: -0.88...0.88)),
                     behavior: behavior, shape: shape)
    }
}

struct DiffuseSkyObject {
    enum Kind: CaseIterable {
        case nebula, gasCloud, distantGalaxy
    }

    let kind: Kind
    let center: NSPoint
    let radius: CGFloat
    let rotation: CGFloat
    let start: TimeInterval
    let lifetime: TimeInterval

    var footprint: NSRect {
        let padding = radius * 1.2
        return NSRect(x: center.x - padding, y: center.y - padding, width: padding * 2, height: padding * 2)
    }

    func opacity(at now: TimeInterval) -> CGFloat {
        let age = now - start
        let fade = max(0, min(1, age / 5, (lifetime - age) / 7))
        return CGFloat(fade * fade * (3 - 2 * fade))
    }

    func draw(in fieldCenter: NSPoint, focalLength: CGFloat, at now: TimeInterval) {
        let alpha = opacity(at: now)
        guard alpha > 0 else { return }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let transform = NSAffineTransform()
        transform.translateX(by: fieldCenter.x + center.x * focalLength,
                             yBy: fieldCenter.y + center.y * focalLength)
        transform.rotate(byRadians: rotation)
        transform.scale(by: radius * focalLength)
        transform.concat()

        func glow(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ tint: NSColor, _ peak: CGFloat) {
            NSGraphicsContext.saveGraphicsState()
            defer { NSGraphicsContext.restoreGraphicsState() }
            let lobe = NSAffineTransform()
            lobe.translateX(by: x, yBy: y)
            lobe.scaleX(by: width, yBy: height)
            lobe.concat()
            let gradient = NSGradient(colorsAndLocations: (tint.withAlphaComponent(peak * alpha), 0),
                                      (tint.withAlphaComponent(peak * alpha * 0.35), 0.46),
                                      (tint.withAlphaComponent(0), 1))
            gradient?.draw(fromCenter: .zero, radius: 0, toCenter: .zero, radius: 1, options: [])
        }

        switch kind {
        case .nebula:
            glow(-0.28, 0.12, 0.65, 0.43, NSColor(srgbRed: 0.54, green: 0.32, blue: 0.88, alpha: 1), 0.16)
            glow(0.23, -0.15, 0.57, 0.47, NSColor(srgbRed: 0.88, green: 0.37, blue: 0.62, alpha: 1), 0.13)
            glow(0.05, 0.28, 0.40, 0.34, .systemIndigo, 0.12)
        case .gasCloud:
            glow(-0.29, 0.08, 0.57, 0.32, .systemTeal, 0.15)
            glow(0.15, 0.02, 0.68, 0.26, .systemBlue, 0.14)
            glow(0.42, -0.19, 0.39, 0.24, .systemMint, 0.11)
        case .distantGalaxy:
            glow(0, 0, 0.92, 0.31, .systemIndigo, 0.20)
            glow(0, 0, 0.48, 0.19, .systemPurple, 0.18)
            glow(0, 0, 0.16, 0.10, NSColor(srgbRed: 0.88, green: 0.80, blue: 0.71, alpha: 1), 0.32)
        }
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

        func backgroundOpacity(for star: Star, at index: Int, dimmingMargin: CGFloat) -> CGFloat {
            guard !members.contains(index) else { return 1 }
            let position = NSPoint(x: star.x / star.depth, y: star.y / star.depth)
            if clearing.contains(position) {
                return star.redPulse == nil && neighbors.contains(index) && !core.contains(position) ? 1 : 0
            }
            guard dimmingMargin > 0,
                  clearing.insetBy(dx: -dimmingMargin, dy: -dimmingMargin).contains(position) else { return 1 }
            let dx = max(clearing.minX - position.x, position.x - clearing.maxX, 0)
            let dy = max(clearing.minY - position.y, position.y - clearing.maxY, 0)
            let fraction = min(1, hypot(dx, dy) / dimmingMargin)
            return 0.30 + 0.70 * fraction
        }
    }

    private struct FieldTransition {
        static let duration: TimeInterval = 4
        let replacements: [Int: Star]
        let skyFeatures: [SkyFeature]
        let revealOutcome: StillFieldRevealOdds.Reveal
        let start: TimeInterval
        let isTourReveal: Bool

        func progress(at now: TimeInterval) -> CGFloat {
            let t = CGFloat(max(0, min(1, (now - start) / Self.duration)))
            return t * t * (3 - 2 * t)
        }
    }

    private let background = NSColor(srgbRed: 0.014, green: 0.022, blue: 0.054, alpha: 1)
    private let stillRed = NSColor(srgbRed: 0.88, green: 0.035, blue: 0.19, alpha: 1)
    private let palette = [
        NSColor(srgbRed: 0.73, green: 0.84, blue: 1, alpha: 1),
        NSColor(srgbRed: 0.41, green: 0.66, blue: 1, alpha: 1),
        NSColor(srgbRed: 1, green: 0.73, blue: 0.46, alpha: 1),
        NSColor(srgbRed: 0.45, green: 0.92, blue: 0.56, alpha: 1),
        NSColor(srgbRed: 0.58, green: 0.10, blue: 0.96, alpha: 1)
    ]
    private enum PreviewMode: String, CaseIterable {
        case moving = "Moving Field"
        case still = "Still Field"
        case tour = "Still Field Tour"
    }

    private var movingPurpleGenerator = PurpleStarGenerator()
    private var movingPurpleStars: [Star] = []
    private var stillPurpleStars = PurpleStarGenerator()
    private var previewMode: PreviewMode = .moving
    private var nextPreviewModeTime: TimeInterval?
    private var stars: [Star] = []
    private lazy var previewFlightStars = makeField(count: 200)
    private var twinkleBounds: NSRect?
    private var twinkleCandidates: [Int] = []
    private var remainingTwinkleTurns: [Int] = []
    private var twinkle: StarTwinkle?
    private var previousTwinkleIndex: Int?
    private var nextTwinkleTime: TimeInterval?
    private var nextFieldTime: TimeInterval?
    private var nextTourRevealTime: TimeInterval?
    private var fieldTransition: FieldTransition?
    private var skyFeatures: [SkyFeature] = []
    private var diffuseObjects: [DiffuseSkyObject] = []
    private var nextDiffuseTime: TimeInterval?
    private var lastFrame: TimeInterval?
    private static let tourKey = "RunStillFieldTour"
    private static let tourRevealInterval: ClosedRange<TimeInterval> = 10...15
    private var revealOdds = StillFieldRevealOdds()
    private var crimsonStarOdds = CrimsonStarOdds()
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
        resetDiffuseObjects()
        movingPurpleGenerator = PurpleStarGenerator()
        movingPurpleStars.removeAll()
        stillPurpleStars = PurpleStarGenerator()
        revealOdds = StillFieldRevealOdds()
        crimsonStarOdds = CrimsonStarOdds()
        shapedTwinkleOdds = ShapedTwinkleOdds()
        resetReducedMotion()
        previewMode = .moving
        nextPreviewModeTime = nil
        tourActive = !isPreview && tourEnabled
        resetTour()
        super.startAnimation()
    }

    override func stopAnimation() {
        super.stopAnimation()
        resetDiffuseObjects()
        lastFrame = nil
        resetReducedMotion()
    }

    override func animateOneFrame() {
        let now = ProcessInfo.processInfo.systemUptime
        let delta = min(now - (lastFrame ?? now), 0.05)
        lastFrame = now
        if isPreview {
            advancePreview(at: now, delta: delta)
            return
        }
        if tourActive != tourEnabled {
            tourActive = tourEnabled
            resetTour()
            resetReducedMotion()
        }
        if reduceMotion {
            advanceStillPurpleStars(at: now)
            advanceReducedMotion(at: now)
            advanceDiffuseObjects(at: now)
            if stars.contains(where: { $0.redPulse != nil }) { needsDisplay = true }
            return
        }
        if nextFieldTime != nil { resetReducedMotion() }
        if !skyFeatures.isEmpty { skyFeatures.removeAll() }
        if nextDiffuseTime != nil { resetDiffuseObjects() }
        advanceMovingPurpleStars(at: now, by: CGFloat(delta) * 0.29)
        advanceFlight(&stars, by: CGFloat(delta) * 0.29)
        needsDisplay = true
    }

    private func advancePreview(at now: TimeInterval, delta: TimeInterval) {
        if let deadline = nextPreviewModeTime {
            if now >= deadline {
                let modes = PreviewMode.allCases
                previewMode = modes[(modes.firstIndex(of: previewMode)! + 1) % modes.count]
                nextPreviewModeTime = now + 10
                movingPurpleGenerator = PurpleStarGenerator()
                movingPurpleStars.removeAll()
                stillPurpleStars = PurpleStarGenerator()
                resetReducedMotion()
                resetDiffuseObjects()
                skyFeatures.removeAll()
                tourActive = previewMode == .tour
                resetTour()
                if previewMode != .moving {
                    crimsonStarOdds = CrimsonStarOdds()
                    stars = makeField(count: 240)
                }
                needsDisplay = true
            }
        } else {
            nextPreviewModeTime = now + 10
        }

        if previewMode == .moving {
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                advanceMovingPurpleStars(at: now, by: CGFloat(delta) * 0.29)
                advanceFlight(&previewFlightStars, by: CGFloat(delta) * 0.29)
                needsDisplay = true
            }
        } else {
            advanceStillPurpleStars(at: now)
            advanceReducedMotion(at: now)
            advanceDiffuseObjects(at: now)
            if stars.contains(where: { $0.redPulse != nil }) { needsDisplay = true }
        }
    }

    private func resetDiffuseObjects() {
        diffuseObjects.removeAll()
        nextDiffuseTime = nil
    }

    private func advanceDiffuseObjects(at now: TimeInterval) {
        if !diffuseObjects.isEmpty { needsDisplay = true }
        diffuseObjects.removeAll { now >= $0.start + $0.lifetime }
        guard let deadline = nextDiffuseTime else {
            nextDiffuseTime = now + (isPreview ? 1 : .random(in: 8...16))
            return
        }
        guard now >= deadline else { return }
        nextDiffuseTime = now + .random(in: 12...24)
        guard diffuseObjects.count < 3 else { return }

        let focalLength = min(bounds.width, bounds.height) * 0.47
        guard focalLength > 0 else { return }
        let kind = DiffuseSkyObject.Kind.allCases.randomElement()!
        let radius: CGFloat = kind == .distantGalaxy ? .random(in: 0.10...0.17) : .random(in: 0.16...0.29)
        let halfWidth = bounds.width / (2 * focalLength) - radius * 1.2
        let halfHeight = bounds.height / (2 * focalLength) - radius * 1.2
        guard halfWidth > 0, halfHeight > 0 else { return }

        let exhibits = skyFeatures + (fieldTransition?.skyFeatures ?? [])
        let occupied = diffuseObjects.map(\.footprint) + exhibits.map {
            $0.clearing.insetBy(dx: -0.08, dy: -0.08)
        }
        for _ in 0..<24 {
            let center = NSPoint(x: .random(in: -halfWidth...halfWidth), y: .random(in: -halfHeight...halfHeight))
            let object = DiffuseSkyObject(kind: kind, center: center, radius: radius,
                                          rotation: .random(in: 0...(2 * .pi)), start: now,
                                          lifetime: .random(in: 60...120))
            guard !occupied.contains(where: { $0.intersects(object.footprint) }) else { continue }
            diffuseObjects.append(object)
            needsDisplay = true
            break
        }
    }

    private func advanceStillPurpleStars(at now: TimeInterval) {
        let hadStars = !stillPurpleStars.events.isEmpty
        stillPurpleStars.advanceStill(at: now)
        if hadStars || !stillPurpleStars.events.isEmpty { needsDisplay = true }
    }

    private func advanceMovingPurpleStars(at now: TimeInterval, by distance: CGFloat) {
        advanceFlight(&movingPurpleStars, by: distance, respawn: false)
        let focalLength = min(bounds.width, bounds.height) * 0.47
        guard focalLength > 0, movingPurpleGenerator.shouldSpawn(at: now) else { return }
        let count = PurpleStarGenerator.movingSpawnCount(for: Int.random(in: 0..<300))
        let bandWidth = CGFloat(0.87) / CGFloat(count)
        for index in 0..<count {
            let fraction = count == 1 ? CGFloat.random(in: 0.08...0.95)
                : 0.08 + (CGFloat(index) + CGFloat.random(in: 0.15...0.85)) * bandWidth
            let offset = PurpleStarGenerator.sweepOffset(at: now, fraction: fraction, in: bounds)
            movingPurpleStars.append(Star(depth: 1, x: offset.x / focalLength,
                                          y: offset.y / focalLength, color: .purple, redPulse: nil))
        }
    }

    private func advanceFlight(_ field: inout [Star], by distance: CGFloat, respawn: Bool = true) {
        for index in field.indices {
            field[index].depth -= distance
            if respawn && field[index].depth < 0.12 {
                field[index] = Star(depth: 1)
            }
        }
        if !respawn { field.removeAll { $0.depth < 0.12 } }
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
            guard !avoiding.contains(where: { $0.clearing.intersects(candidate) }),
                  !diffuseObjects.contains(where: {
                      $0.footprint.intersects(candidate.insetBy(dx: -0.08, dy: -0.08))
                  }) else { continue }
            return (points.map { NSPoint(x: $0.x + dx, y: $0.y + dy) },
                    candidate, core.offsetBy(dx: dx, dy: dy), NSPoint(x: label.x + dx, y: label.y + dy))
        }
        return nil
    }

    private func resetTour() {
        nextTourRevealTime = nil
        tourTurn = 0
        tourConstellationIndex = 0
        tourObjectIndex = 0
        tourConstellations.shuffle()
        tourObjects.shuffle()
    }

    private func makeTransition(at now: TimeInterval, isTourReveal: Bool) -> FieldTransition? {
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
            if tourActive {
                return !isTourReveal || skyFeatures.count < 3 || feature.id != skyFeatures.first?.id
            }
            let lingerChance = feature.object == nil ? 5 : 25
            return Int.random(in: 0..<100) < lingerChance
        }
        let retainedMembers = Set(lingering.flatMap { $0.members })
        let outgoingMembers = Set(skyFeatures.flatMap { $0.members }).subtracting(retainedMembers)
        let additional = visible.filter { !outgoingMembers.contains($0) && !retainedMembers.contains($0) }.shuffled()
        let reveal: StillFieldRevealOdds.Reveal
        if isTourReveal {
            reveal = tourTurn % 3 == 0 && !tourConstellations.isEmpty ? .constellation : .object
        } else {
            reveal = tourActive ? .miss : revealOdds.reveal(for: Int.random(in: 0..<10_000))
        }
        let figure: ConstellationFigure?
        let object: AstronomicalObject?
        if lingering.count < 3 && reveal == .constellation {
            figure = tourActive ? tourConstellations[tourConstellationIndex] : Self.constellations.randomElement()
            object = nil
        } else if lingering.count < 3 && reveal == .object {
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
        let objectFeature: SkyFeature?
        if let object {
            let footprint = ConstellationFigure(name: object.name, points: [[-0.5, -0.5], [0.5, 0.5]], paths: [])
            if let position = placeFigure(footprint, in: interior, focalLength: focalLength,
                                          sizeFraction: 0.0575, avoiding: skyFeatures, includesLabel: false) {
                let low = position.points[0], high = position.points[1]
                let center = NSPoint(x: (low.x + high.x) / 2, y: (low.y + high.y) / 2)
                objectFeature = SkyFeature(members: [], neighbors: [], core: position.core,
                                               clearing: position.clearing, name: object.name, paths: [],
                                               labelPosition: position.label,
                                               object: (object, center, (high.x - low.x) * 0.30))
            } else {
                objectFeature = nil
            }
        } else {
            objectFeature = nil
        }
        if isTourReveal && placement == nil && objectFeature == nil { return nil }
        let pattern = placement?.points ?? []
        let ordinaryCount = isTourReveal ? 0 : max(1, Int((Double(visible.count) * 0.1).rounded()))
        let count = max(outgoingMembers.count, pattern.count, ordinaryCount)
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
            let roll = Int.random(in: 0..<CrimsonStarOdds.rollCount)
            let redPulse: RedStarPulse? = crimsonStarOdds.succeeds(for: roll) ? .random() : nil
            return (index, Star(depth: depth, x: .random(in: -horizontal...horizontal),
                                y: .random(in: -vertical...vertical), redPulse: redPulse))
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
        if let objectFeature { nextFeatures.append(objectFeature) }
        if isTourReveal {
            tourTurn += 1
            if figure != nil {
                tourConstellationIndex = (tourConstellationIndex + 1) % tourConstellations.count
            } else {
                tourObjectIndex = (tourObjectIndex + 1) % tourObjects.count
            }
        }
        let outcome: StillFieldRevealOdds.Reveal = nextFeatures.count > lingering.count ? reveal : .miss
        return FieldTransition(replacements: replacements, skyFeatures: nextFeatures, revealOutcome: outcome,
                               start: now, isTourReveal: isTourReveal)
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
            nextFieldTime = now + (isPreview ? 1 : .random(in: 25...45))
        }
        if tourActive && nextTourRevealTime == nil {
            nextTourRevealTime = now + (isPreview ? 1 : .random(in: Self.tourRevealInterval))
        }
        if let transition = fieldTransition {
            if now >= transition.start + FieldTransition.duration {
                for (index, star) in transition.replacements {
                    stars[index] = star
                }
                let pendingFieldTime = nextFieldTime
                resetReducedMotion()
                skyFeatures = transition.skyFeatures
                if transition.isTourReveal {
                    nextFieldTime = pendingFieldTime
                } else {
                    if !transition.replacements.values.contains(where: { $0.redPulse != nil }) {
                        crimsonStarOdds.recordMissedCrossfade()
                    }
                    if !tourActive { revealOdds.record(transition.revealOutcome) }
                    nextFieldTime = transition.start + TimeInterval.random(in: 25...45)
                }
            }
            needsDisplay = true
            return
        }
        guard let nextFieldTime else { return }
        let revealDeadline = tourActive ? nextTourRevealTime ?? .infinity : .infinity
        let deadline = min(nextFieldTime, revealDeadline)
        if now >= deadline {
            let isTourReveal = revealDeadline <= nextFieldTime
            if isTourReveal { nextTourRevealTime = now + TimeInterval.random(in: Self.tourRevealInterval) }
            guard let transition = makeTransition(at: now, isTourReveal: isTourReveal) else {
                if !isTourReveal { self.nextFieldTime = now + TimeInterval.random(in: 25...45) }
                return
            }
            twinkle = nil
            fieldTransition = transition
            needsDisplay = true
            return
        }
        advanceTwinkle(at: now, before: deadline)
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
                let haloMargin = (tourActive ? 28 : 8) / focalLength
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
        let showTrails = isPreview ? previewMode == .moving : !reduceMotion
        let now = lastFrame ?? 0
        let transition = showTrails ? nil : fieldTransition
        let progress = transition?.progress(at: now) ?? 0
        let rotatesFullTour = transition?.isTourReveal == true && skyFeatures.count == 3
        let outgoingProgress = rotatesFullTour ? min(1, 2 * progress) : progress
        let incomingProgress = rotatesFullTour ? max(0, 2 * progress - 1) : progress
        let activeTwinkle = showTrails || transition != nil ? nil : twinkle
        let intensity = activeTwinkle?.intensity(at: now) ?? 0
        let center = NSPoint(x: bounds.midX, y: bounds.midY)
        let focalLength = min(bounds.width, bounds.height) * 0.47
        let visible = bounds.insetBy(dx: -8, dy: -8)

        if !showTrails {
            for object in diffuseObjects {
                object.draw(in: center, focalLength: focalLength, at: now)
            }
        }

        let outgoingFeatures: [(feature: SkyFeature, opacity: CGFloat)] = showTrails ? [] : skyFeatures.map { figure in
            let stays = transition?.skyFeatures.contains { $0.id == figure.id } ?? true
            return (feature: figure, opacity: stays ? 1 : 1 - outgoingProgress)
        }
        let incomingFeatures = (transition?.skyFeatures ?? []).filter { figure in
            !skyFeatures.contains { $0.id == figure.id }
        }
        for (figure, opacity) in outgoingFeatures {
            drawSkyFeature(figure, center: center, focalLength: focalLength, opacity: opacity)
        }
        for figure in incomingFeatures {
            drawSkyFeature(figure, center: center, focalLength: focalLength, opacity: incomingProgress)
        }

        let dimmingMargin = tourActive ? 28 / focalLength : 0
        func opacity(for star: Star, at index: Int, around figure: SkyFeature) -> CGFloat {
            figure.backgroundOpacity(for: star, at: index, dimmingMargin: dimmingMargin)
        }

        let field = showTrails ? (isPreview ? previewFlightStars : stars) + movingPurpleStars : stars
        for (index, star) in field.enumerated() {
            let oldOpacity = outgoingFeatures.reduce(CGFloat(1)) { alpha, exhibit in
                min(alpha, 1 - exhibit.opacity * (1 - opacity(for: star, at: index, around: exhibit.feature)))
            }
            if let transition {
                let incoming = transition.replacements[index] ?? star
                let newOpacity = transition.skyFeatures.reduce(CGFloat(1)) { alpha, figure in
                    min(alpha, opacity(for: incoming, at: index, around: figure))
                }
                if transition.replacements[index] != nil {
                    drawStar(star, center: center, focalLength: focalLength, visible: visible,
                             opacity: oldOpacity * (1 - outgoingProgress), showTrails: false, pulse: 0, redPulseTime: now)
                    drawStar(incoming, center: center, focalLength: focalLength, visible: visible,
                             opacity: newOpacity * incomingProgress, showTrails: false, pulse: 0, redPulseTime: now)
                } else {
                    let blendedOpacity = incomingFeatures.reduce(oldOpacity) { alpha, figure in
                        min(alpha, 1 - incomingProgress * (1 - opacity(for: star, at: index, around: figure)))
                    }
                    drawStar(star, center: center, focalLength: focalLength, visible: visible,
                             opacity: blendedOpacity,
                             showTrails: false, pulse: 0, redPulseTime: now)
                }
            } else {
                drawStar(star, center: center, focalLength: focalLength, visible: visible,
                         opacity: oldOpacity, showTrails: showTrails,
                         pulse: index == activeTwinkle?.index ? intensity : 0,
                         shape: index == activeTwinkle?.index ? activeTwinkle?.shape ?? .halo : .halo,
                         trailDepth: isPreview ? 0.095 : 0.035, redPulseTime: showTrails ? nil : now)
            }
        }
        for event in showTrails ? [] : stillPurpleStars.events {
            let offset = NSPoint(x: event.position.x * bounds.width / 2, y: event.position.y * bounds.height / 2)
            let depth: CGFloat = 0.30
            let star = Star(depth: depth, x: offset.x * depth / focalLength,
                            y: offset.y * depth / focalLength, color: .purple, redPulse: nil)
            let oldOpacity = outgoingFeatures.reduce(CGFloat(1)) { alpha, exhibit in
                min(alpha, 1 - exhibit.opacity * (1 - opacity(for: star, at: -1, around: exhibit.feature)))
            }
            let skyOpacity = incomingFeatures.reduce(oldOpacity) { alpha, figure in
                min(alpha, 1 - incomingProgress * (1 - opacity(for: star, at: -1, around: figure)))
            }
            let age = now - event.start
            let fade = max(0, min(1, age / 0.3, (event.lifetime - age) / 0.4))
            drawStar(star, center: center, focalLength: focalLength, visible: visible,
                     opacity: fade * skyOpacity, showTrails: false,
                     pulse: event.intensity(at: now), shape: event.shape)
        }
        if isPreview { drawPreviewLabel() }
    }

    private func drawPreviewLabel() {
        let label = previewMode.rawValue as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: max(10, min(17, bounds.height * 0.07)), weight: .semibold),
            .foregroundColor: palette[0].withAlphaComponent(0.95)
        ]
        let size = label.size(withAttributes: attributes)
        let position = NSPoint(x: bounds.minX + 10, y: bounds.minY + 8)
        background.withAlphaComponent(0.85).setFill()
        NSBezierPath(roundedRect: NSRect(x: position.x - 5, y: position.y - 3,
                                        width: size.width + 10, height: size.height + 6),
                     xRadius: 4, yRadius: 4).fill()
        label.draw(at: position, withAttributes: attributes)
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
        let redPulse = showTrails ? nil : star.redPulse
        let isGreen = redPulse == nil && star.color == .softGreen
        let isPurple = redPulse == nil && star.color == .purple
        let radius = (0.4 + proximity * 1.65) * (isPreview ? 1.45 : 1)
            * (isGreen ? 1.14 : 1) * (isPurple ? 1.55 : 1)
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
            let trailBoost: CGFloat = isPurple ? 0.35 : (isGreen ? 0.12 : 0)
            color.withAlphaComponent(trailAlpha + trailBoost * (1 - trailAlpha)).setStroke()
            trail.stroke()
        }
        let glow = isPurple ? 0.28 + 0.72 * pulse : pulse
        if glow > 0 {
            for ring in [1.0, 0.7, 0.45] {
                let glowRadius = radius + (isPurple ? 7 : 5) * ring * glow
                color.withAlphaComponent((isPurple ? 0.39 : 0.23) * glow * opacity).setFill()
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
        let baseAlpha = isPreview ? 0.55 + proximity * 0.45 : 0.25 + proximity * 0.75
        let coreBoost: CGFloat = isPurple ? 0.65 : (isGreen ? 0.18 : 0)
        let alpha = baseAlpha + coreBoost * (1 - baseAlpha)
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
