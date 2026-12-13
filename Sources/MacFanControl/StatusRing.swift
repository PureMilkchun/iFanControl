import AppKit
import CoreText

enum RingStyle: String {
    case dualArc, gauge

    private var colorKey: String { "ifancontrol.ui.\(rawValue).temperature_color" }

    var colored: Bool {
        get { UserDefaults.standard.object(forKey: colorKey) as? Bool ?? true }
        nonmutating set { UserDefaults.standard.set(newValue, forKey: colorKey) }
    }
}

/// Display-only bands shared by the status item and its key in Display Settings.
enum TemperatureBand: CaseIterable {
    case blue, green, orange, red

    static func forReading(_ value: Int) -> Self {
        switch value {
        case ..<50: return .blue
        case ..<65: return .green
        case ..<85: return .orange
        default: return .red
        }
    }

    var label: String {
        switch self {
        case .blue: return "<50°C"
        case .green: return "50–64°C"
        case .orange: return "65–84°C"
        case .red: return "≥85°C"
        }
    }

    func color(dark: Bool) -> NSColor {
        let hex: Int
        switch self {
        case .blue:   hex = dark ? 0x48caff : 0x0056e6
        case .green:  hex = dark ? 0x38f584 : 0x00753a
        case .orange: hex = dark ? 0xffb328 : 0xad4600
        case .red:    hex = dark ? 0xff606a : 0xd30031
        }
        return NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
                       blue: CGFloat(hex & 255) / 255, alpha: 1)
    }

    var adaptiveColor: NSColor {
        NSColor(name: nil) { appearance in
            self.color(dark: appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua)
        }
    }
}

/// Template artwork uses the menu bar's own foreground and transparent blade gaps.
@MainActor
enum MenuBarAppIcon {
    static let mode = "iconOnly"
    static let button = image(side: 22)
    static let preview = image(side: 66)

