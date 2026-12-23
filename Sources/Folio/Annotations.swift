import ImageIO
import PDFKit
import UniformTypeIdentifiers

enum Tool: String, CaseIterable, Identifiable {
    case select, highlight, underline, strike, note, text, rect, oval, line, arrow, pen, sign, initial, stamp, date, editText, redact

    var id: Self { self }

    /// In the language Folio shows.
    var name: String {
        let english = switch self {
        case .select: "Select"
        case .highlight: "Highlight"
        case .underline: "Underline"
        case .strike: "Strike Through"
        case .note: "Note"
        case .text: "Text Box"
        case .rect: "Rectangle"
        case .oval: "Oval"
        case .line: "Line"
        case .arrow: "Arrow"
        case .pen: "Pen"
        case .sign: "Sign"
        case .initial: "Initial"
        case .stamp: "Stamp"
        case .date: "Date"
        case .editText: "Edit Text"
        case .redact: "Redact"
        }
        return NSLocalizedString(english, comment: "")
    }

    var symbol: String {
        switch self {
        case .select: "cursorarrow"
        case .highlight: "highlighter"
        case .underline: "underline"
        case .strike: "strikethrough"
        case .note: "note.text"
        case .text: "textformat"
        case .rect: "rectangle"
        case .oval: "circle"
        case .line: "line.diagonal"
        case .arrow: "arrow.up.right"
        case .pen: "pencil.tip"
        case .sign: "signature"
        case .initial: "pencil.and.scribble"
        case .stamp: "seal"
        case .date: "calendar"
        case .editText: "character.cursor.ibeam"
        case .redact: "rectangle.fill"
        }
    }

    /// The key that picks the tool while the page has the keyboard.
    var key: String {
        switch self {
        case .select: "v"
        case .highlight: "h"
        case .underline: "u"
        case .strike: "k"
        case .note: "n"
        case .text: "t"
        case .rect: "r"
        case .oval: "o"
        case .line: "l"
        case .arrow: "a"
        case .pen: "p"
        case .sign: "s"
        case .initial: "i"
        case .stamp: "c"
        case .date: "d"
        case .editText: "e"
        case .redact: "x"
        }
    }

    init?(key: String) {
        guard let tool = Self.allCases.first(where: { $0.key == key }) else { return nil }
        self = tool
    }
}

/// One highlight, underline or strike-through for each line of the selection.
func markups(_ selection: PDFSelection, type: PDFAnnotationSubtype, color: NSColor) -> [(page: PDFPage, annotation: PDFAnnotation)] {
    selection.selectionsByLine().flatMap { line in
        line.pages.compactMap { page -> (page: PDFPage, annotation: PDFAnnotation)? in
            let bounds = line.bounds(for: page)
            guard !bounds.isEmpty else { return nil }
            let mark = PDFAnnotation(bounds: bounds, forType: type, withProperties: nil)
            mark.color = color
            // Other apps draw text markup from its quadrilateral, top left, top right, bottom left, bottom right.
            mark.quadrilateralPoints = [CGPoint(x: 0, y: bounds.height), CGPoint(x: bounds.width, y: bounds.height),
                                        .zero, CGPoint(x: bounds.width, y: 0)].map { $0 as NSValue }
            return (page, mark)
        }
    }
}

/// A rectangle, oval, line or arrow, or a redaction mark, dragged from `start` to `end` in page space.
func shape(_ tool: Tool, from start: CGPoint, to end: CGPoint, color: NSColor, width: CGFloat = 2) -> PDFAnnotation {
    let type: PDFAnnotationSubtype = tool == .oval ? .circle : tool == .line || tool == .arrow ? .line : .square
    let a = PDFAnnotation(bounds: type == .line ? lineBox(start, end, width: width) : extent([[start, end]]), forType: type, withProperties: nil)
    a.border = PDFBorder()
    a.border?.lineWidth = tool == .redact ? 2 : width
    a.color = color
    if type == .line {
        a.startPoint = CGPoint(x: start.x - a.bounds.minX, y: start.y - a.bounds.minY)
        a.endPoint = CGPoint(x: end.x - a.bounds.minX, y: end.y - a.bounds.minY)
        if tool == .arrow { a.endLineStyle = .openArrow }
    }
    if tool == .redact {
        a.color = .systemRed
        a.interiorColor = NSColor.systemRed.withAlphaComponent(0.25)
        a.setValue("folio-redaction", forAnnotationKey: .name)
    }
    return a
}

