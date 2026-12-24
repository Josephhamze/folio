import ImageIO
import PDFKit
import UIKit
import XCTest
@testable import Folio

/// Letter pages holding these lines in Georgia 18, 72 points from the left and 25 apart from 60 below the top.
private func makePDF(_ pages: [[String]]) -> PDFDocument {
    PDFDocument(data: UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792)).pdfData { context in
        for lines in pages {
            context.beginPage()
            for (row, line) in lines.enumerated() {
                line.draw(at: CGPoint(x: 72, y: 60 + CGFloat(row) * 25), withAttributes: [.font: UIFont(name: "Georgia", size: 18)!])
            }
        }
    })!
}

private func act(_ undo: UndoManager, _ change: () -> Void) {
    undo.beginUndoGrouping()
    change()
    undo.endUndoGrouping()
}

/// A one-finger drag between view points, as the pan reports it.
private func drag(_ canvas: Canvas, _ from: CGPoint, _ to: CGPoint) {
    canvas.panned(.began, at: from)
    canvas.panned(.changed, at: to)
    canvas.panned(.ended, at: to)
}

/// The view points just inside the ends of a page's line.
private func ends(ofLine row: Int, on page: PDFPage, in canvas: Canvas) -> (start: CGPoint, end: CGPoint) {
    let line = page.selection(for: page.bounds(for: .mediaBox))!.selectionsByLine()[row].bounds(for: page)
    return (canvas.convert(CGPoint(x: line.minX + 1, y: line.midY), from: page), canvas.convert(CGPoint(x: line.maxX - 1, y: line.midY), from: page))
}

/// The share of the picture's pixels in `rect`, a box of pixels from its top left, that are dark.
private func darkShare(of image: CGImage, in rect: CGRect) -> Double {
    let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    let pixels = context.data!.bindMemory(to: UInt8.self, capacity: image.width * image.height * 4)
    var dark = 0
    for y in Int(rect.minY)..<Int(rect.maxY) {
        for x in Int(rect.minX)..<Int(rect.maxX) where pixels[(y * image.width + x) * 4] < 128 { dark += 1 }
    }
    return Double(dark) / Double(rect.width * rect.height)
}

/// How many marks show once PDFKit has drawn: it draws each in a layer of its own.
private func shownMarks(_ canvas: Canvas) -> Int {
    RunLoop.main.run(until: Date() + 0.3)
    var count = 0
    func walk(_ layer: CALayer) {
        if NSStringFromClass(type(of: layer)) == "PDFPageLayerAnnotationEffect", !layer.isHidden { count += 1 }
        layer.sublayers?.forEach(walk)
    }
    walk(canvas.layer)
    return count
}

final class TouchTests: XCTestCase {
    /// The page view lays its pages out only in a window, kept for the test.
    private var window: UIWindow?

    /// A viewer of `pdf` with its page view in a phone-sized window, and an undo manager that groups only when told.
    private func host(_ pdf: PDFDocument) -> (Viewer, UndoManager) {
        let viewer = Viewer(doc: FolioDocument(pdf: pdf)), undo = UndoManager()
        undo.groupsByEvent = false
        viewer.doc.undo = undo
        let window = UIWindow(windowScene: UIApplication.shared.connectedScenes.first as! UIWindowScene)
        window.frame = CGRect(x: 0, y: 0, width: 390, height: 700)
        viewer.canvas.frame = window.bounds
        window.addSubview(viewer.canvas)
        window.isHidden = false
        viewer.showPages()
        viewer.canvas.layoutIfNeeded()
        self.window = window
        return (viewer, undo)
    }

    func testAppLaunchesWithAPageView() {
        XCTAssertNotNil(host(FolioDocument().pdf).0.canvas.document)
    }

