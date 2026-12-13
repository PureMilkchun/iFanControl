import AppKit
import CoreText

enum RingStyle: String {
    case dualArc, gauge

    private var colorKey: String { "ifancontrol.ui.\(rawValue).temperature_color" }

    var colored: Bool {
        get { UserDefaults.standard.object(forKey: colorKey) as? Bool ?? (self == .dualArc) }
        nonmutating set { UserDefaults.standard.set(newValue, forKey: colorKey) }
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
            let tint = colored ? temperature.map(palette.tint) ?? palette.ink : palette.ink
            c.saveGState()
            defer { c.restoreGState() }
            c.translateBy(x: rect.midX, y: rect.midY)
            c.scaleBy(x: rect.width / 22, y: rect.height / 22)
            c.setShouldAntialias(true)
            switch style {
            case .dualArc:
                blades(c, palette.ink)
                // Display scale only. Fan control never uses these palette or arc thresholds.
                dial(c, palette, 166, -152, temperature.map { (CGFloat($0) - 30) / 70 }, tint)
                dial(c, palette, 194, 152, fraction, palette.ink)
            case .gauge:
                dial(c, palette, 225, -270, fraction, palette.ink)
                digits(c, temperature, tint)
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
        func tint(_ t: Int) -> Color {
            let range = [40, 57, 70, 80, 90, 105]
            let tones =
                (dark
                ? [0x44e2b4, 0xa1de62, 0xffcc4a, 0xff984a, 0xff6665, 0xff5d66]
                : [0x007a61, 0x557e11, 0xa36400, 0xc34e00, 0xc92934, 0xb81737]).map(rgb)
            for i in 1..<range.count where t <= range[i] {
                let f = max(0, CGFloat(t - range[i - 1]) / CGFloat(range[i] - range[i - 1]))
                return tones[i - 1].blended(withFraction: f, of: tones[i])!
            }
            return tones.last!
        }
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
        _ color: Color
    ) {
        guard let f = fraction else {
            arc(c, p.ink.withAlphaComponent(0.75), 9.05, a, sweep, width: 1.35, dash: true)
            return
        }
        arc(c, p.rail, 9.05, a, sweep)
        arc(c, color, 9.05, a, sweep * min(1, max(0, f)))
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
            ofSize: three ? 10.5 : 11.5, weight: three ? .bold : .semibold)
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
