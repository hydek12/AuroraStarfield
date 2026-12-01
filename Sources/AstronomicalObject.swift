import AppKit

struct AstronomicalObject {
    enum Shape {
        case planet, banded, ringed, elongated, spiral, elliptical, irregular, merger, lens
    }

    let name: String
    let shape: Shape
    let tint: NSColor

    private init(_ name: String, _ shape: Shape, _ r: CGFloat, _ g: CGFloat, _ b: CGFloat) {
        self.name = name
        self.shape = shape
        tint = NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
    }

    static let catalog = [
        Self("Mercury", .planet, 0.63, 0.57, 0.53),
        Self("Venus", .planet, 0.96, 0.77, 0.46),
        Self("Earth", .planet, 0.31, 0.65, 0.98),
        Self("Mars", .planet, 0.92, 0.45, 0.28),
        Self("Jupiter", .banded, 0.88, 0.67, 0.51),
        Self("Saturn", .ringed, 0.94, 0.78, 0.52),
        Self("Uranus", .planet, 0.49, 0.83, 0.84),
        Self("Neptune", .banded, 0.37, 0.49, 0.94),
        Self("Ceres", .planet, 0.67, 0.65, 0.62),
        Self("Pluto", .planet, 0.79, 0.64, 0.59),
        Self("Haumea", .elongated, 0.81, 0.85, 0.94),
        Self("Makemake", .planet, 0.88, 0.59, 0.43),
        Self("Eris", .planet, 0.80, 0.85, 0.95),
        Self("Spiral galaxy", .spiral, 0.55, 0.70, 1),
        Self("Elliptical galaxy", .elliptical, 1, 0.72, 0.48),
        Self("Irregular galaxy", .irregular, 0.78, 0.58, 1),
        Self("Merging galaxies", .merger, 0.95, 0.60, 0.68),
        Self("Gravitational lens", .lens, 0.54, 0.78, 1)
    ]

    func draw(center: NSPoint, radius: CGFloat, opacity: CGFloat) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let transform = NSAffineTransform()
        transform.translateX(by: center.x, yBy: center.y)
        transform.scale(by: radius)
        transform.concat()
        switch shape {
        case .planet, .banded, .ringed, .elongated:
            drawPlanet(opacity: opacity)
        case .spiral, .elliptical, .irregular, .merger, .lens:
            drawDeepField(opacity: opacity)
        }
    }

    private func ellipse(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> NSBezierPath {
        NSBezierPath(ovalIn: NSRect(x: x - width / 2, y: y - height / 2, width: width, height: height))
    }

    private func drawPlanet(opacity: CGFloat) {
        if shape == .ringed {
            NSGraphicsContext.saveGraphicsState()
            let tilt = NSAffineTransform()
            tilt.rotate(byDegrees: 22)
            tilt.concat()
            for width in [2.4, 2.75, 2.95] {
                let ring = ellipse(0, 0, width, width * 0.29)
                ring.lineWidth = 0.035
                tint.withAlphaComponent(0.62 * opacity).setStroke()
                ring.stroke()
            }
            NSGraphicsContext.restoreGraphicsState()
        }
        let disk = ellipse(0, 0, shape == .ringed ? 1.55 : 1.85, shape == .elongated ? 1.15 : 1.72)
        let lit = tint.blended(withFraction: 0.32, of: .white) ?? tint
        let shade = tint.blended(withFraction: 0.76, of: .black) ?? tint
        NSGradient(starting: lit.withAlphaComponent(0.96 * opacity),
                   ending: shade.withAlphaComponent(0.86 * opacity))?.draw(in: disk, angle: -45)
        if shape == .banded {
            NSGraphicsContext.saveGraphicsState()
            disk.addClip()
            for y in [-0.52, -0.18, 0.16, 0.49] {
                lit.withAlphaComponent(0.26 * opacity).setFill()
                ellipse(0, y, 2, 0.17).fill()
            }
            NSGraphicsContext.restoreGraphicsState()
        }
    }

    private func drawDeepField(opacity: CGFloat) {
        func glow(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ color: NSColor, _ strength: CGFloat) {
            NSGradient(starting: color.withAlphaComponent(strength * opacity),
                       ending: color.withAlphaComponent(0))?.draw(in: ellipse(x, y, width, height), relativeCenterPosition: .zero)
        }
        let rotation = NSAffineTransform()
        rotation.rotate(byDegrees: 24)
        rotation.concat()
        switch shape {
        case .spiral:
            glow(0, 0, 2.8, 1.9, tint, 0.36)
            for offset in [0.0, Double.pi] {
                let arm = NSBezierPath()
                for step in 0...36 {
                    let t = Double(step) / 36
                    let angle = offset + 4.3 * t
                    let r = 0.08 + 1.26 * t
                    let p = NSPoint(x: r * cos(angle), y: 0.65 * r * sin(angle))
                    if step == 0 { arm.move(to: p) } else { arm.line(to: p) }
                }
                arm.lineCapStyle = .round
                arm.lineWidth = 0.14
                tint.withAlphaComponent(0.44 * opacity).setStroke()
                arm.stroke()
            }
            glow(0, 0, 0.7, 0.45, .white, 0.86)
        case .elliptical:
            glow(0, 0, 2.9, 1.72, tint, 0.74)
            glow(0, 0, 1.1, 0.65, .white, 0.58)
        case .irregular:
            glow(-0.36, 0.31, 1.55, 0.95, tint, 0.63)
            glow(0.39, -0.12, 1.54, 1.28, tint, 0.58)
            glow(0.07, 0.1, 0.55, 0.4, .white, 0.74)
            glow(0.56, -0.24, 0.43, 0.35, .white, 0.59)
        case .merger:
            glow(-0.45, 0.11, 1.95, 1.15, tint, 0.75)
            glow(0.48, -0.17, 1.94, 1.10, tint, 0.64)
            glow(-0.45, 0.11, 0.62, 0.43, .white, 0.84)
            glow(0.48, -0.17, 0.56, 0.39, .white, 0.76)
        case .lens:
            glow(0, 0, 1.5, 1.1, .systemOrange, 0.70)
            glow(0, 0, 0.5, 0.4, .white, 0.83)
            for start in [15.0, 205.0] {
                let arc = NSBezierPath()
                arc.appendArc(withCenter: .zero, radius: 1.02, startAngle: start, endAngle: start + 100)
                arc.lineWidth = 0.12
                arc.lineCapStyle = .round
                tint.withAlphaComponent(0.78 * opacity).setStroke()
                arc.stroke()
            }
        default:
            break
        }
    }
}