/// The box of a line, to which PDFKit cuts it: 10 points past its ends, to press, or more for a thick arrow's head, which
/// reaches twice its thickness to each side.
private func lineBox(_ start: CGPoint, _ end: CGPoint, width: CGFloat) -> CGRect {
    let room = max(10, width * 2.5)
    return extent([[start, end]]).insetBy(dx: -room, dy: -room)
}

/// Strokes in page space, as one ink annotation. Its paths are relative to its bounds.
func ink(_ strokes: [[CGPoint]], color: NSColor, width: CGFloat) -> PDFAnnotation {
    let bounds = extent(strokes).insetBy(dx: -width, dy: -width)
    let a = PDFAnnotation(bounds: bounds, forType: .ink, withProperties: nil)
    a.color = color
    a.border = PDFBorder()
    a.border?.lineWidth = width
    for stroke in strokes {
        let line = CGMutablePath()
        line.addLines(between: stroke.map { CGPoint(x: $0.x - bounds.minX, y: $0.y - bounds.minY) })
        a.add(path(line, width: width))
    }
    return a
}

/// The box around every point of the strokes.
private func extent(_ strokes: [[CGPoint]]) -> CGRect {
    strokes.joined().reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }
}

/// A white text box over the line of text at `point`, holding the same words in the same font and size, to be edited.
func coverLine(at point: CGPoint, on page: PDFPage) -> PDFAnnotation? {
    guard let line = page.selectionForLine(at: point), let words = line.string?.trimmingCharacters(in: .whitespacesAndNewlines),
          !words.isEmpty else { return nil }
    let bounds = line.bounds(for: page).insetBy(dx: -2, dy: -2)
    guard bounds.contains(point) else { return nil }
    let a = PDFAnnotation(bounds: bounds, forType: .freeText, withProperties: nil)
    a.contents = words
    a.font = line.attributedString?.attribute(.font, at: 0, effectiveRange: nil) as? NSFont ?? .systemFont(ofSize: bounds.height * 0.75)
    a.fontColor = .black
    a.color = .white
    a.border = PDFBorder()
    a.border?.lineWidth = 0
    return a
}

/// An empty text box at `point` in the font, size and colour of the nearest text on the page, so what is typed matches it.
/// At the height of a line it takes that line's nearest text and puts the words on its baseline; elsewhere it is centred on
/// the point. A page with no text gets Helvetica 12 in black, a font every PDF app has.
func textBox(at point: CGPoint, on page: PDFPage) -> PDFAnnotation {
    // Each run of one font and colour on the page, with its line's bounds.
    var runs: [(bounds: CGRect, line: CGRect, style: [NSAttributedString.Key: Any])] = []
    for line in page.selection(for: page.bounds(for: .mediaBox))?.selectionsByLine() ?? [] {
        guard let text = line.attributedString else { continue }
        let start = line.range(at: 0, on: page).location, bounds = line.bounds(for: page)
        text.enumerateAttributes(in: NSRange(location: 0, length: text.length)) { style, range, _ in
            let run = page.selection(for: NSRange(location: start + range.location, length: range.length))?.bounds(for: page) ?? .zero
            if !run.isEmpty { runs.append((run, bounds, style)) }
        }
    }
    let distance = { (r: CGRect) in hypot(max(r.minX - point.x, 0, point.x - r.maxX), max(r.minY - point.y, 0, point.y - r.maxY)) }
    let beside = runs.filter { $0.line.minY...$0.line.maxY ~= point.y }
    let near = (beside.isEmpty ? runs : beside).min { distance($0.bounds) < distance($1.bounds) }
    // PDFKit draws a text box's words 2 pt in from its left and about 3.5 pt down from its top, so a box 2 pt under the line's
    // descent and 3.5 pt over its ascent puts them on the line's baseline.
    let font = near?.style[.font] as? NSFont ?? NSFont(name: "Helvetica", size: 12)!, height = font.ascender - font.descender + 5.5
    let y = beside.isEmpty ? point.y - height / 2 : near!.line.minY - 2
    let box = PDFAnnotation(bounds: CGRect(x: point.x - 2, y: y, width: font.pointSize, height: height), forType: .freeText, withProperties: nil)
    box.font = font
    box.fontColor = near?.style[.foregroundColor] as? NSColor ?? .black
    box.color = .clear
    box.border = PDFBorder()
    box.border?.lineWidth = 0
    return box
}

