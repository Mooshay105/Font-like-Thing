import Foundation

class nameTable {

    struct nameRecord {
        var platformID: UInt16
        var platformSpecificID: UInt16
        var languageID: UInt16
        var nameID: UInt16
        var length: UInt16
        var offset: UInt16
    }

    var format: UInt16
    var count: UInt16
    var stringOffset: UInt16
    var nameRecords: [nameRecord]

    var nameTableOffset: UInt32

    func getFormat() -> UInt16 { return self.format }
    func getCount() -> UInt16 { return self.count }
    func getStringOffset() -> UInt16 { return self.stringOffset }
    func getNameRecords() -> [nameRecord] { return self.nameRecords }

    /** Decoded strings keyed by nameID, preferring Unicode and Windows records over Macintosh ones. */
    var names: [UInt16: String] = [:]

    func getName(id nameID: UInt16) -> String? { return self.names[nameID] }

    init(rawData: Data, fontHeader: FontHeader) {
        nameTableOffset = fontHeader.findTableOffset(forTag: "name")
        let fileIO: FileIO = FileIO()
        self.format = fileIO.getUInt16(rawData: rawData, at: nameTableOffset)
        self.count = fileIO.getUInt16(rawData: rawData, at: nameTableOffset + 2)
        self.stringOffset = fileIO.getUInt16(rawData: rawData, at: nameTableOffset + 4)
        self.nameRecords = []
        for i: UInt16 in 0..<self.count {
            let platformID: UInt16 = fileIO.getUInt16(rawData: rawData, at: UInt32(nameTableOffset + UInt32(6 + UInt32(i) * 12)))
            let platformSpecificID: UInt16 = fileIO.getUInt16(rawData: rawData, at: UInt32(nameTableOffset + UInt32(6 + UInt32(i) * 12 + 2)))
            let languageID: UInt16 = fileIO.getUInt16(rawData: rawData, at: UInt32(nameTableOffset + UInt32(6 + UInt32(i) * 12 + 4)))
            let nameID: UInt16 = fileIO.getUInt16(rawData: rawData, at: UInt32(nameTableOffset + UInt32(6 + UInt32(i) * 12 + 6)))
            let length: UInt16 = fileIO.getUInt16(rawData: rawData, at: UInt32(nameTableOffset + UInt32(6 + UInt32(i) * 12 + 8)))
            let offset: UInt16 = fileIO.getUInt16(rawData: rawData, at: UInt32(nameTableOffset + UInt32(6 + UInt32(i) * 12 + 10)))
            self.nameRecords.append(nameRecord(platformID: platformID, platformSpecificID: platformSpecificID, languageID: languageID, nameID: nameID, length: length, offset: offset))
        }

        for record: nameRecord in self.nameRecords {
            let start: Int = Int(nameTableOffset) + Int(self.stringOffset) + Int(record.offset)
            let end: Int = start + Int(record.length)
            guard end <= rawData.count else { continue }
            let bytes: Data = rawData.subdata(in: start..<end)
            let isUnicode: Bool = record.platformID == 0 || record.platformID == 3
            let isEnglishWindows: Bool = record.platformID == 3 && record.languageID == 0x0409
            if isUnicode && (self.names[record.nameID] == nil || isEnglishWindows) {
                if let string: String = String(data: bytes, encoding: .utf16BigEndian) {
                    self.names[record.nameID] = string
                }
            } else if record.platformID == 1 && self.names[record.nameID] == nil {
                if let string: String = String(data: bytes, encoding: .macOSRoman) {
                    self.names[record.nameID] = string
                }
            }
        }
    }
}
