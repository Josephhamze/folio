import ImageIO
import PDFKit
import Vision
#if os(macOS)
import Quartz
#endif

/// The page's own drawing, without its annotations, on white at `dpi`, as the file has it: the whole media box, unturned,
/// with the areas `blacked`, in page space, filled black. A page so big it would pass 4,000 pixels a side gets fewer dots,
/// to fit a phone's memory.
func render(_ page: PDFPage, dpi: CGFloat, blacking blacked: [CGRect] = []) -> CGImage? {
    let box = page.bounds(for: .mediaBox), scale = min(dpi / 72, 4000 / max(box.width, box.height, 1))
    guard let context = CGContext(data: nil, width: Int(box.width * scale), height: Int(box.height * scale), bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
    context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: context.width, height: context.height))
    context.scaleBy(x: scale, y: scale)
    context.translateBy(x: -box.minX, y: -box.minY)
    drawContent(of: page, in: context)
    context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
    context.fill(blacked)
    return context.makeImage()
}

/// Draws the page's own content, not its annotations, unturned, in the page's space.
private func drawContent(of page: PDFPage, in context: CGContext) {
    if let ref = page.pageRef { return context.drawPDFPage(ref) }
    // A page made in memory, such as one from a picture, has no page of a file to draw, and PDFKit draws it turned.
    let (shown, turn) = (page.displaysAnnotations, page.rotation)
    (page.displaysAnnotations, page.rotation) = (false, 0)
    page.draw(with: .mediaBox, to: context)
    (page.displaysAnnotations, page.rotation) = (shown, turn)
}

/// The lines of text Vision reads in the picture, each with its box as a share of the picture, from the bottom left. It
/// finds the language itself, among those it reads, which include English, French and Chinese.
func recognize(_ image: CGImage) async throws -> [(text: String, box: CGRect)] {
    var request = RecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.automaticallyDetectsLanguage = true
    return try await request.perform(on: image).compactMap { line in line.topCandidates(1).first.map { (text: $0.string, box: line.boundingBox.cgRect) } }
}

/// The page drawn again, or `picture` in its place, filling its media box, with these lines of text under it, invisible,
/// each fitted to its box, so the words can be found, selected and copied where they show. The new page keeps the page's
/// turn, crop box and annotations, but popups.
func rebuilt(_ page: PDFPage, text: [(text: String, box: CGRect)], over picture: CGImage? = nil) -> PDFPage? {
    var media = page.bounds(for: .mediaBox)
    let data = NSMutableData()
    guard let consumer = CGDataConsumer(data: data as CFMutableData), let context = CGContext(consumer: consumer, mediaBox: &media, nil) else { return nil }
    context.beginPDFPage(nil)
    if let picture { context.draw(picture, in: media) } else { drawContent(of: page, in: context) }
    context.setTextDrawingMode(.invisible)
    for (words, share) in text {
        let box = CGRect(x: media.minX + share.minX * media.width, y: media.minY + share.minY * media.height,
                         width: share.width * media.width, height: share.height * media.height)
        // Helvetica, or for other scripts the font Core Text finds, at the line's height and stretched to its width, on
        // a baseline above the descenders.
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: words, attributes: [.font: CTFontCreateWithName("Helvetica" as CFString, box.height * 0.8, nil)]))
        let width = CTLineGetTypographicBounds(line, nil, nil, nil)
        guard width > 0 else { continue }
        // Stretched by the context, not the text matrix, which Core Text sets for itself as it draws.
        context.saveGState()
        context.translateBy(x: box.minX, y: box.minY + box.height * 0.2)
        context.scaleBy(x: box.width / width, y: 1)
        context.textPosition = .zero
        CTLineDraw(line, context)
        context.restoreGState()
    }
    context.endPDFPage()
    context.closePDF()
    // Not a copy: on iOS and macOS 26, a copy draws nothing once the document it was made from is gone.
    guard let new = PDFDocument(data: data as Data)?.page(at: 0) else { return nil }
    new.rotation = page.rotation
    new.setBounds(page.bounds(for: .cropBox), for: .cropBox)
    for a in page.annotations where a.type != "Popup" { new.addAnnotation(a.copy() as! PDFAnnotation) }
    return new
}