/// `bounds` grown to hold `text` in `font`, from the same top left corner. Never shrunk: an Edit Text cover that shrank would
/// uncover the line beneath it.
func fit(_ bounds: CGRect, around text: String, in font: NSFont) -> CGRect {
    let size = (text as NSString).size(withAttributes: [.font: font])
    let width = max(bounds.width, size.width + 8), height = max(bounds.height, size.height + 4)
    return CGRect(x: bounds.minX, y: bounds.maxY - height, width: width, height: height)
}

extension PDFAnnotation {
    var isRedaction: Bool { value(forAnnotationKey: .name) as? String == "folio-redaction" }

    /// What the Select tool picks: any annotation but a form field, a link or a note's popup.
    var isMark: Bool { !["Widget", "Link", "Popup"].contains(type ?? "") }

    /// Whether PDFKit's quick way to save keeps all there is to it: see `FolioDocument.saveWhole`.
    var savesQuickly: Bool { ["Text", "Highlight", "Underline", "StrikeOut", "Stamp"].contains(type ?? "") }

    var isComment: Bool {
        !isRedaction && ["Text", "FreeText", "Highlight", "Underline", "StrikeOut", "Square", "Circle", "Line", "Ink"].contains(type ?? "")
    }
}

/// What a change to a mark can touch: its box, a line's ends and a drawing's strokes, all in page space, a text box's words and
/// font, its colour and its thickness.
struct Look {
    let type: String
    var box: CGRect
    var ends: [CGPoint] = []
    var strokes: [CGPath] = []
    var words = ""
    var font: NSFont?
    var color: NSColor
    var width: CGFloat

    /// Where it's taken hold of to resize it: a line's ends, or the corners, one after the next. None for what follows the
    /// text, or for a note.
    var handles: [CGPoint] {
        if type == "Line" { return ends }
        guard ["Square", "Circle", "Ink", "Stamp", "FreeText"].contains(type), !box.isEmpty else { return [] }
        return [CGPoint(x: box.minX, y: box.minY), CGPoint(x: box.maxX, y: box.minY), CGPoint(x: box.maxX, y: box.maxY), CGPoint(x: box.minX, y: box.maxY)]
    }

    /// The look with one of its handles moved by this much. A line's other end stays where it is, and so does the opposite
    /// corner of anything else. Rectangles and ovals stretch. The rest keep their shape, and text takes a font that grows
    /// with it. A side stops at 8 points, or as short as it was.
    func pulling(_ handle: Int, by move: CGVector) -> Look {
        var new = self
        if type == "Line" {
            new.ends[handle] = CGPoint(x: ends[handle].x + move.dx, y: ends[handle].y + move.dy)
            return new
        }
        let corner = handles[handle], fixed = handles[(handle + 2) % 4], across = CGVector(dx: corner.x - fixed.x, dy: corner.y - fixed.y)
        let least = (x: min(1, 8 / box.width), y: min(1, 8 / box.height))
        var by = (x: max(1 + move.dx / across.dx, least.x), y: max(1 + move.dy / across.dy, least.y))
        if type != "Square", type != "Circle" {
            // As far as the pull goes along the line from corner to corner.
            let along = 1 + (move.dx * across.dx + move.dy * across.dy) / (across.dx * across.dx + across.dy * across.dy)
            by = (max(along, least.x, least.y), max(along, least.x, least.y))
        }
        var scale = CGAffineTransform(translationX: fixed.x, y: fixed.y).scaledBy(x: by.x, y: by.y).translatedBy(x: -fixed.x, y: -fixed.y)
        new.box = box.applying(scale)
        new.strokes = strokes.map { $0.copy(using: &scale)! }
        if let font {
            let grown = font.withSize(font.pointSize * by.y)
            (new.font, new.box) = (grown, fit(new.box, around: words, in: grown))
        }
        return new
    }
}

