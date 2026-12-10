import Foundation

/** Errors raised while loading a font file. */
public enum FontError: Error, CustomStringConvertible, Equatable {
    /** A table needed for rendering is missing from the font. */
    case missingTable(String)
    /** The file is not a TrueType font with glyf outlines, for example a CFF based OpenType font. */
    case unsupportedFormat(String)

    public var description: String {
        switch self {
        case .missingTable(let tag): return "The font has no '\(tag)' table."
        case .unsupportedFormat(let reason): return "Unsupported font: \(reason)"
        }
    }
}

/** A point of a glyph outline in font units. */
public struct OutlinePoint: Equatable {
    public var x: Double
    public var y: Double
    /** True for points on the curve; false for quadratic Bezier control points. */
    public var onCurve: Bool

    public init(x: Double, y: Double, onCurve: Bool) {
        self.x = x
        self.y = y
        self.onCurve = onCurve
    }
}

/** The fully resolved outline of one glyph, with compound glyphs flattened into plain contours. */
public struct GlyphOutline {
    public let glyphIndex: UInt16
    /** Closed contours made of quadratic Bezier on-curve and off-curve points. */
    public var contours: [[OutlinePoint]]
    /** Horizontal distance to advance the pen after drawing this glyph, in font units. */
    public let advanceWidth: Int
    public let leftSideBearing: Int
    /** Bounding box declared in the glyf table, in font units. */
    public let xMin: Int
    public let yMin: Int
    public let xMax: Int
    public let yMax: Int

    public var pointCount: Int { return contours.reduce(0) { $0 + $1.count } }
}

/** A parsed TrueType font that can map characters to glyphs and produce glyph outlines. */
public final class Font {
    let rawData: Data
    let fontHeader: FontHeader
    let headTable: headTable
    let hheaTable: hheaTable
    let maxpTable: maxpTable
    let hmtxTable: hmtxTable
    let locaTable: locaTable
    let glyfTable: glyfTable
    let cmapTable: cmapTable
    let nameTable: nameTable?
    let postTable: postTable?

    /** Deepest nesting of compound glyphs that is followed before giving up. */
    static let maxComponentDepth: Int = 16

    public convenience init(path: String) throws {
        try self.init(data: try FileIO().getRawData(filePath: path))
    }

    public init(data: Data) throws {
        let data: Data = Data(data)
        guard data.count >= 12 else { throw FontError.unsupportedFormat("file is too small to be a font") }
        let header: FontHeader = FontHeader(rawData: data)
        let scalerType: UInt32 = header.getScalerType()
        guard scalerType == 0x0001_0000 || scalerType == 0x7472_7565 else {
            let tag: String = FileIO().convertUInt32ToASCII(value: scalerType)
            throw FontError.unsupportedFormat("scaler type '\(tag)' is not TrueType")
        }
        guard header.tag.count == Int(header.getNumTables()) else {
            throw FontError.unsupportedFormat("the table directory runs past the end of the file")
        }
        for tag: String in ["head", "hhea", "maxp", "hmtx", "loca", "glyf", "cmap"] {
            guard header.hasTable(forTag: tag) else { throw FontError.missingTable(tag) }
            let end: UInt64 = UInt64(header.findTableOffset(forTag: tag)) + UInt64(header.findTableLength(forTag: tag))
            guard end <= UInt64(data.count) else { throw FontError.unsupportedFormat("the '\(tag)' table runs past the end of the file") }
        }

        self.rawData = data
        self.fontHeader = header
        self.headTable = FontLikeThing.headTable(rawData: data, fontHeader: header)
        self.hheaTable = FontLikeThing.hheaTable(rawData: data, fontHeader: header)
        self.maxpTable = FontLikeThing.maxpTable(rawData: data, fontHeader: header)
        self.hmtxTable = FontLikeThing.hmtxTable(rawData: data, fontHeader: header, hheaTable: self.hheaTable, maxpTable: self.maxpTable)
        self.locaTable = FontLikeThing.locaTable(rawData: data, fontHeader: header, headTable: self.headTable, maxpTable: self.maxpTable)
        self.glyfTable = FontLikeThing.glyfTable(rawData: data, fontHeader: header, locaTable: self.locaTable, maxpTable: self.maxpTable)
        self.cmapTable = FontLikeThing.cmapTable(rawData: data, fontHeader: header)
        self.nameTable = header.hasTable(forTag: "name") ? FontLikeThing.nameTable(rawData: data, fontHeader: header) : nil
        self.postTable = header.hasTable(forTag: "post") ? FontLikeThing.postTable(rawData: data, fontHeader: header) : nil

        guard self.cmapTable.selectedSubtable != nil else {
            throw FontError.unsupportedFormat("no Unicode cmap subtable in format 0, 4, 6 or 12")
        }
    }

