import Foundation

class hmtxTable {
    var advanceWidths: [UInt16]
    var leftSideBearings: [Int16]

    var hmtxTableOffset: UInt32

    func getAdvanceWidth(forGlyph glyphIndex: Int) -> UInt16 { return glyphIndex < advanceWidths.count ? advanceWidths[glyphIndex] : advanceWidths.last ?? 0 }
    func getLeftSideBearing(forGlyph glyphIndex: Int) -> Int16 { return glyphIndex < leftSideBearings.count ? leftSideBearings[glyphIndex] : 0 }

    init(rawData: Data, fontHeader: FontHeader, hheaTable: hheaTable, maxpTable: maxpTable) {
        hmtxTableOffset = fontHeader.findTableOffset(forTag: "hmtx")
        let fileIO: FileIO = FileIO()
        let numGlyphs: Int = Int(maxpTable.getNumGlyphs())
        let numberOfHMetrics: Int = min(Int(hheaTable.getNumberOfHMetrics()), numGlyphs)

        self.advanceWidths = [UInt16](repeating: 0, count: numberOfHMetrics)
        self.leftSideBearings = [Int16](repeating: 0, count: numGlyphs)

        for i: Int in 0..<numberOfHMetrics {
            let offset: UInt32 = hmtxTableOffset + UInt32(i * 4)
            self.advanceWidths[i] = fileIO.getUInt16(rawData: rawData, at: offset)
            self.leftSideBearings[i] = fileIO.getInt16(rawData: rawData, at: offset + 2)
        }

        for i: Int in numberOfHMetrics..<numGlyphs {
            let offset: UInt32 = hmtxTableOffset + UInt32(numberOfHMetrics * 4 + (i - numberOfHMetrics) * 2)
            self.leftSideBearings[i] = fileIO.getInt16(rawData: rawData, at: offset)
        }
    }
}