extension PDFAnnotation {
    var look: Look {
        get {
            var place = CGAffineTransform(translationX: bounds.minX, y: bounds.minY)
            let text = type == "FreeText"
            return Look(type: type ?? "", box: bounds, ends: type == "Line" ? [startPoint, endPoint].map { $0.applying(place) } : [],
                        strokes: type == "Ink" ? (paths ?? []).map { $0.cgPath.copy(using: &place)! } : [], words: text ? contents ?? "" : "",
                        font: text ? font ?? .systemFont(ofSize: 12) : nil, color: text ? fontColor ?? .black : color, width: border?.lineWidth ?? 1)
        }
        set {
            let old = look
            if old.width != newValue.width {
                let new = PDFBorder()
                border.map { (new.style, new.dashPattern) = ($0.style, $0.dashPattern) }
                new.lineWidth = newValue.width
                border = new
            }
            switch type {
            case "FreeText":
                if old.words != newValue.words { contents = newValue.words }
                (font, fontColor, bounds) = (newValue.font, newValue.color, newValue.box)
            case "Line":
                color = newValue.color
                bounds = lineBox(newValue.ends[0], newValue.ends[1], width: newValue.width)
                startPoint = CGPoint(x: newValue.ends[0].x - bounds.minX, y: newValue.ends[0].y - bounds.minY)
                endPoint = CGPoint(x: newValue.ends[1].x - bounds.minX, y: newValue.ends[1].y - bounds.minY)
            case "Ink" where !newValue.strokes.isEmpty:
                color = newValue.color
                paths?.forEach(remove)
                bounds = newValue.strokes.reduce(CGRect.null) { $0.union($1.boundingBoxOfPath) }.insetBy(dx: -newValue.width, dy: -newValue.width)
                var place = CGAffineTransform(translationX: -bounds.minX, y: -bounds.minY)
                for stroke in newValue.strokes { add(path(stroke.copy(using: &place)!, width: newValue.width)) }
            default:
                (color, bounds) = (newValue.color, newValue.box)
            }
            // PDFKit goes on drawing a mark read from a file as the file does, whatever changes, until that look is taken off
            // it. A stamp has no other, and it fills the box.
            if type != "Stamp" { removeValue(forAnnotationKey: .appearanceDictionary) }
        }
    }
}

/// The path as PDFKit takes an ink annotation's.
private func path(_ line: CGPath, width: CGFloat) -> NSBezierPath {
    let path = NSBezierPath(cgPath: line)
    path.lineWidth = width
    return path
}

/// The user's signature, initials or stamp: strokes drawn on the pad, y up; typed and shown in a script font; or a picture,
/// such as a photo of the company's stamp, kept as a PNG of its ink alone.
enum Signature: Codable, Equatable {
    case drawn([[CGPoint]])
    case typed(String)
    case image(Data)

