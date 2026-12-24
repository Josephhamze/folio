import PDFKit
import SwiftUI
import UniformTypeIdentifiers
import XCTest
@testable import Folio

final class ViewerTests: XCTestCase {
    /// Looks for the words, and waits until PDFKit has looked everywhere.
    private func find(_ words: String, in viewer: Viewer) {
        viewer.query = words
        viewer.find()
        while viewer.doc.pdf.isFinding { RunLoop.main.run(until: .now + 0.01) }
    }

    func testFindStepsWrapsAndClears() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["apple pie", "apple tart"], ["green apple"]])))
        viewer.canvas.document = viewer.doc.pdf
        find("Apple", in: viewer)
        XCTAssertEqual(viewer.matchLabel, "1 of 3")
        viewer.step(1)
        viewer.step(1)
        viewer.step(1)
        XCTAssertEqual(viewer.matchLabel, "1 of 3")
        viewer.step(-1)
        XCTAssertEqual(viewer.matchLabel, "3 of 3")
        find("pear", in: viewer)
        XCTAssertEqual(viewer.matchLabel, "No matches")
        XCTAssertNil(viewer.canvas.currentSelection)
        viewer.step(1)
        find("", in: viewer)
        XCTAssertEqual(viewer.matchLabel, "")
        XCTAssertTrue(viewer.canvas.highlightedSelections?.isEmpty ?? true)
        // Typed on while it looks, only the last words count.
        viewer.query = "apple"
        viewer.find()
        find("tart", in: viewer)
        XCTAssertEqual(viewer.matchLabel, "1 of 1")
    }

    /// The matches take the panes' place while there are words to find, and one chosen shows on its page.
    func testMatchesAreListedWithTheWordsAroundThem() {
        let doc = FolioDocument(pdf: makePDF([["Maize"], ["The north farm's report counts the sacks of", "maize sold before the rains came."], ["玉米和大米的数量比去年多，请在本周内确认玉米的价格并告诉我们。"]]))
        let viewer = Viewer(doc: doc)
        viewer.canvas.document = doc.pdf
        viewer.pane = .comments
        find("maize", in: viewer)
        XCTAssertEqual(viewer.pane, .matches)
        let lines = viewer.matches.map(\.context)
        XCTAssertEqual(lines.map(\.match), ["Maize", "maize"])
        XCTAssertEqual(lines[0].before, "")
        XCTAssertEqual(lines[1].before, "…report counts the sacks of ")
        XCTAssertTrue(lines[1].after.hasPrefix(" sold before the rains came."), lines[1].after)
        viewer.goToMatch(1)
        XCTAssertEqual(viewer.matchLabel, "2 of 2")
        XCTAssertEqual(viewer.canvas.currentSelection?.pages, [doc.pages[1]])
        // A language without spaces between its words.
        find("玉米的价格", in: viewer)
        XCTAssertEqual(viewer.matches.first?.context.match, "玉米的价格")
        XCTAssertTrue(viewer.matches.first?.context.before.hasSuffix("请在本周内确认") == true)
        find("", in: viewer)
        XCTAssertEqual(viewer.pane, .comments)
        // A pane chosen meanwhile stays.
        find("maize", in: viewer)
        viewer.pane = .thumbnails
        find("maize sold", in: viewer)
        find("", in: viewer)
        XCTAssertEqual(viewer.pane, .thumbnails)
    }

    /// Once a page has come or gone the list is of the pages there are, from the match at the page in view on, and it's drawn
    /// before that too, when a match can be on a page that's gone.
    func testMatchesFollowThePages() {
        let doc = FolioDocument(pdf: makePDF([["apple one"], ["apple two"], ["pear"], ["apple three"]])), viewer = Viewer(doc: doc)
        let windows = [viewer.canvas, NSHostingView(rootView: Matches(viewer: viewer))].map { view in
            let window = NSWindow(contentRect: CGRect(x: -4000, y: -4000, width: 700, height: 900), styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = view
            return window
        }
        defer { windows.forEach { $0.contentView = nil } }
        let draw = { RunLoop.main.run(until: .now + 0.1) }, look = {
            draw()
            viewer.findAgain()
            while doc.pdf.isFinding { RunLoop.main.run(until: .now + 0.01) }
            draw()
        }
        viewer.canvas.document = doc.pdf
        find("apple", in: viewer)
        viewer.go(toPage: 2)
        let first = doc.pages[0]
        doc.delete([first])
        look()
        XCTAssertEqual(viewer.matches.map(\.pages), [[doc.pages[0]], [doc.pages[2]]])
        // It stays on the page in view, whose match is the one in use.
        XCTAssertEqual(viewer.canvas.currentPage, doc.pages[0])
        XCTAssertEqual(viewer.matchLabel, "1 of 2")
        doc.insert([first], at: 0)
        look()
        XCTAssertEqual(viewer.matches.map(\.pages), [0, 1, 3].map { [doc.pages[$0]] })
        XCTAssertEqual(viewer.canvas.currentPage, doc.pages[1])
        XCTAssertEqual(viewer.matchLabel, "2 of 3")
        // Every page is another once the file is rewritten.
        doc.pdf = makePDF([["apple"], ["pear"]])
        viewer.canvas.document = doc.pdf
        look()
        XCTAssertEqual(viewer.matches.map(\.pages), [[doc.pages[0]]])
        // Nothing has come or gone: nothing to look for.
        viewer.findAgain()
        XCTAssertFalse(doc.pdf.isFinding)
    }

    /// A PDF made on a Mac says 工 is the radical that looks the same, ⼯, and PDFKit tells the two apart.
    func testFindsChineseWordsAsAMacWritesThem() throws {
        let font = try XCTUnwrap(NSFont(name: "PingFangSC-Regular", size: 14))
        let doc = FolioDocument(pdf: makePDF(styled: [[NSAttributedString(string: "工具当天放回工具房。", attributes: [.font: font])]]))
        XCTAssertTrue(doc.pages[0].string?.contains("\u{2F2F}具") == true, doc.pages[0].string ?? "")
        let viewer = Viewer(doc: doc)
        viewer.canvas.document = doc.pdf
        find("工具", in: viewer)
        XCTAssertEqual(viewer.matches.count, 2)
        find("工具房", in: viewer)
        XCTAssertEqual(viewer.matches.count, 1)
    }

    /// The Mac's sidebar numbers pages by where they are, not by where they came from.
    func testThumbnailsNumberPagesByPlace() {
        let doc = FolioDocument(pdf: makePDF([["A"], ["B"], ["C"]]))
        _ = PDFPage.numberedByPlace
        doc.move([doc.pages[2]], to: 0)
        doc.insert(FolioDocument(pdf: makePDF([["D"], ["E"]])).pages + [FolioDocument.blankPage()], at: 1)
        XCTAssertEqual(doc.pages.map(\.label), ["1", "2", "3", "4", "5", "6"])
        doc.delete([doc.pages[0]])
        XCTAssertEqual(doc.pages.map(\.label), ["1", "2", "3", "4", "5"])
    }

    func testTargetPagesFollowTheMode() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["A"], ["B"], ["C"]])))
        viewer.canvas.document = viewer.doc.pdf
        let p = viewer.doc.pages
        viewer.canvas.go(to: p[1])
        XCTAssertEqual(viewer.targetPages, [p[1]])
        viewer.organizing = true
        viewer.selection = [p[2], p[0]]
        XCTAssertEqual(viewer.targetPages, [p[0], p[2]])
    }

    func testFilledFieldIsOneUndoableChange() {
        let pdf = makePDF([["Name:"]]), page = pdf.page(at: 0)!
        let field = PDFAnnotation(bounds: CGRect(x: 150, y: 700, width: 200, height: 24), forType: .widget, withProperties: nil)
        field.widgetFieldType = .text
        page.addAnnotation(field)
        let viewer = Viewer(doc: FolioDocument(pdf: pdf)), undo = manualUndo(viewer.doc)
        viewer.canvas.snapshotFields(on: page)
        field.widgetStringValue = "Joseph"
        act(undo) { viewer.canvas.commitFields() }
        XCTAssertEqual(undo.undoActionName, "Fill Form")
        undo.undo()
        XCTAssertEqual(field.widgetStringValue ?? "", "")
        let revision = viewer.doc.revision
        act(undo) { viewer.canvas.commitFields() }
        XCTAssertEqual(viewer.doc.revision, revision)   // nothing new since the last commit
    }

    func testNewTextBoxJoinsTheDocumentOnlyWithWords() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["Name:"]]))), page = viewer.doc.pages[0], undo = manualUndo(viewer.doc)
        viewer.canvas.document = viewer.doc.pdf
        let words = { page.annotations.map { $0.contents ?? "" } }
        viewer.canvas.edit(textBox(at: CGPoint(x: 300, y: 725), on: page), on: page, adding: "Add Text")
        viewer.canvas.editor!.field.string = "Jo"
        act(undo) { viewer.canvas.finishEditing() }
        XCTAssertEqual(words(), ["Jo"])
        XCTAssertEqual(undo.undoActionName, "Add Text")
        undo.undo()
        XCTAssertEqual(words(), [])
        // Left empty, a box is never added.
        viewer.canvas.edit(textBox(at: CGPoint(x: 300, y: 725), on: page), on: page, adding: "Add Text")
        act(undo) { viewer.canvas.finishEditing() }
        XCTAssertEqual(words(), [])
        // An emptied cover blanks out its line.
        viewer.canvas.edit(coverLine(at: CGPoint(x: 90, y: 725), on: page)!, on: page, adding: "Edit Text")
        viewer.canvas.editor!.field.string = ""
        act(undo) { viewer.canvas.finishEditing() }
        XCTAssertEqual(words(), [""])
        XCTAssertEqual(undo.undoActionName, "Edit Text")
    }

    /// While typing, Return starts a line, the words show at the page's zoom in the box they'll have, ⌘Z takes back the typing
    /// alone, and Esc ends it.
    func testReturnStartsALineAndEscEndsTheTyping() throws {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["Name:"]]))), page = viewer.doc.pages[0], undo = manualUndo(viewer.doc), canvas = viewer.canvas
        let window = NSWindow(contentRect: CGRect(x: -4000, y: -4000, width: 600, height: 400), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = canvas
        canvas.document = viewer.doc.pdf
        canvas.scaleFactor = 2
        canvas.layoutDocumentView()
        canvas.edit(textBox(at: CGPoint(x: 300, y: 725), on: page), on: page, adding: "Add Text")
        let (field, box) = try (XCTUnwrap(canvas.editor).field, XCTUnwrap(canvas.editor).box)
        XCTAssertTrue(window.firstResponder === field)
        let key = { (characters: String, code: UInt16) in
            field.keyDown(with: NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                                 characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code)!)
        }
        key("J", 38)
        key("\r", 36)
        key("o", 31)
        XCTAssertEqual(field.string, "J\no")
        let shown = canvas.convert(field.bounds, from: field)
        XCTAssertEqual(field.font!.pointSize * canvas.convert(CGRect(x: 0, y: 0, width: 1, height: 1), from: field).height, 36, accuracy: 0.01)
        XCTAssertEqual(viewer.doc.revision, 0)
        field.undoManager?.undo()
        XCTAssertNotEqual(field.string, "J\no")
        field.undoManager?.redo()
        act(undo) { key("\u{1b}", 53) }
        XCTAssertNil(canvas.editor)
        XCTAssertTrue(window.firstResponder === canvas)
        XCTAssertEqual(page.annotations.map { $0.contents ?? "" }, ["J\no"])
        let placed = canvas.convert(box.bounds, from: page)
        for (a, b) in [(shown.minX, placed.minX), (shown.minY, placed.minY), (shown.width, placed.width), (shown.height, placed.height)] { XCTAssertEqual(a, b, accuracy: 0.5) }
        XCTAssertEqual(box.bounds.height, 2 * 21 + 5, accuracy: 0.01)
    }

    func testDraggedShapeIsOneUndoStep() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["Hi"]]))), page = viewer.doc.pages[0], undo = manualUndo(viewer.doc)
        viewer.canvas.document = viewer.doc.pdf
        viewer.tool = .rect
        act(undo) {
            XCTAssertTrue(viewer.canvas.begin(at: CGPoint(x: 100, y: 100), on: page))
            XCTAssertTrue(viewer.canvas.extend(to: CGPoint(x: 150, y: 130)))
            viewer.canvas.end(at: CGPoint(x: 150, y: 130))
        }
        let squares = { page.annotations.filter { $0.type == "Square" } }
        XCTAssertEqual(squares().map(\.bounds), [CGRect(x: 100, y: 100, width: 50, height: 30)])
        XCTAssertEqual(undo.undoActionName, "Add Shape")
        undo.undo()
        XCTAssertEqual(squares().count, 0)
    }

    /// Sign, Initial and Stamp ask for theirs while none is saved, and pick their tool once it is.
    func testPickAsksForTheSignatureOnlyWhileNoneIsSaved() {
        let saved = Signature[.sign]
        defer { Signature[.sign] = saved }
        Signature[.sign] = nil
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["Hi"]])))
        viewer.pick(.sign)
        XCTAssertEqual(viewer.sheet, .signature(.sign))
        XCTAssertEqual(viewer.tool, .select)
        viewer.sheet = nil
        Signature[.sign] = .typed("Jo")
        viewer.pick(.sign)
        XCTAssertNil(viewer.sheet)
        XCTAssertEqual(viewer.tool, .sign)
        viewer.pick(.highlight)
        XCTAssertEqual(viewer.tool, .highlight)
    }

    func testTapPlacesSignatureAtTheUsualSize() {
        let saved = Signature[.sign]
        defer { Signature[.sign] = saved }
        Signature[.sign] = .typed("Jo")
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["Hi"]]))), page = viewer.doc.pages[0], undo = manualUndo(viewer.doc)
        viewer.canvas.document = viewer.doc.pdf
        viewer.tool = .sign
        act(undo) {
            XCTAssertTrue(viewer.canvas.begin(at: CGPoint(x: 300, y: 400), on: page))
            viewer.canvas.end(at: CGPoint(x: 300, y: 400))
        }
        let stamps = page.annotations.filter { $0.type == "Stamp" }
        XCTAssertEqual(stamps.count, 1)
        XCTAssertTrue(CGRect(x: 210, y: 377.5, width: 180, height: 45).insetBy(dx: -0.01, dy: -0.01).contains(stamps[0].bounds))
        XCTAssertEqual(viewer.tool, .select)
        // Selected, to move or delete straight away.
        XCTAssertTrue(viewer.canvas.selected === stamps[0])
    }

    func testTapPlacesAStampAtItsUsualSize() throws {
        let saved = Signature[.stamp]
        defer { Signature[.stamp] = saved }
        Signature[.stamp] = .image(try XCTUnwrap(Signature.lifted(from: stampPhoto())))
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["Hi"]]))), page = viewer.doc.pages[0], undo = manualUndo(viewer.doc)
        viewer.canvas.document = viewer.doc.pdf
        viewer.tool = .stamp
        act(undo) {
            XCTAssertTrue(viewer.canvas.begin(at: CGPoint(x: 300, y: 400), on: page))
            viewer.canvas.end(at: CGPoint(x: 300, y: 400))
        }
        let stamp = try XCTUnwrap(page.annotations.first)
        XCTAssertEqual(stamp.type, "Stamp")
        XCTAssertEqual(max(stamp.bounds.width, stamp.bounds.height), 120, accuracy: 0.01)
        XCTAssertEqual(min(stamp.bounds.width, stamp.bounds.height), 120, accuracy: 3)
        XCTAssertEqual(stamp.bounds.midX, 300, accuracy: 0.01)
        XCTAssertEqual(stamp.bounds.midY, 400, accuracy: 0.01)
        XCTAssertEqual(undo.undoActionName, "Stamp")
        XCTAssertTrue(viewer.canvas.selected === stamp)
    }

    func testDateToolTypesTodayBesideTheLine() throws {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["Date:"]]))), page = viewer.doc.pages[0], undo = manualUndo(viewer.doc)
        viewer.canvas.document = viewer.doc.pdf
        viewer.tool = .date
        act(undo) {
            XCTAssertTrue(viewer.canvas.begin(at: CGPoint(x: 300, y: 725), on: page))
            viewer.canvas.end(at: CGPoint(x: 300, y: 725))
        }
        let date = try XCTUnwrap(page.annotations.first)
        let today = Date.now.formatted(date: .numeric, time: .omitted)
        XCTAssertEqual(date.type, "FreeText")
        XCTAssertEqual(date.contents, today)
        // In the line's font, wide enough for the date, and selected to drag into place.
        XCTAssertEqual(date.font?.fontName, "Georgia")
        XCTAssertGreaterThan(date.bounds.width, (today as NSString).size(withAttributes: [.font: date.font!]).width)
        XCTAssertEqual(viewer.tool, .select)
        XCTAssertTrue(viewer.canvas.selected === date)
        XCTAssertEqual(undo.undoActionName, "Add Date")
        undo.undo()
        XCTAssertTrue(page.annotations.isEmpty)
    }

    func testSelectedMarkMovesAsOneStep() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["Hi"]]))), page = viewer.doc.pages[0], undo = manualUndo(viewer.doc)
        viewer.canvas.document = viewer.doc.pdf
        let box = shape(.rect, from: CGPoint(x: 100, y: 100), to: CGPoint(x: 150, y: 130), color: .red)
        page.addAnnotation(box)
        act(undo) {
            XCTAssertTrue(viewer.canvas.begin(at: CGPoint(x: 110, y: 110), on: page))
            XCTAssertTrue(viewer.canvas.extend(to: CGPoint(x: 130, y: 140)))
            viewer.canvas.end(at: CGPoint(x: 130, y: 140))
        }
        XCTAssertEqual(box.bounds.origin, CGPoint(x: 120, y: 130))
        XCTAssertEqual(undo.undoActionName, "Move")
    }

    /// A press on the selected mark's corner, or just outside it, and a drag make it bigger, as one step. By its middle it
    /// still moves, however small it is.
    func testPullingACornerResizesAsOneStep() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["Hi"]]))), page = viewer.doc.pages[0], undo = manualUndo(viewer.doc)
        let window = NSWindow(contentRect: CGRect(x: -4000, y: -4000, width: 700, height: 900), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = viewer.canvas
        viewer.canvas.document = viewer.doc.pdf
        viewer.canvas.layoutDocumentView()
        let box = shape(.rect, from: CGPoint(x: 100, y: 100), to: CGPoint(x: 150, y: 130), color: .red), drag = { (from: CGPoint, to: CGPoint) in
            act(undo) {
                XCTAssertTrue(viewer.canvas.begin(at: from, on: page))
                XCTAssertTrue(viewer.canvas.extend(to: to))
                viewer.canvas.end(at: to)
            }
        }
        page.addAnnotation(box)
        viewer.canvas.selected = box
        drag(CGPoint(x: 153, y: 133), CGPoint(x: 203, y: 163))
        XCTAssertEqual(box.bounds, CGRect(x: 100, y: 100, width: 100, height: 60))
        XCTAssertEqual(undo.undoActionName, "Resize")
        undo.undo()
        XCTAssertEqual(box.bounds, CGRect(x: 100, y: 100, width: 50, height: 30))
        box.bounds = CGRect(x: 100, y: 100, width: 12, height: 12)
        drag(CGPoint(x: 106, y: 106), CGPoint(x: 116, y: 116))
        XCTAssertEqual(box.bounds, CGRect(x: 110, y: 110, width: 12, height: 12))
        XCTAssertEqual(undo.undoActionName, "Move")
        // A press on a corner that goes nowhere changes nothing.
        let revision = viewer.doc.revision
        XCTAssertTrue(viewer.canvas.begin(at: CGPoint(x: 122, y: 122), on: page))
        viewer.canvas.end(at: CGPoint(x: 122, y: 122))
        XCTAssertEqual(viewer.doc.revision, revision)
    }

    /// A page with words, and over them marks another app made and drew its own way: a see-through box, a line across it and a
    /// polygon.
    private func anotherAppsFile() -> Data {
        let drawn = { (box: String, ink: String) in
            "<< /Type /XObject /Subtype /Form /BBox [\(box)] /Resources << /ExtGState << /G << /ca 0.3 >> >> >> /Length \(ink.utf8.count) >>\nstream\n\(ink)\nendstream"
        }, words = "BT /F 18 Tf 72 712 Td (TOTAL DUE 4471) Tj ET"
        return written([
            "<< /Type /Catalog /Pages 2 0 R >>",
            "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
            "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F 5 0 R >> >> /Annots [6 0 R 7 0 R 8 0 R] >>",
            "<< /Length \(words.utf8.count) >>\nstream\n\(words)\nendstream",
            "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
            "<< /Type /Annot /Subtype /Square /Rect [60 690 260 750] /C [1 1 0] /IC [1 1 0] /CA 0.3 /F 4 /AP << /N 9 0 R >> >>",
            "<< /Type /Annot /Subtype /Line /Rect [50 710 270 730] /L [60 720 260 720] /C [0 0 1] /F 4 /AP << /N 10 0 R >> >>",
            "<< /Type /Annot /Subtype /Polygon /Rect [100 300 200 400] /Vertices [105 305 195 305 150 395] /C [1 0 0] /F 4 /AP << /N 11 0 R >> >>",
            drawn("0 0 200 60", "/G gs 1 1 0 rg 0 0 200 60 re f"),
            drawn("0 0 220 20", "0 0 1 RG 10 10 m 210 10 l S"),
            drawn("0 0 100 100", "1 0 0 RG 5 5 m 95 5 l 50 95 l s"),
        ])
    }

    /// A mark another app drew shows a change to it, still under the marks that lie over it, and undo puts it back as that app
    /// drew it. It stays selected all along.
    func testUndoPutsAnotherAppsMarkBackAsItWas() throws {
        let viewer = Viewer(doc: FolioDocument(pdf: PDFDocument(data: anotherAppsFile())!)), page = viewer.doc.pages[0], undo = manualUndo(viewer.doc)
        let window = NSWindow(contentRect: CGRect(x: -4000, y: -4000, width: 700, height: 900), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = viewer.canvas
        viewer.canvas.document = viewer.doc.pdf
        viewer.canvas.layoutDocumentView()
        let picture = { (page: PDFPage) in shown(page, dpi: 72)!.dataProvider!.data! as Data }, saved = {
            picture(PDFDocument(data: try viewer.doc.snapshot(contentType: .pdf))!.page(at: 0)!)
        }
        let marks = page.annotations, box = marks[0], corner = CGPoint(x: 260, y: 750), before = picture(page), file = try saved()
        let pull = { (stops: [CGPoint]) in
            XCTAssertTrue(viewer.canvas.begin(at: corner, on: page))
            stops.forEach { XCTAssertTrue(viewer.canvas.extend(to: $0)) }
            viewer.canvas.end(at: stops.last ?? corner)
        }
        viewer.canvas.selected = box
        // A press on its corner that goes nowhere, or there and back, leaves it alone.
        pull([])
        pull([CGPoint(x: 290, y: 760), corner])
        XCTAssertEqual(viewer.doc.revision, 0)
        XCTAssertEqual(page.annotations, marks)
        XCTAssertEqual(picture(page), before)

        act(undo) { pull([CGPoint(x: 290, y: 760), CGPoint(x: 300, y: 770)]) }
        XCTAssertEqual(undo.undoActionName, "Resize")
        let resized = page.annotations
        XCTAssertEqual(resized.map(\.type), ["Square", "Line", "Polygon"])
        XCTAssertEqual(resized[0].bounds, CGRect(x: 60, y: 690, width: 240, height: 80))
        XCTAssertTrue(viewer.mark === resized[0])
        act(undo) { viewer.ink.color = Ink.blue }
        XCTAssertNotEqual(picture(page), before)
        XCTAssertNotEqual(try saved(), file)
        undo.undo()
        XCTAssertEqual(viewer.mark?.bounds, CGRect(x: 60, y: 690, width: 240, height: 80))
        undo.undo()
        XCTAssertEqual(page.annotations, marks)
        XCTAssertTrue(viewer.mark === box)
        XCTAssertEqual(picture(page), before)
        XCTAssertEqual(try saved(), file)
        undo.redo()
        XCTAssertEqual(page.annotations, resized)
        XCTAssertTrue(viewer.mark === resized[0])
        XCTAssertEqual(resized[0].bounds, CGRect(x: 60, y: 690, width: 240, height: 80))

        // PDFKit has no drawing of its own for a polygon: in another colour it would vanish.
        viewer.canvas.selected = marks[2]
        XCTAssertFalse(viewer.hasColor)
    }

    /// A text box read from a file takes other words, and another colour while they're typed, in the one box there is.
    func testAFilesTextBoxTakesOtherWords() throws {
        let first = FolioDocument(pdf: makePDF([[]])), words = textBox(at: CGPoint(x: 100, y: 600), on: first.pages[0])
        words.look = words.look.holding("Draft")
        first.pages[0].addAnnotation(words)
        let viewer = Viewer(doc: FolioDocument(pdf: PDFDocument(data: try first.snapshot(contentType: .pdf))!)), page = viewer.doc.pages[0]
        let undo = manualUndo(viewer.doc), box = page.annotations[0]
        viewer.canvas.document = viewer.doc.pdf
        viewer.canvas.selected = box
        viewer.canvas.edit(box, on: page)
        act(undo) { viewer.ink.color = Ink.blue }
        viewer.canvas.editor!.field.string = "Final"
        act(undo) { viewer.canvas.finishEditing() }
        XCTAssertEqual(page.annotations.map(\.contents), ["Final"])
        XCTAssertTrue(viewer.mark === page.annotations[0])
        XCTAssertNil(viewer.typing)
        for (a, b) in zip(try XCTUnwrap(viewer.mark?.fontColor).shares, Ink.blue.shares) { XCTAssertEqual(a, b, accuracy: 0.001) }
        undo.undo()
        XCTAssertEqual(page.annotations.map(\.contents), ["Draft"])
        undo.undo()
        XCTAssertEqual(page.annotations, [box])
        // By words alone, the first thing done to it.
        viewer.canvas.edit(box, on: page)
        viewer.canvas.editor!.field.string = "Signed"
        act(undo) { viewer.canvas.finishEditing() }
        XCTAssertEqual(page.annotations.map(\.contents), ["Signed"])
        XCTAssertTrue(viewer.mark === page.annotations[0])
        undo.undo()
        XCTAssertTrue(viewer.mark === box && page.annotations == [box])
    }

    /// Each tool draws in a colour and thickness of its own, which every window shares.
    func testEachToolKeepsItsColourAndThickness() throws {
        let saved = [Tool.pen, .rect].map { ($0, Inks.shared[$0]) }
        defer { saved.forEach { Inks.shared[$0] = $1 } }
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["Hi"]]))), page = viewer.doc.pages[0], green = Ink.colors[5].color
        viewer.canvas.document = viewer.doc.pdf
        viewer.tool = .rect
        viewer.ink.width = 1
        viewer.tool = .pen
        viewer.ink.color = green
        viewer.ink.width = 7
        XCTAssertTrue(viewer.canvas.begin(at: CGPoint(x: 100, y: 100), on: page))
        XCTAssertTrue(viewer.canvas.extend(to: CGPoint(x: 150, y: 130)))
        viewer.canvas.end(at: CGPoint(x: 150, y: 130))
        let stroke = try XCTUnwrap(page.annotations.first)
        XCTAssertEqual(stroke.look.width, 7)
        for (a, b) in zip(stroke.color.shares, green.shares) { XCTAssertEqual(a, b, accuracy: 0.001) }
        viewer.tool = .rect
        XCTAssertEqual(viewer.ink.width, 1)
        let other = Viewer(doc: FolioDocument(pdf: makePDF([["Hi"]])))
        other.tool = .pen
        XCTAssertEqual(other.ink.width, 7)
        XCTAssertEqual(other.ink.color.shares, green.shares)
    }

    /// With a mark selected, its colour and thickness show, and change alone. A picture has neither to change.
    func testColourAndThicknessGoToTheSelectedMark() throws {
        let pen = Inks.shared[.pen].width
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["Hi"]]))), page = viewer.doc.pages[0], undo = manualUndo(viewer.doc)
        viewer.canvas.document = viewer.doc.pdf
        XCTAssertFalse(viewer.hasColor)
        let stroke = ink([[CGPoint(x: 100, y: 100), CGPoint(x: 150, y: 130)]], color: Ink.red, width: 4)
        page.addAnnotation(stroke)
        viewer.canvas.selected = stroke
        XCTAssertTrue(viewer.hasColor && viewer.hasWidth)
        XCTAssertEqual(viewer.ink.width, 4)
        act(undo) { viewer.ink.color = Ink.blue }
        XCTAssertEqual(undo.undoActionName, "Change Colour")
        act(undo) { viewer.ink.width = 12 }
        XCTAssertEqual(undo.undoActionName, "Change Thickness")
        XCTAssertEqual(stroke.look.width, 12)
        XCTAssertEqual(stroke.look.strokes[0].boundingBox, CGRect(x: 100, y: 100, width: 50, height: 30))
        XCTAssertEqual(Inks.shared[.pen].width, pen)
        undo.undo()
        undo.undo()
        XCTAssertEqual(stroke.look.width, 4)
        for (a, b) in zip(stroke.color.shares, Ink.red.shares) { XCTAssertEqual(a, b, accuracy: 0.001) }
        let stamp = Signature.image(try XCTUnwrap(Signature.lifted(from: stampPhoto()))).annotation(in: CGRect(x: 100, y: 300, width: 100, height: 100))
        page.addAnnotation(stamp)
        viewer.canvas.selected = stamp
        XCTAssertFalse(viewer.hasColor || viewer.hasWidth)
    }

    /// A colour chosen while typing goes to the words, before the first as well, and the typing goes on.
    func testColourChosenWhileTypingGoesToTheWords() throws {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["Name:"]]))), page = viewer.doc.pages[0], undo = manualUndo(viewer.doc)
        viewer.canvas.document = viewer.doc.pdf
        viewer.canvas.edit(textBox(at: CGPoint(x: 300, y: 725), on: page), on: page, adding: "Add Text")
        XCTAssertTrue(viewer.hasColor)
        XCTAssertFalse(viewer.hasWidth)
        viewer.ink.color = Ink.red
        XCTAssertFalse(undo.canUndo)
        viewer.canvas.editor!.field.string = "Jo"
        act(undo) { viewer.canvas.finishEditing() }
        let box = try XCTUnwrap(page.annotations.first)
        XCTAssertEqual(box.contents, "Jo")
        XCTAssertNil(viewer.typing)
        for (a, b) in zip(try XCTUnwrap(box.fontColor).shares, Ink.red.shares) { XCTAssertEqual(a, b, accuracy: 0.001) }
        // Words already on the page change colour at once, as a step of its own.
        viewer.canvas.edit(box, on: page)
        act(undo) { viewer.ink.color = Ink.blue }
        XCTAssertEqual(undo.undoActionName, "Change Colour")
        XCTAssertTrue(viewer.typing === box)
        XCTAssertEqual(viewer.canvas.editor!.field.textColor?.shares, Ink.blue.shares)
    }

    func testMouseDrivesTheTools() {
        let saved = Signature[.sign]
        defer { Signature[.sign] = saved }
        Signature[.sign] = .typed("Jo")
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["Highlight me"]]))), page = viewer.doc.pages[0], undo = manualUndo(viewer.doc)
        let window = NSWindow(contentRect: CGRect(x: -4000, y: -4000, width: 700, height: 900), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = viewer.canvas
        viewer.canvas.document = viewer.doc.pdf
        viewer.canvas.layoutDocumentView()
        // A press, a drag and a release between page points, as the mouse sends them.
        let drag = { (from: CGPoint, to: CGPoint) in
            let event = { (type: NSEvent.EventType, at: CGPoint) in
                NSEvent.mouseEvent(with: type, location: viewer.canvas.convert(viewer.canvas.convert(at, from: page), to: nil), modifierFlags: [],
                                   timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            }
            act(undo) {
                viewer.canvas.mouseDown(with: event(.leftMouseDown, from))
                if from != to { viewer.canvas.mouseDragged(with: event(.leftMouseDragged, to)) }
                viewer.canvas.mouseUp(with: event(.leftMouseUp, to))
            }
        }
        let types = { page.annotations.map { $0.type ?? "" } }
        viewer.tool = .rect
        drag(CGPoint(x: 100, y: 100), CGPoint(x: 150, y: 130))
        XCTAssertEqual(types(), ["Square"])
        viewer.tool = .select
        drag(CGPoint(x: 110, y: 110), CGPoint(x: 130, y: 140))
        let moved = page.annotations[0].bounds.origin   // through the view's coordinates, so not exact
        XCTAssertEqual(hypot(moved.x - 120, moved.y - 130), 0, accuracy: 0.01)
        XCTAssertEqual(undo.undoActionName, "Move")
        // A markup's press goes to PDFKit, which waits on the real mouse, so its selection is made here.
        viewer.tool = .highlight
        act(undo) { viewer.canvas.markUp(page.selection(for: page.bounds(for: .mediaBox))!) }
        XCTAssertEqual(types(), ["Square", "Highlight"])
        XCTAssertEqual(undo.undoActionName, "Highlight")
        viewer.tool = .sign
        drag(CGPoint(x: 300, y: 400), CGPoint(x: 300, y: 400))
        XCTAssertEqual(types(), ["Square", "Highlight", "Stamp"])
        viewer.tool = .text
        drag(CGPoint(x: 300, y: 600), CGPoint(x: 300, y: 600))
        XCTAssertNotNil(viewer.canvas.editor)
    }

    /// A right click on a mark, whatever the tool, selects it with the Select tool and puts Delete first in the menu, which
    /// Edit › Delete does too while it's selected, then Add to Every Page. Elsewhere the page view's own menu shows.
    func testRightClickOffersToDeleteAMark() throws {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["Hi"], ["There"]]))), page = viewer.doc.pages[0], undo = manualUndo(viewer.doc)
        let window = NSWindow(contentRect: CGRect(x: -4000, y: -4000, width: 700, height: 900), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = viewer.canvas
        viewer.canvas.document = viewer.doc.pdf
        viewer.canvas.layoutDocumentView()
        let box = shape(.rect, from: CGPoint(x: 100, y: 100), to: CGPoint(x: 150, y: 130), color: .red)
        page.addAnnotation(box)
        // The menu of the view a right click lands on, at a page point.
        let menu = { (at: CGPoint) -> NSMenu? in
            let point = viewer.canvas.convert(viewer.canvas.convert(at, from: page), to: nil)
            let event = NSEvent.mouseEvent(with: .rightMouseDown, location: point, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                                           context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            return window.contentView?.hitTest(point)?.menu(for: event)
        }
        let delete = #selector(NSText.delete(_:))
        viewer.tool = .pen
        XCTAssertFalse(menu(CGPoint(x: 300, y: 300))?.items.contains { $0.title == "Delete" } ?? true)
        XCTAssertEqual(viewer.tool, .pen)
        XCTAssertFalse(viewer.canvas.responds(to: delete))
        let items = try XCTUnwrap(menu(CGPoint(x: 110, y: 110))?.items), item = items[0]
        XCTAssertEqual(items.prefix(3).map(\.title), ["Delete", "Add to Every Page", ""])
        XCTAssertEqual(viewer.tool, .select)
        XCTAssertTrue(viewer.canvas.selected === box)
        XCTAssertTrue(viewer.canvas.responds(to: delete))
        act(undo) { NSApplication.shared.sendAction(items[1].action!, to: items[1].target, from: items[1]) }
        XCTAssertEqual(viewer.doc.pages[1].annotations.map(\.type), ["Square"])
        XCTAssertEqual(viewer.message, "Added to 1 more page")
        act(undo) { NSApplication.shared.sendAction(item.action!, to: item.target, from: item) }
        XCTAssertTrue(page.annotations.isEmpty)
        XCTAssertEqual(undo.undoActionName, "Delete")
        XCTAssertFalse(viewer.canvas.responds(to: delete))
    }

    /// ⌘ and the scroll wheel zoom around the pointer: a notch away zooms in, one back zooms out, and without ⌘ the wheel is
    /// left to the pages. The wheel goes through the app, as the system's does.
    func testCommandScrollZoomsAroundThePointer() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["A"], ["B"]]))), canvas = viewer.canvas, page = viewer.doc.pages[0]
        let window = NSWindow(contentRect: CGRect(x: -4000, y: -4000, width: 700, height: 900), styleMask: .borderless, backing: .buffered, defer: false)
        // Lines of the wheel, sent to the window. CGEvent's field 51, which isn't documented, names the window; the event's
        // point in it can't be set, so the page view goes under wherever it is.
        let wheel = { (lines: Int32, flags: CGEventFlags) -> NSEvent in
            let cg = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: lines, wheel2: 0, wheel3: 0)!
            cg.flags = flags
            cg.setIntegerValueField(CGEventField(rawValue: 51)!, value: Int64(window.windowNumber))
            return NSEvent(cgEvent: cg)!
        }
        let pointer = wheel(0, []).locationInWindow
        window.contentView = NSView()
        canvas.frame = CGRect(x: pointer.x - 300, y: pointer.y - 400, width: 700, height: 900)
        window.contentView!.addSubview(canvas)
        canvas.document = viewer.doc.pdf
        canvas.layoutDocumentView()
        let fit = canvas.scaleFactor, under = { canvas.convert(canvas.convert(pointer, from: nil), to: page) }, before = under()
        NSApplication.shared.sendEvent(wheel(3, .maskCommand))
        XCTAssertEqual(canvas.scaleFactor, fit * exp(0.3), accuracy: 0.001)
        let after = under()
        XCTAssertEqual(hypot(after.x - before.x, after.y - before.y), 0, accuracy: 0.5)
        XCTAssertFalse(canvas.autoScales)
        NSApplication.shared.sendEvent(wheel(-3, .maskCommand))
        XCTAssertEqual(canvas.scaleFactor, fit, accuracy: 0.001)
        NSApplication.shared.sendEvent(wheel(-3, []))
        XCTAssertEqual(canvas.scaleFactor, fit, accuracy: 0.001)
    }

    func testLockedFileTakesNoTool() throws {
        let data = makePDF([["A"]]).dataRepresentation(options: [PDFDocumentWriteOption.userPasswordOption: "pw", .ownerPasswordOption: "pw"])!
        let viewer = Viewer(doc: FolioDocument(pdf: PDFDocument(data: data)!)), page = try XCTUnwrap(viewer.doc.pdf.page(at: 0))
        viewer.tool = .pen
        XCTAssertFalse(viewer.canvas.begin(at: CGPoint(x: 100, y: 100), on: page))
        XCTAssertFalse(viewer.canvas.extend(to: CGPoint(x: 150, y: 150)))
        viewer.canvas.end(at: CGPoint(x: 150, y: 150))
        XCTAssertTrue(page.annotations.isEmpty)
    }

    func testKeysPickToolsNudgeDeleteAndDeselect() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["A"]]))), page = viewer.doc.pages[0], undo = manualUndo(viewer.doc)
        viewer.canvas.document = viewer.doc.pdf
        press("t", 17, on: viewer)
        XCTAssertEqual(viewer.tool, .text)
        press("v", 9, on: viewer)
        XCTAssertEqual(viewer.tool, .select)
        let box = shape(.rect, from: CGPoint(x: 100, y: 100), to: CGPoint(x: 150, y: 150), color: .red)
        page.addAnnotation(box)
        viewer.canvas.selected = box
        act(undo) { press("\u{F703}", 124, on: viewer) }   // →
        XCTAssertEqual(box.bounds.minX, 101)
        act(undo) { press("\u{F700}", 126, [.shift], on: viewer) }   // ⇧↑
        XCTAssertEqual(box.bounds.minY, 110)
        undo.undo()
        XCTAssertEqual(box.bounds.minY, 100)
        press("\u{F703}", 124, [.command], on: viewer)   // ⌘→ is the page view's, not a nudge
        XCTAssertEqual(box.bounds.minX, 101)
        act(undo) { press("\u{7F}", 51, on: viewer) }   // ⌫
        XCTAssertTrue(page.annotations.isEmpty)
        XCTAssertNil(viewer.canvas.selected)
        viewer.tool = .pen
        press("\u{1B}", 53, on: viewer)
        XCTAssertNil(viewer.canvas.selected)
        XCTAssertEqual(viewer.tool, .select)
        press("t", 17, [.command], on: viewer)
        XCTAssertEqual(viewer.tool, .select)
        // Read Mode has no tools.
        viewer.readMode = true
        press("h", 4, on: viewer)
        XCTAssertEqual(viewer.tool, .select)
        // A locked file can't be marked up, so its keys pick nothing.
        let data = makePDF([["A"]]).dataRepresentation(options: [PDFDocumentWriteOption.userPasswordOption: "pw", .ownerPasswordOption: "pw"])!
        let locked = Viewer(doc: FolioDocument(pdf: PDFDocument(data: data)!))
        press("t", 17, on: locked)
        XCTAssertEqual(locked.tool, .select)
    }

    private func press(_ key: String, _ code: UInt16, _ flags: NSEvent.ModifierFlags = [], on viewer: Viewer) {
        viewer.canvas.keyDown(with: NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
                                                     context: nil, characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: code)!)
    }

    func testFontsPanelSetsTheBoxBeingTyped() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["Name:"]]))), page = viewer.doc.pages[0], undo = manualUndo(viewer.doc)
        viewer.canvas.document = viewer.doc.pdf
        let box = textBox(at: CGPoint(x: 300, y: 725), on: page)
        viewer.canvas.edit(box, on: page, adding: "Add Text")
        viewer.canvas.editor!.field.string = "Jo"
        // Format › Font › Bigger, which the Fonts panel's size works through too.
        let bigger = NSMenuItem()
        bigger.tag = Int(NSFontAction.sizeUpFontAction.rawValue)
        act(undo) { NSFontManager.shared.modifyFont(bigger) }
        XCTAssertEqual(page.annotations.map { $0.contents ?? "" }, ["Jo"])
        XCTAssertEqual(box.font?.pointSize, 19)
        XCTAssertTrue(viewer.canvas.selected === box)
        XCTAssertNil(NSFontManager.shared.target)
    }

    /// Closing with changes asks whether to save them, and writes nothing until Save, which saves the words being typed too.
    func testClosingAsksToSaveTheWordsBeingTyped() throws {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["Name:"]]))), page = viewer.doc.pages[0]
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("typing.pdf")
        try Data().write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let document = try Asking(contentsOf: file, ofType: "com.adobe.pdf")
        document.doc = viewer.doc
        let window = NSWindow(contentRect: CGRect(x: -4000, y: -4000, width: 600, height: 400), styleMask: .borderless, backing: .buffered, defer: false)
        document.addWindowController(NSWindowController(window: window))
        window.contentView = viewer.canvas
        viewer.canvas.document = viewer.doc.pdf
        viewer.doc.undo = document.undoManager
        viewer.canvas.edit(textBox(at: CGPoint(x: 300, y: 725), on: page), on: page, adding: "Add Text")
        try XCTUnwrap(viewer.canvas.editor).field.insertText("Jo", replacementRange: NSRange(location: NSNotFound, length: 0))
        // Closes as the close button, ⌘W and ⌘Q do, and answers the question.
        let close = { (answer: String) in
            self.closes = nil
            document.canClose(withDelegate: self, shouldClose: #selector(self.document(_:shouldClose:contextInfo:)), contextInfo: nil)
            for _ in 0..<20 where window.attachedSheet == nil { RunLoop.main.run(until: Date() + 0.05) }
            func buttons(in view: NSView) -> [NSButton] { [view as? NSButton].compactMap { $0 } + view.subviews.flatMap(buttons) }
            let choices = (window.attachedSheet?.contentView).map(buttons) ?? []
            XCTAssertEqual(choices.map(\.title), ["Save", "Don’t Save", "Cancel"])
            choices.first { $0.title == answer }?.performClick(nil)
            for _ in 0..<20 where self.closes == nil { RunLoop.main.run(until: Date() + 0.05) }
        }
        close("Cancel")
        XCTAssertEqual(closes, false)
        XCTAssertEqual(try Data(contentsOf: file), Data())
        close("Save")
        XCTAssertEqual(closes, true)
        XCTAssertEqual(PDFDocument(url: file)?.page(at: 0)?.annotations.map { $0.contents ?? "" }, ["Jo"])
    }

    private var closes: Bool?
    @objc private func document(_ document: NSDocument, shouldClose: Bool, contextInfo: UnsafeMutableRawPointer?) { closes = shouldClose }

    /// As Folio's documents are: saved only when asked.
    private final class Asking: NSDocument {
        var doc: FolioDocument?
        override class var autosavesInPlace: Bool { false }
        override func read(from data: Data, ofType typeName: String) throws {}
        override func data(ofType typeName: String) throws -> Data { try doc!.snapshot(contentType: .pdf) }
    }

    /// SwiftUI's documents save as they change; Folio's wait to be saved.
    func testDocumentsWaitToBeSaved() {
        _ = FolioApp()
        XCTAssertEqual((NSClassFromString("SwiftUI.FileWrapperPlatformDocument") as? NSDocument.Type)?.autosavesInPlace, false)
    }

    func testALockedFileOpensAtItsLastPageOnceUnlocked() {
        let data = makePDF([["A"], ["B"], ["C"]]).dataRepresentation(options: [PDFDocumentWriteOption.userPasswordOption: "pw", .ownerPasswordOption: "pw"])!
        let viewer = Viewer(doc: FolioDocument(pdf: PDFDocument(data: data)!))
        viewer.resume = 2
        viewer.showPages()
        XCTAssertNil(viewer.canvas.document)
        XCTAssertTrue(viewer.doc.unlock("pw"))
        viewer.showPages()
        for _ in 0..<20 where viewer.pageIndex != 2 { RunLoop.main.run(until: Date() + 0.05) }
        XCTAssertEqual(viewer.canvas.currentPage, viewer.doc.pages[2])
        XCTAssertEqual(viewer.pageIndex, 2)
    }

    func testPageBoxGoesAndClamps() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["A"], ["B"], ["C"]]))), p = viewer.doc.pages
        viewer.canvas.document = viewer.doc.pdf
        viewer.go(toPage: 2)
        XCTAssertEqual(viewer.canvas.currentPage, p[1])
        XCTAssertEqual(viewer.pageIndex, 1)
        viewer.go(toPage: 99)
        XCTAssertEqual(viewer.canvas.currentPage, p[2])
        viewer.go(toPage: 0)
        XCTAssertEqual(viewer.canvas.currentPage, p[0])
        XCTAssertEqual(viewer.pageIndex, 0)
    }

    func testLastPageKeepsOnlyRecentFiles() {
        defer { UserDefaults.standard.removeObject(forKey: "pages") }
        let a = URL(fileURLWithPath: "/tmp/a.pdf"), b = URL(fileURLWithPath: "/tmp/b.pdf")
        Viewer.remember(page: 3, of: a)
        Viewer.remember(page: 5, of: b)
        // The test runner has no recent files, so only the file just remembered keeps its page.
        XCTAssertNil(Viewer.lastPage(of: a))
        XCTAssertEqual(Viewer.lastPage(of: b), 5)
    }

    func testClickSelectsTogglesAndExtends() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["A"], ["B"], ["C"], ["D"]]))), p = viewer.doc.pages
        viewer.click(p[1], modifiers: [])
        XCTAssertEqual(viewer.selection, [p[1]])
        viewer.click(p[3], modifiers: .command)
        XCTAssertEqual(viewer.selection, [p[1], p[3]])
        viewer.click(p[1], modifiers: .command)
        XCTAssertEqual(viewer.selection, [p[3]])
        viewer.click(p[0], modifiers: [])
        viewer.click(p[2], modifiers: .shift)
        XCTAssertEqual(viewer.selection, [p[0], p[1], p[2]])
    }

    func testDropMovesTheSelection() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["A"], ["B"], ["C"], ["D"]]))), p = viewer.doc.pages
        _ = manualUndo(viewer.doc)
        viewer.doc.undo?.beginUndoGrouping()
        viewer.selection = [p[0], p[1]]
        viewer.drop(p[0], before: p[3])
        XCTAssertEqual(texts(viewer.doc.pdf), ["C", "A", "B", "D"])
        viewer.drop(p[3], before: p[2])
        XCTAssertEqual(texts(viewer.doc.pdf), ["D", "C", "A", "B"])
        viewer.drop(p[3], before: nil)
        XCTAssertEqual(texts(viewer.doc.pdf), ["C", "A", "B", "D"])
        viewer.doc.undo?.endUndoGrouping()
    }

    func testDropTakesOnlyPagesDraggedInTheSameWindow() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["A"], ["B"], ["C"]]))), p = viewer.doc.pages
        let other = Viewer(doc: FolioDocument(pdf: makePDF([["X"], ["Y"], ["Z"]])))
        XCTAssertFalse(viewer.drop("2", before: p[0]))
        XCTAssertFalse(viewer.drop(other.dragged(other.doc.pages[2]), before: p[0]))
        XCTAssertFalse(viewer.drop(viewer.dragged(p[2]) + "0", before: p[0]))   // past the last page
        XCTAssertTrue(viewer.drop(viewer.dragged(p[2]), before: p[0]))
        XCTAssertEqual(texts(viewer.doc.pdf), ["C", "A", "B"])
    }

    func testExtractedPagesKeepTheFilesPassword() throws {
        let data = makePDF([["A"], ["B"]]).dataRepresentation(options: [PDFDocumentWriteOption.userPasswordOption: "a", .ownerPasswordOption: "a"])!
        let viewer = Viewer(doc: FolioDocument(pdf: PDFDocument(data: data)!))
        XCTAssertTrue(viewer.doc.unlock("a"))
        viewer.organizing = true
        viewer.selection = [viewer.doc.pages[1]]
        viewer.doc.pages[1].addAnnotation(shape(.rect, from: .zero, to: CGPoint(x: 20, y: 20), color: .red))
        viewer.extract()
        let file = try XCTUnwrap(PDFDocument(data: try XCTUnwrap(viewer.extracted).snapshot(contentType: .pdf)))
        XCTAssertTrue(file.isLocked)
        XCTAssertTrue(file.unlock(withPassword: "a"))
        XCTAssertEqual(texts(file), ["B"])
        XCTAssertEqual(file.page(at: 0)?.annotations.count, 1)
        viewer.doc.setPassword("b", restrictions: .init(password: "perm"))
        viewer.extract()
        XCTAssertEqual(viewer.extracted?.newPassword, "b")
        XCTAssertEqual(viewer.extracted?.newRestrictions?.password, "perm")
    }

    func testOrganizingSelectsWhatItInsertsAndEndsOnTheFirstSelectedPage() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["A"], ["B"], ["C"]]))), p = viewer.doc.pages
        viewer.canvas.document = viewer.doc.pdf
        viewer.organize()
        XCTAssertTrue(viewer.organizing)
        XCTAssertEqual(viewer.targetPages, [])
        viewer.selection = [p[1]]
        let blank = FolioDocument.blankPage()
        viewer.insert([blank])
        XCTAssertEqual(viewer.doc.pages, [p[0], p[1], blank, p[2]])
        XCTAssertEqual(viewer.selection, [blank])
        viewer.selection = [p[2], blank]
        viewer.organize()
        XCTAssertFalse(viewer.organizing)
        XCTAssertEqual(viewer.selection, [])
        XCTAssertEqual(viewer.canvas.currentPage, blank)
    }

    /// What another device hands over, such as a scan from an iPhone, a PDF's pages and a picture, goes in after the page in
    /// view, in its order, as a scan does: the PDF's own words kept as they are.
    func testImportedPagesGoInAfterThePageInView() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["A"], ["B"]]))), photo = URL(fileURLWithPath: "/System/Library/Wallpapers/.default/DefaultAerial.jpg")
        viewer.canvas.document = viewer.doc.pdf
        let scan = NSItemProvider(item: makePDF([["Scan"]]).dataRepresentation()! as NSData, typeIdentifier: UTType.pdf.identifier)
        XCTAssertTrue(viewer.importItems([scan, NSItemProvider(contentsOf: photo)!]))
        for _ in 0..<600 where viewer.doc.pdf.pageCount < 4 { RunLoop.main.run(until: Date() + 0.05) }
        let words = texts(viewer.doc.pdf)
        XCTAssertEqual(words.count, 4)
        XCTAssertEqual([words[0], words[1], words[3]], ["A", "Scan", "B"])
    }

    /// Applying redactions puts the pages back, and stays on the page in view.
    /// Whatever comes, goes or moves around it, the page in view stays, and the next takes the place of one that's deleted.
    func testThePageInViewStaysAsPagesChange() throws {
        let doc = FolioDocument(pdf: makePDF((1...12).map { ["Page \($0)"] })), viewer = Viewer(doc: doc), undo = manualUndo(doc), pages = doc.pages
        let window = NSWindow(contentRect: CGRect(x: -4000, y: -4000, width: 700, height: 800), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = viewer.canvas
        viewer.showPages()
        viewer.go(toPage: 5)
        let check = { (page: PDFPage, number: Int, line: UInt) in
            RunLoop.main.run(until: .now + 0.1)
            XCTAssertEqual(viewer.canvas.page(for: CGPoint(x: 350, y: 400), nearest: true), page, line: line)
            XCTAssertEqual(viewer.pageIndex, number - 1, line: line)
        }
        check(pages[4], 5, #line)
        act(undo) { doc.delete([pages[4]]) }
        check(pages[5], 5, #line)
        undo.undo()
        check(pages[5], 6, #line)
        act(undo) { doc.delete([pages[0], pages[11]]) }
        check(pages[5], 5, #line)
        undo.undo()
        act(undo) { doc.insert([FolioDocument.blankPage()], at: 2) }
        check(pages[5], 7, #line)
        act(undo) { doc.move([pages[1]], to: 13) }
        check(pages[5], 6, #line)
        // The file rewritten, as when it's made smaller, and back.
        let old = doc.pdf, new = makePDF((1...13).map { ["Smaller \($0)"] })
        for pdf in [new, old] {
            doc.pdf = pdf
            viewer.showPages()
            check(doc.pages[5], 6, #line)
        }
    }

    /// A protected file's pages move to another PDF as its password changes, and back, and the page in view stays, whether the
    /// window catches up at once or in its own time.
    func testThePageInViewStaysAsThePasswordChanges() throws {
        let data = try XCTUnwrap(makePDF((1...12).map { ["Page \($0)"] }).dataRepresentation(options: [PDFDocumentWriteOption.userPasswordOption: "a", .ownerPasswordOption: "a"]))
        for wait in [0, 0.1] {
            let doc = FolioDocument(pdf: try XCTUnwrap(PDFDocument(data: data))), viewer = Viewer(doc: doc), undo = manualUndo(doc)
            XCTAssertTrue(doc.unlock("a"))
            let window = NSWindow(contentRect: CGRect(x: -4000, y: -4000, width: 700, height: 800), styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = viewer.canvas
            viewer.showPages()
            viewer.go(toPage: 5)
            RunLoop.main.run(until: .now + 0.1)
            for step in [{ act(undo) { doc.setPassword("b", restrictions: nil) } }, { undo.undo() }, { undo.redo() }] {
                step()
                if wait > 0 { RunLoop.main.run(until: .now + wait) }
                viewer.showPages()
                RunLoop.main.run(until: .now + 0.1)
                XCTAssertEqual(viewer.canvas.document, doc.pdf)
                XCTAssertEqual(viewer.canvas.page(for: CGPoint(x: 350, y: 400), nearest: true), doc.pages[4])
                XCTAssertEqual(viewer.pageIndex, 4)
            }
        }
    }

    func testApplyRedactionsStaysOnThePage() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([["A"], ["B"], ["C"]]))), page = viewer.doc.pages[1]
        viewer.canvas.document = viewer.doc.pdf
        viewer.go(toPage: 2)
        page.addAnnotation(shape(.redact, from: CGPoint(x: 72, y: 700), to: CGPoint(x: 120, y: 730), color: .red))
        viewer.applyRedactions()
        for _ in 0..<600 where viewer.busy != nil { RunLoop.main.run(until: Date() + 0.05) }
        RunLoop.main.run(until: .now + 0.05)
        XCTAssertNotEqual(viewer.doc.pages[1], page)
        XCTAssertEqual(viewer.canvas.currentPage, viewer.doc.pages[1])
    }

    func testAnnotationsAreDrawnAtTheScreensPixels() {
        let viewer = Viewer(doc: FolioDocument(pdf: makePDF([[]]))), page = viewer.doc.pages[0]
        page.addAnnotation(Signature.typed("Jo").annotation(in: CGRect(x: 100, y: 600, width: 100, height: 50)))
        // Off the screen, so the test shows nothing.
        let window = NSWindow(contentRect: CGRect(x: -4000, y: -4000, width: 600, height: 400), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = viewer.canvas
        viewer.canvas.document = viewer.doc.pdf
        viewer.canvas.scaleFactor = 3
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }
        // The layer PDFKit draws each annotation into, at a pixel a point unless Folio redraws it.
        let layers = {
            var found: [CALayer] = []
            func walk(_ layer: CALayer) {
                if NSStringFromClass(type(of: layer)) == "PDFPageLayerAnnotationEffect" { found.append(layer) }
                layer.sublayers?.forEach(walk)
            }
            walk(viewer.canvas.layer!)
            return found
        }
        let sharp = { (count: Int) in layers().count == count && layers().allSatisfy { $0.contentsScale == 3 * window.backingScaleFactor } }
        for _ in 0..<100 where !sharp(1) { RunLoop.main.run(until: Date() + 0.05) }
        XCTAssertTrue(sharp(1), "\(layers().map(\.contentsScale))")
        // One added later, as each change is.
        page.addAnnotation(Signature.typed("JH").annotation(in: CGRect(x: 100, y: 500, width: 100, height: 50)))
        viewer.canvas.sharpenAnnotations()
        for _ in 0..<100 where !sharp(2) { RunLoop.main.run(until: Date() + 0.05) }
        XCTAssertTrue(sharp(2), "\(layers().map(\.contentsScale))")
    }
}
