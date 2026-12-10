import Foundation
import XCTest
@testable import FontLikeThing

final class FontTests: XCTestCase {
    static let repositoryRoot: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()

    func loadFont(_ name: String) throws -> Font {
        return try Font(path: FontTests.repositoryRoot.appendingPathComponent(name).path)
    }

    func testReadsHeaderAndMetrics() throws {
        let font: Font = try loadFont("JetBrainsMono-Bold.ttf")
        XCTAssertEqual(font.fontHeader.getNumTables(), 17)
        XCTAssertEqual(font.headTable.getMagicNumber(), 0x5F0F_3CF5)
        XCTAssertEqual(font.unitsPerEm, 1000)
        XCTAssertEqual(font.fullName, "JetBrains Mono Bold")
        XCTAssertEqual(font.headTable.getIndexToLocFormat(), 1)
    }

    func testShortLocaFormat() throws {
        let font: Font = try loadFont("ComicNeue-Italic.ttf")
        XCTAssertEqual(font.headTable.getIndexToLocFormat(), 0)
        XCTAssertEqual(font.familyName, "Comic Neue")
        let outline: GlyphOutline = font.outline(for: "O")
        XCTAssertEqual(outline.contours.count, 2)
    }

    func testCharacterMapping() throws {
        for name: String in ["JetBrainsMono-Bold.ttf", "ComicNeue-Italic.ttf"] {
            let font: Font = try loadFont(name)
            for character: Unicode.Scalar in ["A", "z", "0", " ", "é", "&"] {
                XCTAssertNotEqual(font.glyphIndex(for: character), 0, "\(name) has no glyph for \(character)")
            }
            XCTAssertEqual(font.glyphIndex(for: "\u{10FFFD}"), 0)
            XCTAssertNotEqual(font.glyphIndex(for: "A"), font.glyphIndex(for: "B"))
        }
    }

    func testEveryGlyphStaysInsideItsBoundingBox() throws {
        for name: String in ["JetBrainsMono-Bold.ttf", "ComicNeue-Italic.ttf"] {
            let font: Font = try loadFont(name)
            for index: UInt16 in 0..<UInt16(font.numberOfGlyphs) {
                let glyf: glyfTable.Glyf = try XCTUnwrap(font.glyfTable.getGlyf(id: index))
                guard !glyf.isCompound, glyf.numberOfContours > 0 else { continue }
                let pointCount: Int = Int(glyf.endPtsOfContours.last!) + 1
                XCTAssertEqual(glyf.flags.count, pointCount)
                XCTAssertEqual(glyf.xCoordinates.count, pointCount)
                XCTAssertEqual(glyf.yCoordinates.count, pointCount)
                XCTAssertEqual(glyf.xCoordinates.min(), Int(glyf.xMin), "\(name) glyph \(index)")
                XCTAssertEqual(glyf.xCoordinates.max(), Int(glyf.xMax), "\(name) glyph \(index)")
                XCTAssertEqual(glyf.yCoordinates.min(), Int(glyf.yMin), "\(name) glyph \(index)")
                XCTAssertEqual(glyf.yCoordinates.max(), Int(glyf.yMax), "\(name) glyph \(index)")
            }
        }
    }

    func testCompoundGlyphsResolveInsideTheirBoundingBox() throws {
        for name: String in ["JetBrainsMono-Bold.ttf", "ComicNeue-Italic.ttf"] {
            let font: Font = try loadFont(name)
            var compoundCount: Int = 0
            for index: UInt16 in 0..<UInt16(font.numberOfGlyphs) {
                let glyf: glyfTable.Glyf = try XCTUnwrap(font.glyfTable.getGlyf(id: index))
                guard glyf.isCompound else { continue }
                compoundCount += 1
                let outline: GlyphOutline = font.outline(forGlyph: index)
                XCTAssertFalse(outline.contours.isEmpty, "\(name) compound glyph \(index) has no contours")
                for point: OutlinePoint in outline.contours.joined() where point.onCurve {
                    XCTAssertGreaterThanOrEqual(point.x, Double(outline.xMin) - 1, "\(name) glyph \(index)")
                    XCTAssertLessThanOrEqual(point.x, Double(outline.xMax) + 1, "\(name) glyph \(index)")
                    XCTAssertGreaterThanOrEqual(point.y, Double(outline.yMin) - 1, "\(name) glyph \(index)")
                    XCTAssertLessThanOrEqual(point.y, Double(outline.yMax) + 1, "\(name) glyph \(index)")
                }
            }
            XCTAssertGreaterThan(compoundCount, 0)
        }
    }

