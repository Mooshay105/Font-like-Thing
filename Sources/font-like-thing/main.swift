import Foundation
import FontLikeThing

let usage: String = """
Usage:
  font-like-thing info <font.ttf>
  font-like-thing glyph <font.ttf> <character>
  font-like-thing render <font.ttf> <text> [--size <pixels>] [--output <file.svg>]

render writes an SVG to the output file, or to standard output when no file is given.
"""

func fail(_ message: String) -> Never {
    FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
    exit(1)
}

func loadFont(_ path: String) -> Font {
    do {
        return try Font(path: path)
    } catch let error as FontError {
        fail("\(path): \(error)")
    } catch {
        fail("\(path): \(error.localizedDescription)")
    }
}

var arguments: [String] = Array(CommandLine.arguments.dropFirst())
guard let command: String = arguments.first else { fail(usage) }
arguments.removeFirst()

switch command {
case "info":
    guard arguments.count == 1 else { fail(usage) }
    print(FontInfo.describe(loadFont(arguments[0])))

case "glyph":
    guard arguments.count == 2, let scalar: Unicode.Scalar = arguments[1].unicodeScalars.first else { fail(usage) }
    let font: Font = loadFont(arguments[0])
    print("Character: U+\(String(format: "%04X", scalar.value))")
    print(FontInfo.describeGlyph(font.outline(for: scalar)))

case "render":
    guard arguments.count >= 2 else { fail(usage) }
    let font: Font = loadFont(arguments[0])
    let text: String = arguments[1]
    var renderer: SVGRenderer = SVGRenderer()
    var outputPath: String? = nil
    var index: Int = 2
    while index < arguments.count {
        let option: String = arguments[index]
        guard index + 1 < arguments.count else { fail("Missing value for \(option)\n\n\(usage)") }
        let value: String = arguments[index + 1]
        switch option {
        case "--size", "-s":
            guard let size: Double = Double(value), size > 0 else { fail("Invalid size: \(value)") }
            renderer.fontSize = size
        case "--output", "-o":
            outputPath = value
        default:
            fail("Unknown option: \(option)\n\n\(usage)")
        }
        index += 2
    }
    let svg: String = renderer.render(text: text, font: font)
    if let outputPath: String = outputPath {
        do {
            try svg.write(toFile: outputPath, atomically: true, encoding: .utf8)
        } catch {
            fail("Could not write \(outputPath): \(error.localizedDescription)")
        }
        print("Wrote \(outputPath)")
    } else {
        print(svg, terminator: "")
    }

case "help", "--help", "-h":
    print(usage)

default:
    fail("Unknown command: \(command)\n\n\(usage)")
}
