import Foundation

class glyfTable {
    /** One component of a compound glyph: another glyph placed with an affine transform. */
    struct Component {
        /** Index of the glyph this component draws. */
        var glyphIndex: UInt16
        /** Raw component flags from the font. */
        var flags: UInt16
        /** Horizontal offset in font units, or a parent point number when `usesPointMatching` is true. */
        var argument1: Int
        /** Vertical offset in font units, or a child point number when `usesPointMatching` is true. */
        var argument2: Int
        /** True when the arguments are point numbers to align instead of x and y offsets. */
        var usesPointMatching: Bool
        /** Transform matrix entries, applied as x' = a*x + c*y and y' = b*x + d*y. */
        var a: Double
        var b: Double
        var c: Double
        var d: Double
    }

    struct Glyf {
        /** Number of contours. Negative for compound glyphs, zero for empty glyphs such as space. */
        var numberOfContours: Int16
        var xMin: Int16
        var yMin: Int16
        var xMax: Int16
        var yMax: Int16
        /** Index of the last point of each contour. */
        var endPtsOfContours: [UInt16]
        var instructionLength: UInt16
        var instructions: [UInt8]
        /** Expanded per-point flags; bit 0 marks a point that lies on the curve. */
        var flags: [UInt8]
        /** Absolute x coordinate of each point, in font units. */
        var xCoordinates: [Int]
        /** Absolute y coordinate of each point, in font units. */
        var yCoordinates: [Int]
        /** Components of a compound glyph. Empty for simple glyphs. */
        var components: [Component]

        var isCompound: Bool { return numberOfContours < 0 }
    }

    /** Flag bits used by simple glyph points. */
    enum PointFlag {
        static let onCurve: UInt8 = 0x01
        static let xShortVector: UInt8 = 0x02
        static let yShortVector: UInt8 = 0x04
        static let repeatFlag: UInt8 = 0x08
        static let xIsSameOrPositive: UInt8 = 0x10
        static let yIsSameOrPositive: UInt8 = 0x20
    }

    /** Flag bits used by compound glyph components. */
    enum ComponentFlag {
        static let argumentsAreWords: UInt16 = 0x0001
        static let argumentsAreXYValues: UInt16 = 0x0002
        static let weHaveAScale: UInt16 = 0x0008
        static let moreComponents: UInt16 = 0x0020
        static let weHaveAnXAndYScale: UInt16 = 0x0040
        static let weHaveATwoByTwo: UInt16 = 0x0080
    }

    let rawData: Data
    let locaTable: locaTable
    let glyfTableOffset: UInt32
    let numberOfGlyphs: UInt16
    private var cache: [UInt16: Glyf] = [:]

    func getNumberOfGlyphs() -> UInt16 { return self.numberOfGlyphs }

    init(rawData: Data, fontHeader: FontHeader, locaTable: locaTable, maxpTable: maxpTable) {
        self.rawData = rawData
        self.locaTable = locaTable
        self.glyfTableOffset = fontHeader.findTableOffset(forTag: "glyf")
        self.numberOfGlyphs = maxpTable.getNumGlyphs()
    }

    func getGlyf(id glyphIndex: UInt16) -> Glyf? {
        guard glyphIndex < self.numberOfGlyphs else { return nil }
        if let cached: Glyf = self.cache[glyphIndex] { return cached }
        let glyf: Glyf = readGlyf(id: glyphIndex)
        self.cache[glyphIndex] = glyf
        return glyf
    }

    func getGlyfs() -> [Glyf] {
        return (0..<self.numberOfGlyphs).compactMap { getGlyf(id: $0) }
    }

    private func readGlyf(id glyphIndex: UInt16) -> Glyf {
        let fileIO: FileIO = FileIO()
        var glyf: Glyf = Glyf(
            numberOfContours: 0, xMin: 0, yMin: 0, xMax: 0, yMax: 0,
            endPtsOfContours: [], instructionLength: 0, instructions: [],
            flags: [], xCoordinates: [], yCoordinates: [], components: []
        )
        guard self.locaTable.getLength(id: Int(glyphIndex)) > 0 else { return glyf }

        let start: UInt32 = self.glyfTableOffset + self.locaTable.getOffset(id: Int(glyphIndex))
        glyf.numberOfContours = fileIO.getInt16(rawData: rawData, at: start)
        glyf.xMin = fileIO.getInt16(rawData: rawData, at: start + 2)
        glyf.yMin = fileIO.getInt16(rawData: rawData, at: start + 4)
        glyf.xMax = fileIO.getInt16(rawData: rawData, at: start + 6)
        glyf.yMax = fileIO.getInt16(rawData: rawData, at: start + 8)

        if glyf.numberOfContours < 0 {
            glyf.components = readComponents(at: start + 10)
        } else if glyf.numberOfContours > 0 {
            readSimpleGlyf(into: &glyf, at: start + 10)
        }
        return glyf
    }

