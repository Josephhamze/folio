import Observation
import PDFKit
import XCTest
@testable import Folio

/// Pages holding these lines in Georgia 18: the first 72 pt from the top, then one every 40 pt, starting 72 pt from the left.
func makePDF(_ pages: [[String]], size: CGSize = CGSize(width: 612, height: 792)) -> PDFDocument {
    makePDF(styled: pages.map { $0.map { NSAttributedString(string: $0, attributes: [.font: NSFont(name: "Georgia", size: 18)!]) } }, size: size)
}

/// Pages holding these lines in their own styles, placed as above.
func makePDF(styled pages: [[NSAttributedString]], size: CGSize = CGSize(width: 612, height: 792)) -> PDFDocument {
    let data = NSMutableData()
    var box = CGRect(origin: .zero, size: size)
    let context = CGContext(consumer: CGDataConsumer(data: data)!, mediaBox: &box, nil)!
    for lines in pages {
        context.beginPDFPage(nil)
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        for (row, line) in lines.enumerated() { line.draw(at: CGPoint(x: 72, y: size.height - 72 - CGFloat(row) * 40)) }
        context.endPDFPage()
    }
    NSGraphicsContext.current = nil
    context.closePDF()
    return PDFDocument(data: data as Data)!
}

/// Two blank pages, titled "Q3", with bookmarks, "Second" to the second and "First" to the first, the way some files have
/// it, by a go-to action, and on the first a link to the second.
func outlinedPDF() -> Data {
    let objects = [
        "<< /Type /Catalog /Pages 2 0 R /Outlines 5 0 R >>",
        "<< /Type /Pages /Kids [3 0 R 4 0 R] /Count 2 >>",
        "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Annots [9 0 R] >>",
        "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] >>",
        "<< /Type /Outlines /First 6 0 R /Last 8 0 R /Count 2 >>",
        "<< /Title (Second) /Parent 5 0 R /Next 8 0 R /Dest [4 0 R /XYZ 0 792 0] >>",
        "<< /Title (Q3) >>",
        "<< /Title (First) /Parent 5 0 R /Prev 6 0 R /A << /S /GoTo /D [3 0 R /XYZ 0 792 0] >> >>",
        "<< /Type /Annot /Subtype /Link /Rect [72 72 172 92] /Border [0 0 0] /Dest [4 0 R /XYZ 0 792 0] >>",
    ]
    return written(objects, trailer: "/Info 7 0 R")
}

/// A PDF of these objects, the first its catalog, as they stand.
func written(_ objects: [String], trailer: String = "") -> Data {
    var pdf = "%PDF-1.4\n", offsets: [Int] = []
    for (i, object) in objects.enumerated() {
        offsets.append(pdf.utf8.count)
        pdf += "\(i + 1) 0 obj\n\(object)\nendobj\n"
    }
    let xref = pdf.utf8.count
    pdf += "xref\n0 \(objects.count + 1)\n0000000000 65535 f \n" + offsets.map { String(format: "%010d 00000 n \n", $0) }.joined()
    pdf += "trailer\n<< /Size \(objects.count + 1) /Root 1 0 R \(trailer) >>\nstartxref\n\(xref)\n%%EOF\n"
    return Data(pdf.utf8)
}

