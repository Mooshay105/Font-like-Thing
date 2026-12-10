import Foundation

class postTable {
    var formatInt32: Int32
    var format: Double
    var italicAngleInt32: Int32
    var italicAngle: Double
    var underlinePosition: Int16
    var underlineThickness: Int16
    var isFixedPitch: UInt32
    var minMemType42: UInt32
    var maxMemType42: UInt32
    var minMemType1: UInt32
    var maxMemType1: UInt32

    var postTableOffset: UInt32

    func getFormatInt32() -> Int32 { return self.formatInt32 }
    func getFormat() -> Double { return self.format }
    func getItalicAngleInt32() -> Int32 { return self.italicAngleInt32 }
    func getItalicAngle() -> Double { return self.italicAngle }
    func getUnderlinePosition() -> Int16 { return self.underlinePosition }
    func getUnderlineThickness() -> Int16 { return self.underlineThickness }
    func getIsFixedPitch() -> UInt32 { return self.isFixedPitch }
    func getMinMemType42() -> UInt32 { return self.minMemType42 }
    func getMaxMemType42() -> UInt32 { return self.maxMemType42 }
    func getMinMemType1() -> UInt32 { return self.minMemType1 }
    func getMaxMemType1() -> UInt32 { return self.maxMemType1 }

    init(rawData: Data, fontHeader: FontHeader) {
        postTableOffset = fontHeader.findTableOffset(forTag: "post")
        let fileIO: FileIO = FileIO()
        self.formatInt32 = fileIO.getInt32(rawData: rawData, at: postTableOffset)
        self.format = Double(self.formatInt32) / 65536.0
        self.italicAngleInt32 = fileIO.getInt32(rawData: rawData, at: postTableOffset + 4)
        self.italicAngle = abs(Double(self.italicAngleInt32) / 65536.0)
        self.underlinePosition = fileIO.getInt16(rawData: rawData, at: postTableOffset + 8)
        self.underlineThickness = fileIO.getInt16(rawData: rawData, at: postTableOffset + 10)
        self.isFixedPitch = fileIO.getUInt32(rawData: rawData, at: postTableOffset + 12)
        self.minMemType42 = fileIO.getUInt32(rawData: rawData, at: postTableOffset + 16)
        self.maxMemType42 = fileIO.getUInt32(rawData: rawData, at: postTableOffset + 20)
        self.minMemType1 = fileIO.getUInt32(rawData: rawData, at: postTableOffset + 24)
        self.maxMemType1 = fileIO.getUInt32(rawData: rawData, at: postTableOffset + 28)
    }
}