    /// The signature the sign tool places, the initials for the initial tool, or the stamp for the stamp tool. It's read on
    /// every step of a drag, so the last one decoded is kept for as long as it's the one saved.
    static subscript(tool: Tool) -> Signature? {
        get {
            let data = UserDefaults.standard.data(forKey: tool.rawValue)
            if let read, read.data == data { return read.signature }
            let signature = data.flatMap { try? JSONDecoder().decode(Signature.self, from: $0) }
            read = (data, signature)
            return signature
        }
        set { UserDefaults.standard.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: tool.rawValue) }
    }
    private static var read: (data: Data?, signature: Signature?)?

    /// Its outline, to fill, y up: the strokes in ink, or the name's letters with no line finer than a pen's. A picture has
    /// none.
    var path: CGPath {
        switch self {
        case .image:
            return CGMutablePath()
        case .drawn(let strokes):
            let path = CGMutablePath()
            strokes.forEach { path.addPath(inked($0)) }
            return path
        case .typed(let name):
            let letters = CGMutablePath()
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: name, attributes: [.font: NSFont(name: "SnellRoundhand", size: 100)!]))
            for run in CTLineGetGlyphRuns(line) as! [CTRun] {
                let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont, count = CTRunGetGlyphCount(run)
                var glyphs = [CGGlyph](repeating: 0, count: count), positions = [CGPoint](repeating: .zero, count: count)
                CTRunGetGlyphs(run, CFRange(), &glyphs)
                CTRunGetPositions(run, CFRange(), &positions)
                for (glyph, position) in zip(glyphs, positions) {
                    var at = CGAffineTransform(translationX: position.x, y: position.y)
                    // The script's hairlines are finer than any pen's, and vanish when the name is small. Letter by letter
                    // is seven times quicker than the whole name, which matters while a drag redraws it.
                    CTFontCreatePathForGlyph(font, glyph, &at).map {
                        letters.addPath($0.union($0.copy(strokingWithWidth: 1.5, lineCap: .round, lineJoin: .round, miterLimit: 1)))
                    }
                }
            }
            return letters
        }
    }

    /// Its outline fitted into `rect`, keeping its shape, in the middle.
    func path(in rect: CGRect) -> CGPath {
        let path = path
        guard !path.isEmpty else { return path }   // a name not typed yet, or only spaces: nothing to fit
        let box = path.boundingBoxOfPath, scale = min(rect.width / box.width, rect.height / box.height)
        var fit = CGAffineTransform(translationX: rect.midX - box.width * scale / 2, y: rect.midY - box.height * scale / 2)
            .scaledBy(x: scale, y: scale).translatedBy(x: -box.minX, y: -box.minY)
        return path.copy(using: &fit)!
    }

    /// The signature fitted into `rect`, keeping its shape, in this colour unless it's a picture.
    func annotation(in rect: CGRect, type: PDFAnnotationSubtype = .stamp, color: NSColor = .black) -> PDFAnnotation {
        if case .image(let png) = self, let picture = Self.picture(png) {
            let scale = min(rect.width / CGFloat(picture.width), rect.height / CGFloat(picture.height))
            let size = CGSize(width: CGFloat(picture.width) * scale, height: CGFloat(picture.height) * scale)
            let a = SignatureAnnotation(bounds: CGRect(origin: CGPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2), size: size),
                                        forType: type, withProperties: nil)
            a.picture = picture
            return a
        }
        let path = path(in: rect)
        let a = SignatureAnnotation(bounds: path.boundingBoxOfPath, forType: type, withProperties: nil)
        var origin = CGAffineTransform(translationX: -a.bounds.minX, y: -a.bounds.minY)
        a.outline = path.copy(using: &origin)!
        a.color = color
        return a
    }

    /// The picture in a PNG, decoded now rather than each time it's drawn. Asked for on every step of a drag, so the last
    /// one is kept for its PNG.
    static func picture(_ png: Data) -> CGImage? {
        if let decoded, decoded.png == png { return decoded.picture }
        let now = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        let picture = CGImageSourceCreateWithData(png as CFData, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, now) }
        decoded = (png, picture)
        return picture
    }
    private static var decoded: (png: Data, picture: CGImage?)?

    /// A photo or scan of a signature or stamp on paper, as a PNG of its ink alone: the paper made clear, the ink in its own
    /// colour, turned upright, at most 1,000 pixels a side and cropped to the ink. Nil for a file that isn't a picture, or
    /// a picture with no ink.
    static func lifted(from data: Data) -> Data? {
        let upright = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                       kCGImageSourceThumbnailMaxPixelSize: 1000] as CFDictionary
        let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), let photo = CGImageSourceCreateThumbnailAtIndex(source, 0, upright)
        else { return nil }
        let (width, height) = (photo.width, photo.height), all = CGRect(x: 0, y: 0, width: width, height: height)
        // The photo on white, so a clear background counts as paper.
        guard let read = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: rgb,
                                   bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
              let write = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: rgb,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        read.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        read.fill(all)
        read.draw(photo, in: all)
        write.clear(all)
        let (from, to) = (read.data!.assumingMemoryBound(to: UInt8.self), write.data!.assumingMemoryBound(to: UInt8.self))
        // How dark each pixel is, by the darkest of its red, green and blue. The paper is the level 90% of the pixels are
        // no lighter than, and the ink the level 2% are no lighter than.
        var counts = [Int](repeating: 0, count: 256)
        for y in 0..<height {
            for x in 0..<width { let p = from + y * read.bytesPerRow + x * 4; counts[Int(min(p[0], p[1], p[2]))] += 1 }
        }
        let level = { (share: Double) in Double(counts.indices.first { counts[...$0].reduce(0, +) >= Int(share * Double(width * height)) } ?? 255) }
        let paper = max(level(0.9), 1), ink = level(0.02) / paper
        // Clear within 15% of the paper; solid 60% of the way to the ink, or darker; partly clear between.
        let clear = 0.15, solid = max(clear + 0.1, 0.6 * (1 - ink))
        var inked = (minX: width, minY: height, maxX: -1, maxY: -1)
        for y in 0..<height {
            for x in 0..<width {
                let p = from + y * read.bytesPerRow + x * 4, q = to + y * write.bytesPerRow + x * 4
                let r = min(Double(p[0]) / paper, 1), g = min(Double(p[1]) / paper, 1), b = min(Double(p[2]) / paper, 1)
                let alpha = min(max((1 - min(r, g, b) - clear) / (solid - clear), 0), 1)
                guard alpha > 0 else { continue }
                // Premultiplied by the ink's share, with the white it lets through taken out.
                let channel = { (c: Double) in UInt8(min(max(c - 1 + alpha, 0), alpha) * 255) }
                (q[0], q[1], q[2], q[3]) = (channel(r), channel(g), channel(b), UInt8(alpha * 255))
                if alpha >= 0.5 { inked = (min(inked.minX, x), min(inked.minY, y), max(inked.maxX, x), max(inked.maxY, y)) }
            }
        }
        let crop = CGRect(x: inked.minX - 2, y: inked.minY - 2, width: inked.maxX - inked.minX + 5, height: inked.maxY - inked.minY + 5)
        let png = NSMutableData()
        guard inked.maxX >= 0, let cropped = write.makeImage()?.cropping(to: crop.intersection(all)),
              let file = CGImageDestinationCreateWithData(png as CFMutableData, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(file, cropped, nil)
        return CGImageDestinationFinalize(file) ? png as Data : nil
    }
}

