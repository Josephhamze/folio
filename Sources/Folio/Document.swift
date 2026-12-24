import PDFKit
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// A PDF open in a window. Every edit goes through `change`, so it can be undone and marks the document edited.
@Observable
final class FolioDocument: ReferenceFileDocument, @unchecked Sendable {
    static let readableContentTypes: [UTType] = [.pdf]

    var pdf: PDFDocument
    /// Goes up on every change, for the views that show what PDFKit changes without telling.
    var revision = 0
    /// The password that unlocked the file.
    var password: String?
    /// The password the file opened with, when it asked for one.
    var opensWith: String?
    /// What the file allowed without its permissions password as it was opened, when it was restricted, and that password
    /// once it's typed.
    var ownRestrictions: Restrictions?
    /// The password the file opens with once it's saved, when one was set here. Without one, it's saved as `pdf` is.
    var newPassword: String?
    /// What the file allows without its permissions password once it's saved, when that was set here.
    var newRestrictions: Restrictions?
    @ObservationIgnored weak var undo: UndoManager?
    /// The PDF that `saveWhole` has seen to.
    @ObservationIgnored private weak var savedWhole: PDFDocument?

    init() {
        pdf = PDFDocument()
        pdf.insert(Self.blankPage(), at: 0)
    }

    init(pdf: PDFDocument) {
        self.pdf = pdf
        noteRestrictions()
        mend()
    }

    /// A document of these pages, made for it or from others.
    convenience init(pages: [PDFPage]) {
        let pdf = PDFDocument()
        for page in pages { pdf.insert(page, at: pdf.pageCount) }
        self.init(pdf: pdf)
    }