    /// The app carries Folio's French and Chinese, and the camera's reason in both.
    func testAppSpeaksFrenchAndChinese() throws {
        for (language, organize, camera) in [("fr", "Organiser les pages", "Folio numérise"), ("zh-Hans", "整理页面", "Folio 使用相机")] {
            let bundle = try XCTUnwrap(Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)))
            XCTAssertEqual(bundle.localizedString(forKey: "Organize Pages", value: nil, table: nil), organize)
            XCTAssertTrue(bundle.localizedString(forKey: "NSCameraUsageDescription", value: nil, table: "InfoPlist").hasPrefix(camera))
        }
    }

    /// A phone's photo, kept on its side with a note to turn it, goes on its page as it's seen: here red over blue.
    func testPhotoGoesOnItsPageUpright() throws {
        // Kept 1600 by 800, bigger than a page, red left and blue right, with the note an iPhone puts on a photo taken upright:
        // turn it right. A picture smaller than a page sits in its middle, as it is.
        let kept = CGContext(data: nil, width: 1600, height: 800, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                             bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        kept.setFillColor(UIColor.red.cgColor)
        kept.fill(CGRect(x: 0, y: 0, width: 800, height: 800))
        kept.setFillColor(UIColor.blue.cgColor)
        kept.fill(CGRect(x: 800, y: 0, width: 800, height: 800))
        let photo = NSMutableData(), file = CGImageDestinationCreateWithData(photo, "public.jpeg" as CFString, 1, nil)!
        CGImageDestinationAddImage(file, kept.makeImage()!, [kCGImagePropertyOrientation: 6] as CFDictionary)
        CGImageDestinationFinalize(file)

        let page = try XCTUnwrap(FolioDocument.pages(from: photo as Data, isPDF: false).first)
        let box = page.bounds(for: .mediaBox)
        XCTAssertLessThan(box.width, box.height)
        let seen = try XCTUnwrap(page.thumbnail(of: CGSize(width: box.width / 10, height: box.height / 10), for: .mediaBox).cgImage)
        let (width, height) = (seen.width, seen.height)
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(seen, in: CGRect(x: 0, y: 0, width: width, height: height))
        // Row by row from the top: red and blue down the middle of the page, a third of the way down, and two thirds.
        let pixels = UnsafeBufferPointer(start: context.data!.assumingMemoryBound(to: UInt8.self), count: width * height * 4)
        let colour = { (down: Double) in (red: pixels[(Int(Double(height) * down) * width + width / 2) * 4],
                                          blue: pixels[(Int(Double(height) * down) * width + width / 2) * 4 + 2]) }
        XCTAssertGreaterThan(colour(1 / 3).red, colour(1 / 3).blue)
        XCTAssertGreaterThan(colour(2 / 3).blue, colour(2 / 3).red)
    }

    func testDragAcrossTextHighlightsIt() {
        let (viewer, undo) = host(makePDF([["Highlight this line"]]))
        let canvas = viewer.canvas, page = viewer.doc.pages[0], line = ends(ofLine: 0, on: page, in: canvas)
        viewer.tool = .highlight
        act(undo) { drag(canvas, line.start, line.end) }
        XCTAssertEqual(page.annotations.map(\.type), ["Highlight"])
        XCTAssertEqual(undo.undoActionName, "Highlight")
    }

    func testHighlightAcrossAPageBreakMarksBothPages() {
        let (viewer, undo) = host(makePDF([["First page", "Its last line"], ["Second page"]]))
        let canvas = viewer.canvas, pages = viewer.doc.pages
        viewer.tool = .highlight
        act(undo) { drag(canvas, ends(ofLine: 1, on: pages[0], in: canvas).start, ends(ofLine: 0, on: pages[1], in: canvas).end) }
        let highlights = { pages.map { $0.annotations.filter { $0.type == "Highlight" }.count } }
        XCTAssertEqual(highlights(), [1, 1])
        undo.undo()
        XCTAssertEqual(highlights(), [0, 0])
    }

    func testDragDrawsAShapeAsOneStep() {
        let (viewer, undo) = host(makePDF([["Hi"]]))
        let canvas = viewer.canvas, page = viewer.doc.pages[0]
        viewer.tool = .oval
        act(undo) { drag(canvas, canvas.convert(CGPoint(x: 100, y: 300), from: page), canvas.convert(CGPoint(x: 200, y: 360), from: page)) }
        XCTAssertEqual(page.annotations.map(\.type), ["Circle"])
        XCTAssertEqual(undo.undoActionName, "Add Shape")
    }

    func testTapAddsANoteWhereTapped() throws {
        let (viewer, _) = host(makePDF([["Hi"]]))
        let canvas = viewer.canvas, page = viewer.doc.pages[0]
        canvas.scaleFactor = 2
        canvas.go(to: CGRect(x: 150, y: 450, width: 100, height: 100), on: page)
        viewer.tool = .note
        canvas.tapped(at: canvas.convert(CGPoint(x: 200, y: 500), from: page))
        let note = try XCTUnwrap(page.annotations.first)
        XCTAssertEqual(note.type, "Text")
        XCTAssertEqual(note.bounds.midX, 200, accuracy: 0.5)
        XCTAssertEqual(note.bounds.midY, 500, accuracy: 0.5)
        XCTAssertTrue(viewer.showsPanes)
        XCTAssertEqual(viewer.tool, .select)
        XCTAssertTrue(canvas.selected === note)
    }

    func testTextBoxJoinsOnlyWithWords() throws {
        let (viewer, undo) = host(makePDF([["Name:"]]))
        let canvas = viewer.canvas, page = viewer.doc.pages[0], point = canvas.convert(CGPoint(x: 300, y: 600), from: page)
        viewer.tool = .text
        canvas.tapped(at: point)
        try XCTUnwrap(canvas.editor).field.string = ""
        act(undo) { viewer.settle() }
        XCTAssertEqual(page.annotations.count, 0)
        viewer.tool = .text
        canvas.tapped(at: point)
        try XCTUnwrap(canvas.editor).field.string = "Jo"
        act(undo) { viewer.settle() }
        XCTAssertEqual(page.annotations.map(\.contents), ["Jo"])
        XCTAssertEqual(undo.undoActionName, "Add Text")
    }

    /// Return starts a line, and the words take the room their box will have as they're typed.
    func testReturnStartsALine() throws {
        let (viewer, undo) = host(makePDF([["Name:"]]))
        let canvas = viewer.canvas, page = viewer.doc.pages[0]
        viewer.tool = .text
        canvas.tapped(at: canvas.convert(CGPoint(x: 300, y: 600), from: page))
        let field = try XCTUnwrap(canvas.editor).field
        for typed in ["One", "\n", "Two"] { field.insertText(typed) }
        XCTAssertEqual(field.string, "One\nTwo")
        let shown = field.convert(field.bounds, to: canvas)
        act(undo) { viewer.settle() }
        XCTAssertEqual(page.annotations.map(\.contents), ["One\nTwo"])
        let placed = canvas.convert(page.annotations[0].bounds, from: page)
        for (a, b) in [(shown.minX, placed.minX), (shown.minY, placed.minY), (shown.width, placed.width), (shown.height, placed.height)] { XCTAssertEqual(a, b, accuracy: 0.5) }
        XCTAssertEqual(page.annotations[0].bounds.height, 2 * 21 + 5, accuracy: 0.01)
    }

    /// Every line of a text box shows in the saved file, whatever its letters: more room would show no more.
    func testEveryLineShows() throws {
        let sentence = "A line that goes on to the page's edge and then below, with a word or two to spare, gjpq, and on again until it has to go on once more below that, gjpq."
        for (name, size) in [("Georgia", 18), ("Helvetica", 12), ("Menlo-Regular", 10), ("TimesNewRomanPSMT", 11), ("PingFangSC-Regular", 14), ("Arial-BoldMT", 30)] as [(String, CGFloat)] {
            for words in ["Hxgj\n\n中文gj\nÇgj", "gj\ngj\ngj\ngj\ngj\ngj\ngj", sentence, sentence + "中文字也要换行，" + sentence] {
                let drawn = try [0, 60].map { spare -> Data? in
                    let doc = FolioDocument(pdf: makePDF([[]])), box = textBox(at: CGPoint(x: 100, y: 700), on: doc.pages[0])
                    doc.pages[0].addAnnotation(box)
                    box.font = UIFont(name: name, size: size)
                    box.look = box.look.holding(words)
                    box.bounds = CGRect(x: box.bounds.minX, y: box.bounds.minY - spare, width: box.bounds.width, height: box.bounds.height + spare)
                    return picture(of: PDFDocument(data: try doc.snapshot(contentType: .pdf))!.page(at: 0)!, dpi: 72)
                }
                XCTAssertTrue(drawn[0] != nil && drawn[0] == drawn[1], "\(name) \(size) \(words.prefix(12))")
            }
        }
    }

    func testEditorSitsOverTheBoxAtThePagesZoom() throws {
        let (viewer, _) = host(makePDF([["Name:"]]))
        let canvas = viewer.canvas, page = viewer.doc.pages[0]
        canvas.scaleFactor = 2
        canvas.go(to: CGRect(x: 250, y: 650, width: 100, height: 100), on: page)
        viewer.tool = .text
        canvas.tapped(at: canvas.convert(CGPoint(x: 300, y: 700), from: page))
        let editor = try XCTUnwrap(canvas.editor)
        let shown = editor.field.convert(editor.field.bounds, to: canvas), box = canvas.convert(editor.box.bounds, from: page)
        XCTAssertEqual(shown.minX, box.minX, accuracy: 0.5)
        XCTAssertEqual(shown.minY, box.minY, accuracy: 0.5)
        XCTAssertEqual(shown.height, box.height, accuracy: 0.5)
        // The words show at the box's size times the zoom.
        let onScreen = editor.field.font!.pointSize * editor.field.convert(CGRect(x: 0, y: 0, width: 1, height: 1), to: canvas).height
        XCTAssertEqual(onScreen, editor.box.font!.pointSize * 2, accuracy: 0.01)
    }

    /// Reading, a tap leaves a mark unpicked; in Markup it picks it, and a drag on it moves it while others scroll.
    func testSelectedMarkDragsAndOthersScroll() throws {
        let (viewer, undo) = host(makePDF([["Hi"]]))
        let canvas = viewer.canvas, page = viewer.doc.pages[0], at = { (point: CGPoint) in canvas.convert(point, from: page) }
        let square = shape(.rect, from: CGPoint(x: 100, y: 300), to: CGPoint(x: 200, y: 360), color: .red)
        page.addAnnotation(square)
        canvas.tapped(at: at(CGPoint(x: 150, y: 330)))
        XCTAssertNil(canvas.selected)
        viewer.markingUp = true
        canvas.tapped(at: at(CGPoint(x: 150, y: 330)))
        XCTAssertTrue(canvas.selected === square)
        XCTAssertTrue(canvas.pans(at: at(CGPoint(x: 150, y: 330))))
        XCTAssertFalse(canvas.pans(at: at(CGPoint(x: 300, y: 500))))
        XCTAssertEqual(canvas.pan.maximumNumberOfTouches, 1)
        let scroll = try XCTUnwrap(canvas.documentView?.superview as? UIScrollView)
        XCTAssertEqual(canvas.pan.delegate?.gestureRecognizer?(canvas.pan, shouldBeRequiredToFailBy: scroll.panGestureRecognizer), true)
        act(undo) { drag(canvas, at(CGPoint(x: 150, y: 330)), at(CGPoint(x: 170, y: 340))) }
        XCTAssertEqual(square.bounds.minX, 120, accuracy: 0.5)
        XCTAssertEqual(square.bounds.minY, 310, accuracy: 0.5)
        XCTAssertEqual(undo.undoActionName, "Move")
    }

    /// A finger near the selected mark's corner, outside it and even off the page, makes it bigger instead of scrolling.
    func testFingerOnACornerResizes() {
        let (viewer, undo) = host(makePDF([["Hi"]]))
        let canvas = viewer.canvas, page = viewer.doc.pages[0], at = { (point: CGPoint) in canvas.convert(point, from: page) }
        let square = shape(.rect, from: CGPoint(x: 300, y: 300), to: CGPoint(x: 400, y: 360), color: .red)
        page.addAnnotation(square)
        viewer.markingUp = true
        canvas.selected = square
        let corner = at(CGPoint(x: 400, y: 360)), finger = CGPoint(x: corner.x + 12, y: corner.y - 12), moved = at(CGPoint(x: 450, y: 420))
        XCTAssertTrue(canvas.pans(at: finger))
        act(undo) { drag(canvas, finger, CGPoint(x: finger.x + moved.x - corner.x, y: finger.y + moved.y - corner.y)) }
        XCTAssertEqual(square.bounds.maxX, 450, accuracy: 0.5)
        XCTAssertEqual(square.bounds.maxY, 420, accuracy: 0.5)
        XCTAssertEqual(square.bounds.minX, 300, accuracy: 0.5)
        XCTAssertEqual(undo.undoActionName, "Resize")
        // A corner on the page's edge: the finger is off the page.
        square.bounds = CGRect(x: 512, y: 300, width: 100, height: 60)
        let edge = at(CGPoint(x: 612, y: 360)), off = CGPoint(x: edge.x + 6, y: edge.y)
        XCTAssertTrue(canvas.pans(at: off))
        act(undo) { drag(canvas, off, CGPoint(x: off.x - 60, y: off.y)) }
        XCTAssertLessThan(square.bounds.maxX, 560)
        XCTAssertEqual(square.bounds.minX, 512, accuracy: 0.5)
        // One on a page turned on its side.
        page.rotation = 90
        canvas.layoutDocumentView()
        square.bounds = CGRect(x: 200, y: 300, width: 100, height: 60)
        act(undo) { drag(canvas, at(CGPoint(x: 300, y: 360)), at(CGPoint(x: 340, y: 390))) }
        XCTAssertEqual(square.bounds.maxX, 340, accuracy: 0.5)
        XCTAssertEqual(square.bounds.maxY, 390, accuracy: 0.5)
    }

    /// A new colour shows on a shape, and on words in a saved file, as the colour that was chosen.
    func testColourGoesToTheMarkAsChosen() throws {
        let first = FolioDocument(pdf: makePDF([["Hi"]])), words = textBox(at: CGPoint(x: 100, y: 300), on: first.pages[0])
        words.look = words.look.holding("Hello")
        first.add(words, to: first.pages[0], name: "Add Text")
        first.add(shape(.rect, from: CGPoint(x: 100, y: 100), to: CGPoint(x: 200, y: 200), color: Ink.black, width: 12), to: first.pages[0], name: "Add Shape")
        let (viewer, undo) = host(PDFDocument(data: try first.snapshot(contentType: .pdf))!), page = viewer.doc.pages[0]
        viewer.markingUp = true
        for (type, spot) in [("FreeText", CGPoint(x: 0, y: 0)), ("Square", CGPoint(x: 6, y: 50))] {
            let mark = try XCTUnwrap(page.annotations.first { $0.type == type })
            viewer.canvas.selected = mark
            act(undo) { viewer.ink.color = Ink.colors[6].color }
            for (a, b) in zip(viewer.ink.color.shares, Ink.colors[6].color.shares) { XCTAssertEqual(a, b, accuracy: 0.01) }
            // The most ink in the mark's box: on the shape's edge, or somewhere in the words.
            let box = type == "Square" ? CGRect(x: mark.bounds.minX + spot.x - 2, y: mark.bounds.minY + spot.y, width: 4, height: 4) : mark.bounds
            let drawn = UIGraphicsImageRenderer(bounds: CGRect(origin: .zero, size: box.size), format: .preferred()).image { context in
                UIColor.white.setFill()
                context.fill(CGRect(origin: .zero, size: box.size))
                context.cgContext.translateBy(x: -box.minX, y: box.maxY)
                context.cgContext.scaleBy(x: 1, y: -1)
                page.draw(with: .mediaBox, to: context.cgContext)
            }.cgImage!
            var pixels = [UInt8](repeating: 0, count: drawn.width * drawn.height * 4)
            CGContext(data: &pixels, width: drawn.width, height: drawn.height, bitsPerComponent: 8, bytesPerRow: drawn.width * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
                .draw(drawn, in: CGRect(x: 0, y: 0, width: drawn.width, height: drawn.height))
            let inkiest = stride(from: 0, to: pixels.count, by: 4).min { pixels[$0] < pixels[$1] }!
            for (a, b) in zip(pixels[inkiest..<inkiest + 3], [0, 0.48 * 255, 255]) { XCTAssertEqual(Double(a), b, accuracy: 6, type) }
        }
    }

    /// A mark read from a file changes in its place, under the one that lies over it, and undo puts it back: each way both
    /// marks show, and are saved, which version 27's quick way to save would leave the changed one out of.
    func testAMarkFromAFileChangesInItsPlace() throws {
        let first = FolioDocument(pdf: makePDF([["Hi"]]))
        first.add(shape(.rect, from: CGPoint(x: 100, y: 300), to: CGPoint(x: 200, y: 400), color: Ink.red), to: first.pages[0], name: "Add Shape")
        first.add(shape(.line, from: CGPoint(x: 80, y: 350), to: CGPoint(x: 220, y: 350), color: Ink.black), to: first.pages[0], name: "Add Shape")
        let (viewer, undo) = host(PDFDocument(data: try first.snapshot(contentType: .pdf))!), page = viewer.doc.pages[0], marks = page.annotations
        viewer.markingUp = true
        viewer.canvas.selected = marks[0]
        let check = { (color: UIColor) in
            XCTAssertEqual(shownMarks(viewer.canvas), 2)
            XCTAssertTrue(viewer.mark === page.annotations.first)
            let saved = PDFDocument(data: try viewer.doc.snapshot(contentType: .pdf))!.page(at: 0)!.annotations
            for list in [page.annotations, saved] {
                XCTAssertEqual(list.map(\.type), ["Square", "Line"])
                for (a, b) in zip(try XCTUnwrap(list.first).color.shares, color.shares) { XCTAssertEqual(a, b, accuracy: 0.01) }
            }
        }
        try check(Ink.red)
        act(undo) { viewer.ink.color = Ink.blue }
        try check(Ink.blue)
        undo.undo()
        XCTAssertEqual(page.annotations, marks)
        try check(Ink.red)
        undo.redo()
        try check(Ink.blue)
    }

    /// Bookmarks are saved: the first in a file, and those added, renamed and deleted among a file's own, which version 27
    /// would save as they came.
    func testBookmarksAreSaved() throws {
        let first = FolioDocument(pdf: makePDF([["1"], ["2"], ["3"]])), kids = { (pdf: PDFDocument) in pdf.outlineRoot?.kids ?? [] }
        first.addBookmark(to: first.pages[0], label: "Own")
        first.addBookmark(to: first.pages[1], label: "Gone")
        let doc = FolioDocument(pdf: PDFDocument(data: try first.snapshot(contentType: .pdf))!)
        XCTAssertEqual(kids(doc.pdf).map(\.label), ["Own", "Gone"])
        guard kids(doc.pdf).count == 2 else { return }
        doc.addBookmark(to: doc.pages[2], label: "New")
        doc.renameBookmark(kids(doc.pdf)[0], to: "Renamed")
        doc.deleteBookmark(kids(doc.pdf)[1])
        let saved = PDFDocument(data: try doc.snapshot(contentType: .pdf))!
        XCTAssertEqual(kids(saved).map(\.label), ["Renamed", "New"])
        XCTAssertEqual(kids(saved).map { $0.target?.page.map(saved.index(for:)) }, [0, 2])
    }

    /// A file keeps the font and thickness of marks put on it, and highlights, notes and their words, saved time and again.
    /// PDFKit's quick way to save, from version 27, loses the first two.
    func testMarksAreSavedWithAllThereIsToThem() throws {
        var doc = FolioDocument(pdf: makePDF([["Highlight me"], ["Two"]])), page = doc.pages[0]
        let reopen = { doc = FolioDocument(pdf: PDFDocument(data: try doc.snapshot(contentType: .pdf))!); page = doc.pages[0] }
        let mark = { (type: String) in try XCTUnwrap(page.annotations.first { $0.type == type }) }
        // The quick way first, then the whole file, then a change to what came with it.
        doc.add(markups(page.selection(for: page.bounds(for: .mediaBox))!, type: .highlight, color: Ink.yellow)[0].annotation, to: page, name: "Highlight")
        try reopen()
        XCTAssertEqual(try mark("Highlight").quadrilateralPoints?.count, 4)
        let words = textBox(at: CGPoint(x: 100, y: 300), on: page)
        words.look = words.look.holding("Hello")
        words.fontColor = Ink.red
        doc.add(words, to: page, name: "Add Text")
        doc.add(shape(.arrow, from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 200), color: Ink.red, width: 7), to: page, name: "Add Shape")
        try reopen()
        doc.set(\.bounds, of: try mark("FreeText"), to: words.bounds.offsetBy(dx: 50, dy: 0), name: "Move")
        try reopen()
        XCTAssertEqual(page.annotations.compactMap(\.type).filter { $0 != "Popup" }, ["Highlight", "FreeText", "Line"])
        XCTAssertEqual(try mark("FreeText").font?.fontName, "Georgia")
        XCTAssertEqual(try mark("FreeText").font?.pointSize, words.font?.pointSize)
        for (a, b) in zip(try XCTUnwrap(try mark("FreeText").fontColor).shares, Ink.red.shares) { XCTAssertEqual(a, b, accuracy: 0.01) }
        XCTAssertEqual(try mark("FreeText").look.width, 0)
        XCTAssertEqual(try mark("Line").look.width, 7)
        XCTAssertEqual(doc.pdf.pageCount, 2)
    }

    /// A file's pages show in the document they're put in, and their links go to their pages there.
    func testInsertedPagesShowAndKeepTheirLinks() throws {
        let file = FolioDocument(pdf: makePDF([["Contents"], ["Chapter"]])), link = PDFAnnotation(bounds: CGRect(x: 72, y: 700, width: 90, height: 20), forType: .link, withProperties: nil)
        link.action = PDFActionGoTo(destination: PDFDestination(page: file.pages[1], at: CGPoint(x: 0, y: 700)))
        file.add(link, to: file.pages[0], name: "Add Link")
        let doc = FolioDocument(pdf: makePDF([["First"]]))
        doc.insert(FolioDocument.pages(from: try file.snapshot(contentType: .pdf), isPDF: true), at: 1)
        for pdf in [doc.pdf, PDFDocument(data: try doc.snapshot(contentType: .pdf))!] {
            for page in 1...2 { XCTAssertGreaterThan(darkShare(of: try XCTUnwrap(shown(pdf.page(at: page)!, dpi: 72)), in: CGRect(x: 72, y: 60, width: 60, height: 20)), 0.05) }
            XCTAssertEqual(pdf.page(at: 1)!.annotations.first { $0.type == "Link" }?.target?.page.map(pdf.index(for:)), 2)
        }
    }

    /// Flattened marks, those a file came with and new ones, are part of their page, in the window and once saved.
    func testFlattenedMarksArePartOfThePage() async throws {
        let first = FolioDocument(pdf: makePDF([["One"], ["Two"]])), box = shape(.rect, from: CGPoint(x: 100, y: 100), to: CGPoint(x: 200, y: 160), color: .black)
        box.interiorColor = .black
        first.add(box, to: first.pages[1], name: "Add Shape")
        let doc = FolioDocument(pdf: PDFDocument(data: try first.snapshot(contentType: .pdf))!), page = doc.pages[0], words = textBox(at: CGPoint(x: 100, y: 300), on: page)
        words.look = words.look.holding("Paid")
        doc.add(words, to: page, name: "Add Text")
        let done = await doc.flatten()
        XCTAssertTrue(done)
        for pdf in [doc.pdf, PDFDocument(data: try doc.snapshot(contentType: .pdf))!] {
            let pages = (0..<2).compactMap(pdf.page)
            XCTAssertEqual(pages.map(\.annotations.count), [0, 0])
            XCTAssertEqual(pages.map { $0.string?.trimmingCharacters(in: .whitespacesAndNewlines).prefix(3) }, ["One", "Two"])
            let typed = CGRect(x: 100, y: 792 - words.bounds.maxY, width: words.bounds.width, height: words.bounds.height)
            XCTAssertGreaterThan(darkShare(of: try XCTUnwrap(shown(pages[0], dpi: 72)), in: typed), 0.05)
            XCTAssertGreaterThan(darkShare(of: try XCTUnwrap(shown(pages[1], dpi: 72)), in: CGRect(x: 100, y: 792 - 160, width: 100, height: 60).insetBy(dx: 2, dy: 2)), 0.99)
        }
    }

    /// Reduce File Size keeps a scan as a smaller picture, with its words, marks, and the bookmark and link that go to it, and
    /// undoes. A page of text stays as it is, and a document of nothing else can't be reduced.
    func testReduceFileSizeShrinksAScan() async throws {
        let letter = CGRect(x: 0, y: 0, width: 612, height: 792), format = UIGraphicsImageRendererFormat()
        format.scale = 300 / 72
        // Paper's grain, as a camera sees it, which is what makes a scan heavy.
        let grain = CIFilter(name: "CIRandomGenerator")!.outputImage!.cropped(to: CGRect(x: 0, y: 0, width: 2550, height: 3300))
        let paper = UIImage(cgImage: CIContext().createCGImage(grain, from: grain.extent)!)
        let scan = UIGraphicsImageRenderer(bounds: letter, format: format).image { context in
            UIColor.white.setFill()
            context.fill(letter)
            paper.draw(in: letter, blendMode: .normal, alpha: 0.15)
            "Cement 50 bags".draw(at: CGPoint(x: 100, y: 200), withAttributes: [.font: UIFont(name: "Helvetica", size: 24)!])
        }.cgImage!
        let blank = makePDF([[]]), words = [(text: "Cement 50 bags", box: CGRect(x: 100.0 / 612, y: 568.0 / 792, width: 170.0 / 612, height: 24.0 / 792))]
        let first = FolioDocument(pdf: makePDF([["Words"]]))
        first.pdf.insert(try XCTUnwrap(rebuilt(blank.page(at: 0)!, text: words, over: asJPEG(scan))), at: 1)
        first.add(shape(.oval, from: CGPoint(x: 100, y: 100), to: CGPoint(x: 200, y: 160), color: .red), to: first.pages[1], name: "Add Shape")
        first.addBookmark(to: first.pages[1], label: "Scan")
        let doc = FolioDocument(pdf: PDFDocument(data: try first.snapshot(contentType: .pdf))!), page = doc.pages[1], undo = UndoManager()
        let place = try XCTUnwrap(doc.pdf.findString("50 bags", withOptions: []).first).bounds(for: page)
        undo.groupsByEvent = false
        doc.undo = undo
        undo.beginUndoGrouping()
        let sizes = await doc.reduceFileSize()
        undo.endUndoGrouping()
        let (before, after) = try XCTUnwrap(sizes)
        print("Reduce File Size on iOS: \(before) → \(after)")
        XCTAssertLessThan(after, before / 2)
        for pdf in [doc.pdf, PDFDocument(data: try doc.snapshot(contentType: .pdf))!] {
            let found = pdf.findString("50 bags", withOptions: []), now = try XCTUnwrap(found.first).bounds(for: pdf.page(at: 1)!)
            XCTAssertEqual(found.first?.pages, [pdf.page(at: 1)!])
            for (a, b) in [(now.minX, place.minX), (now.maxX, place.maxX), (now.minY, place.minY), (now.maxY, place.maxY)] { XCTAssertEqual(a, b, accuracy: 2) }
            XCTAssertEqual(pdf.page(at: 1)?.annotations.map(\.type), ["Circle"])
            XCTAssertEqual(pdf.outlineRoot?.child(at: 0)?.destination?.page.map(pdf.index(for:)), 1)
            XCTAssertGreaterThan(darkShare(of: try XCTUnwrap(shown(pdf.page(at: 1)!, dpi: 72)), in: CGRect(x: 100, y: 200, width: 170, height: 24)), 0.05)
        }
        undo.undo()
        XCTAssertIdentical(doc.pages[1], page)
        let text = await FolioDocument(pdf: makePDF([["Words"]])).reduceFileSize()
        XCTAssertNil(text)
    }

    /// Whatever comes and goes around it, the page in view stays, and the next takes the place of one that's deleted.
    func testThePageInViewStaysAsPagesChange() {
        let (viewer, undo) = host(makePDF((1...12).map { ["Page \($0)"] })), doc = viewer.doc, pages = doc.pages
        let check = { (page: PDFPage, number: Int, line: UInt) in
            RunLoop.main.run(until: Date() + 0.4)
            XCTAssertEqual(viewer.canvas.page(for: CGPoint(x: viewer.canvas.bounds.midX, y: viewer.canvas.bounds.midY), nearest: true), page, line: line)
            XCTAssertEqual(viewer.pageIndex, number - 1, line: line)
        }
        viewer.go(toPage: 5)
        check(pages[4], 5, #line)
        act(undo) { doc.delete([pages[4]]) }
        check(pages[5], 5, #line)
        undo.undo()
        check(pages[5], 6, #line)
        act(undo) { doc.insert([FolioDocument.blankPage(), FolioDocument.blankPage()], at: 0) }
        check(pages[5], 8, #line)
    }

    /// A protected file's pages move to another PDF as its password changes, and back, and the page in view stays, whether the
    /// window catches up at once or in its own time.
    func testThePageInViewStaysAsThePasswordChanges() throws {
        let data = try XCTUnwrap(makePDF((1...12).map { ["Page \($0)"] }).dataRepresentation(options: [PDFDocumentWriteOption.userPasswordOption: "a", .ownerPasswordOption: "a"]))
        for wait in [0, 0.4] {
            let pdf = try XCTUnwrap(PDFDocument(data: data))
            XCTAssertTrue(pdf.unlock(withPassword: "a"))
            let (viewer, undo) = host(pdf), doc = viewer.doc
            viewer.go(toPage: 5)
            RunLoop.main.run(until: Date() + 0.4)
            for step in [{ act(undo) { doc.setPassword("b", restrictions: nil) } }, { undo.undo() }, { undo.redo() }] {
                step()
                if wait > 0 { RunLoop.main.run(until: Date() + wait) }
                viewer.showPages()
                RunLoop.main.run(until: Date() + 0.4)
                XCTAssertEqual(viewer.canvas.document, doc.pdf)
                XCTAssertEqual(viewer.canvas.page(for: CGPoint(x: viewer.canvas.bounds.midX, y: viewer.canvas.bounds.midY), nearest: true), doc.pages[4])
                XCTAssertEqual(viewer.pageIndex, 4)
            }
        }
    }

    /// Find lists its matches in the panes, and one chosen shows on its page, with iPhone's panes out of the way.
    func testChoosingAMatchGoesToIt() {
        let (viewer, _) = host(makePDF([["One maize"], ["Two"], ["More maize here"]]))
        viewer.query = "maize"
        viewer.find()
        while viewer.doc.pdf.isFinding { RunLoop.main.run(until: Date() + 0.01) }
        XCTAssertEqual(viewer.matches.map { [$0.context.before, $0.context.match, $0.context.after] }, [["One ", "maize", ""], ["More ", "maize", " here"]])
        viewer.show(.matches)
        viewer.goToMatch(1)
        XCTAssertEqual(viewer.matchLabel, "2 of 2")
        XCTAssertEqual(viewer.canvas.currentSelection?.pages, [viewer.doc.pages[2]])
        XCTAssertEqual(viewer.showsPanes, UIDevice.current.userInterfaceIdiom == .pad)
    }

    /// A tool ends Find, and one Done ends Markup with Organize Pages started over it.
    func testToolEndsFindAndDoneEndsEveryMode() {
        let (viewer, _) = host(makePDF([["Hi"]]))
        viewer.finding = true
        viewer.query = "Hi"
        viewer.tool = .pen
        XCTAssertTrue(viewer.markingUp)
        XCTAssertFalse(viewer.finding)
        XCTAssertEqual(viewer.query, "")
        viewer.organize()
        viewer.backToReading()
        XCTAssertFalse(viewer.organizing)
        XCTAssertFalse(viewer.markingUp)
        XCTAssertEqual(viewer.tool, .select)
    }

    /// A placed signature is selected, so a drag moves it straight away, rather than scrolling the page.
    func testPlacedSignatureDragsStraightAway() throws {
        let saved = Signature[.sign]
        defer { Signature[.sign] = saved }
        Signature[.sign] = .typed("Jo")
        let (viewer, undo) = host(makePDF([["Hi"]]))
        let canvas = viewer.canvas, page = viewer.doc.pages[0], at = { (point: CGPoint) in canvas.convert(point, from: page) }
        viewer.tool = .sign
        act(undo) { canvas.tapped(at: at(CGPoint(x: 300, y: 300))) }
        let signature = try XCTUnwrap(page.annotations.first)
        XCTAssertTrue(canvas.pans(at: at(CGPoint(x: 300, y: 300))))
        act(undo) { drag(canvas, at(CGPoint(x: 300, y: 300)), at(CGPoint(x: 320, y: 280))) }
        XCTAssertEqual(signature.bounds.midX, 320, accuracy: 0.5)
        XCTAssertEqual(signature.bounds.midY, 280, accuracy: 0.5)
        XCTAssertEqual(undo.undoActionName, "Move")
        act(undo) { canvas.deleteMark() }
        XCTAssertTrue(page.annotations.isEmpty)
        XCTAssertNil(viewer.mark)
    }

    /// A tap places the stamp at its usual size, selected, so the tool bar's Add to Every Page puts it on the other pages;
    /// the date tool's tap places today's date, and its drag scrolls.
    func testTapsPlaceAStampOnEveryPageAndTheDate() throws {
        let saved = Signature[.stamp]
        defer { Signature[.stamp] = saved }
        Signature[.stamp] = .typed("ACME SARL")
        let (viewer, undo) = host(makePDF([["Date:"], ["Page two"]]))
        let canvas = viewer.canvas, page = viewer.doc.pages[0], at = { (point: CGPoint) in canvas.convert(point, from: page) }
        viewer.tool = .stamp
        act(undo) { canvas.tapped(at: at(CGPoint(x: 300, y: 300))) }
        let stamp = try XCTUnwrap(page.annotations.first)
        XCTAssertEqual(stamp.bounds.midX, 300, accuracy: 0.5)
        XCTAssertEqual(max(stamp.bounds.width, stamp.bounds.height), 120, accuracy: 0.5)
        XCTAssertTrue(canvas.selected === stamp)
        XCTAssertTrue(viewer.canAddToEveryPage)
        act(undo) { viewer.addToEveryPage() }
        XCTAssertEqual(viewer.doc.pages[1].annotations.map(\.type), ["Stamp"])
        XCTAssertEqual(undo.undoActionName, "Add to Every Page")
        viewer.tool = .date
        XCTAssertFalse(canvas.pans(at: at(CGPoint(x: 300, y: 500))))
        act(undo) { canvas.tapped(at: at(CGPoint(x: 300, y: 500))) }
        let date = try XCTUnwrap(page.annotations.last)
        XCTAssertEqual(date.type, "FreeText")
        XCTAssertEqual(date.contents, Date.now.formatted(date: .numeric, time: .omitted))
        XCTAssertTrue(canvas.selected === date)
        XCTAssertEqual(undo.undoActionName, "Add Date")
    }

    /// A redacted page shows the rest of its words, and black where the mark was, drawn as PDFKit draws it on screen.
    func testRedactedPageShowsTheRest() async throws {
        let doc = FolioDocument(pdf: makePDF([["Delivery note 2026-41", "Bank account 99-1234"]]))
        let page = doc.pages[0], secret = try XCTUnwrap(doc.pdf.findString("Bank account 99-1234", withOptions: []).first).bounds(for: page)
        page.addAnnotation(shape(.redact, from: secret.origin, to: CGPoint(x: secret.maxX, y: secret.maxY), color: .red))
        let redacted = await doc.applyRedactions()
        XCTAssertEqual(redacted, 1)
        let shown = try XCTUnwrap(doc.pages[0].thumbnail(of: CGSize(width: 612, height: 792), for: .mediaBox).cgImage)
        let scale = CGFloat(shown.width) / 612
        // The first line, from 60 points below the top, and the second's black box, 25 below it.
        XCTAssertGreaterThan(darkShare(of: shown, in: CGRect(x: 72 * scale, y: 62 * scale, width: 150 * scale, height: 14 * scale)), 0.05)
        XCTAssertGreaterThan(darkShare(of: shown, in: CGRect(x: 80 * scale, y: 90 * scale, width: 100 * scale, height: 8 * scale)), 0.9)
    }

    /// A page sent as a picture is the page at two pixels a point.
    func testPageSentAsAPicture() throws {
        let page = try XCTUnwrap(makePDF([["Hi"]]).page(at: 0))
        let image = try XCTUnwrap(picture(of: page).flatMap { CGImageSourceCreateWithData($0 as CFData, nil) }.flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) })
        XCTAssertEqual([image.width, image.height], [1224, 1584])
    }

    /// A tap that slips a little, as a finger's does, places the usual signature, not one the size of the slip.
    func testSlippedTapPlacesTheUsualSignature() {
        let saved = Signature[.sign]
        defer { Signature[.sign] = saved }
        Signature[.sign] = .typed("Jo")
        let (viewer, undo) = host(makePDF([["Hi"]]))
        let canvas = viewer.canvas, page = viewer.doc.pages[0], at = { (point: CGPoint) in canvas.convert(point, from: page) }
        viewer.tool = .sign
        act(undo) { canvas.tapped(at: at(CGPoint(x: 300, y: 300))) }
        viewer.tool = .sign
        act(undo) { drag(canvas, at(CGPoint(x: 300, y: 500)), at(CGPoint(x: 308, y: 509))) }
        XCTAssertEqual(page.annotations.map(\.bounds.size), [page.annotations[0].bounds.size, page.annotations[0].bounds.size])
    }

    func testSignatureLeavesNothingBehindOnTheScreen() {
        let saved = Signature[.sign]
        defer { Signature[.sign] = saved }
        Signature[.sign] = .typed("Jo")
        let (viewer, undo) = host(makePDF([["Hi"]]))
        let canvas = viewer.canvas, page = viewer.doc.pages[0], at = { (point: CGPoint) in canvas.convert(point, from: page) }
        viewer.tool = .sign
        // Dragged to size, the screen drawn between moves as it is under a finger.
        act(undo) {
            canvas.panned(.began, at: at(CGPoint(x: 100, y: 300)))
            for x: CGFloat in [200, 250, 300] {
                canvas.panned(.changed, at: at(CGPoint(x: x, y: 380)))
                XCTAssertEqual(shownMarks(canvas), 1)
            }
            canvas.panned(.ended, at: at(CGPoint(x: 300, y: 380)))
        }
        XCTAssertEqual(page.annotations.map(\.type), ["Stamp"])
        XCTAssertEqual(shownMarks(canvas), 1)
        undo.undo()
        XCTAssertEqual(shownMarks(canvas), 0)
        undo.redo()
        XCTAssertEqual(shownMarks(canvas), 1)
        act(undo) { viewer.doc.remove(page.annotations[0]) }
        XCTAssertEqual(shownMarks(canvas), 0)
    }

    /// Return, a tap or a drag leaves the keys with the page, where iPad's Edit menu sends Undo, Redo and Copy, but not a tap
    /// on a form field, which PDFKit gives them to.
    func testPageTakesTheKeys() throws {
        let (viewer, _) = host(makePDF([["Hi"]]))
        let canvas = viewer.canvas, page = viewer.doc.pages[0], pages = try XCTUnwrap(canvas.documentView)
        let at = { (point: CGPoint) in canvas.convert(point, from: page) }
        viewer.tool = .text
        canvas.tapped(at: at(CGPoint(x: 300, y: 600)))
        let field = try XCTUnwrap(canvas.editor).field
        XCTAssertTrue(field.isFirstResponder)
        canvas.finishEditing()   // Esc on a keyboard
        XCTAssertTrue(pages.isFirstResponder)
        pages.resignFirstResponder()
        canvas.tapped(at: at(CGPoint(x: 300, y: 500)))
        XCTAssertTrue(pages.isFirstResponder)
        pages.resignFirstResponder()
        viewer.tool = .rect
        drag(canvas, at(CGPoint(x: 100, y: 300)), at(CGPoint(x: 200, y: 360)))
        XCTAssertTrue(pages.isFirstResponder)
        pages.resignFirstResponder()
        let widget = PDFAnnotation(bounds: CGRect(x: 100, y: 100, width: 200, height: 30), forType: .widget, withProperties: nil)
        widget.widgetFieldType = .text
        page.addAnnotation(widget)
        canvas.tapped(at: at(CGPoint(x: 150, y: 115)))
        XCTAssertFalse(pages.isFirstResponder)
    }

    /// Restricted by its author, the file shows its pages, which take no marks. A locked file shows none to touch.
    func testRestrictedFileTakesNoTouch() {
        let data = makePDF([["A"]]).dataRepresentation(options: [PDFDocumentWriteOption.ownerPasswordOption: "pw",
                                                                 PDFDocumentWriteOption.accessPermissionsOption: PDFAccessPermissions.allowsLowQualityPrinting.rawValue])!
        let (viewer, _) = host(PDFDocument(data: data)!)
        let canvas = viewer.canvas, page = viewer.doc.pages[0], point = canvas.convert(CGPoint(x: 100, y: 300), from: page)
        XCTAssertNotNil(canvas.document)
        viewer.tool = .pen
        XCTAssertFalse(canvas.pans(at: point))
        viewer.tool = .note
        canvas.tapped(at: point)
        XCTAssertTrue(page.annotations.isEmpty)
    }
}
