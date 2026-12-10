import Foundation

/** Lays out text with a font and draws it as an SVG document. */
public struct SVGRenderer {
    /** Size of one em, in SVG pixels. */
    public var fontSize: Double
    /** Empty space around the text, in SVG pixels. */
    public var padding: Double
    /** Fill color of the glyphs. */
    public var foreground: String
    /** Page color, or nil for a transparent page. */
    public var background: String?

    public init(fontSize: Double = 64, padding: Double = 16, foreground: String = "#111111", background: String? = "#ffffff") {
        self.fontSize = fontSize
        self.padding = padding
        self.foreground = foreground
        self.background = background
    }

    public func render(text: String, font: Font) -> String {
        let scale: Double = fontSize / Double(font.unitsPerEm)
        let ascent: Double = Double(font.ascent) * scale
        let descent: Double = Double(font.descent) * scale
        let lineHeight: Double = Double(font.ascent - font.descent + font.lineGap) * scale
        let spaceGlyph: UInt16 = font.glyphIndex(for: " ")
        let lines: [Substring] = text.split(separator: "\n", omittingEmptySubsequences: false)

        var paths: [String] = []
        var widestLine: Double = 0
        for (lineNumber, line): (Int, Substring) in lines.enumerated() {
            let baseline: Double = padding + ascent + Double(lineNumber) * lineHeight
            var penX: Double = padding
            for scalar: Unicode.Scalar in line.unicodeScalars {
                if scalar == "\t" {
                    penX += Double(font.advanceWidth(forGlyph: spaceGlyph) * 4) * scale
                    continue
                }
                if scalar == "\r" { continue }
                let outline: GlyphOutline = font.outline(for: scalar)
                let pathData: String = SVGRenderer.pathData(for: outline) { (point: OutlinePoint) -> (Double, Double) in
                    (penX + point.x * scale, baseline - point.y * scale)
                }
                if !pathData.isEmpty {
                    paths.append("<path d=\"\(pathData)\"/>")
                }
                penX += Double(outline.advanceWidth) * scale
            }
            widestLine = max(widestLine, penX - padding)
        }

        let width: Double = (widestLine + padding * 2).rounded(.up)
        let height: Double = (padding * 2 + ascent - descent + Double(max(lines.count - 1, 0)) * lineHeight).rounded(.up)
        var svg: String = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(SVGRenderer.format(width))\" height=\"\(SVGRenderer.format(height))\" viewBox=\"0 0 \(SVGRenderer.format(width)) \(SVGRenderer.format(height))\">\n"
        svg += "<title>\(SVGRenderer.escapeXML(text))</title>\n"
        if let background: String = background {
            svg += "<rect width=\"100%\" height=\"100%\" fill=\"\(SVGRenderer.escapeXML(background))\"/>\n"
        }
        svg += "<g fill=\"\(SVGRenderer.escapeXML(foreground))\" fill-rule=\"nonzero\">\n"
        for path: String in paths {
            svg += path + "\n"
        }
        svg += "</g>\n</svg>\n"
        return svg
    }

    /**
     Converts a glyph outline into SVG path data, turning TrueType quadratic contours into M, L, Q and Z commands.
     - Parameters:
       - outline: The glyph to convert.
       - transform: Maps a point in font units to SVG coordinates.
     - Returns: The path data, or an empty string for a glyph with no contours.
     */
    public static func pathData(for outline: GlyphOutline, transform: (OutlinePoint) -> (Double, Double)) -> String {
        var commands: [String] = []
        for contour: [OutlinePoint] in outline.contours where !contour.isEmpty {
            let count: Int = contour.count
            let startIndex: Int = contour.firstIndex { $0.onCurve } ?? -1
            let start: OutlinePoint
            let first: Int
            if startIndex >= 0 {
                start = contour[startIndex]
                first = startIndex
            } else {
                start = midpoint(contour[0], contour[1 % count])
                first = 0
            }

            let (startX, startY): (Double, Double) = transform(start)
            commands.append("M\(format(startX)) \(format(startY))")

            var control: OutlinePoint? = nil
            for step: Int in 1...count {
                let point: OutlinePoint = contour[(first + step) % count]
                if point.onCurve {
                    let (x, y): (Double, Double) = transform(point)
                    if let control: OutlinePoint = control {
                        let (cx, cy): (Double, Double) = transform(control)
                        commands.append("Q\(format(cx)) \(format(cy)) \(format(x)) \(format(y))")
                    } else {
                        commands.append("L\(format(x)) \(format(y))")
                    }
                    control = nil
                } else {
                    if let previous: OutlinePoint = control {
                        let (cx, cy): (Double, Double) = transform(previous)
                        let (x, y): (Double, Double) = transform(midpoint(previous, point))
                        commands.append("Q\(format(cx)) \(format(cy)) \(format(x)) \(format(y))")
                    }
                    control = point
                }
            }
            if let control: OutlinePoint = control {
                let (cx, cy): (Double, Double) = transform(control)
                commands.append("Q\(format(cx)) \(format(cy)) \(format(startX)) \(format(startY))")
            }
            commands.append("Z")
        }
        return commands.joined()
    }

    private static func midpoint(_ a: OutlinePoint, _ b: OutlinePoint) -> OutlinePoint {
        return OutlinePoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2, onCurve: true)
    }

    private static func format(_ value: Double) -> String {
        var string: String = String(format: "%.2f", value)
        while string.hasSuffix("0") { string.removeLast() }
        if string.hasSuffix(".") { string.removeLast() }
        return string == "-0" ? "0" : string
    }

    private static func escapeXML(_ string: String) -> String {
        return string
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