    public var unitsPerEm: Int { return Int(headTable.getUnitsPerEm()) }
    public var ascent: Int { return Int(hheaTable.getAscent()) }
    public var descent: Int { return Int(hheaTable.getDescent()) }
    public var lineGap: Int { return Int(hheaTable.getLineGap()) }
    public var numberOfGlyphs: Int { return Int(maxpTable.getNumGlyphs()) }
    public var familyName: String? { return nameTable?.getName(id: 1) }
    public var fullName: String? { return nameTable?.getName(id: 4) }
    public var mappedCharacterCount: Int { return cmapTable.characterToGlyph.count }

    public func glyphIndex(for scalar: Unicode.Scalar) -> UInt16 {
        return cmapTable.getGlyphIndex(forCodePoint: scalar.value)
    }

    public func advanceWidth(forGlyph glyphIndex: UInt16) -> Int {
        return Int(hmtxTable.getAdvanceWidth(forGlyph: Int(glyphIndex)))
    }

    public func outline(for scalar: Unicode.Scalar) -> GlyphOutline {
        return outline(forGlyph: glyphIndex(for: scalar))
    }

    public func outline(forGlyph glyphIndex: UInt16) -> GlyphOutline {
        let glyf: FontLikeThing.glyfTable.Glyf? = glyfTable.getGlyf(id: glyphIndex)
        var contours: [[OutlinePoint]] = []
        if let glyf: FontLikeThing.glyfTable.Glyf = glyf {
            contours = resolveContours(glyf: glyf, depth: 0)
        }
        return GlyphOutline(
            glyphIndex: glyphIndex,
            contours: contours,
            advanceWidth: advanceWidth(forGlyph: glyphIndex),
            leftSideBearing: Int(hmtxTable.getLeftSideBearing(forGlyph: Int(glyphIndex))),
            xMin: Int(glyf?.xMin ?? 0),
            yMin: Int(glyf?.yMin ?? 0),
            xMax: Int(glyf?.xMax ?? 0),
            yMax: Int(glyf?.yMax ?? 0)
        )
    }

    private func resolveContours(glyf: FontLikeThing.glyfTable.Glyf, depth: Int) -> [[OutlinePoint]] {
        if !glyf.isCompound {
            var contours: [[OutlinePoint]] = []
            var start: Int = 0
            for endPoint: UInt16 in glyf.endPtsOfContours {
                let end: Int = Int(endPoint)
                guard end >= start, end < glyf.flags.count else { break }
                contours.append((start...end).map { (i: Int) -> OutlinePoint in
                    OutlinePoint(
                        x: Double(glyf.xCoordinates[i]),
                        y: Double(glyf.yCoordinates[i]),
                        onCurve: glyf.flags[i] & FontLikeThing.glyfTable.PointFlag.onCurve != 0
                    )
                })
                start = end + 1
            }
            return contours
        }

        guard depth < Font.maxComponentDepth else { return [] }
        var contours: [[OutlinePoint]] = []
        for component: FontLikeThing.glyfTable.Component in glyf.components {
            guard let child: FontLikeThing.glyfTable.Glyf = glyfTable.getGlyf(id: component.glyphIndex) else { continue }
            var childContours: [[OutlinePoint]] = resolveContours(glyf: child, depth: depth + 1)
            for i: Int in childContours.indices {
                for j: Int in childContours[i].indices {
                    let point: OutlinePoint = childContours[i][j]
                    childContours[i][j].x = component.a * point.x + component.c * point.y
                    childContours[i][j].y = component.b * point.x + component.d * point.y
                }
            }

            var dx: Double = Double(component.argument1)
            var dy: Double = Double(component.argument2)
            if component.usesPointMatching {
                let parentPoints: [OutlinePoint] = contours.flatMap { $0 }
                let childPoints: [OutlinePoint] = childContours.flatMap { $0 }
                if component.argument1 < parentPoints.count, component.argument2 < childPoints.count {
                    dx = parentPoints[component.argument1].x - childPoints[component.argument2].x
                    dy = parentPoints[component.argument1].y - childPoints[component.argument2].y
                } else {
                    dx = 0
                    dy = 0
                }
            }

            for i: Int in childContours.indices {
                for j: Int in childContours[i].indices {
                    childContours[i][j].x += dx
                    childContours[i][j].y += dy
                }
            }
            contours.append(contentsOf: childContours)
        }
        return contours
    }
}
