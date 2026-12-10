# Font-like Thing

A small TrueType font parser and text renderer written in Swift, with no dependencies.
It reads a `.ttf` file, maps characters to glyphs, decodes the glyph outlines and draws text as an SVG.

Inspired by Sebastian Lague's `Text-Rendering` project.

## Usage

Requires Swift 5.10 or newer.

```sh
swift build

# Print the font header, tables and glyph statistics
swift run font-like-thing info JetBrainsMono-Bold.ttf

# Print the outline points of one character
swift run font-like-thing glyph ComicNeue-Italic.ttf "é"

# Render text to an SVG (writes to standard output without --output)
swift run font-like-thing render JetBrainsMono-Bold.ttf "Hello, World!" --size 64 --output hello.svg
```

`render` accepts multiple lines (`$'line one\nline two'` in bash) and expands tabs to four spaces.
`./run.sh` renders "Hello, World!" to `hello.svg`.

Run the tests with `swift test`.

## Using it as a library

```swift
import FontLikeThing

let font = try Font(path: "JetBrainsMono-Bold.ttf")
let outline = font.outline(for: "A")
let svg = SVGRenderer(fontSize: 48).render(text: "Hi", font: font)
```

`GlyphOutline` holds each contour as a list of quadratic Bezier points (`onCurve` or control points) in font units.
Compound glyphs, such as accented letters, are flattened into plain contours.

## What is supported

- TrueType fonts with `glyf` outlines (scaler type `0x00010000` or `true`)
- Short and long `loca` formats
- `cmap` subtables in formats 0, 4, 6 and 12 (Unicode or Windows encodings, preferring format 12)
- Simple glyphs: contour end points, instructions, repeated flags and short or long coordinate deltas
- Compound glyphs: word or byte arguments, x/y offsets or point matching, and scale, x/y scale or 2x2 transforms
- `head`, `hhea`, `hmtx`, `maxp`, `name` and `post` tables

Not supported: CFF outlines (`.otf` files with `OTTO`), hinting instructions, kerning and other `GPOS`/`GSUB` features,
and bitmap rasterisation (SVG output only).

## Project layout

- `Sources/FontLikeThing/FontHeader.swift` reads the offset subtable and table directory.
- `Sources/FontLikeThing/tables/` holds one parser per TrueType table.
- `Sources/FontLikeThing/Font.swift` loads the tables once and resolves glyph outlines.
- `Sources/FontLikeThing/SVGRenderer.swift` lays out text and converts outlines to SVG paths.
- `Sources/FontLikeThing/FontInfo.swift` builds the text printed by `info` and `glyph`.
- `Sources/font-like-thing/main.swift` is the command line tool.

## Font file structure

The font header is split into two blocks.

The `offset subtable` block (Block 1) contains:

- scalerType
- numTables
- searchRange
- entrySelector
- rangeShift

The `table directory` block (Block 2) has one 16 byte entry per table:

- tag
- checkSum
- offset
- length

Each table is then read from its `offset`. Glyph outlines live in `glyf`, and `loca` gives the offset of each glyph inside it.
`cmap` maps character codes to glyph indices, and `hmtx` gives each glyph's advance width.

## Fonts

`JetBrainsMono-Bold.ttf` and `ComicNeue-Italic.ttf` are included for testing. Both are released under the SIL Open Font License.
