import Foundation

/** Helpers for reading files and decoding big-endian values from raw font data. */
class FileIO {
    /**
     Reads a file from disk.
     - Parameter filePath: Path of the file to read.
     - Returns: The raw bytes of the file.
     */
    func getRawData(filePath: String) throws -> Data {
        let fileURL: URL = URL(fileURLWithPath: filePath)
        let rawData: Data = try Data(contentsOf: fileURL)
        return rawData
    }

    /**
     Converts a UInt32 into the ASCII string it encodes, such as a table tag.
     - Parameter value: The value to convert.
     - Returns: The ASCII string, or an empty string if the bytes are not ASCII.
     */
    func convertUInt32ToASCII(value: UInt32) -> String {
        let bytes: [UnsafeRawBufferPointer.Element] = withUnsafeBytes(of: value.bigEndian, Array.init)
        return String(bytes: bytes, encoding: .ascii) ?? ""
    }

    /**
     Converts a UInt16 into the ASCII string it encodes.
     - Parameter value: The value to convert.
     - Returns: The ASCII string, or an empty string if the bytes are not ASCII.
     */
    func convertUInt16ToASCII(value: UInt16) -> String {
        let bytes: [UnsafeRawBufferPointer.Element] = withUnsafeBytes(of: value.bigEndian, Array.init)
        return String(bytes: bytes, encoding: .ascii) ?? ""
    }

    /**
     Formats data as space separated hex bytes.
     - Parameter rawData: The data to format.
     - Returns: The hex string, for example "00 01 ff".
     */
    func getHexString(rawData: Data) -> String {
        return rawData.map { String(format: "%02x", $0) }.joined(separator: " ")
    }

    /**
     Parses a hex string.
     - Parameter hex: The hex string, without a prefix.
     - Returns: The decimal value, or 0 if the string is not valid hex.
     */
    func hexToDecimal(hex: String) -> Int {
        return Int(hex, radix: 16) ?? 0
    }

    /**
     Formats a number as hex.
     - Parameter decimal: The number to format.
     - Returns: The lowercase hex string, at least two digits long.
     */
    func decimalToHex(decimal: Int) -> String {
        return String(format: "%02x", decimal)
    }

    /**
     Reads an unsigned 8-bit value.
     - Parameters:
       - rawData: The font data.
       - location: Byte offset to read from.
     - Returns: The value at the offset.
     */
    func getUInt8(rawData: Data, at location: UInt32) -> UInt8 {
        return rawData[rawData.startIndex + Int(location)]
    }

    /**
     Reads a big-endian unsigned 16-bit value.
     - Parameters:
       - rawData: The font data.
       - location: Byte offset to read from.
     - Returns: The value at the offset.
     */
    func getUInt16(rawData: Data, at location: UInt32) -> UInt16 {
        return rawData.subdata(in: Int(location)..<Int(location) + 2).withUnsafeBytes { $0.loadUnaligned(as: UInt16.self) }.bigEndian
    }

    /**
     Reads a big-endian unsigned 32-bit value.
     - Parameters:
       - rawData: The font data.
       - location: Byte offset to read from.
     - Returns: The value at the offset.
     */
    func getUInt32(rawData: Data, at location: UInt32) -> UInt32 {
        return rawData.subdata(in: Int(location)..<Int(location) + 4).withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }.bigEndian
    }

    /**
     Reads a big-endian unsigned 64-bit value.
     - Parameters:
       - rawData: The font data.
       - location: Byte offset to read from.
     - Returns: The value at the offset.
     */
    func getUInt64(rawData: Data, at location: UInt32) -> UInt64 {
        return rawData.subdata(in: Int(location)..<Int(location) + 8).withUnsafeBytes { $0.loadUnaligned(as: UInt64.self) }.bigEndian
    }

    /**
     Reads a signed 8-bit value.
     - Parameters:
       - rawData: The font data.
       - location: Byte offset to read from.
     - Returns: The value at the offset.
     */
    func getInt8(rawData: Data, at location: UInt32) -> Int8 {
        return Int8(bitPattern: getUInt8(rawData: rawData, at: location))
    }

    /**
     Reads a big-endian signed 16-bit value.
     - Parameters:
       - rawData: The font data.
       - location: Byte offset to read from.
     - Returns: The value at the offset.
     */
    func getInt16(rawData: Data, at location: UInt32) -> Int16 {
        return Int16(bitPattern: getUInt16(rawData: rawData, at: location))
    }

    /**
     Reads a big-endian signed 32-bit value.
     - Parameters:
       - rawData: The font data.
       - location: Byte offset to read from.
     - Returns: The value at the offset.
     */
    func getInt32(rawData: Data, at location: UInt32) -> Int32 {
        return Int32(bitPattern: getUInt32(rawData: rawData, at: location))
    }

    /**
     Reads a big-endian signed 64-bit value.
     - Parameters:
       - rawData: The font data.
       - location: Byte offset to read from.
     - Returns: The value at the offset.
     */
    func getInt64(rawData: Data, at location: UInt32) -> Int64 {
        return Int64(bitPattern: getUInt64(rawData: rawData, at: location))
    }

    /**
     Reads a big-endian 2.14 fixed point number, as used for glyph scales.
     - Parameters:
       - rawData: The font data.
       - location: Byte offset to read from.
     - Returns: The value as a Double.
     */
    func getF2Dot14(rawData: Data, at location: UInt32) -> Double {
        return Double(getInt16(rawData: rawData, at: location)) / 16384.0
    }

    /**
     Splits a UInt16 into its bits, most significant first.
     - Parameter value: The value to split.
     - Returns: 16 booleans, one per bit.
     */
    func bitsToArrayUInt16(value: UInt16) -> [Bool] {
        var bitsArray: [Bool] = []
        for i: Int in (0..<16).reversed() {
            bitsArray.append((value >> i) & 1 == 1)
        }
        return bitsArray
    }

    /**
     Splits a UInt16 into its bits, most significant first.
     - Parameter value: The value to split.
     - Returns: 16 integers, each 0 or 1.
     */
    func bitsToArrayUInt16(value: UInt16) -> [Int] {
        var bitsArray: [Int] = [Int](repeating: 0, count: 16)
        for i: Int in (0..<16).reversed() {
            bitsArray[i] = Int((value >> (15 - i)) & 1)
        }
        return bitsArray
    }

    /**
     Splits a UInt8 into its bits, most significant first.
     - Parameter value: The value to split.
     - Returns: 8 booleans, one per bit.
     */
    func bitsToArrayUInt8(value: UInt8) -> [Bool] {
        var bitsArray: [Bool] = []
        for i: Int in (0..<8).reversed() {
            bitsArray.append((value >> i) & 1 == 1)
        }
        return bitsArray
    }

    /**
     Splits a UInt8 into its bits, most significant first.
     - Parameter value: The value to split.
     - Returns: 8 integers, each 0 or 1.
     */
    func bitsToArrayUInt8(value: UInt8) -> [Int] {
        var bitsArray: [Int] = [Int](repeating: 0, count: 8)
        for i: Int in (0..<8).reversed() {
            bitsArray[i] = Int((value >> (7 - i)) & 1)
        }
        return bitsArray
    }
}