    private func readSimpleGlyf(into glyf: inout Glyf, at location: UInt32) {
        let fileIO: FileIO = FileIO()
        var position: UInt32 = location

        for _ in 0..<Int(glyf.numberOfContours) {
            glyf.endPtsOfContours.append(fileIO.getUInt16(rawData: rawData, at: position))
            position += 2
        }

        glyf.instructionLength = fileIO.getUInt16(rawData: rawData, at: position)
        position += 2
        for _ in 0..<Int(glyf.instructionLength) {
            glyf.instructions.append(fileIO.getUInt8(rawData: rawData, at: position))
            position += 1
        }

        let numberOfPoints: Int = Int(glyf.endPtsOfContours.last ?? 0) + 1
        while glyf.flags.count < numberOfPoints {
            let flag: UInt8 = fileIO.getUInt8(rawData: rawData, at: position)
            position += 1
            glyf.flags.append(flag)
            if flag & PointFlag.repeatFlag != 0 {
                let repeatCount: UInt8 = fileIO.getUInt8(rawData: rawData, at: position)
                position += 1
                for _ in 0..<Int(repeatCount) where glyf.flags.count < numberOfPoints {
                    glyf.flags.append(flag)
                }
            }
        }

        glyf.xCoordinates = readCoordinates(
            flags: glyf.flags, position: &position,
            shortVector: PointFlag.xShortVector, sameOrPositive: PointFlag.xIsSameOrPositive
        )
        glyf.yCoordinates = readCoordinates(
            flags: glyf.flags, position: &position,
            shortVector: PointFlag.yShortVector, sameOrPositive: PointFlag.yIsSameOrPositive
        )
    }

    private func readCoordinates(flags: [UInt8], position: inout UInt32, shortVector: UInt8, sameOrPositive: UInt8) -> [Int] {
        let fileIO: FileIO = FileIO()
        var coordinates: [Int] = []
        coordinates.reserveCapacity(flags.count)
        var value: Int = 0
        for flag: UInt8 in flags {
            if flag & shortVector != 0 {
                let delta: Int = Int(fileIO.getUInt8(rawData: rawData, at: position))
                position += 1
                value += flag & sameOrPositive != 0 ? delta : -delta
            } else if flag & sameOrPositive == 0 {
                value += Int(fileIO.getInt16(rawData: rawData, at: position))
                position += 2
            }
            coordinates.append(value)
        }
        return coordinates
    }

    private func readComponents(at location: UInt32) -> [Component] {
        let fileIO: FileIO = FileIO()
        var position: UInt32 = location
        var components: [Component] = []
        var flags: UInt16 = ComponentFlag.moreComponents

        while flags & ComponentFlag.moreComponents != 0 {
            flags = fileIO.getUInt16(rawData: rawData, at: position)
            let glyphIndex: UInt16 = fileIO.getUInt16(rawData: rawData, at: position + 2)
            position += 4

            let areXYValues: Bool = flags & ComponentFlag.argumentsAreXYValues != 0
            var argument1: Int
            var argument2: Int
            if flags & ComponentFlag.argumentsAreWords != 0 {
                if areXYValues {
                    argument1 = Int(fileIO.getInt16(rawData: rawData, at: position))
                    argument2 = Int(fileIO.getInt16(rawData: rawData, at: position + 2))
                } else {
                    argument1 = Int(fileIO.getUInt16(rawData: rawData, at: position))
                    argument2 = Int(fileIO.getUInt16(rawData: rawData, at: position + 2))
                }
                position += 4
            } else {
                if areXYValues {
                    argument1 = Int(fileIO.getInt8(rawData: rawData, at: position))
                    argument2 = Int(fileIO.getInt8(rawData: rawData, at: position + 1))
                } else {
                    argument1 = Int(fileIO.getUInt8(rawData: rawData, at: position))
                    argument2 = Int(fileIO.getUInt8(rawData: rawData, at: position + 1))
                }
                position += 2
            }

            var a: Double = 1
            var b: Double = 0
            var c: Double = 0
            var d: Double = 1
            if flags & ComponentFlag.weHaveAScale != 0 {
                a = fileIO.getF2Dot14(rawData: rawData, at: position)
                d = a
                position += 2
            } else if flags & ComponentFlag.weHaveAnXAndYScale != 0 {
                a = fileIO.getF2Dot14(rawData: rawData, at: position)
                d = fileIO.getF2Dot14(rawData: rawData, at: position + 2)
                position += 4
            } else if flags & ComponentFlag.weHaveATwoByTwo != 0 {
                a = fileIO.getF2Dot14(rawData: rawData, at: position)
                b = fileIO.getF2Dot14(rawData: rawData, at: position + 2)
                c = fileIO.getF2Dot14(rawData: rawData, at: position + 4)
                d = fileIO.getF2Dot14(rawData: rawData, at: position + 6)
                position += 8
            }

            components.append(Component(
                glyphIndex: glyphIndex, flags: flags,
                argument1: argument1, argument2: argument2,
                usesPointMatching: !areXYValues,
                a: a, b: b, c: c, d: d
            ))
        }
        return components
    }
}