/// A photo of a company's stamp: a blue ring 200 pixels across, its line 12 thick, on grey paper in poor light, as a JPEG.
func stampPhoto(ring: Bool = true) -> Data {
    let context = CGContext(data: nil, width: 400, height: 300, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.setFillColor(CGColor(red: 0.8, green: 0.78, blue: 0.75, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 400, height: 300))
    if ring {
        context.setStrokeColor(CGColor(red: 0.1, green: 0.2, blue: 0.7, alpha: 1))
        context.setLineWidth(12)
        context.strokeEllipse(in: CGRect(x: 100, y: 50, width: 200, height: 200))
    }
    let data = NSMutableData(), file = CGImageDestinationCreateWithData(data, "public.jpeg" as CFString, 1, nil)!
    CGImageDestinationAddImage(file, context.makeImage()!, nil)
    CGImageDestinationFinalize(file)
    return data as Data
}

/// Each page's text, trimmed.
func texts(_ pdf: PDFDocument) -> [String] {
    (0..<pdf.pageCount).map { pdf.page(at: $0)!.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" }
}

/// An undo manager that groups only when told, so tests can undo without a run loop.
func manualUndo(_ doc: FolioDocument) -> UndoManager {
    let undo = UndoManager()
    undo.groupsByEvent = false
    doc.undo = undo
    return undo
}

/// XCTAssertThrowsError for an expression that awaits, which XCTest's own can't take.
func assertThrowsAsync<T>(_ expression: @autoclosure () async throws -> T, file: StaticString = #filePath, line: UInt = #line) async {
    do {
        _ = try await expression()
        XCTFail("No error thrown", file: file, line: line)
    } catch {}
}

func act(_ undo: UndoManager, _ change: () -> Void) {
    undo.beginUndoGrouping()
    change()
    undo.endUndoGrouping()
}

final class DocumentTests: XCTestCase {
    /// Marks Folio 1.0 saved on version 27, with their font as a name and their thickness gone, get them back. Another app's
    /// line of the default thickness keeps it.
    func testMarksMissingTheirFontAndThicknessGetThemBack() throws {
        let pdf = try XCTUnwrap(PDFDocument(data: written([
            "<< /Type /Catalog /Pages 2 0 R >>",
            "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
            "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Annots [4 0 R 5 0 R 6 0 R] >>",
            "<< /Type /Annot /Subtype /FreeText /Rect [100 600 300 640] /Contents (Added) /DA /Georgia#2024#20Tf#201.000#200.230#200.190#20rg /F 4 >>",
            "<< /Type /Annot /Subtype /Line /Rect [90 490 310 510] /L [100 500 300 500] /C [1 0 0] /BS << >> /F 4 >>",
            "<< /Type /Annot /Subtype /Square /Rect [100 300 200 400] /C [1 0 0] /F 4 >>",
        ])))
        let marks = try XCTUnwrap(FolioDocument(pdf: pdf).pages.first).annotations
        XCTAssertEqual(marks.map(\.type), ["FreeText", "Line", "Square"])
        XCTAssertEqual(marks[0].font?.fontName, "Georgia")
        XCTAssertEqual(marks[0].font?.pointSize, 24)
        // Red, not the black it's read as, though the Mac takes the file's numbers in another space than iOS.
        let red = try XCTUnwrap(marks[0].fontColor).shares
        XCTAssertTrue(red[0] > 0.9 && red[1] < 0.4 && red[2] < 0.4, "\(red)")
        XCTAssertEqual(marks.map(\.look.width), [0, 2, 1])
    }

    func testBlankDocumentIsOnePaperSizedPage() {
        let doc = FolioDocument()
        XCTAssertEqual(doc.pdf.pageCount, 1)
        XCTAssertEqual(doc.pdf.page(at: 0)!.bounds(for: .mediaBox).size, NSPrintInfo.shared.paperSize)
        XCTAssertNotNil(PDFDocument(data: try! doc.snapshot(contentType: .pdf)))
    }

    func testSnapshotRoundTrips() {
        let doc = FolioDocument(pdf: makePDF([["One"], ["Two"]]))
        XCTAssertEqual(texts(PDFDocument(data: try! doc.snapshot(contentType: .pdf))!), ["One", "Two"])
    }

    func testEncryptedFileUnlocksAndStaysEncrypted() {
        let data = makePDF([["Secret"]]).dataRepresentation(options: [PDFDocumentWriteOption.userPasswordOption: "pw",
                                                                       .ownerPasswordOption: "pw"])!
        let doc = FolioDocument(pdf: PDFDocument(data: data)!)
        XCTAssertTrue(doc.pdf.isLocked)
        XCTAssertFalse(doc.canEdit)
        XCTAssertThrowsError(try doc.snapshot(contentType: .pdf))
        XCTAssertFalse(doc.unlock("nope"))
        XCTAssertTrue(doc.unlock("pw"))
        XCTAssertEqual(doc.password, "pw")
        XCTAssertTrue(PDFDocument(data: try! doc.snapshot(contentType: .pdf))!.isEncrypted)
    }

    /// A file its author kept from being copied or printed, open without the permissions password, takes marks but gives no
    /// pages to another file, which would go without what the author forbids. The permissions password lifts that.
    func testRestrictedFileGivesNoPages() throws {
        // The Mac's PDFKit has these as a plain enum, not a set.
        let editable = [PDFAccessPermissions.allowsDocumentChanges, .allowsDocumentAssembly, .allowsCommenting, .allowsFormFieldEntry].reduce(UInt(0)) { $0 | $1.rawValue }
        let data = makePDF([["A"]]).dataRepresentation(options: [PDFDocumentWriteOption.ownerPasswordOption: "pw", .accessPermissionsOption: editable])!
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).pdf")
        try data.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertEqual(FolioDocument.pages(from: [url]).pages, [])
        let doc = FolioDocument(pdf: PDFDocument(data: data)!)
        XCTAssertTrue(doc.canEdit)
        XCTAssertFalse(doc.pdf.hasFullRights)
        XCTAssertTrue(doc.unlock("pw"))
        XCTAssertTrue(doc.pdf.hasFullRights)
    }

    func testPasswordToOpenGoesOnWhenSavedAndUndoes() throws {
        let doc = FolioDocument(pdf: makePDF([["A"]])), undo = manualUndo(doc)
        act(undo) { doc.setPassword("pw", restrictions: nil) }
        let file = try reopened(doc)
        XCTAssertTrue(file.isLocked)
        XCTAssertFalse(file.unlock(withPassword: "nope"))
        XCTAssertTrue(file.unlock(withPassword: "pw"))
        XCTAssertEqual(texts(file), ["A"])
        undo.undo()
        XCTAssertFalse(try reopened(doc).isEncrypted)
    }

    func testNewPasswordReplacesTheFilesOwn() throws {
        let data = makePDF([["A"]]).dataRepresentation(options: [PDFDocumentWriteOption.userPasswordOption: "a", .ownerPasswordOption: "a"])!
        let doc = FolioDocument(pdf: PDFDocument(data: data)!)
        XCTAssertTrue(doc.unlock("a"))
        doc.setPassword("b", restrictions: nil)
        let file = try reopened(doc)
        XCTAssertFalse(file.unlock(withPassword: "a"))
        XCTAssertTrue(file.unlock(withPassword: "b"))
        XCTAssertEqual(texts(file), ["A"])
    }

    /// The title, author, subject and keywords are saved in the file, a protected file's too, an emptied one taken off, and
    /// undo puts them back. The same again is no change.
    func testPropertiesAreSavedAndUndo() throws {
        let doc = FolioDocument(pdf: makePDF([["A"]])), undo = manualUndo(doc)
        doc.pdf.documentAttributes = [PDFDocumentAttribute.titleAttribute: "Draft", PDFDocumentAttribute.authorAttribute: "Someone"]
        act(undo) { doc.setProperties(["Lease", " ", " Mining ", "lease, Kolwezi,, 2026 "]) }
        XCTAssertEqual(FolioDocument(pdf: try reopened(doc)).properties, ["Lease", "", "Mining", "lease, Kolwezi, 2026"])
        undo.undo()
        XCTAssertEqual(doc.properties, ["Draft", "Someone", "", ""])
        let revision = doc.revision
        doc.setProperties(["Draft ", "Someone", "", ","])
        XCTAssertEqual(doc.revision, revision)

        let data = makePDF([["A"]]).dataRepresentation(options: [PDFDocumentWriteOption.userPasswordOption: "pw", .ownerPasswordOption: "pw"])!
        let protected = FolioDocument(pdf: try XCTUnwrap(PDFDocument(data: data)))
        XCTAssertTrue(protected.unlock("pw"))
        protected.setProperties(["Lease", "", "", "mining"])
        let file = try reopened(protected)
        XCTAssertTrue(file.unlock(withPassword: "pw"))
        XCTAssertEqual(FolioDocument(pdf: file).properties, ["Lease", "", "", "mining"])
    }

    /// Inserting, moving and deleting pages keeps each of the file's bookmarks and links to its page once saved, and undoes.
    func testOrganizingKeepsEachBookmarkAndLinkToItsPage() throws {
        let doc = FolioDocument(pdf: try XCTUnwrap(PDFDocument(data: outlinedPDF()))), undo = manualUndo(doc)
        let second = doc.pages[1]
        act(undo) { doc.insert([FolioDocument.blankPage(), FolioDocument.blankPage()], at: 0) }
        act(undo) { doc.move([second], to: 1) }
        act(undo) { doc.delete([doc.pages[2]]) }
        // A blank, Second, First: none on the first page, where a lost bookmark goes.
        let file = try reopened(doc)
        XCTAssertEqual(bookmarked(file), [1, 2])
        XCTAssertEqual(linked(file, from: 2), 1)
        undo.undo()
        undo.undo()
        undo.undo()
        let back = try reopened(doc)
        XCTAssertEqual(bookmarked(back), [1, 0])
        XCTAssertEqual(linked(back, from: 0), 1)
    }

    /// Bookmarks added to pages are saved in the file by their pages, among a file's own too; renamed and deleted ones as
    /// well; and each change undoes.
    func testBookmarksAreAddedRenamedAndDeleted() throws {
        let doc = FolioDocument(pdf: makePDF([["1"], ["2"], ["3"]])), undo = manualUndo(doc)
        act(undo) { doc.addBookmark(to: doc.pages[2], label: "Page 3") }
        act(undo) { doc.addBookmark(to: doc.pages[0], label: "Page 1") }
        var file = try reopened(doc)
        XCTAssertEqual(labels(file), ["Page 1", "Page 3"])
        XCTAssertEqual(bookmarked(file), [0, 2])
        let (first, last) = (try XCTUnwrap(doc.pdf.outlineRoot?.child(at: 0)), try XCTUnwrap(doc.pdf.outlineRoot?.child(at: 1)))
        act(undo) { doc.renameBookmark(last, to: "Summary") }
        act(undo) { doc.deleteBookmark(first) }
        file = try reopened(doc)
        XCTAssertEqual(labels(file), ["Summary"])
        XCTAssertEqual(bookmarked(file), [2])
        undo.undo()
        undo.undo()
        XCTAssertEqual(labels(try reopened(doc)), ["Page 1", "Page 3"])
        undo.undo()
        undo.undo()
        XCTAssertNil(try reopened(doc).outlineRoot)

        let outlined = FolioDocument(pdf: try XCTUnwrap(PDFDocument(data: outlinedPDF())))
        outlined.addBookmark(to: outlined.pages[0], label: "New")
        file = try reopened(outlined)
        XCTAssertEqual(labels(file), ["New", "Second", "First"])
        XCTAssertEqual(bookmarked(file), [0, 1, 0])
    }

    private func labels(_ file: PDFDocument) -> [String] { file.outlineRoot?.kids?.map { $0.label ?? "" } ?? [] }

    /// The pages the bookmarks go to, by the bookmark or by its go-to action.
    private func bookmarked(_ file: PDFDocument) -> [Int?] {
        (0..<(file.outlineRoot?.numberOfChildren ?? 0)).map { i in
            file.outlineRoot?.child(at: i)?.target?.page.map(file.index(for:))
        }
    }

    /// The page the link on this page goes to.
    private func linked(_ file: PDFDocument, from index: Int) -> Int? {
        let link = file.page(at: index)?.annotations.first { $0.type == "Link" }
        return (link?.destination ?? (link?.action as? PDFActionGoTo)?.destination)?.page.map(file.index(for:))
    }

    /// Taking off a file's password keeps its pages, marks, title and bookmarks, each to its page, and undoes.
    func testRemovePasswordKeepsWhatsInTheFileAndUndoes() throws {
        let pdf = try XCTUnwrap(PDFDocument(data: outlinedPDF()))
        pdf.page(at: 1)!.addAnnotation(shape(.rect, from: .zero, to: CGPoint(x: 20, y: 20), color: .red))
        let data = try XCTUnwrap(pdf.dataRepresentation(options: [PDFDocumentWriteOption.userPasswordOption: "a", .ownerPasswordOption: "a"]))
        let doc = FolioDocument(pdf: try XCTUnwrap(PDFDocument(data: data))), undo = manualUndo(doc)
        XCTAssertTrue(doc.unlock("a"))
        act(undo) { doc.setPassword(nil, restrictions: nil) }
        let file = try reopened(doc)
        XCTAssertFalse(file.isEncrypted)
        XCTAssertEqual(file.pageCount, 2)
        XCTAssertEqual(file.page(at: 1)?.annotations.count, 1)
        XCTAssertEqual(file.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String, "Q3")
        XCTAssertEqual(file.outlineRoot?.child(at: 0)?.label, "Second")
        XCTAssertEqual(file.outlineRoot?.child(at: 0)?.destination?.page.map(file.index(for:)), 1)
        undo.undo()
        let back = try reopened(doc)
        XCTAssertTrue(back.isLocked)
        XCTAssertTrue(back.unlock(withPassword: "a"))
        XCTAssertEqual(back.outlineRoot?.child(at: 0)?.destination?.page.map(back.index(for:)), 1)
        XCTAssertEqual(doc.pdf.pageCount, 2)
    }

    /// PDFKit saves a file whose password isn't all ASCII unprotected, without a word, so then the save fails instead.
    func testPasswordPDFKitCantUseFailsTheSave() throws {
        let doc = FolioDocument(pdf: makePDF([["A"]]))
        doc.setPassword("密码", restrictions: nil)
        XCTAssertThrowsError(try doc.snapshot(contentType: .pdf))
        doc.setPassword("mima", restrictions: nil)
        XCTAssertTrue(try reopened(doc).isEncrypted)
    }

    /// Restrictions go on once saved, with or without a password to open the file: without the permissions password the file
    /// allows only what was allowed, Folio's own editing included, and with it, everything. Undo takes them off. A
    /// permissions password that's the open one, or one PDFKit can't protect with, fails the save.
    func testRestrictionsGoOnWhenSavedAndUndo() throws {
        let doc = FolioDocument(pdf: makePDF([["A"]])), undo = manualUndo(doc)
        act(undo) { doc.setPassword(nil, restrictions: .init(password: "perm", printing: true)) }
        let file = try reopened(doc)
        XCTAssertFalse(file.isLocked)
        XCTAssertEqual([file.allowsPrinting, file.allowsCopying, file.allowsDocumentChanges, file.allowsCommenting], [true, false, false, false])
        let opened = FolioDocument(pdf: file)
        XCTAssertFalse(opened.canEdit)
        XCTAssertFalse(opened.unlock("nope"))
        XCTAssertNil(opened.keptRestrictions)
        XCTAssertTrue(opened.unlock("perm"))
        XCTAssertTrue(opened.canEdit)
        XCTAssertTrue(opened.pdf.hasFullRights)
        // Opened again, it keeps its own restrictions in what's made from it, and asks for no password it didn't.
        XCTAssertEqual(opened.keptRestrictions, .init(password: "perm", printing: true))
        XCTAssertNil(opened.keptPassword)
        undo.undo()
        XCTAssertFalse(try reopened(doc).isEncrypted)

        act(undo) { doc.setPassword("open", restrictions: .init(password: "perm", copying: true)) }
        let both = try reopened(doc)
        XCTAssertTrue(both.isLocked)
        XCTAssertTrue(both.unlock(withPassword: "open"))
        XCTAssertEqual([both.allowsPrinting, both.allowsCopying, both.allowsDocumentChanges], [false, true, false])
        XCTAssertTrue(both.unlock(withPassword: "perm"))
        XCTAssertEqual(both.permissionsStatus, .owner)
        let again = FolioDocument(pdf: try reopened(doc))
        XCTAssertTrue(again.unlock("open"))
        XCTAssertTrue(again.unlock("perm"))
        XCTAssertEqual(again.keptPassword, "open")
        XCTAssertEqual(again.keptRestrictions, .init(password: "perm", copying: true))

        for restrictions in [FolioDocument.Restrictions(password: "open"), .init(password: "权限")] {
            act(undo) { doc.setPassword("open", restrictions: restrictions) }
            XCTAssertThrowsError(try doc.snapshot(contentType: .pdf), restrictions.password)
        }
    }

    /// The document as its file would be read back.
    private func reopened(_ doc: FolioDocument) throws -> PDFDocument {
        try XCTUnwrap(PDFDocument(data: try doc.snapshot(contentType: .pdf)))
    }

    func testUnlockRedrawsWhatReadCanEdit() {
        let data = makePDF([["Secret"]]).dataRepresentation(options: [PDFDocumentWriteOption.userPasswordOption: "pw"])!
        let doc = FolioDocument(pdf: PDFDocument(data: data)!)
        let told = expectation(description: "told")
        withObservationTracking { _ = doc.canEdit } onChange: { told.fulfill() }
        XCTAssertTrue(doc.unlock("pw"))
        wait(for: [told], timeout: 0)
    }

    func testChangeUndoesAndRedoes() {
        let doc = FolioDocument(), undo = manualUndo(doc)
        var value = 1
        act(undo) { doc.change("Set Value", do: { value = 2 }, undo: { value = 1 }) }
        XCTAssertEqual(value, 2)
        XCTAssertEqual(doc.revision, 1)
        XCTAssertEqual(undo.undoActionName, "Set Value")
        undo.undo()
        XCTAssertEqual(value, 1)
        undo.redo()
        XCTAssertEqual(value, 2)
    }

    func testPageOperationsUndo() {
        let doc = FolioDocument(pdf: makePDF([["A"], ["B"], ["C"], ["D"]])), undo = manualUndo(doc)
        let p = doc.pages
        act(undo) { doc.rotate([p[0]], by: 90) }
        XCTAssertEqual(p[0].rotation, 90)
        undo.undo()
        XCTAssertEqual(p[0].rotation, 0)
        // Typed words stay upright as their page turns, in a box of the same shape around the same middle.
        let box = textBox(at: CGPoint(x: 100, y: 100), on: p[0])
        p[0].addAnnotation(box)
        box.look = box.look.holding("Stays whole")
        let old = box.bounds
        act(undo) { doc.rotate([p[0]], by: 90) }
        XCTAssertEqual([box.bounds.width, box.bounds.height, box.bounds.midX, box.bounds.midY], [old.height, old.width, old.midX, old.midY])
        act(undo) { doc.rotate([p[0]], by: 180) }
        XCTAssertEqual(box.bounds.width, old.height)
        undo.undo()
        undo.undo()
        XCTAssertEqual(hypot(box.bounds.minX - old.minX, box.bounds.minY - old.minY), 0, accuracy: 0.001)
        p[0].removeAnnotation(box)

        act(undo) { doc.delete([p[1], p[2]]) }
        XCTAssertEqual(texts(doc.pdf), ["A", "D"])
        undo.undo()
        XCTAssertEqual(texts(doc.pdf), ["A", "B", "C", "D"])

        act(undo) { doc.insert([FolioDocument.blankPage()], at: 1) }
        XCTAssertEqual(doc.pdf.pageCount, 5)
        undo.undo()
        XCTAssertEqual(doc.pdf.pageCount, 4)

        act(undo) { doc.move([p[3]], to: 0) }
        XCTAssertEqual(texts(doc.pdf), ["D", "A", "B", "C"])
        undo.undo()
        XCTAssertEqual(texts(doc.pdf), ["A", "B", "C", "D"])
        undo.redo()
        XCTAssertEqual(texts(doc.pdf), ["D", "A", "B", "C"])

        act(undo) { doc.move([p[3], p[0]], to: 4) }
        XCTAssertEqual(texts(doc.pdf), ["B", "C", "D", "A"])
    }

    func testExtractKeepsDocumentOrder() {
        let doc = FolioDocument(pdf: makePDF([["A"], ["B"], ["C"]]))
        XCTAssertEqual(texts(doc.extract([doc.pages[2], doc.pages[0]])), ["A", "C"])
        XCTAssertEqual(doc.pdf.pageCount, 3)
    }

    func testSplitEveryTwo() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Folio Split \(UUID())")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let urls = try await FolioDocument(pdf: makePDF([["1"], ["2"], ["3"], ["4"], ["5"]])).split(every: 2, into: folder, name: "Report")
        XCTAssertEqual(urls.map(\.lastPathComponent), ["Report 1.pdf", "Report 2.pdf", "Report 3.pdf"])
        XCTAssertEqual(urls.map { PDFDocument(url: $0)!.pageCount }, [2, 2, 1])
        XCTAssertEqual(texts(PDFDocument(url: urls[2])!), ["5"])
    }

    func testSplitNeverOverwrites() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let mine = folder.appendingPathComponent("Doc 2.pdf")
        try Data("keep".utf8).write(to: mine)
        let doc = FolioDocument(pdf: makePDF([["1"], ["2"]]))
        await assertThrowsAsync(try await doc.split(every: 1, into: folder, name: "Doc"))
        XCTAssertEqual(try Data(contentsOf: mine), Data("keep".utf8))
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("Doc 1.pdf").path))
    }

    /// Each file split off a protected document opens with its password, and a password PDFKit can't protect with writes none.
    func testSplitKeepsThePassword() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let doc = FolioDocument(pdf: makePDF([["1"], ["2"], ["3"]]))
        doc.newPassword = "pw"
        let pieces = try await doc.split(every: 2, into: folder, name: "Doc").map { try XCTUnwrap(PDFDocument(url: $0)) }
        XCTAssertEqual(pieces.map(\.isLocked), [true, true])
        XCTAssertEqual(pieces.map { $0.unlock(withPassword: "pw") }, [true, true])
        XCTAssertEqual(pieces.map(texts), [["1", "2"], ["3"]])
        doc.newRestrictions = .init(password: "perm")
        let whole = try await doc.split(every: 3, into: folder, name: "Restricted")
        let restricted = try XCTUnwrap(PDFDocument(url: whole[0]))
        XCTAssertTrue(restricted.unlock(withPassword: "pw"))
        XCTAssertFalse(restricted.allowsCopying)
        doc.newPassword = "密码"
        await assertThrowsAsync(try await doc.split(every: 2, into: folder, name: "Other"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("Other 1.pdf").path))
    }

    func testPagesFromFilesFitPhotosToPaper() {
        let pdfURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).pdf")
        makePDF([["One"], ["Two"]]).write(to: pdfURL)
        let photo = URL(fileURLWithPath: "/System/Library/Wallpapers/.default/DefaultAerial.jpg")   // 3840×2160
        let (pages, leftOut) = FolioDocument.pages(from: [pdfURL, photo, URL(fileURLWithPath: "/nowhere/Gone.pdf")])
        XCTAssertEqual(leftOut, ["Gone.pdf"])
        XCTAssertEqual(pages.count, 3)
        let paper = NSPrintInfo.shared.paperSize
        XCTAssertEqual(pages[2].bounds(for: .mediaBox).size, CGSize(width: paper.height, height: paper.width))
        XCTAssertEqual(pages[0].string?.trimmingCharacters(in: .whitespacesAndNewlines), "One")
    }

    /// Combine Files makes one PDF of PDFs and pictures, with a bookmark for each file over any the file has, whose links and
    /// bookmarks still go to their pages, and names the files it leaves out.
    func testCombineMakesOnePDFWithABookmarkForEachFile() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let report = FolioDocument(pdf: linked()), files = ["Letter.pdf", "Report.pdf", "Secret.pdf"].map(folder.appendingPathComponent)
        makePDF([["Dear Sam"]]).write(to: files[0])
        report.pdf.write(to: files[1])
        makePDF([["Hush"]]).write(to: files[2], withOptions: [.userPasswordOption: "pw", .ownerPasswordOption: "pw"])
        let photo = URL(fileURLWithPath: "/System/Library/Wallpapers/.default/DefaultAerial.jpg")
        let (doc, leftOut) = FolioDocument.combined(files + [photo])
        XCTAssertEqual(leftOut, ["Secret.pdf"])
        for pdf in try [XCTUnwrap(doc).pdf, XCTUnwrap(PDFDocument(data: XCTUnwrap(doc).snapshot(contentType: .pdf)))] {
            XCTAssertEqual(texts(pdf), ["Dear Sam", "Contents", "Two", "Chapter", ""])
            let files = try XCTUnwrap(pdf.outlineRoot?.kids)
            XCTAssertEqual(files.map(\.label), ["Letter", "Report", "DefaultAerial"])
            XCTAssertEqual(files.map { $0.target?.page.map(pdf.index(for:)) }, [0, 1, 4])
            XCTAssertEqual(files[1].kids?.map(\.label), ["Chapter"])
            XCTAssertEqual(files[1].kids?.map { $0.target?.page.map(pdf.index(for:)) }, [3])
            XCTAssertEqual(links(on: 1, of: pdf), [3, 2])
        }
        XCTAssertNil(FolioDocument.combined([files[2]]).doc)
    }

    /// The links of pages taken out go to the pages taken with them, and one to a page left behind goes.
    func testLinksOfPagesTakenOut() throws {
        let doc = FolioDocument(pdf: linked()), out = doc.extract([doc.pages[0], doc.pages[2]])
        for pdf in try [out, XCTUnwrap(PDFDocument(data: XCTUnwrap(out.dataRepresentation())))] { XCTAssertEqual(links(on: 0, of: pdf), [1]) }
        XCTAssertEqual(links(on: 0, of: doc.pdf), [2, 1])
    }

    /// A file of three pages, read back from its data: the first has links to the third and the second, and a bookmark goes to
    /// the third.
    private func linked() -> PDFDocument {
        let doc = FolioDocument(pdf: makePDF([["Contents"], ["Two"], ["Chapter"]]))
        for (row, page) in [2, 1].enumerated() {
            let link = PDFAnnotation(bounds: CGRect(x: 72, y: 700 - row * 30, width: 90, height: 20), forType: .link, withProperties: nil)
            link.action = PDFActionGoTo(destination: PDFDestination(page: doc.pages[page], at: CGPoint(x: 0, y: 700)))
            doc.pages[0].addAnnotation(link)
        }
        doc.addBookmark(to: doc.pages[2], label: "Chapter")
        return PDFDocument(data: doc.pdf.dataRepresentation()!)!
    }

    /// The pages the links on a page go to.
    private func links(on page: Int, of pdf: PDFDocument) -> [Int?] {
        (pdf.page(at: page)?.annotations ?? []).filter { $0.type == "Link" }.map { $0.target?.page.map(pdf.index(for:)) }
    }
}