/// A placed signature: its outline, filled in its colour, or its picture, filling the bounds. PDFKit writes this drawing
/// into the file as the annotation's appearance, so it is the same picture at any size and zoom, here and in other apps.
final class SignatureAnnotation: PDFAnnotation {
    var outline: CGPath = CGMutablePath()
    var picture: CGImage?

    override func draw(with box: PDFDisplayBox, in context: CGContext) {
        context.saveGState()
        if let picture {
            context.interpolationQuality = .high
            context.draw(picture, in: bounds)
        } else if case let box = outline.boundingBoxOfPath, !box.isEmpty {
            context.translateBy(x: bounds.minX, y: bounds.minY)
            context.scaleBy(x: bounds.width / box.width, y: bounds.height / box.height)
            context.translateBy(x: -box.minX, y: -box.minY)
            context.addPath(outline)
            context.setFillColor(color.cgColor)
            context.fillPath()
        }
        context.restoreGState()
    }

    /// PDFKit copies a page's annotations this way, for Extract and Split, and would leave the outline and picture behind.
    override func copy(with zone: NSZone? = nil) -> Any {
        let copy = super.copy(with: zone) as! SignatureAnnotation
        copy.outline = outline
        copy.picture = picture
        return copy
    }
}

/// A stroke of the pen as ink, an outline to fill: smoothed into curves between the midpoints of its points, and thinner
/// where the pen moved faster. The points come at a steady rate, so the gap between two is the speed.
private func inked(_ stroke: [CGPoint]) -> CGPath {
    var points: [SIMD3<Double>] = []   // x, y and the speed there, then the width
    for p in stroke where points.last.map({ hypot(p.x - $0.x, p.y - $0.y) >= 1 }) ?? true {
        let gap = points.last.map { hypot(p.x - $0.x, p.y - $0.y) } ?? 0, speed = 0.7 * gap + 0.3 * (points.last?.z ?? 0)
        points.append(SIMD3(p.x, p.y, speed))
    }
    points = points.map { SIMD3($0.x, $0.y, max(3.5 / (1 + $0.z / 10), 1)) }
    guard points.count > 1 else {
        return CGPath(ellipseIn: CGRect(x: stroke[0].x - 1.75, y: stroke[0].y - 1.75, width: 3.5, height: 3.5), transform: nil)
    }
    // Each point is the control of a quadratic curve from the midpoint before it to the one after; the ends are the ends.
    let ends = [points[0]] + zip(points, points.dropFirst()).map { ($0 + $1) / 2 } + [points[points.count - 1]]
    var samples = [points[0]]
    for (i, c) in points.enumerated() {
        let a = ends[i], b = ends[i + 1], steps = max(1, Int((hypot(c.x - a.x, c.y - a.y) + hypot(b.x - c.x, b.y - c.y)) / 4))
        for step in 1...steps {
            let t = Double(step) / Double(steps)
            samples.append((1 - t) * (1 - t) * a + 2 * (1 - t) * t * c + t * t * b)
        }
    }
    // Half the width out to the left of each sample, round the end, back along the right and round the start.
    let normals = samples.indices.map { i in
        let d = samples[min(i + 1, samples.count - 1)] - samples[max(i - 1, 0)]
        return atan2(d.y, d.x) + .pi / 2
    }
    let edge = { (i: Int, angle: Double) in
        CGPoint(x: samples[i].x + samples[i].z / 2 * cos(angle), y: samples[i].y + samples[i].z / 2 * sin(angle))
    }
    let last = samples.count - 1, cap = (1..<8).map { Double.pi * Double($0) / 8 }
    let outline = samples.indices.map { edge($0, normals[$0]) } + cap.map { edge(last, normals[last] - $0) }
        + samples.indices.reversed().map { edge($0, normals[$0] + .pi) } + cap.map { edge(0, normals[0] + .pi - $0) }
    // Through the midpoints of the outline too, so it stays a curve however far it is zoomed.
    let path = CGMutablePath(), mid = { (i: Int) in
        let a = outline[i], b = outline[(i + 1) % outline.count]
        return CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
    }
    path.move(to: mid(outline.count - 1))
    for i in outline.indices { path.addQuadCurve(to: mid(i), control: outline[i]) }
    path.closeSubpath()
    return path
}

