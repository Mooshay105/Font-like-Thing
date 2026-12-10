import Foundation

/** Builds a human readable summary of a font's header and tables. */
public enum FontInfo {
    public static func describe(_ font: Font) -> String {
        let fileIO: FileIO = FileIO()
        let header: FontHeader = font.fontHeader
        var lines: [String] = []

        if let fullName: String = font.fullName {
            lines.append("Font: \(fullName)")
        }
        if let familyName: String = font.familyName {
            lines.append("Family: \(familyName)")
        }
        lines.append("")
        lines.append("Header Scaler Type: 0x\(String(header.getScalerType(), radix: 16))")
        lines.append("Header Num Tables: \(header.getNumTables())")
        lines.append("Header Search Range: \(header.getSearchRange())")
        lines.append("Header Entry Selector: \(header.getEntrySelector())")
        lines.append("Header Range Shift: \(header.getRangeShift())")
        lines.append("Header End Of Header Location: \(header.getEndOfHeaderLocation())")
        lines.append("")
        for i: Int in 0..<Int(header.getNumTables()) {
            let tag: String = fileIO.convertUInt32ToASCII(value: header.getTag(id: i))
            lines.append("Tag: \(tag) Offset: \(header.getOffset(id: i)) Checksum: \(header.getCheckSum(id: i)) Length: \(header.getLength(id: i))")
        }
        lines.append("")
        lines.append("Units Per Em: \(font.unitsPerEm)")
        lines.append("Ascent: \(font.ascent) Descent: \(font.descent) Line Gap: \(font.lineGap)")
        lines.append("Number Of Glyphs: \(font.numberOfGlyphs)")
        lines.append("Loca Format: \(font.headTable.getIndexToLocFormat() == 0 ? "short" : "long")")

        let cmap: cmapTable = font.cmapTable
        for i: Int in 0..<Int(cmap.getNumTables()) {
            let selected: String = cmap.selectedSubtable == i ? " (used)" : ""
            lines.append("Cmap Subtable: platform \(cmap.getPlatformID(id: i)) encoding \(cmap.getPlatformSpecificID(id: i)) format \(cmap.getFormat(id: i))\(selected)")
        }
        lines.append("Mapped Characters: \(font.mappedCharacterCount)")

        var simple: Int = 0
        var compound: Int = 0
        var empty: Int = 0
        for glyf: FontLikeThing.glyfTable.Glyf in font.glyfTable.getGlyfs() {
            if glyf.isCompound {
                compound += 1
            } else if glyf.numberOfContours == 0 {
                empty += 1
            } else {
                simple += 1
            }
        }
        lines.append("Glyphs: \(simple) simple, \(compound) compound, \(empty) empty")

        if let post: postTable = font.postTable {
            lines.append("Italic Angle: \(post.getItalicAngle())")
            lines.append("Fixed Pitch: \(post.getIsFixedPitch() != 0 ? "yes" : "no")")
        }
        return lines.joined(separator: "\n")
    }

    public static func describeGlyph(_ outline: GlyphOutline) -> String {
        var lines: [String] = []
        lines.append("Glyph \(outline.glyphIndex): \(outline.contours.count) contours, \(outline.pointCount) points")
        lines.append("Advance Width: \(outline.advanceWidth) Left Side Bearing: \(outline.leftSideBearing)")
        lines.append("Bounds: (\(outline.xMin), \(outline.yMin)) to (\(outline.xMax), \(outline.yMax))")
        for (index, contour): (Int, [OutlinePoint]) in outline.contours.enumerated() {
            lines.append("Contour \(index):")
            for point: OutlinePoint in contour {
                let kind: String = point.onCurve ? "on " : "off"
                lines.append("  \(kind) \(formatCoordinate(point.x)), \(formatCoordinate(point.y))")
            }
        }
        return lines.joined(separator: "\n")
    }

    private static func formatCoordinate(_ value: Double) -> String {
        return value == value.rounded() ? String(Int(value)) : String(format: "%.2f", value)
    }
}