    convenience init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents, let pdf = PDFDocument(data: data) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.init(pdf: pdf)
    }

    /// Puts back what Folio 1.0 lost of its marks where it saved them on version 27 (see `saveWhole`), for when they're changed:
    /// the font and colour of a text box, which the file has as a name, passed over by PDFKit, and that it has no frame; and
    /// the 2 points each of its lines was thick.
    private func mend() {
        guard !pdf.isLocked, let file = pdf.documentRef, file.numberOfPages > 0 else { return }
        for number in 1...file.numberOfPages {
            var marks: CGPDFArrayRef?
            guard let page = file.page(at: number)?.dictionary, CGPDFDictionaryGetArray(page, "Annots", &marks), let marks else { continue }
            for i in 0..<CGPDFArrayGetCount(marks) {
                var mark: CGPDFDictionaryRef?, style: CGPDFDictionaryRef?, font: UnsafePointer<CChar>?
                guard CGPDFArrayGetDictionary(marks, i, &mark), let mark else { continue }
                let lostFont = CGPDFDictionaryGetName(mark, "DA", &font)
                guard lostFont || CGPDFDictionaryGetDictionary(mark, "BS", &style) && CGPDFDictionaryGetCount(style!) == 0,
                      let marks = pdf.page(at: number - 1)?.annotations, marks.indices.contains(i) else { continue }
                if lostFont { marks[i].setValue("/" + String(cString: font!), forAnnotationKey: .defaultAppearance) }
                let border = PDFBorder()
                border.lineWidth = lostFont ? 0 : 2
                marks[i].border = border
            }
        }
    }

    /// Notes what a restricted file allows, which PDFKit tells only until the permissions password is typed.
    private func noteRestrictions() {
        guard pdf.isEncrypted, !pdf.isLocked, pdf.permissionsStatus == .user else { return }
        let changes = pdf.allowsDocumentChanges && pdf.allowsDocumentAssembly && pdf.allowsCommenting && pdf.allowsFormFieldEntry
        guard !(pdf.allowsPrinting && pdf.allowsCopying && changes) else { return }
        ownRestrictions = Restrictions(password: "", printing: pdf.allowsPrinting, copying: pdf.allowsCopying, changes: changes)
    }

    /// The system's paper size. iOS has none: Letter where the region measures in US units, A4 elsewhere.
    static var paper: CGSize {
        #if os(macOS)
        NSPrintInfo.shared.paperSize
        #else
        Locale.current.measurementSystem == .us ? CGSize(width: 612, height: 792) : CGSize(width: 595, height: 842)
        #endif
    }

    static func blankPage() -> PDFPage {
        let page = PDFPage()
        page.setBounds(CGRect(origin: .zero, size: paper), for: .mediaBox)
        return page
    }

    func snapshot(contentType: UTType) throws -> Data {
        var options: [PDFDocumentWriteOption: Any] = [:]
        if let newPassword {
            options[.userPasswordOption] = newPassword
            options[.ownerPasswordOption] = newPassword
        }
        if let newRestrictions {
            options[.ownerPasswordOption] = newRestrictions.password
            options[.accessPermissionsOption] = newRestrictions.permissions
        }
        guard !pdf.isLocked, let data = pdf.dataRepresentation(options: options) else { throw CocoaError(.fileWriteUnknown) }
        // PDFKit writes a file it can't protect, as with a password not in ASCII, unprotected, and says nothing: the file must
        // open only with its password, and keep to its restrictions until their password is given, or it isn't saved.
        if !options.isEmpty, PDFDocument(data: data).map(isProtected) != true { throw CocoaError(.fileWriteUnknown) }
        return data
    }

    /// Whether the file as saved opens only with the new password, and allows only what the new restrictions do until
    /// their password is given.
    private func isProtected(_ file: PDFDocument) -> Bool {
        guard file.isEncrypted, file.isLocked == (newPassword != nil), newPassword.map(file.unlock(withPassword:)) ?? true else { return false }
        guard let restrictions = newRestrictions else { return true }
        let changes = [file.allowsDocumentChanges, file.allowsDocumentAssembly, file.allowsCommenting, file.allowsFormFieldEntry]
        return file.permissionsStatus == .user && file.allowsPrinting == restrictions.printing && file.allowsCopying == restrictions.copying
            && changes.allSatisfy { $0 == restrictions.changes } && file.unlock(withPassword: restrictions.password)
            && file.permissionsStatus == .owner
    }

    func fileWrapper(snapshot: Data, configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: snapshot)
    }

    func unlock(_ password: String) -> Bool {
        // PDFKit says yes to any password for a file that's already open, where only the permissions password does anything.
        let opening = pdf.isLocked
        guard pdf.unlock(withPassword: password), opening || pdf.permissionsStatus == .owner else { return false }
        self.password = password
        if opening {
            opensWith = password
            mend()
        }
        if pdf.permissionsStatus == .owner { ownRestrictions?.password = password } else { noteRestrictions() }
        revision += 1
        return true
    }

    /// False while the file is locked, or restricted by its author and opened without the permissions password.
    var canEdit: Bool {
        _ = revision // an unlock changes the answer, and bumps this
        return !pdf.isLocked && (!pdf.isEncrypted || pdf.permissionsStatus == .owner
            || pdf.allowsDocumentChanges && pdf.allowsDocumentAssembly && pdf.allowsCommenting && pdf.allowsFormFieldEntry)
    }

    /// Runs `redo` and registers `revert` under `name`, in English, which Edit › Undo shows in the language Folio shows.
    /// Undoing registers the pair the other way round, so redo works. `quick` says PDFKit saves the change right in the quick
    /// way it has from version 27: see `saveWhole`.
    func change(_ name: String, quick: Bool = false, do redo: @escaping () -> Void, undo revert: @escaping () -> Void) {
        if !quick { saveWhole() }
        redo()
        revision += 1
        undo?.registerUndo(withTarget: self) { $0.change(name, quick: quick, do: revert, undo: redo) }
        undo?.setActionName(NSLocalizedString(name, comment: ""))
    }

    /// From version 27, PDFKit saves an opened file by adding what changed to its end, which is quick however long the file
    /// is, but loses the font of a text box, the thickness of a line and any change to the bookmarks. Once the file's list
    /// of pages has changed it writes the whole file, with all of them, as version 26 always does: a blank page put on the end
    /// and taken off again is enough, and leaves the file's own pages, and the page in view, alone.
    private func saveWhole() {
        guard #available(iOS 27, macOS 27, *), savedWhole !== pdf else { return }
        savedWhole = pdf
        let count = pdf.pageCount
        pdf.insert(PDFPage(), at: count)
        if pdf.pageCount > count { pdf.removePage(at: count) }
    }

    /// What a file allows without its permissions password. Changes are changing, assembling, commenting and filling in
    /// forms together, as Folio's own editing needs them all.
    struct Restrictions: Equatable {
        var password: String
        var printing = false, copying = false, changes = false

        /// PDFKit's permission bits, which the Mac's PDFKit has as a plain enum, not a set. Screen readers may always read.
        var permissions: UInt {
            var allowed: [PDFAccessPermissions] = [.allowsContentAccessibility]
            if printing { allowed += [.allowsLowQualityPrinting, .allowsHighQualityPrinting] }
            if copying { allowed.append(.allowsContentCopying) }
            if changes { allowed += [.allowsDocumentChanges, .allowsDocumentAssembly, .allowsCommenting, .allowsFormFieldEntry] }
            return allowed.reduce(UInt(0)) { $0 | $1.rawValue }
        }
    }

    /// Sets the password that opens the file once it's saved, and what it allows without its permissions password, taking
    /// off each that's nil. PDFKit saves a protected file with its own protection, whatever it's asked, so the pages of one
    /// move into a document without any, with its bookmarks, title and other attributes.
    func setPassword(_ new: String?, restrictions: Restrictions?) {
        let (old, plain) = ((pdf: pdf, password: newPassword, restrictions: newRestrictions), pdf.isEncrypted ? PDFDocument() : pdf)
        if plain !== old.pdf {
            // The bookmarks are copied before the pages move, while they still find them.
            plain.outlineRoot = pdf.outlineRoot.map(Self.copied)
            plain.documentAttributes = pdf.documentAttributes
        }
        change(new == nil && restrictions == nil ? "Remove Password" : "Set Password", do: {
            if plain !== old.pdf {
                self.pin()
                Self.move(from: old.pdf, to: plain)
            }
            (self.pdf, self.newPassword, self.newRestrictions) = (plain, new, restrictions)
        }, undo: {
            if plain !== old.pdf { Self.move(from: plain, to: old.pdf) }
            (self.pdf, self.newPassword, self.newRestrictions) = old
        })
    }

    /// Adds a bookmark to the top of `page`, among the others by their pages, as one change.
    func addBookmark(to page: PDFPage, label: String) {
        let root = pdf.outlineRoot ?? PDFOutline(), had = pdf.outlineRoot != nil, item = PDFOutline(), index = pdf.index(for: page)
        item.label = label
        item.destination = PDFDestination(page: page, at: CGPoint(x: 0, y: page.bounds(for: .cropBox).maxY))
        let at = root.kids?.firstIndex { ($0.target?.page).map(pdf.index(for:)) ?? -1 > index } ?? root.numberOfChildren
        change("Add Bookmark", do: {
            if !had { self.pdf.outlineRoot = root }
            root.insertChild(item, at: at)
        }, undo: {
            item.removeFromParent()
            if !had { self.pdf.outlineRoot = nil }
        })
    }

    func renameBookmark(_ item: PDFOutline, to label: String) {
        let old = item.label
        guard label != old else { return }
        change("Rename Bookmark", do: { item.label = label }, undo: { item.label = old })
    }

    /// Deletes the bookmark, and those under it.
    func deleteBookmark(_ item: PDFOutline) {
        guard let parent = item.parent else { return }
        let at = item.index
        change("Delete Bookmark", do: { item.removeFromParent() }, undo: { parent.insertChild(item, at: at) })
    }

    /// What the file says about itself, which other apps and searches show, in Properties…' order.
    static let propertyKeys: [PDFDocumentAttribute] = [.titleAttribute, .authorAttribute, .subjectAttribute, .keywordsAttribute]

    /// Each of the file's properties as typed: its keywords, which PDFKit keeps as a list, separated by commas.
    var properties: [String] { Self.typed(pdf.documentAttributes ?? [:]) }

    /// Sets the properties, in `propertyKeys`' order, taking off each one left empty.
    func setProperties(_ values: [String]) {
        let old = pdf.documentAttributes
        var new = old ?? [:]
        for (key, value) in zip(Self.propertyKeys, values) {
            let value = value.trimmingCharacters(in: .whitespacesAndNewlines), words = Self.words(value)
            new[key] = key == .keywordsAttribute ? (words.isEmpty ? nil : words) : (value.isEmpty ? nil : value)
        }
        guard Self.typed(new) != properties else { return }
        change("Change Properties", do: { self.pdf.documentAttributes = new }, undo: { self.pdf.documentAttributes = old })
    }

    private static func typed(_ attributes: [AnyHashable: Any]) -> [String] {
        propertyKeys.map { key in
            let value = attributes[key] as? [String] ?? (attributes[key] as? String).map { [$0] } ?? []
            return key == .keywordsAttribute ? words(value.joined(separator: ",")).joined(separator: ", ") : value.joined()
        }
    }

    private static func words(_ keywords: String) -> [String] {
        keywords.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    /// Moves every page from one document to the other.
    private static func move(from: PDFDocument, to: PDFDocument) {
        while from.pageCount > 0, let page = from.page(at: 0) {
            from.removePage(at: 0)
            to.insert(page, at: to.pageCount)
        }
    }

    /// A copy of the bookmarks, each to the same page. A file's own bookmark finds its page through the file, so loses it
    /// once the page leaves; the copy holds the page.
    private static func copied(_ outline: PDFOutline) -> PDFOutline {
        let copy = PDFOutline()
        (copy.label, copy.isOpen) = (outline.label, outline.isOpen)
        if let to = outline.target, let page = to.page {
            copy.destination = PDFDestination(page: page, at: to.point)
        } else {
            copy.action = outline.action
        }
        for i in 0..<outline.numberOfChildren { outline.child(at: i).map { copy.insertChild(copied($0), at: copy.numberOfChildren) } }
        return copy
    }

    // MARK: Pages

    var pages: [PDFPage] { (0..<pdf.pageCount).compactMap { pdf.page(at: $0) } }

    /// Puts these pages in the document, in this order, and a bookmark to a page in `replacing` on the page that replaces it.
    /// Undo puts the same page objects back as they were, and the bookmarks with them.
    func setPages(_ new: [PDFPage], name: String, replacing: [PDFPage: PDFPage] = [:]) {
        let old = pages, back = Dictionary(uniqueKeysWithValues: replacing.map { ($1, $0) })
        change(name, do: { self.fill(new, replacing: replacing) }, undo: { self.fill(old, replacing: back) })
    }

    private func fill(_ list: [PDFPage], replacing: [PDFPage: PDFPage]) {
        NotificationCenter.default.post(name: .pagesChanging, object: pdf)
        pin(replacing)
        while pdf.pageCount > 0 { pdf.removePage(at: pdf.pageCount - 1) }
        for page in list { pdf.insert(page, at: pdf.pageCount) }
    }

    /// Points each bookmark, and each link to a page, at the page itself, or at the page that replaces it, as the pages are
    /// about to leave: one the file came with finds its page through the file, so would lose it, and open the first page
    /// once saved.
    private func pin(_ replacing: [PDFPage: PDFPage] = [:]) {
        func pinned(_ to: PDFDestination?) -> PDFDestination? {
            guard let to, let page = to.page else { return nil }
            return PDFDestination(page: replacing[page] ?? page, at: to.point)
        }
        func walk(_ item: PDFOutline) {
            if let to = pinned(item.destination) {
                item.destination = to
            } else if let to = pinned((item.action as? PDFActionGoTo)?.destination) {
                item.action = PDFActionGoTo(destination: to)
            }
            for i in 0..<item.numberOfChildren { item.child(at: i).map(walk) }
        }
        pdf.outlineRoot.map(walk)
        for link in (pages + replacing.values).flatMap(\.annotations) where link.type == "Link" {
            if let to = pinned(link.destination) {
                link.destination = to
            } else if let to = pinned((link.action as? PDFActionGoTo)?.destination) {
                link.action = PDFActionGoTo(destination: to)
            }
        }
    }

    func rotate(_ chosen: [PDFPage], by degrees: Int) {
        // PDFKit keeps the words of a text box upright as its page turns, so the box takes their shape again, around its
        // middle. One read from a file has the look the file gives it, which turns with the page.
        let boxes = chosen.flatMap(\.annotations).filter { $0.type == "FreeText" && !$0.hasAppearanceStream }
        let turn = { (by: Int) in
            chosen.forEach { $0.rotation = ($0.rotation + by + 360) % 360 }
            for box in boxes where by % 180 != 0 {
                let old = box.bounds
                box.bounds = CGRect(x: old.midX - old.height / 2, y: old.midY - old.width / 2, width: old.height, height: old.width)
            }
        }
        change("Rotate", do: { turn(degrees) }, undo: { turn(-degrees) })
    }

    func delete(_ doomed: [PDFPage]) {
        setPages(pages.filter { !doomed.contains($0) }, name: "Delete Pages")
    }

    func insert(_ new: [PDFPage], at index: Int) {
        var list = pages
        list.insert(contentsOf: new, at: min(index, list.count))
        setPages(list, name: "Insert Pages")
    }

    /// Moves the pages, in their document order, to `index`: a slot in the list as it is before they leave it.
    func move(_ moving: [PDFPage], to index: Int) {
        let list = pages, index = min(index, list.count)
        var rest = list.filter { !moving.contains($0) }
        rest.insert(contentsOf: list.filter { moving.contains($0) }, at: index - list[..<index].filter { moving.contains($0) }.count)
        setPages(rest, name: "Move Pages")
    }

    /// Copies of these pages, in document order, in a new document.
    func extract(_ chosen: [PDFPage]) -> PDFDocument {
        let from = pages.filter(chosen.contains), copies = from.map { $0.copy() as! PDFPage }, copy = Dictionary(uniqueKeysWithValues: zip(from, copies))
        // A link goes to the copy of its page. One to a page left behind would open the first page, so it goes.
        for (page, new) in zip(from, copies) {
            for (link, its) in zip(page.annotations, new.annotations) where link.type == "Link" {
                guard let to = link.target, let page = to.page else { continue }
                if let there = copy[page] { its.destination = PDFDestination(page: there, at: to.point) } else { new.removeAnnotation(its) }
            }
        }
        return FolioDocument(pages: copies).pdf
    }

    /// The password a file made from this one's pages opens with: the one set here, or the one this one opened with.
    var keptPassword: String? { newPassword ?? (pdf.isEncrypted ? opensWith : nil) }
    /// The restrictions a file made from this one's pages keeps: those set here, or this one's own, once their password's
    /// typed. Until it is, nothing can be made from a restricted file.
    var keptRestrictions: Restrictions? {
        newRestrictions ?? (pdf.isEncrypted ? ownRestrictions.flatMap { $0.password.isEmpty ? nil : $0 } : nil)
    }

    /// Writes the pages into files of `count` pages each, in `folder`: "<name> 1.pdf", "<name> 2.pdf" and so on, each with
    /// the kept password and restrictions. It writes over no file: when one of the names is taken, it throws
    /// before writing any. When a file can't be written, it takes back those it wrote, so trying again finds the names free.
    /// The pages are copied here, into documents of their own, and the files written away from the window.
    @MainActor func split(every count: Int, into folder: URL, name: String) async throws -> [URL] {
        let all = pages, starts = Array(stride(from: 0, to: all.count, by: count))
        let urls = starts.indices.map { folder.appendingPathComponent("\(name) \($0 + 1).pdf") }
        if let taken = urls.first(where: { FileManager.default.fileExists(atPath: $0.path) }) {
            throw CocoaError(.fileWriteFileExists, userInfo: [NSFilePathErrorKey: taken.path])
        }
        let pieces = starts.map { start in
            let piece = FolioDocument(pdf: extract(Array(all[start..<min(start + count, all.count)])))
            (piece.newPassword, piece.newRestrictions) = (keptPassword, keptRestrictions)
            return piece
        }
        return try await Task.detached {
            var written: [URL] = []
            do {
                for (piece, url) in zip(pieces, urls) {
                    try piece.snapshot(contentType: .pdf).write(to: url, options: .withoutOverwriting)
                    written.append(url)
                }
            } catch {
                written.forEach { try? FileManager.default.removeItem(at: $0) }
                throw error
            }
            return urls
        }.value
    }

    /// Pages from files, and the names of the files that gave none. Each file is read whole at once, while a file chosen in a
    /// panel may still be read.
    static func pages(from urls: [URL]) -> (pages: [PDFPage], leftOut: [String]) {
        let files = urls.map { (name: $0.lastPathComponent, pages: opened($0)?.pages ?? []) }
        return (files.flatMap(\.pages), files.filter(\.pages.isEmpty).map(\.name))
    }

    /// A PDF's pages, or a picture on a page of its own.
    static func pages(from data: Data, isPDF: Bool) -> [PDFPage] { opened(data, isPDF: isPDF)?.pages ?? [] }

    /// One document of the files' pages, in the files' order, with a bookmark for each file, over any of its own, and the names
    /// of the files that gave no pages. Nil when none did.
    static func combined(_ urls: [URL]) -> (doc: FolioDocument?, leftOut: [String]) {
        let files = urls.map { (url: $0, doc: opened($0)) }, root = PDFOutline()
        let doc = FolioDocument(pages: files.flatMap { $0.doc?.pages ?? [] })
        for file in files {
            guard let first = file.doc?.pages.first else { continue }
            let item = file.doc?.pdf.outlineRoot ?? PDFOutline()
            item.label = file.url.deletingPathExtension().lastPathComponent
            item.destination = PDFDestination(page: first, at: CGPoint(x: 0, y: first.bounds(for: .cropBox).maxY))
            root.insertChild(item, at: root.numberOfChildren)
        }
        doc.pdf.outlineRoot = root
        return (doc.pdf.pageCount > 0 ? doc : nil, files.filter { $0.doc == nil }.map(\.url.lastPathComponent))
    }

    /// Says which files gave no pages, and why they may not.
    static func telling(_ leftOut: [String]) -> String {
        String(localized: "Left out \(leftOut.formatted()): a PDF with a password or restrictions gives no pages")
    }

    private static func opened(_ url: URL) -> FolioDocument? {
        (try? Data(contentsOf: url)).flatMap { opened($0, isPDF: UTType(filenameExtension: url.pathExtension)?.conforms(to: .pdf) == true) }
    }

    /// A PDF, or a picture on a page of its own, to take its pages from: its links and bookmarks go with them. Nil for a PDF
    /// with a password or restrictions, or data that can't be read.
    private static func opened(_ data: Data, isPDF: Bool) -> FolioDocument? {
        guard isPDF else { return NSImage(data: data).flatMap(page(from:)).map { FolioDocument(pages: [$0]) } }
        guard let pdf = PDFDocument(data: data), pdf.hasFullRights else { return nil }
        let doc = FolioDocument(pdf: pdf)
        doc.pin()
        return doc
    }

    /// A picture fitted to a page of the system's paper size, turned landscape for a wide picture.
    static func page(from image: NSImage) -> PDFPage? {
        let size = image.size.width > image.size.height ? CGSize(width: paper.height, height: paper.width) : paper
        #if os(iOS)
        // Drawn upright, as it's seen: a phone keeps a photo on its side, with a note to turn it. And no finer than the page
        // printed at 300 dpi: a camera's photo as it comes would make a page of tens of megabytes.
        let pixels = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let fit = min(1, max(size.width, size.height) * 300 / 72 / max(pixels.width, pixels.height, 1))
        let drawn = CGSize(width: max(1, (pixels.width * fit).rounded()), height: max(1, (pixels.height * fit).rounded()))
        let format = UIGraphicsImageRendererFormat()
        (format.scale, format.opaque) = (1, true)
        let picture = UIGraphicsImageRenderer(size: drawn, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: drawn))
            image.draw(in: CGRect(origin: .zero, size: drawn))
        }
        #else
        let picture = image
        #endif
        return PDFPage(image: picture, options: [.mediaBox: CGRect(origin: .zero, size: size), .compressionQuality: 0.8])
    }

    /// A scan's page: the paper's own shape, the biggest that fits the system's paper size, turned landscape for a wide one.
    /// A receipt makes a long, narrow page and a business card a wide one.
    static func scanSize(_ picture: CGSize) -> CGSize {
        let paper = picture.width > picture.height ? CGSize(width: paper.height, height: paper.width) : paper
        let fit = min(paper.width / max(picture.width, 1), paper.height / max(picture.height, 1))
        return CGSize(width: picture.width * fit, height: picture.height * fit)
    }

    /// A scan's page, filled by its picture kept as a JPEG, with these lines of text read on it under it, invisible.
    static func page(scanned picture: CGImage, text: [(text: String, box: CGRect)]) -> PDFPage? {
        let page = PDFPage()
        page.setBounds(CGRect(origin: .zero, size: scanSize(CGSize(width: picture.width, height: picture.height))), for: .mediaBox)
        return asJPEG(picture).flatMap { rebuilt(page, text: text, over: $0) }
    }

    #if os(iOS)
    /// The photos chosen in Photos' picker, each on a page of its own, in the order chosen: none for Cancel.
    @MainActor static func pagesOfChosenPhotos() async -> [PDFPage] {
        await PhotoPicker().choose().flatMap { Self.pages(from: $0, isPDF: false) }
    }
    #endif
}

