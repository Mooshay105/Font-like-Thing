import Foundation

class locaTable {
    var indexToLocFormat: Int16
    /** Byte offset of each glyph from the start of the glyf table, with one extra entry marking the end of the last glyph. Short format offsets are already doubled. */
    var offsets: [UInt32]

    var locaTableOffset: UInt32

    func getOffset(id i: Int) -> UInt32 { return self.offsets[i] }
    func getLength(id i: Int) -> UInt32 { return self.offsets[i + 1] - self.offsets[i] }

    init(rawData: Data, fontHeader: FontHeader, headTable: headTable, maxpTable: maxpTable) {
        locaTableOffset = fontHeader.findTableOffset(forTag: "loca")
        let fileIO: FileIO = FileIO()

        self.indexToLocFormat = headTable.getIndexToLocFormat()
        self.offsets = []
        for i: UInt32 in 0...UInt32(maxpTable.getNumGlyphs()) {
            if self.indexToLocFormat == 0 {
                self.offsets.append(UInt32(fileIO.getUInt16(rawData: rawData, at: locaTableOffset + i * 2)) * 2)
            } else {
                self.offsets.append(fileIO.getUInt32(rawData: rawData, at: locaTableOffset + i * 4))
            }
        }
    }
}
