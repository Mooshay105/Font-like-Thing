import Foundation

class cmapTable {
    var version: UInt16
    var numTables: UInt16
    var platformID: [UInt16]
    var platformSpecificID: [UInt16]
    var offset: [UInt32]
    var format: [UInt16]

    /** Index of the encoding subtable used for character lookups, or nil if no supported subtable exists. */
    var selectedSubtable: Int?
    /** Maps Unicode code points to glyph indices, built from the selected subtable. */
    var characterToGlyph: [UInt32: UInt16]
    var cmapTableOffset: UInt32

    func getVersion() -> UInt16 { return self.version }
    func getNumTables() -> UInt16 { return self.numTables }
    func getPlatformID(id i: Int) -> UInt16 { return self.platformID[i] }
    func getPlatformSpecificID(id i: Int) -> UInt16 { return self.platformSpecificID[i] }
    func getOffset(id i: Int) -> UInt32 { return self.offset[i] }
    func getFormat(id i: Int) -> UInt16 { return self.format[i] }
    func getGlyphIndex(forCodePoint codePoint: UInt32) -> UInt16 { return self.characterToGlyph[codePoint] ?? 0 }

    init(rawData: Data, fontHeader: FontHeader) {
        cmapTableOffset = fontHeader.findTableOffset(forTag: "cmap")
        let fileIO: FileIO = FileIO()
        self.version = fileIO.getUInt16(rawData: rawData, at: cmapTableOffset)
        self.numTables = fileIO.getUInt16(rawData: rawData, at: cmapTableOffset + 2)
        self.platformID = []
        self.platformSpecificID = []
        self.offset = []
        self.format = []
        self.characterToGlyph = [:]

        var bestScore: Int = 0
        for i: UInt32 in 0..<UInt32(self.numTables) {
            let recordOffset: UInt32 = cmapTableOffset + 4 + i * 8
            let platformID: UInt16 = fileIO.getUInt16(rawData: rawData, at: recordOffset)
            let platformSpecificID: UInt16 = fileIO.getUInt16(rawData: rawData, at: recordOffset + 2)
            let offset: UInt32 = fileIO.getUInt32(rawData: rawData, at: recordOffset + 4)
            let format: UInt16 = fileIO.getUInt16(rawData: rawData, at: cmapTableOffset + offset)
            self.platformID.append(platformID)
            self.platformSpecificID.append(platformSpecificID)
            self.offset.append(offset)
            self.format.append(format)

            let isUnicode: Bool = platformID == 0 || (platformID == 3 && (platformSpecificID == 1 || platformSpecificID == 10))
            guard isUnicode else { continue }
            let score: Int
            switch format {
            case 12: score = 4
            case 4: score = 3
            case 6: score = 2
            case 0: score = 1
            default: score = 0
            }
            if score > bestScore {
                bestScore = score
                self.selectedSubtable = Int(i)
            }
        }

        guard let selected: Int = self.selectedSubtable else { return }
        let subtableOffset: UInt32 = cmapTableOffset + self.offset[selected]
        switch self.format[selected] {
        case 0: readFormat0(rawData: rawData, at: subtableOffset)
        case 4: readFormat4(rawData: rawData, at: subtableOffset)
        case 6: readFormat6(rawData: rawData, at: subtableOffset)
        case 12: readFormat12(rawData: rawData, at: subtableOffset)
        default: break
        }
    }

    private func readFormat0(rawData: Data, at subtableOffset: UInt32) {
        let fileIO: FileIO = FileIO()
        for code: UInt32 in 0..<256 {
            let glyph: UInt16 = UInt16(fileIO.getUInt8(rawData: rawData, at: subtableOffset + 6 + code))
            if glyph != 0 { self.characterToGlyph[code] = glyph }
        }
    }

    private func readFormat4(rawData: Data, at subtableOffset: UInt32) {
        let fileIO: FileIO = FileIO()
        let segCount: UInt32 = UInt32(fileIO.getUInt16(rawData: rawData, at: subtableOffset + 6)) / 2
        let endCodes: UInt32 = subtableOffset + 14
        let startCodes: UInt32 = endCodes + segCount * 2 + 2
        let idDeltas: UInt32 = startCodes + segCount * 2
        let idRangeOffsets: UInt32 = idDeltas + segCount * 2

        for segment: UInt32 in 0..<segCount {
            let endCode: UInt32 = UInt32(fileIO.getUInt16(rawData: rawData, at: endCodes + segment * 2))
            let startCode: UInt32 = UInt32(fileIO.getUInt16(rawData: rawData, at: startCodes + segment * 2))
            let idDelta: UInt16 = fileIO.getUInt16(rawData: rawData, at: idDeltas + segment * 2)
            let rangeOffsetLocation: UInt32 = idRangeOffsets + segment * 2
            let idRangeOffset: UInt32 = UInt32(fileIO.getUInt16(rawData: rawData, at: rangeOffsetLocation))
            guard startCode <= endCode else { continue }

            for code: UInt32 in startCode...endCode where code != 0xFFFF {
                var glyph: UInt16
                if idRangeOffset == 0 {
                    glyph = UInt16(truncatingIfNeeded: code) &+ idDelta
                } else {
                    let glyphLocation: UInt32 = rangeOffsetLocation + idRangeOffset + (code - startCode) * 2
                    glyph = fileIO.getUInt16(rawData: rawData, at: glyphLocation)
                    if glyph != 0 { glyph = glyph &+ idDelta }
                }
                if glyph != 0 { self.characterToGlyph[code] = glyph }
            }
        }
    }

    private func readFormat6(rawData: Data, at subtableOffset: UInt32) {
        let fileIO: FileIO = FileIO()
        let firstCode: UInt32 = UInt32(fileIO.getUInt16(rawData: rawData, at: subtableOffset + 6))
        let entryCount: UInt32 = UInt32(fileIO.getUInt16(rawData: rawData, at: subtableOffset + 8))
        for i: UInt32 in 0..<entryCount {
            let glyph: UInt16 = fileIO.getUInt16(rawData: rawData, at: subtableOffset + 10 + i * 2)
            if glyph != 0 { self.characterToGlyph[firstCode + i] = glyph }
        }
    }

    private func readFormat12(rawData: Data, at subtableOffset: UInt32) {
        let fileIO: FileIO = FileIO()
        let numGroups: UInt32 = fileIO.getUInt32(rawData: rawData, at: subtableOffset + 12)
        for group: UInt32 in 0..<numGroups {
            let groupOffset: UInt32 = subtableOffset + 16 + group * 12
            let startCharCode: UInt32 = fileIO.getUInt32(rawData: rawData, at: groupOffset)
            let endCharCode: UInt32 = fileIO.getUInt32(rawData: rawData, at: groupOffset + 4)
            let startGlyphID: UInt32 = fileIO.getUInt32(rawData: rawData, at: groupOffset + 8)
            guard startCharCode <= endCharCode, endCharCode <= 0x10FFFF else { continue }
            for code: UInt32 in startCharCode...endCharCode {
                let glyph: UInt16 = UInt16(truncatingIfNeeded: startGlyphID + (code - startCharCode))
                if glyph != 0 { self.characterToGlyph[code] = glyph }
            }
        }
    }
}