extension [URL] {
    /// In the order of their names, as Finder and Files list them.
    var inOrder: [URL] { sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending } }
}

#if os(iOS)
/// What's on top of the key window, for a picker or the scanner to show over whatever is on screen, once it's done coming
/// or going: UIKit holds back a presentation over a controller still coming or going, as a new document is while it
/// opens on iOS 27, and shows it after its caller has taken it for dropped.
@MainActor func topController() async -> UIViewController? {
    var top = UIApplication.shared.connectedScenes.lazy.compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }.first
    while let shown = top?.presentedViewController { top = shown }
    guard let coordinator = top?.transitionCoordinator else { return top }
    let waited = await withCheckedContinuation { done in
        if !coordinator.animate(alongsideTransition: nil, completion: { _ in done.resume(returning: true) }) { done.resume(returning: false) }
    }
    return waited ? await topController() : top
}

/// Photos' picker, shown over whatever is on screen, for one call to wait on: Create from Photos shows it over the launch
/// screen, or on iOS 27 as the new document opens, and Organize Pages to insert photos, with no SwiftUI state to hang it on.
private final class PhotoPicker: NSObject, PHPickerViewControllerDelegate {
    private var chosen: CheckedContinuation<[PHPickerResult], Never>?

    /// The photos chosen, in the order chosen, as their files' data: none for Cancel.
    @MainActor func choose() async -> [Data] {
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        configuration.selection = .ordered
        configuration.selectionLimit = 0
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        guard let top = await topController() else { return [] }
        let results = await withCheckedContinuation { chosen = $0; top.present(picker, animated: true) }
        var photos: [Data] = []
        for result in results {
            let data = await withCheckedContinuation { (loaded: CheckedContinuation<Data?, Never>) in
                _ = result.itemProvider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in loaded.resume(returning: data) }
            }
            if let data { photos.append(data) }
        }
        return photos
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        // Once it's gone, so the document made of them can show.
        picker.dismiss(animated: true) { [self] in
            chosen?.resume(returning: results)
            chosen = nil
        }
    }
}
#endif

extension PDFDocument {
    /// False for a file its author restricted, open without the permissions password: pages or a file made from it, or a
    /// new password, would go without what the author forbids.
    var hasFullRights: Bool {
        !isLocked && (permissionsStatus == .owner || allowsPrinting && allowsCopying && allowsContentAccessibility
            && allowsDocumentChanges && allowsDocumentAssembly && allowsCommenting && allowsFormFieldEntry)
    }
}