extension PDFPage {
    /// Takes the annotation off the page. iOS's PDFKit leaves a stamp's picture on the screen once it's off, unless it was
    /// hidden as it went; it's shown again after, for when it comes back.
    func drop(_ a: PDFAnnotation) {
        let shown = a.shouldDisplay
        a.shouldDisplay = false
        removeAnnotation(a)
        a.shouldDisplay = shown
    }
}

extension FolioDocument {
    func add(_ a: PDFAnnotation, to page: PDFPage, name: String) {
        change(name, quick: a.savesQuickly, do: { page.addAnnotation(a) }, undo: { page.drop(a) })
    }

    func remove(_ a: PDFAnnotation) {
        guard let page = a.page else { return }
        change("Delete", quick: a.savesQuickly, do: { page.drop(a) }, undo: { page.addAnnotation(a) })
    }

    func set<V>(_ key: ReferenceWritableKeyPath<PDFAnnotation, V>, of a: PDFAnnotation, to value: V, name: String) {
        let old = a[keyPath: key]
        change(name, quick: a.savesQuickly, do: { a[keyPath: key] = value }, undo: { a[keyPath: key] = old })
    }

    func set(_ look: Look, of a: PDFAnnotation, name: String) {
        let old = a.look
        change(name, quick: a.savesQuickly, do: { a.look = look }, undo: { a.look = old })
    }

    /// Puts the text box in `font`, grown to hold its words in it.
    func setFont(_ font: NSFont, of box: PDFAnnotation) {
        var look = box.look
        (look.font, look.box) = (font, fit(look.box, around: look.words, in: font))
        set(look, of: box, name: "Change Font")
    }

    /// Copies of the mark on every other page, at the same place on each, as one change: initials on each page of a
    /// contract, or a stamp. On a page of another size the copy keeps its size, and its middle sits as far across and up
    /// the page as the mark's does on its own. It returns how many pages got one.
    /// shortcut: a page turned another way than the mark's gets its copy unturned. Turn the copies with their pages if
    /// files that mix upright and turned pages ever need it.
    @discardableResult
    func addToEveryPage(_ mark: PDFAnnotation) -> Int {
        guard let home = mark.page, pdf.pageCount > 1 else { return 0 }
        let from = home.bounds(for: .cropBox), size = mark.bounds.size
        let copies = pages.filter { $0 != home }.map { page in
            let to = page.bounds(for: .cropBox), copy = mark.copy() as! PDFAnnotation
            let middle = CGPoint(x: to.minX + (mark.bounds.midX - from.minX) / from.width * to.width,
                                 y: to.minY + (mark.bounds.midY - from.minY) / from.height * to.height)
            copy.bounds = CGRect(origin: CGPoint(x: middle.x - size.width / 2, y: middle.y - size.height / 2), size: size)
            return (page: page, mark: copy)
        }
        change("Add to Every Page", do: { copies.forEach { $0.page.addAnnotation($0.mark) } }, undo: { copies.forEach { $0.page.drop($0.mark) } })
        return copies.count
    }

    /// Every comment, page by page.
    var comments: [(page: PDFPage, annotation: PDFAnnotation)] {
        pages.flatMap { page in page.annotations.filter(\.isComment).map { (page, $0) } }
    }

    var hasRedactions: Bool { pages.contains { $0.annotations.contains(where: \.isRedaction) } }
}