    func testEmptyGlyphHasAdvanceButNoContours() throws {
        let font: Font = try loadFont("JetBrainsMono-Bold.ttf")
        let space: GlyphOutline = font.outline(for: " ")
        XCTAssertTrue(space.contours.isEmpty)
        XCTAssertEqual(space.advanceWidth, 600)
    }

    func testPathDataForSquareAndAllOffCurveContour() {
        let square: GlyphOutline = GlyphOutline(
            glyphIndex: 1,
            contours: [[
                OutlinePoint(x: 0, y: 0, onCurve: true),
                OutlinePoint(x: 10, y: 0, onCurve: true),
                OutlinePoint(x: 10, y: 10, onCurve: true),
                OutlinePoint(x: 0, y: 10, onCurve: true),
            ]],
            advanceWidth: 10, leftSideBearing: 0, xMin: 0, yMin: 0, xMax: 10, yMax: 10
        )
        XCTAssertEqual(SVGRenderer.pathData(for: square) { ($0.x, $0.y) }, "M0 0L10 0L10 10L0 10L0 0Z")

        let circle: GlyphOutline = GlyphOutline(
            glyphIndex: 2,
            contours: [[
                OutlinePoint(x: 0, y: 0, onCurve: false),
                OutlinePoint(x: 10, y: 0, onCurve: false),
                OutlinePoint(x: 10, y: 10, onCurve: false),
                OutlinePoint(x: 0, y: 10, onCurve: false),
            ]],
            advanceWidth: 10, leftSideBearing: 0, xMin: 0, yMin: 0, xMax: 10, yMax: 10
        )
        XCTAssertEqual(
            SVGRenderer.pathData(for: circle) { ($0.x, $0.y) },
            "M5 0Q10 0 10 5Q10 10 5 10Q0 10 0 5Q0 0 5 0Z"
        )
    }

    func testRenderProducesOnePathPerVisibleGlyph() throws {
        let font: Font = try loadFont("JetBrainsMono-Bold.ttf")
        let svg: String = SVGRenderer(fontSize: 100).render(text: "Hi <3\nok", font: font)
        XCTAssertTrue(svg.hasPrefix("<svg"))
        XCTAssertEqual(svg.components(separatedBy: "<path ").count - 1, 6)
        XCTAssertTrue(svg.contains("<title>Hi &lt;3\nok</title>"))
        XCTAssertTrue(svg.contains("width=\"332\""))
    }

    func testLoadsFromDataSlice() throws {
        let fileData: Data = try Data(contentsOf: FontTests.repositoryRoot.appendingPathComponent("ComicNeue-Italic.ttf"))
        let padded: Data = Data([1, 2, 3]) + fileData
        let font: Font = try Font(data: padded[3...])
        XCTAssertEqual(font.fullName, "Comic Neue Italic")
        XCTAssertEqual(font.outline(for: "O").contours.count, 2)
    }

    func testRejectsNonFontData() {
        XCTAssertThrowsError(try Font(data: Data("not a font at all".utf8))) { (error: Error) in
            XCTAssertEqual(error as? FontError, .unsupportedFormat("scaler type 'not ' is not TrueType"))
        }
        XCTAssertThrowsError(try Font(data: Data([0, 1])))
    }
}