    private static func image(side: CGFloat) -> NSImage {
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.saveGState()
            defer { c.restoreGState() }
            c.translateBy(x: rect.midX, y: rect.midY)
            c.scaleBy(x: rect.width / 22, y: rect.height / 22)
            c.setFillColor(NSColor.black.cgColor)
            c.addEllipse(in: CGRect(x: -2.6, y: -2.6, width: 5.2, height: 5.2))
            c.addEllipse(in: CGRect(x: -1.2, y: -1.2, width: 2.4, height: 2.4))
            c.fillPath(using: .evenOdd)
            for _ in 0..<7 {
                c.move(to: CGPoint(x: -0.85, y: 2.2))
                c.addCurve(to: CGPoint(x: 0.15, y: 9.25), control1: CGPoint(x: -2.2, y: 5.0),
                           control2: CGPoint(x: -2.1, y: 8.85))
                c.addCurve(to: CGPoint(x: 5.15, y: 7.75), control1: CGPoint(x: 1.8, y: 9.55),
                           control2: CGPoint(x: 4.1, y: 8.9))
                c.addQuadCurve(to: CGPoint(x: 4.7, y: 6.45), control: CGPoint(x: 5.85, y: 6.9))
                c.addCurve(to: CGPoint(x: 0.7, y: 2.2), control1: CGPoint(x: 2.5, y: 5.9),
                           control2: CGPoint(x: 1.25, y: 4.4))
                c.closePath()
                c.fillPath()
                c.rotate(by: 2 * .pi / 7)
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}

/// One immutable frame for the status button and the Display Settings preview.
/// Fractions use the fastest fan's own reported limit, never a control fallback.
struct StatusRing: Equatable {
    let style: RingStyle
    let temperature: Int?
    let fraction: CGFloat?
    let colored: Bool

    static func speedFraction(rpms: [Int: Int], fans: [FanInfo]) -> CGFloat? {
        guard
            let fastest = rpms.max(by: {
                $0.value == $1.value ? $0.key > $1.key : $0.value < $1.value
            }), fastest.value >= 0
        else { return nil }
        if fastest.value == 0 { return 0 }
        guard let limit = fans.first(where: { $0.index == fastest.key })?.maxRPM, limit > 0 else {
            return nil
        }
        return min(1, CGFloat(fastest.value) / CGFloat(limit))
    }

    func image(side: CGFloat = 22) -> NSImage {
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            let appearance = NSAppearance.currentDrawing()
            let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let palette = Palette(
                dark: dark,
                highContrast: appearance.name == .accessibilityHighContrastDarkAqua
                    || appearance.name == .accessibilityHighContrastAqua)
            let accent = colored ? temperature.map { TemperatureBand.forReading($0).color(dark: dark) } : nil
            c.saveGState()
            defer { c.restoreGState() }
            c.translateBy(x: rect.midX, y: rect.midY)
            c.scaleBy(x: rect.width / 22, y: rect.height / 22)
            c.setShouldAntialias(true)
            switch style {
            case .dualArc:
                blades(c, palette.ink)
                // Display scale only. Fan control never uses these palette or arc thresholds.
                dial(c, palette, 166, -152, temperature.map { (CGFloat($0) - 30) / 70 },
                     accent ?? palette.ink, temperatureAccent: accent != nil)
                dial(c, palette, 194, 152, fraction, palette.ink)
            case .gauge:
                dial(c, palette, 225, -270, fraction, palette.ink)
                digits(c, temperature, accent ?? palette.ink)
            }
            return true
        }
        image.cacheMode = .never
        image.isTemplate = !colored
        return image
    }

    private typealias Color = NSColor
    private static func rgb(_ n: Int) -> Color {
        Color(
            srgbRed: CGFloat(n >> 16) / 255, green: CGFloat((n >> 8) & 255) / 255,
            blue: CGFloat(n & 255) / 255, alpha: 1)
    }
    private struct Palette {
        let dark: Bool
        let highContrast: Bool
        var ink: Color { rgb(dark ? 0xf8f9fb : 0x161a1c) }
        var rail: Color { ink.withAlphaComponent(highContrast ? 0.38 : (dark ? 0.24 : 0.19)) }
    }

    private func arc(
        _ c: CGContext, _ color: Color, _ radius: CGFloat, _ start: CGFloat, _ sweep: CGFloat,
        width: CGFloat = 1.65, dash: Bool = false
    ) {
        if abs(sweep) < 0.01 { return }
        c.saveGState()
        c.setStrokeColor(color.cgColor)
        c.setLineWidth(width)
        c.setLineCap(.round)
        if dash { c.setLineDash(phase: 0, lengths: [0.65, 3.4]) }
        c.addArc(
            center: .zero, radius: radius, startAngle: start * .pi / 180,
            endAngle: (start + sweep) * .pi / 180, clockwise: sweep < 0)
        c.strokePath()
        c.restoreGState()
    }
    private func dial(
        _ c: CGContext, _ p: Palette, _ a: CGFloat, _ sweep: CGFloat, _ fraction: CGFloat?,
        _ color: Color, temperatureAccent: Bool = false
    ) {
        guard let f = fraction else {
            arc(c, p.ink.withAlphaComponent(0.75), 9.05, a, sweep, width: 1.35, dash: true)
            return
        }
        // Keep the temperature hue visible even near the bottom of the scale.
        let rail = temperatureAccent ? color.withAlphaComponent(p.highContrast ? 0.48 : 0.32) : p.rail
        let width: CGFloat = temperatureAccent ? 2.45 : 1.65
        arc(c, rail, 9.05, a, sweep, width: width)
        arc(c, color, 9.05, a, sweep * min(1, max(0, f)), width: width)
    }
    private func blades(_ c: CGContext, _ ink: Color) {
        c.saveGState()
        c.setFillColor(ink.cgColor)
        c.fillEllipse(in: CGRect(x: -1, y: -1, width: 2, height: 2))
        for _ in 0..<7 {
            c.move(to: .init(x: -0.5, y: 1.46))
            c.addCurve(
                to: .init(x: 0.35, y: 5.85), control1: .init(x: -1.15, y: 2.7),
                control2: .init(x: -1.23, y: 4.14))
            c.addQuadCurve(to: .init(x: 3.68, y: 4.55), control: .init(x: 2.38, y: 5.9))
            c.addCurve(
                to: .init(x: 0.50, y: 1.46), control1: .init(x: 2.02, y: 4.38),
                control2: .init(x: 0.98, y: 3.28))
            c.closePath()
            c.fillPath()
            c.rotate(by: 2 * .pi / 7)
        }
        c.restoreGState()
    }
    private func digits(_ c: CGContext, _ value: Int?, _ ink: Color) {
        guard let value else {
            c.setFillColor(ink.cgColor)
            c.addPath(
                CGPath(
                    roundedRect: CGRect(x: -3.8, y: -0.75, width: 7.6, height: 1.5), cornerWidth: 0.7,
                    cornerHeight: 0.7, transform: nil))
            c.fillPath()
            return
        }
        let three = String(value).count >= 3
        let f = NSFont.monospacedDigitSystemFont(
            ofSize: three ? 10.5 : 11.5, weight: colored || three ? .bold : .semibold)
        let font = f as CTFont
        let glyphs = String(value).utf16.map { ch -> CGGlyph in
            var unichar = ch
            var g: CGGlyph = 0
            CTFontGetGlyphsForCharacters(font, &unichar, &g, 1)
            return g
        }
        let path = CGMutablePath()
        for (n, g) in glyphs.enumerated() {
            let x = CGFloat(n) * (three ? 7.1 : 7.65)
            if let shape = CTFontCreatePathForGlyph(font, g, nil) {
                path.addPath(shape, transform: .init(translationX: x, y: 0))
            }
        }
        let box = path.boundingBoxOfPath
        let sx: CGFloat = min(three ? 0.69 : 0.9, (three ? 13.0 : 12.55) / box.width)
        c.saveGState()
        c.setFillColor(ink.cgColor)
        c.translateBy(x: -box.midX * sx, y: -box.midY - 0.42)
        c.scaleBy(x: sx, y: 1)
        c.addPath(path)
        c.fillPath()
        c.restoreGState()
    }
}