extension PDFPage {
    /// Whether the page has no text to find, as a scan has none until its words are read.
    var hasNoText: Bool { (string ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// Its text as `rebuilt` takes it, to put it back where it is, in lines parted at a gap wide enough to be between a table's
    /// columns, or nil when a word has no place.
    var lines: [(text: String, box: CGRect)]? {
        let string = string ?? "", media = bounds(for: .mediaBox)
        var lines: [(text: String, box: CGRect)] = []
        for word in string.matches(of: #/\S+/#) {
            guard let box = selection(for: NSRange(word.range, in: string))?.bounds(for: self), !box.isEmpty else { return nil }
            if let line = lines.last, abs(line.box.midY - box.midY) < box.height / 2, abs(box.minX - line.box.maxX) < box.height {
                lines[lines.count - 1] = ("\(line.text) \(word.output)", line.box.union(box))
            } else {
                lines.append((String(word.output), box))
            }
        }
        // A word's box is its font's height, which `rebuilt` makes four fifths of the box it's given.
        return lines.map { ($0.text, CGRect(x: ($0.box.minX - media.minX) / media.width, y: ($0.box.minY - media.minY) / media.height,
                                            width: $0.box.width / media.width, height: $0.box.height * 1.25 / media.height)) }
    }
}

/// The page as it shows, its crop, turn and marks included, on white at `dpi`.
func shown(_ page: PDFPage, dpi: CGFloat) -> CGImage? {
    let box = page.bounds(for: .cropBox), scale = dpi / 72, turned = page.rotation % 180 != 0
    let width = Int((turned ? box.height : box.width) * scale), height = Int((turned ? box.width : box.height) * scale)
    guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
    context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    context.scaleBy(x: scale, y: scale)
    page.draw(with: .cropBox, to: context)   // turned and cropped as it shows
    return context.makeImage()
}

/// The page as it shows, as a JPEG at `dpi`: to send in a chat app, where a picture shows at once and a PDF is a file to
/// download.
func picture(of page: PDFPage, dpi: CGFloat = 144) -> Data? { shown(page, dpi: dpi).flatMap { jpeg($0) } }

/// The picture as a JPEG, unless told otherwise at a quality that keeps text sharp.
func jpeg(_ image: CGImage, quality: Double = 0.85) -> Data? {
    let data = NSMutableData()
    guard let file = CGImageDestinationCreateWithData(data, "public.jpeg" as CFString, 1, nil) else { return nil }
    CGImageDestinationAddImage(file, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    return CGImageDestinationFinalize(file) ? data as Data : nil
}

/// The picture kept as a JPEG, which a PDF holds as it is: a page-sized picture kept as drawn would weigh megabytes.
func asJPEG(_ image: CGImage) -> CGImage? { jpeg(image).flatMap(picture) }

/// The picture this JPEG holds, kept as it is.
private func picture(from jpeg: Data) -> CGImage? {
    CGDataProvider(data: jpeg as CFData).flatMap { CGImage(jpegDataProviderSource: $0, decode: nil, shouldInterpolate: true, intent: .defaultIntent) }
}

/// The document in this data, unlocked with its password if it has one.
private func opened(_ data: Data, _ password: String?) -> PDFDocument? {
    PDFDocument(data: data).flatMap { !$0.isLocked || password.map($0.unlock(withPassword:)) == true ? $0 : nil }
}

extension FolioDocument {
    /// Reads the words on each page that has no text, such as a scan, and puts them under the page as invisible text, as one
    /// change. `progress` hears as each page begins: how many are done, of how many. It returns how many pages it read, of
    /// how many had no text.
    @MainActor func recognizeText(progress: (Int, Int) -> Void) async -> (read: Int, of: Int) {
        let scans = pages.filter(\.hasNoText), new = await Self.recognized(scans, progress: progress)
        if !new.isEmpty { setPages(pages.map { new[$0] ?? $0 }, name: "Recognize Text", replacing: new) }
        return (new.count, scans.count)
    }

    /// Reads the words on each of these pages, and gives each it reads any on with the page that has them under it, as
    /// invisible text. `progress` hears as each page begins: how many are done, of how many.
    @MainActor static func recognized(_ pages: [PDFPage], progress: (Int, Int) -> Void) async -> [PDFPage: PDFPage] {
        var found: [(page: PDFPage, text: [(text: String, box: CGRect)])] = []
        for (done, page) in pages.enumerated() {
            progress(done, pages.count)
            guard let image = render(page, dpi: 300), let text = try? await recognize(image), !text.isEmpty else { continue }
            found.append((page, text))
        }
        // Rebuilt only now, so each keeps its page's marks as they are at the end.
        return Dictionary(uniqueKeysWithValues: found.compactMap { page, text in rebuilt(page, text: text).map { (page, $0) } })
    }

    /// Burns in the redaction marks, as one change. Each page with marks becomes a picture of itself at 300 dpi with the
    /// marked areas black, so what was under them is gone from the file. It gets back the words read from the picture, so
    /// the rest can still be found, and its marks but those that overlap a redaction, which could tell what it hid. It
    /// returns how many pages it redacted, or nil, having changed nothing, when a page couldn't be, or the document changed
    /// meanwhile: a mark moved would leave black where it was, and the words where it is.
    @MainActor func applyRedactions() async -> Int? {
        let start = revision
        var new: [PDFPage: PDFPage] = [:]
        for page in pages {
            let marks = page.annotations.filter(\.isRedaction).map(\.bounds)
            guard !marks.isEmpty else { continue }
            guard let image = render(page, dpi: 300, blacking: marks), let picture = asJPEG(image),
                  let redacted = rebuilt(page, text: (try? await recognize(image)) ?? [], over: picture) else { return nil }
            for a in redacted.annotations where a.isRedaction || marks.contains(where: a.bounds.intersects) { redacted.removeAnnotation(a) }
            new[page] = redacted
        }
        guard revision == start else { return nil }
        if !new.isEmpty { setPages(pages.map { new[$0] ?? $0 }, name: "Apply Redactions", replacing: new) }
        return new.count
    }

    /// Makes the marks, and the form fields as filled, part of the pages they're on, as one change, so none can be moved or
    /// taken off. It works on a copy, away from the window, and returns whether it did: it changes nothing when the copy
    /// can't be made, or the document changed meanwhile.
    @MainActor func flatten() async -> Bool {
        guard let before = pdf.dataRepresentation() else { return false }
        let password = password, start = revision
        let flat = await Task.detached { () -> PDFDocument? in
            guard let copy = opened(before, password) else { return nil }
            for page in (0..<copy.pageCount).compactMap(copy.page) {
                for a in page.annotations where !a.flattens { page.removeAnnotation(a) }
            }
            return copy.dataRepresentation(options: [PDFDocumentWriteOption.burnInAnnotationsOption: true]).flatMap { opened($0, password) }
        }.value
        let old = pages
        guard revision == start, let flat, flat.pageCount == old.count else { return false }
        var new: [PDFPage: PDFPage] = [:]
        for (page, after) in zip(old, (0..<flat.pageCount).compactMap(flat.page)) where page.annotations.contains(where: \.flattens) {
            for a in page.annotations where !a.flattens && a.type != "Popup" { after.addAnnotation(a.copy() as! PDFAnnotation) }
            new[page] = after
        }
        setPages(old.map { new[$0] ?? $0 }, name: "Flatten Marks", replacing: new)
        return true
    }

    /// Rewrites the document smaller, and keeps the result as one change when it is. It works on a copy, away from the window,
    /// and returns the sizes before and after, or nil when it changed nothing. A change made meanwhile, such as an undo, would
    /// be lost to the copy, so then it changes nothing either.
    @MainActor func reduceFileSize() async -> (before: Int, after: Int)? {
        guard let before = pdf.dataRepresentation() else { return nil }
        let password = password, encrypted = pdf.isEncrypted, start = revision
        let after = await Task.detached { opened(before, password).flatMap(reduced) }.value
        // Never at the cost of the file's password, marks or bookmarks: each page's marks, and the bookmarks, are counted as
        // PDFKit reads them back, from the file as it was and as it is now.
        let held = { (pdf: PDFDocument) in (0..<pdf.pageCount).map { pdf.page(at: $0)?.annotations.count ?? 0 } + [pdf.outlineRoot?.numberOfChildren ?? -1] }
        guard revision == start, let after, after.count < before.count, let smaller = opened(after, password), smaller.isEncrypted == encrypted,
              let original = opened(before, password), held(smaller) == held(original) else { return nil }
        let old = pdf
        change("Reduce File Size", do: { self.pdf = smaller }, undo: { self.pdf = old })
        return (before.count, after.count)
    }
}

#if os(macOS)
/// The document through macOS's Reduce File Size filter, which keeps pictures as JPEG at 144 dpi. A file of text and lines
/// can grow. (PDFKit's own write options for pictures shrink only those it made from photos, not those of a file it read.)
private func reduced(_ copy: PDFDocument) -> Data? {
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).pdf")
    defer { try? FileManager.default.removeItem(at: file) }
    let filter: QuartzFilter? = QuartzFilter(url: URL(fileURLWithPath: "/System/Library/Filters/Reduce File Size.qfilter"))
    guard let filter, copy.write(to: file, withOptions: [PDFDocumentWriteOption(rawValue: "QuartzFilter"): filter]) else { return nil }
    return try? Data(contentsOf: file)
}
#else
/// The document with each page that is only pictures, as a scan is, kept as one JPEG at 150 dpi, its words under it, where
/// that takes less than three quarters of the space, or nil with no such page. iOS has no filter as the Mac does.
private func reduced(_ copy: PDFDocument) -> Data? {
    let doc = FolioDocument(pdf: copy)
    var new: [PDFPage: PDFPage] = [:]
    for page in doc.pages {
        autoreleasepool {
            guard let bytes = page.pageRef.flatMap(pictureBytes), let small = render(page, dpi: 150).flatMap({ jpeg($0, quality: 0.6) }),
                  small.count < bytes * 3 / 4, let picture = picture(from: small), let lines = page.lines else { return }
            new[page] = rebuilt(page, text: lines, over: picture)
        }
    }
    guard !new.isEmpty else { return nil }
    doc.setPages(doc.pages.map { new[$0] ?? $0 }, name: "Reduce File Size", replacing: new)
    return copy.dataRepresentation()
}
#endif

/// How many bytes the page's pictures take in its file, or nil when it shows anything else, such as words, but for the
/// invisible ones under a scan, or lines.
func pictureBytes(of page: CGPDFPage) -> Int? {
    let seen = Seen()
    seen.read(CGPDFContentStreamCreateWithPage(page))
    return seen.more || seen.bytes == 0 ? nil : seen.bytes
}

/// What a page's drawing shows, as it's read.
private final class Seen {
    var bytes = 0, more = false
    /// Whether words show, now and in each state the drawing goes back to.
    var hidden = [false]
    /// How many drawings deep it is, one inside another. A broken file's could be inside itself.
    var depth = 0

    func read(_ content: CGPDFContentStreamRef) {
        guard depth < 10 else { return more = true }
        depth += 1
        let scanner = CGPDFScannerCreate(content, Self.operators, Unmanaged.passUnretained(self).toOpaque())
        if !CGPDFScannerScan(scanner) { more = true }
        CGPDFScannerRelease(scanner)
        CGPDFContentStreamRelease(content)
        depth -= 1
    }

    static let operators: CGPDFOperatorTableRef = {
        let table = CGPDFOperatorTableCreate()!
        for shows in ["S", "s", "f", "F", "f*", "B", "B*", "b", "b*", "sh", "EI"] {   // lines, areas, shadings and pictures written in the drawing
            CGPDFOperatorTableSetCallback(table, shows) { _, seen in Seen.at(seen).more = true }
        }
        for words in ["Tj", "TJ", "'", "\""] {
            CGPDFOperatorTableSetCallback(table, words) { _, seen in if Seen.at(seen).hidden.last == false { Seen.at(seen).more = true } }
        }
        CGPDFOperatorTableSetCallback(table, "Tr") { scanner, seen in
            var mode = 0
            if CGPDFScannerPopInteger(scanner, &mode) { Seen.at(seen).hidden[Seen.at(seen).hidden.count - 1] = mode == 3 || mode == 7 }
        }
        CGPDFOperatorTableSetCallback(table, "q") { _, seen in Seen.at(seen).hidden.append(Seen.at(seen).hidden.last!) }
        CGPDFOperatorTableSetCallback(table, "Q") { _, seen in if Seen.at(seen).hidden.count > 1 { Seen.at(seen).hidden.removeLast() } }
        CGPDFOperatorTableSetCallback(table, "Do") { scanner, seen in
            let content = CGPDFScannerGetContentStream(scanner)
            var name: UnsafePointer<CChar>?, stream: CGPDFStreamRef?, kind: UnsafePointer<CChar>?, length = 0
            guard CGPDFScannerPopName(scanner, &name), let name, let object = CGPDFContentStreamGetResource(content, "XObject", name),
                  CGPDFObjectGetValue(object, .stream, &stream), let stream, let about = CGPDFStreamGetDictionary(stream),
                  CGPDFDictionaryGetName(about, "Subtype", &kind), let kind else { return Seen.at(seen).more = true }
            if String(cString: kind) == "Image" {
                if CGPDFDictionaryGetInteger(about, "Length", &length) { Seen.at(seen).bytes += length }
            } else {
                var resources: CGPDFDictionaryRef?
                CGPDFDictionaryGetDictionary(about, "Resources", &resources)
                // One without its own finds what it draws with in what it's in.
                Seen.at(seen).read(CGPDFContentStreamCreateWithStream(stream, resources ?? about, content))
            }
        }
        return table
    }()

    private static func at(_ info: UnsafeMutableRawPointer?) -> Seen { Unmanaged<Seen>.fromOpaque(info!).takeUnretainedValue() }
}
