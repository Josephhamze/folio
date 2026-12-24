import PDFKit
import SwiftUI
import UniformTypeIdentifiers

/// A window's state: its document, its page view and what the window shows.
@Observable
final class Viewer {
    enum Pane: String, CaseIterable, Identifiable {
        /// Matches is there while Find has words to look for.
        case thumbnails = "Thumbnails", bookmarks = "Bookmarks", comments = "Comments", matches = "Matches"

        var id: Self { self }
        var symbol: String {
            switch self {
            case .thumbnails: "rectangle.grid.1x2"
            case .bookmarks: "bookmark"
            case .comments: "text.bubble"
            case .matches: "magnifyingglass"
            }
        }
    }

    enum Sheet: Hashable, Identifiable {
        /// The pad for the sign tool's signature, the initial tool's initials, or the stamp tool's stamp.
        case signature(Tool)
        case protect, properties, split

        var id: Self { self }
    }

    let doc: FolioDocument
    @ObservationIgnored lazy var canvas = Canvas(viewer: self)
    var pane = Pane.thumbnails
    /// Whether the panes show, on iOS, where they're an inspector.
    var showsPanes = false
    var organizing = false
    var selection: Set<PDFPage> = []
    /// Whether Insert from File… is choosing its files.
    var choosingPages = false
    #if os(iOS)
    /// Whether Markup's tools show in place of the reading bar: any tool but Select starts it, and Done ends it. Marks can be
    /// picked only then. It ends Find, whose field it takes the place of.
    var markingUp = false {
        didSet { if markingUp { finding = false; query = "" } }
    }
    /// Whether the find field shows in place of the reading bar.
    var finding = false
    #endif
    /// The pages Extract Pages… copied out, or on iOS the document itself for Save a Copy…, while the window saves them.
    var extracted: FolioDocument?
    var readMode = false
    var sheet: Sheet?
    var busy: String?
    /// A line shown over the pages for four seconds.
    var message: String? {
        didSet {
            guard let message else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(4))
                if self.message == message { self.message = nil }
            }
        }
    }
    /// Picking a tool puts down the selected mark: at once, so a tool that places a mark can then select it. On iOS any tool
    /// but Select starts Markup.
    var tool = Tool.select {
        didSet {
            canvas.selected = nil
            #if os(iOS)
            if tool != .select { markingUp = true }
            #endif
        }
    }
    /// The mark the select tool picked, for the views: the page view's `selected`.
    var mark: PDFAnnotation?
    /// The text box being typed into.
    var typing: PDFAnnotation?
    /// The index of the page in view.
    var pageIndex = 0
    /// A note just added, whose comment field takes the keys.
    var focusNote: PDFAnnotation?
    /// The note whose comment is being typed, and what commits the words.
    @ObservationIgnored var comment: (note: PDFAnnotation, commit: () -> Void)?
    var query = ""
    private(set) var matches: [PDFSelection] = []
    private(set) var match = 0
    /// The search under way.
    private var finder: Finder?
    /// The document's pages as the search began.
    @ObservationIgnored private var searched: [PDFPage] = []
    /// The pane the matches took the place of.
    @ObservationIgnored private var aside: Pane?

    init(doc: FolioDocument) {
        self.doc = doc
    }

    /// Picks a tool, first asking for the signature, initials or stamp it places while none is saved. On iOS it says how to
    /// place one.
    func pick(_ tool: Tool) {
        let places = [Tool.sign, .initial, .stamp].contains(tool)
        if places, Signature[tool] == nil {
            sheet = .signature(tool)
            return
        }
        self.tool = tool
        #if os(iOS)
        if places { message = String(localized: "Tap where it goes, or drag to size it") }
        #endif
    }

    #if os(iOS)
    /// Ends Markup and Organize Pages, which iPad's keys can start one over the other, for reading.
    func backToReading() {
        if organizing { organize() } else { settle() }
        tool = .select
        markingUp = false
    }
    #endif

    /// Looks for the words, in place of any search under way, and lists the matches in the panes. PDFKit looks a few pages at a
    /// time, so a long file, which takes seconds the first time, doesn't hold up the window. Until it's done, the matches
    /// stay those of the words before. Then it goes to the first, unless it's `staying` on the page in view.
    func find(staying: Bool = false) {
        finder = nil
        doc.pdf.cancelFindString()
        searched = doc.pages
        guard !query.isEmpty else {
            if pane == .matches { pane = aside ?? .thumbnails }
            aside = nil
            return found([])
        }
        if aside == nil { (aside, pane) = (pane, .matches) }
        let finder = Finder { [weak self] finder in
            guard let self, self.finder === finder else { return }
            self.finder = nil
            found(finder.matches, staying: staying)
        }
        (self.finder, doc.pdf.delegate) = (finder, finder)
        doc.pdf.beginFindStrings(query == query.inRadicals ? [query] : [query, query.inRadicals], withOptions: .caseInsensitive)
    }

    /// Looks again once pages have come, gone or moved: a match on a page that's gone leads nowhere.
    func findAgain() {
        if !query.isEmpty, doc.pages != searched { find(staying: true) }
    }

    private func found(_ new: [PDFSelection], staying: Bool = false) {
        matches = new
        match = staying ? new.firstIndex { doc.pdf.number(of: $0.pages.first) ?? 0 > pageIndex } ?? 0 : 0
        showMatch(staying: staying)
    }

    func goToMatch(_ index: Int) {
        match = index
        showMatch()
        #if os(iOS)
        // On iPhone the panes cover the page.
        if UIDevice.current.userInterfaceIdiom == .phone { showsPanes = false }
        #endif
    }

    func step(_ by: Int) {
        guard !matches.isEmpty else { return }
        match = (match + by + matches.count) % matches.count
        showMatch()
    }

    private func showMatch(staying: Bool = false) {
        for (index, selection) in matches.enumerated() { selection.color = index == match ? .systemOrange : .systemYellow }
        canvas.highlightedSelections = matches
        guard !staying, matches.indices.contains(match) else { return canvas.clearSelection() }
        canvas.setCurrentSelection(matches[match], animate: true)
        canvas.go(to: matches[match])
    }

    /// Goes to the page with this number, counting from 1; past either end, to that end.
    func go(toPage number: Int) {
        let count = doc.pdf.pageCount
        guard count > 0, let page = doc.pdf.page(at: min(max(number, 1), count) - 1) else { return }
        canvas.go(to: page)
    }

    /// The page to open at when the pages first show, where the file was left last time, or when another PDF's take their place.
    @ObservationIgnored var resume: Int?

    /// Puts the pages in the page view, unless the file is locked: PDFKit would ask for its password a second time.
    func showPages() {
        let pdf = doc.pdf.isLocked ? nil : doc.pdf
        guard canvas.document !== pdf else { return }
        if canvas.document != nil, resume == nil { resume = pageIndex }
        canvas.document = pdf
        guard pdf != nil, let resume else { return }
        self.resume = nil
        // Once PDFKit has laid the pages out, which would put the first back in view.
        DispatchQueue.main.async { self.go(toPage: resume + 1) }
    }

    /// The page this file was left on.
    static func lastPage(of url: URL) -> Int? {
        (UserDefaults.standard.dictionary(forKey: "pages") as? [String: Int])?[url.path]
    }

    /// Remembers the page this file was left on, to reopen it there. On the Mac only recent files keep theirs, so the list
    /// never outgrows File › Open Recent.
    /// shortcut: iOS has no recent files, and its sandbox can't see a closed file in another app's storage to tell whether it's
    /// gone, so there every file keeps its page, a short line each. Prune by count if that ever matters.
    static func remember(page index: Int, of url: URL) {
        var pages = UserDefaults.standard.dictionary(forKey: "pages") as? [String: Int] ?? [:]
        #if os(macOS)
        let recent = Set(NSDocumentController.shared.recentDocumentURLs.map(\.path))
        pages = pages.filter { recent.contains($0.key) }
        #endif
        pages[url.path] = index
        UserDefaults.standard.set(pages, forKey: "pages")
    }

    /// Shows this pane, in the inspector on iOS.
    func show(_ pane: Pane) {
        self.pane = pane
        showsPanes = true
    }

    /// Bookmarks the page in view, named after its number, and shows the bookmarks.
    func addBookmark() {
        guard let page = doc.pdf.page(at: pageIndex) else { return }
        doc.addBookmark(to: page, label: String(localized: "Page \(pageIndex + 1)"))
        show(.bookmarks)
    }

    /// Ends the typing, commits the comment being typed and records the form fills, for when the document closes or the app
    /// leaves the screen.
    func settle() {
        canvas.finishEditing()
        canvas.commitFields()
        comment?.commit()
    }

    var matchLabel: String {
        if query.isEmpty || matches.isEmpty && finder != nil { return "" }
        return matches.isEmpty ? String(localized: "No matches") : String(localized: "\(match + 1) of \(matches.count)")
    }

    /// The pages that page commands act on: the selected ones while organizing, otherwise the one in view.
    var targetPages: [PDFPage] {
        organizing ? doc.pages.filter(selection.contains) : [canvas.currentPage].compactMap { $0 }
    }

    #if os(macOS)
    /// Where a ⇧ click's range starts: the page of the last plain or ⌘ click.
    @ObservationIgnored private var anchor: PDFPage?

    func click(_ page: PDFPage, modifiers: NSEvent.ModifierFlags) {
        let pages = doc.pages
        if modifiers.contains(.shift), let anchor, let from = pages.firstIndex(of: anchor), let to = pages.firstIndex(of: page) {
            selection = Set(pages[min(from, to)...max(from, to)])
            return
        }
        if modifiers.contains(.command) { selection.formSymmetricDifference([page]) } else { selection = [page] }
        anchor = page
    }
    #endif

    /// Moves the selection, or only the dragged page when it isn't selected, in front of `target`, or to the end.
    func drop(_ dragged: PDFPage, before target: PDFPage?) {
        let moving = selection.contains(dragged) ? Array(selection) : [dragged]
        if let target, moving.contains(target) { return }
        doc.move(moving, to: target.flatMap { doc.pages.firstIndex(of: $0) } ?? doc.pdf.pageCount)
    }

    /// What a page carries when it's dragged in the organizer: the document it's in, and its place there.
    func dragged(_ page: PDFPage) -> String { "\(UInt(bitPattern: ObjectIdentifier(doc))) \(doc.pdf.index(for: page))" }

    /// Moves the page `item` names, dragged in this window's organizer, as a dragged page moves. Other text dropped there, or
    /// a page from another window, moves nothing.
    func drop(_ item: String, before target: PDFPage?) -> Bool {
        let parts = item.split(separator: " "), pages = doc.pages
        guard isIdle, parts.count == 2, parts[0] == "\(UInt(bitPattern: ObjectIdentifier(doc)))", let index = Int(parts[1]),
              pages.indices.contains(index) else { return false }
        drop(pages[index], before: target)
        return true
    }

    /// Starts organizing, with no page selected, or ends it showing the first selected page.
    func organize() {
        settle()
        canvas.selected = nil   // out of sight, it would still take the Delete key
        if organizing, let first = targetPages.first { canvas.go(to: first) }
        selection = []
        organizing.toggle()
    }

    /// Puts pages after the last target page, selected while organizing.
    func insert(_ pages: [PDFPage]) {
        guard !pages.isEmpty else { return }
        doc.insert(pages, at: (targetPages.last.flatMap { doc.pages.firstIndex(of: $0) } ?? doc.pdf.pageCount - 1) + 1)
        if organizing { selection = Set(pages) }
    }

    /// Puts a scan's pages after the target pages, or in place of every page of a document made for it, once the words on
    /// those with no text are read, so Find finds them and they can be selected and copied. It shows how far it's got, then
    /// says on how many pages it read words.
    @MainActor func insertScanned(_ pages: [PDFPage], replacingAll: Bool = false) async {
        guard !pages.isEmpty else { return }
        settle()
        busy = String(localized: "Recognizing text…")
        let read = await FolioDocument.recognized(pages.filter(\.hasNoText)) { done, count in
            busy = String(localized: "Recognizing text… \(done + 1) of \(count)")
        }
        busy = nil
        let scan = pages.map { read[$0] ?? $0 }
        if replacingAll { doc.setPages(scan, name: "Scan Document") } else { insert(scan) }
        guard !read.isEmpty else { return }
        message = read.count == 1 ? String(localized: "Recognized the text on 1 page") : String(localized: "Recognized the text on \(read.count) pages")
    }

    /// Puts the pages of PDFs and pictures another device hands over, such as a scan from an iPhone by Continuity Camera,
    /// after the target pages, in their order, as a scan goes in. False when the document takes no changes now.
    func importItems(_ providers: [NSItemProvider]) -> Bool {
        guard isIdle else { return false }
        Task { @MainActor in
            var pages: [PDFPage] = []
            for provider in providers {
                guard let type = provider.registeredContentTypes.first(where: { $0.conforms(to: .pdf) || $0.conforms(to: .image) }) else { continue }
                let data = await withCheckedContinuation { (done: CheckedContinuation<Data?, Never>) in
                    _ = provider.loadDataRepresentation(forTypeIdentifier: type.identifier) { data, _ in done.resume(returning: data) }
                }
                pages += data.map { FolioDocument.pages(from: $0, isPDF: type.conforms(to: .pdf)) } ?? []
            }
            if pages.isEmpty { message = String(localized: "Found no pages to insert: a PDF with a password or restrictions gives none") } else { await insertScanned(pages) }
        }
        return true
    }

    /// Copies the target pages into a document of their own, for the window to save. Pages of a protected file stay
    /// protected: by its new password and restrictions, or its own.
    func extract() {
        settle()
        let pages = FolioDocument(pdf: doc.extract(targetPages))
        (pages.newPassword, pages.newRestrictions) = (doc.keptPassword, doc.keptRestrictions)
        extracted = pages
    }

    /// A PDF can't be saved without a page, so the last ones stay.
    var canDelete: Bool { doc.canEdit && !targetPages.isEmpty && targetPages.count < doc.pdf.pageCount }

    func deletePages() {
        doc.delete(targetPages)
        selection = []
    }

    /// Whether the document takes changes now: it can be edited, and nothing is working on it.
    var isIdle: Bool { doc.canEdit && busy == nil }

    /// Whether Add to Every Page has a mark to copy, and pages to copy it to.
    var canAddToEveryPage: Bool {
        _ = doc.revision   // pages come and go without telling
        return isIdle && mark != nil && doc.pdf.pageCount > 1
    }

    /// Copies the selected mark onto every other page, once the words being typed are in, and says onto how many.
    func addToEveryPage() {
        settle()
        guard let mark = canvas.selected else { return }
        let count = doc.addToEveryPage(mark)
        message = count == 1 ? String(localized: "Added to 1 more page") : String(localized: "Added to \(count) more pages")
    }

    /// Reads the words on the pages that have no text, showing how far it's got, then says how it went.
    func recognizeText() {
        settle()
        busy = String(localized: "Recognizing text…")
        Task { @MainActor in
            let (read, of) = await doc.recognizeText { done, count in self.busy = String(localized: "Recognizing text… \(done + 1) of \(count)") }
            busy = nil
            message = of == 0 ? String(localized: "Every page has its text already") : read == 0 ? String(localized: "Found no text to recognize")
                : read == 1 ? String(localized: "Recognized the text on 1 page") : String(localized: "Recognized the text on \(read) pages")
        }
    }

    /// Burns in the redaction marks, showing it's at work, then says how it went.
    func applyRedactions() {
        settle()
        busy = String(localized: "Applying redactions…")
        Task { @MainActor in
            let count = await doc.applyRedactions()
            busy = nil
            message = count.map { $0 == 1 ? String(localized: "Redacted 1 page") : String(localized: "Redacted \($0) pages") }
                ?? String(localized: "Couldn't apply the redactions")
        }
    }

    /// Makes the marks part of the pages, showing it's at work, then says so.
    func flatten() {
        settle()
        busy = String(localized: "Flattening marks…")
        Task { @MainActor in
            let done = await doc.flatten()
            busy = nil
            message = done ? String(localized: "The marks are now part of the pages") : String(localized: "Couldn't flatten the marks")
        }
    }

    /// Rewrites the document smaller, and says by how much, or that it can't be.
    func reduceFileSize() {
        settle()
        busy = String(localized: "Reducing file size…")
        Task { @MainActor in
            let sizes = await doc.reduceFileSize()
            busy = nil
            guard let sizes else { return message = String(localized: "Couldn't make it any smaller") }
            let size = { (bytes: Int) in ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file) }
            message = "\(size(sizes.before)) → \(size(sizes.after))"
        }
    }
}

struct DocumentView: View {
    @State var viewer: Viewer
    /// Where the document is saved, if it is.
    let url: URL?
    /// What files made from the document are named after.
    private var name: String { url?.deletingPathExtension().lastPathComponent ?? String(localized: "Untitled") }
    @FocusState private var searching: Bool
    @Environment(\.undoManager) private var undoManager
    @AppStorage("darkPages") private var darkPages = false
    #if os(macOS)
    @State private var columns = NavigationSplitViewVisibility.all
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    #else
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @State private var guidingDefault = false
    /// What the next document to open was made for, by a button of the launch screen on iOS 27: Create from Photos or Scan
    /// Document, which then show Photos' picker or the scanner.
    enum Making { case photos, scan }
    static var making: Making?
    /// Black over a document made for Scan Document, so its blank page doesn't show as the scanner opens over it and
    /// its pages go in.
    @State private var covered = DocumentView.making == .scan
    #endif

    init(doc: FolioDocument, url: URL?) {
        let viewer = Viewer(doc: doc)
        viewer.resume = url.flatMap(Viewer.lastPage)
        _viewer = State(initialValue: viewer)
        self.url = url
    }

    var body: some View {
        layout
            .onChange(of: viewer.query) { viewer.find() }
            .onSubmit(of: .search) { viewer.step(1) }
            .onChange(of: viewer.pageIndex) { if let url { Viewer.remember(page: viewer.pageIndex, of: url) } }
            .onChange(of: viewer.doc.revision) {
                // An undo can take the selected mark off its page, and recognizing text or reducing the size puts in new
                // pages.
                if let mark = viewer.canvas.selected, mark.page?.document !== viewer.doc.pdf { viewer.canvas.selected = nil }
                viewer.canvas.outlineSelection()
                viewer.canvas.sharpenAnnotations()
                viewer.findAgain()
            }
            .sheet(item: $viewer.sheet) { sheet in
                if case .signature(let tool) = sheet { SignatureSheet(viewer: viewer, tool: tool) }
                if sheet == .protect { PasswordSheet(viewer: viewer) }
                if sheet == .properties { PropertiesSheet(viewer: viewer) }
                if sheet == .split { SplitSheet(viewer: viewer, name: name) }
            }
            .fileImporter(isPresented: $viewer.choosingPages, allowedContentTypes: [.pdf, .image], allowsMultipleSelection: true) { result in
                guard let urls = try? result.get().inOrder else { return }
                let opened = urls.map { $0.startAccessingSecurityScopedResource() }
                let (pages, leftOut) = FolioDocument.pages(from: urls)
                for (url, isOpen) in zip(urls, opened) where isOpen { url.stopAccessingSecurityScopedResource() }
                viewer.insert(pages)
                if !leftOut.isEmpty { viewer.message = FolioDocument.telling(leftOut) }
            }
            // On a view of its own: a second file dialog on the same view never shows.
            .background {
                Color.clear.fileExporter(isPresented: Binding { viewer.extracted != nil } set: { if !$0 { viewer.extracted = nil } },
                                         document: viewer.extracted, contentType: .pdf,
                                         defaultFilename: viewer.extracted === viewer.doc ? name : String(localized: "\(name) pages")) { result in
                    if case .success(let saved) = result { viewer.message = String(localized: "Saved \(saved.lastPathComponent)") }
                }
            }
            #if os(macOS)
            .focusedSceneValue(\.viewer, viewer)
            .focusedSceneValue(\.searchFocus, $searching)
            // File › Import from iPhone or iPad.
            .importsItemProviders([.pdf, .image]) { viewer.importItems($0) }
            #endif
            .onAppear { viewer.doc.undo = undoManager }
            .onChange(of: undoManager) { viewer.doc.undo = undoManager }
    }

    /// Starts organizing the pages, and ends it.
    private var organizeButton: some View {
        Button("Organize Pages", systemImage: viewer.organizing ? "square.grid.2x2.fill" : "square.grid.2x2") { viewer.organize() }
            .help("Organize Pages")
            .disabled(viewer.doc.pdf.isLocked)
    }

    /// The page in view, as a number to type over, and the count.
    @ViewBuilder private var pageBox: some View {
        if !viewer.doc.pdf.isLocked {
            HStack(spacing: 4) {
                TextField("Page", value: Binding(get: { viewer.pageIndex + 1 }, set: { viewer.go(toPage: $0) }), format: .number)
                    .frame(width: 40)
                    .multilineTextAlignment(.trailing)
                    #if os(iOS)
                    .keyboardType(.numbersAndPunctuation)
                    #endif
                Text("of \(viewer.doc.pdf.pageCount)").foregroundStyle(.secondary).monospacedDigit()
            }
        }
    }

    /// The pages, light on dark while Dark Pages is on, as they show here alone: their colours are turned over, then their
    /// hues back, so a yellow mark stays yellowish.
    private var pages: some View {
        PageView(viewer: viewer, dark: darkPages).contrast(darkPages ? -1 : 1).hueRotation(.degrees(darkPages ? 180 : 0))
    }

    #if os(macOS)
    private var layout: some View {
        NavigationSplitView(columnVisibility: $columns) {
            Sidebar(viewer: viewer)
                .navigationSplitViewColumnWidth(min: 180, ideal: 220)
        } detail: {
            pages
                .overlay { if viewer.organizing { Organizer(viewer: viewer) } }
                .overlay(alignment: .top) { Bars(viewer: viewer) }
                .safeAreaInset(edge: .top, spacing: 0) { if !viewer.readMode { ToolBar(viewer: viewer) } }
        }
        .toolbar {
            ToolbarItem { organizeButton }
            ToolbarItem { pageBox.padding(.trailing, 10) }
            if !viewer.matchLabel.isEmpty {
                ToolbarSpacer(.fixed)
                ToolbarItem { Text(viewer.matchLabel).foregroundStyle(.secondary).monospacedDigit().padding(.horizontal, 10) }
            }
        }
        .toolbar(viewer.readMode ? .hidden : .visible, for: .windowToolbar)
        .searchable(text: $viewer.query, placement: .toolbar, prompt: "Find")
        .searchFocused($searching)
        .onChange(of: viewer.readMode) {
            columns = viewer.readMode ? .detailOnly : .all
            if let window = viewer.canvas.window, window.styleMask.contains(.fullScreen) != viewer.readMode {
                window.toggleFullScreen(nil)
            }
        }
        .onExitCommand { viewer.readMode = false }
        // Esc, the green button or ⌃⌘F can end full screen without SwiftUI seeing it.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didExitFullScreenNotification)) {
            if $0.object as? NSWindow === viewer.canvas.window { viewer.readMode = false }
        }
        .frame(minWidth: 700, minHeight: 500)
        .onAppear { dismissWindow(id: "home") }
        // With no document left, Folio goes back to its home window rather than sit with none, once this one is gone.
        .onDisappear { DispatchQueue.main.async { if NSDocumentController.shared.documents.isEmpty { openWindow(id: "home") } } }
    }
    #else
    /// Reading, the pages show with a bar at their foot to see them all, find, mark up and sign, and the navigation bar shares
    /// the document and has its tools. Marking up or organizing, their tools take the foot's bar's place, and a bar of Undo,
    /// Redo and Done, which ends them, the navigation bar's.
    private var layout: some View {
        let editing = viewer.markingUp || viewer.organizing
        return pages
            .overlay { if viewer.organizing { Organizer(viewer: viewer) } }
            .overlay(alignment: .top) { Bars(viewer: viewer) }
            // What acts on the selected mark, over the foot of the page.
            .overlay(alignment: .bottom) {
                if viewer.mark != nil {
                    HStack {
                        Button("Add to Every Page", systemImage: "rectangle.portrait.on.rectangle.portrait") { viewer.addToEveryPage() }
                            .disabled(!viewer.canAddToEveryPage)
                        Button("Delete", systemImage: "trash", role: .destructive) { viewer.canvas.deleteMark() }
                    }
                    .buttonStyle(.glass)
                    .disabled(!viewer.isIdle)
                    .padding(.bottom, 8)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Group {
                    if editing { ToolBar(viewer: viewer) } else if viewer.finding { findBar } else { readingBar }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            // Not in the navigation bar: there, as Markup started beside a long document name, iOS moved Done into a More
            // menu, and kept it there once the name had gone. Its height is the navigation bar's, so the pages stay put.
            .safeAreaInset(edge: .top, spacing: 0) {
                if editing { editingBar.padding(.horizontal).padding(.vertical, 5) }
            }
            // iOS has no switch an app can turn: Files sets the app a PDF opens in.
            .alert("Make Default PDF App", isPresented: $guidingDefault) {
                Button("Open Files") { UIApplication.shared.open(URL(string: "shareddocuments://")!) }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("1. In Files, touch and hold a PDF.\n2. Choose Get Info.\n3. Next to Always Open With, choose Folio.\n4. Choose Always Open PDF Document Files.")
            }
            // The inspector only ever closes the panes: once in a while, as a document opened, it set them shown without
            // showing them, and the next tap on Pages hid them.
            .inspector(isPresented: Binding { viewer.showsPanes } set: { if !$0 { viewer.showsPanes = false } }) {
                Sidebar(viewer: viewer).presentationDetents([.medium, .large])
            }
            // After the inspector: on iOS 27, a toolbar inside it never reaches the navigation bar.
            .toolbar(editing ? .hidden : .visible, for: .navigationBar)
            // Told, as it stays as it was when the device or Dark Pages goes dark with the document open: black on black.
            .toolbarColorScheme(colorScheme, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !editing {
                        ShareButton(viewer: viewer, name: name)
                        // iPhone has no menu bar for the Tools menu. Undo is in it for what it does, which Markup doesn't show.
                        Menu("Tools", systemImage: "ellipsis.circle") {
                            Button("Save", systemImage: "square.and.arrow.down", action: save)
                            // A copy in a folder of your choice, as it is now, protection and all.
                            Button("Save a Copy…", systemImage: "doc.on.doc") {
                                viewer.settle()
                                viewer.extracted = viewer.doc
                            }
                            .disabled(viewer.doc.pdf.isLocked)
                            Divider()
                            ControlGroup { undoRedo }
                            Button("Organize Pages") { viewer.organize() }.disabled(viewer.doc.pdf.isLocked)
                            Toggle("Dark Pages", isOn: $darkPages)
                            Divider()
                            ToolsMenu(viewer: viewer)
                            Divider()
                            Button("Make Default PDF App") { guidingDefault = true }
                        }
                    }
                }
            }
            // Create from Photos and Scan Document on iOS 27: a page for each photo, in the order chosen, or the scan, in the new
            // document's blank page's place; Cancel leaves it blank. SwiftUI opens the document read from the file it was made
            // in, so the note isn't on it, and a file made earlier is one opened after the new one failed to be made.
            .task {
                defer { covered = false }
                guard let making = Self.making else {
                    // The first document to open offers, once, to make Folio the default PDF app, as the Mac does at first
                    // launch: iOS can't tell an app whether it is. Once it's done opening: UIKit holds back an alert over a
                    // controller still coming.
                    if !UserDefaults.standard.bool(forKey: "askedToBeDefault") {
                        UserDefaults.standard.set(true, forKey: "askedToBeDefault")
                        _ = await topController()
                        guidingDefault = true
                    }
                    return
                }
                Self.making = nil
                guard let made = try? url?.resourceValues(forKeys: [.creationDateKey]).creationDate, made > .now - 60 else { return }
                switch making {
                case .photos:
                    let pages = await FolioDocument.pagesOfChosenPhotos()
                    if !pages.isEmpty { viewer.doc.setPages(pages, name: "Create from Photos") }
                case .scan: await viewer.insertScanned(Scanner.scan(), replacingAll: true)
                }
            }
            .overlay { if covered { Color.black.ignoresSafeArea() } }
            // Words being typed, and form fills, are kept when the app or the document goes.
            .onChange(of: scenePhase) { if scenePhase != .active { viewer.settle() } }
            .onDisappear {
                viewer.settle()
                if Front.shared.document?.viewer === viewer { Front.shared.document = nil }
            }
            // The menu bar acts on the document in the key window, which the one it opens in is.
            .onAppear { Front.shared.document = (viewer, $searching) }
            .onReceive(NotificationCenter.default.publisher(for: UIWindow.didBecomeKeyNotification)) {
                if $0.object as? UIWindow === viewer.canvas.window { Front.shared.document = (viewer, $searching) }
            }
    }

    /// Undo, Redo and Done, in the navigation bar's place while marking up or organizing, as Photos has its own while editing.
    private var editingBar: some View {
        HStack {
            HStack(spacing: 0) { undoRedo }
                .buttonStyle(Tile())
                .glassEffect()
            Spacer()
            Button("Done") {
                viewer.backToReading()
                save()
            }
            .fontWeight(.semibold)
            .buttonStyle(.glassProminent)
            .controlSize(.large)
        }
        // Clear of the close and minimize buttons in an iPad window's corner, which the navigation bar made room for.
        .containerCornerOffset(.horizontal, sizeToFit: true)
        .frame(height: 44)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("Editing")
    }

    /// Saves the file now, which iOS otherwise does every so often and as it closes, and says so. A file another app handed
    /// over can be one Folio may only read: then Save a Copy… keeps the changes.
    private func save() {
        viewer.settle()
        guard let url, let file = NSFileCoordinator.filePresenters.first(where: {
            $0.presentedItemURL?.resolvingSymlinksInPath() == url.resolvingSymlinksInPath()
        }) else {
            viewer.message = String(localized: "Folio saves your changes as you make them")
            return
        }
        // On the file's own queue, where the system asks it to save.
        file.presentedItemOperationQueue.addOperation {
            file.savePresentedItemChanges? { error in
                Task { @MainActor in
                    viewer.message = error == nil ? String(localized: "Saved")
                        : String(localized: "Folio can't save to this file. Tools › Save a Copy… keeps your changes")
                }
            }
        }
    }

    /// Undo and Redo. A tap leaves the words being typed in their field, so they become a change of their own first.
    @ViewBuilder private var undoRedo: some View {
        // The undo manager says nothing when it changes; each change bumps the revision.
        let _ = viewer.doc.revision
        Button("Undo", systemImage: "arrow.uturn.backward") {
            viewer.settle()
            undoManager?.undo()
        }
        .disabled(!viewer.isIdle || undoManager?.canUndo != true)
        Button("Redo", systemImage: "arrow.uturn.forward") {
            viewer.settle()
            undoManager?.redo()
        }
        .disabled(!viewer.isIdle || undoManager?.canRedo != true)
    }

    /// The pages and Find, the page in view, Markup, and Sign, the one most looked for.
    private var readingBar: some View {
        HStack {
            HStack(spacing: 0) {
                Button("Pages", systemImage: "rectangle.grid.1x2") { viewer.showsPanes.toggle() }
                Button("Find", systemImage: "magnifyingglass") { viewer.finding = true }
            }
            .buttonStyle(Tile())
            .glassEffect()
            .disabled(viewer.doc.pdf.isLocked)
            Spacer(minLength: 4)
            if !viewer.doc.pdf.isLocked {
                pageBox.fixedSize().padding(.horizontal, 12).frame(height: 44).glassEffect()
            }
            Spacer(minLength: 4)
            Group {
                Button("Markup", systemImage: "pencil.tip.crop.circle") { viewer.markingUp = true }
                    .buttonStyle(Tile())
                    .glassEffect()
                // Its word goes where there's no room for it, as on an iPhone in French from page 10 on: it broke in three.
                ViewThatFits(in: .horizontal) {
                    sign.labelStyle(.titleAndIcon)
                    sign.labelStyle(.iconOnly)
                }
                .layoutPriority(1)
            }
            .disabled(!viewer.isIdle)
        }
    }

    private var sign: some View {
        Button("Sign", systemImage: "signature") { viewer.pick(.sign) }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .lineLimit(1)
    }

    /// Find's field, over what it found, which the bar over the pages counts and steps through. Cancel puts it away.
    private var findBar: some View {
        HStack {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Find", text: $viewer.query)
                    .focused($searching)
                    .submitLabel(.search)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { viewer.step(1) }
                    .onAppear { searching = true }
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
            .glassEffect()
            Button("Cancel", systemImage: "xmark") {
                viewer.query = ""
                viewer.finding = false
            }
            .buttonStyle(Tile())
            .glassEffect()
        }
    }
    #endif
}

#if os(iOS)
/// Shares the document, with its first page for a preview. The preview is drawn again when the document changes, not each
/// time the window's bar is.
struct ShareButton: View {
    let viewer: Viewer
    let name: String

    var body: some View {
        let _ = viewer.doc.revision
        ShareLink(item: SharedPDF(viewer: viewer, name: name), preview: SharePreview(name, image: Image(uiImage:
            viewer.doc.pdf.page(at: 0)?.thumbnail(of: CGSize(width: 240, height: 240), for: .mediaBox) ?? UIImage())))
            .disabled(viewer.doc.pdf.isLocked)
    }
}

/// The document as it is now, the words being typed included, as a PDF file named after it, for the share sheet.
struct SharedPDF: Transferable {
    let viewer: Viewer
    let name: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .pdf) { shared in
            let data = try await MainActor.run {
                shared.viewer.settle()
                return try shared.viewer.doc.snapshot(contentType: .pdf)
            }
            let url = URL.temporaryDirectory.appending(path: shared.name + ".pdf")
            try data.write(to: url)
            return SentTransferredFile(url)
        }
    }
}
#endif

/// The tools, the colour, and Add to Every Page and Delete for the selected mark, in a bar across the top of the pages, or
/// what acts on pages while organizing. On iOS it floats at the foot of the pages, in Markup or while organizing: the tools
/// used most in reach and the rest in a menu, as Apple's Markup has them, and the selected mark's actions float over the page.
struct ToolBar: View {
    @Bindable var viewer: Viewer

    var body: some View {
        #if os(macOS)
        HStack {
            if viewer.organizing {
                PageActions(viewer: viewer)
                Spacer()
            } else {
                Picker("Tool", selection: $viewer.tool) {
                    ForEach(Tool.allCases) { Label($0.name, systemImage: $0.symbol).help("\($0.name) (\($0.key.uppercased()))") }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                InkButton(viewer: viewer)
                Button("Add to Every Page", systemImage: "rectangle.portrait.on.rectangle.portrait") { viewer.addToEveryPage() }
                    .help("Add to Every Page")
                    .disabled(!viewer.canAddToEveryPage)
                Button("Delete", systemImage: "trash", role: .destructive) { viewer.canvas.deleteMark() }
                    .help("Delete")
                    .disabled(viewer.mark == nil)
            }
        }
        .labelStyle(.iconOnly)
        .disabled(!viewer.isIdle)
        .padding(6)
        .frame(maxWidth: .infinity)
        .background(.bar)
        #else
        HStack(spacing: 0) {
            if viewer.organizing {
                PageActions(viewer: viewer)
            } else {
                // Every tool where they fit, as on an iPad; on an iPhone, the ones used most, and the rest under More Tools.
                ViewThatFits(in: .horizontal) {
                    palette(Tool.allCases)
                    palette([.select, .highlight, .pen, .text, .sign])
                }
            }
        }
        .buttonStyle(Tile())
        .labelStyle(.iconOnly)
        .disabled(!viewer.isIdle)
        .padding(4)
        .glassEffect()
        #endif
    }

    #if os(iOS)
    /// The tools in reach, any others under More Tools, and the colour.
    private func palette(_ inReach: [Tool]) -> some View {
        let more = Tool.allCases.filter { !inReach.contains($0) }, picked = more.contains(viewer.tool)
        return HStack(spacing: 0) {
            ForEach(inReach) { tool in
                Button(tool.name, systemImage: tool.symbol) { viewer.pick(tool) }.buttonStyle(Tile(picked: viewer.tool == tool))
            }
            if !more.isEmpty {
                Menu {
                    ForEach(more) { tool in Button(tool.name, systemImage: tool.symbol) { viewer.pick(tool) } }
                } label: {
                    Label("More Tools", systemImage: picked ? viewer.tool.symbol : "ellipsis")
                }
                .menuStyle(.button)
                .buttonStyle(Tile(picked: picked))
            }
            InkButton(viewer: viewer)
        }
    }
    #endif
}

#if os(iOS)
/// A tool or a page action at the foot of the pages: its icon on a 44-point square, white on the accent while it's the tool
/// in use, red when it deletes, and faint while it's off.
struct Tile: ButtonStyle {
    var picked = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .imageScale(.large)
            .frame(width: 44, height: 44)
            .foregroundStyle(picked ? Color.white : configuration.role == .destructive ? Color.red : Color.primary)
            .background(picked ? Color.accentColor : Color.clear, in: .circle)
            .contentShape(.circle)
            .opacity(isEnabled ? configuration.isPressed ? 0.6 : 1 : 0.3)
            .accessibilityAddTraits(picked ? .isSelected : [])
    }
}
#endif

#if os(macOS)
struct PageView: NSViewRepresentable {
    let viewer: Viewer
    let dark: Bool

    func makeNSView(context: Context) -> Canvas { viewer.canvas }

    func updateNSView(_ canvas: Canvas, context: Context) {
        let _ = viewer.doc.revision
        canvas.dark = dark
        viewer.showPages()
    }
}
#else
struct PageView: UIViewRepresentable {
    let viewer: Viewer
    let dark: Bool

    func makeUIView(context: Context) -> Canvas { viewer.canvas }

    func updateUIView(_ canvas: Canvas, context: Context) {
        let _ = viewer.doc.revision
        canvas.dark = dark
        viewer.showPages()
    }
}
#endif

struct Sidebar: View {
    let viewer: Viewer

    var body: some View {
        @Bindable var viewer = viewer
        VStack(spacing: 0) {
            Picker("Show", selection: $viewer.pane) {
                ForEach(Viewer.Pane.allCases.filter { $0 != .matches || !viewer.query.isEmpty }) { Label(LocalizedStringKey($0.rawValue), systemImage: $0.symbol).help(LocalizedStringKey($0.rawValue)) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .labelStyle(.iconOnly)
            .padding(8)
            Group {
                switch viewer.pane {
                case .thumbnails: Thumbnails(canvas: viewer.canvas)
                case .bookmarks: Bookmarks(viewer: viewer)
                case .comments: Comments(viewer: viewer)
                case .matches: Matches(viewer: viewer)
                }
            }
            .frame(maxHeight: .infinity)   // so a pane with nothing in it leaves the picker at the top
        }
    }
}

#if os(macOS)
struct Thumbnails: NSViewRepresentable {
    let canvas: Canvas

    func makeNSView(context: Context) -> PDFThumbnailView {
        _ = PDFPage.numberedByPlace
        let view = PDFThumbnailView()
        view.pdfView = canvas
        view.thumbnailSize = CGSize(width: 120, height: 160)
        view.backgroundColor = .clear
        return view
    }

    func updateNSView(_ view: PDFThumbnailView, context: Context) {}
}

extension PDFPage {
    /// Has PDFKit number a page under its thumbnail by where it is. One moved, inserted, combined or made again keeps the number
    /// it had in the file it's from until the document is reopened. A label the file gives it, such as iv, stays. (A subclass
    /// with a label of its own would have to be asked for everywhere a page is read or made.)
    static let numberedByPlace: Void = {
        let selector = #selector(getter: PDFPage.label), method = class_getInstanceMethod(PDFPage.self, selector)!
        let own = unsafeBitCast(method_getImplementation(method), to: (@convention(c) (PDFPage, Selector) -> NSString?).self)
        let byPlace: @convention(block) (PDFPage) -> NSString? = { page in
            let label = own(page, selector)
            guard let number = page.document?.number(of: page), label == nil || label as String? == page.pageRef.map({ "\($0.pageNumber)" }) else { return label }
            return "\(number)" as NSString
        }
        method_setImplementation(method, imp_implementationWithBlock(byPlace))
    }()
}
#else
struct Thumbnails: UIViewRepresentable {
    let canvas: Canvas

    func makeUIView(context: Context) -> PDFThumbnailView {
        let view = PDFThumbnailView()
        view.pdfView = canvas
        view.layoutMode = .vertical
        view.thumbnailSize = CGSize(width: 120, height: 160)
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ view: PDFThumbnailView, context: Context) {}
}
#endif

extension PDFOutline: @retroactive Identifiable {
    /// The children, or nil for a leaf, as `List` wants them.
    var kids: [PDFOutline]? { numberOfChildren == 0 ? nil : (0..<numberOfChildren).compactMap { child(at: $0) } }
    /// Where it goes: its destination, or its go-to action's, which a file can give it instead.
    var target: PDFDestination? { destination ?? (action as? PDFActionGoTo)?.destination }
}

/// The bookmarks: a tap goes to one's page; a right-click or a long press renames or deletes it. Add Bookmark bookmarks the
/// page in view.
struct Bookmarks: View {
    let viewer: Viewer
    @State private var renaming: PDFOutline?
    @State private var name = ""

    var body: some View {
        let _ = viewer.doc.revision
        VStack(spacing: 0) {
            bookmarks.frame(maxHeight: .infinity)
            Button("Add Bookmark", systemImage: "plus") { viewer.addBookmark() }
                .disabled(!viewer.isIdle)
                .padding(8)
        }
        .alert("Rename Bookmark", isPresented: Binding { renaming != nil } set: { if !$0 { renaming = nil } }) {
            TextField("Name", text: $name)
            Button("Rename") { if let renaming { viewer.doc.renameBookmark(renaming, to: name) } }
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            Button("Cancel", role: .cancel) {}
        }
    }

    @ViewBuilder private var bookmarks: some View {
        if let items = viewer.doc.pdf.outlineRoot?.kids {
            List(items, children: \.kids) { item in
                Text(item.label ?? "")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture { if let target = item.target { viewer.canvas.go(to: target) } }
                    .contextMenu {
                        Group {
                            Button("Rename…") { (renaming, name) = (item, item.label ?? "") }
                            Button("Delete", role: .destructive) { viewer.doc.deleteBookmark(item) }
                        }
                        .disabled(!viewer.isIdle)
                    }
            }
        } else {
            ContentUnavailableView("No Bookmarks", systemImage: "bookmark")
        }
    }
}

extension PDFDocument {
    /// The page's place, counting from 1, or nil once it has left the document, when PDFKit says it's the largest number
    /// there is, and one more is a crash.
    func number(of page: PDFPage?) -> Int? {
        guard let page, case let index = index(for: page), index != NSNotFound else { return nil }
        return index + 1
    }
}

private extension String {
    /// The words as a PDF made on a Mac or iPhone holds them. A Chinese font draws 工 and the radical ⼯ with one shape, which
    /// the file then says is the radical, and PDFKit tells the two apart: looking for 工具 found nothing.
    var inRadicals: String { String(map { Self.radicals[$0] ?? $0 }) }

    private static let radicals = Dictionary(uniqueKeysWithValues: (0x2F00...0x2FD5).map { code in
        let radical = String(UnicodeScalar(code)!)
        return (Character(radical.precomposedStringWithCompatibilityMapping), Character(radical))
    })
}

/// Collects what PDFKit finds as it looks through a file, and says when it's done.
private final class Finder: NSObject, PDFDocumentDelegate {
    private(set) var matches: [PDFSelection] = []
    private let done: (Finder) -> Void

    init(done: @escaping (Finder) -> Void) { self.done = done }

    func didMatchString(_ match: PDFSelection) { matches.append(match) }

    func documentDidEndDocumentFind(_ notification: Notification) { done(self) }
}

extension PDFSelection {
    /// A match and the words around it on its page, on one line.
    var context: (before: String, match: String, after: String) {
        guard let page = pages.first, let text = page.string as NSString?, case let range = range(at: 0, on: page), range.upperBound <= text.length
        else { return ("", string ?? "", "") }
        let start = max(0, range.location - 30), end = min(text.length, range.upperBound + 90)
        let line = { (from: Int, to: Int) in
            from == to ? "" : text.substring(with: text.rangeOfComposedCharacterSequences(for: NSRange(location: from, length: to - from))).replacing(#/\s+/#, with: " ")
        }
        var before = line(start, range.location)
        // From a whole word on, in a language that puts spaces between them.
        if start > 0 { before = "…" + (before.firstIndex(of: " ").map { String(before[$0...].dropFirst()) } ?? before) }
        return (before, line(range.location, range.upperBound), line(range.upperBound, end))
    }
}

/// What Find found: each match among the words around it, and its page. A press goes to it.
struct Matches: View {
    let viewer: Viewer

    var body: some View {
        if viewer.matches.isEmpty {
            // Nothing yet while it looks, rather than say there's nothing.
            if viewer.matchLabel.isEmpty { Spacer() } else { ContentUnavailableView.search(text: viewer.query) }
        } else {
            ScrollViewReader { list in
                List(viewer.matches.indices, id: \.self) { index in
                    let match = viewer.matches[index], words = match.context
                    Button { viewer.goToMatch(index) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            if let number = viewer.doc.pdf.number(of: match.pages.first) {
                                Text("Page \(number)").font(.caption).foregroundStyle(.secondary)
                            }
                            Text("\(words.before)\(Text(words.match).bold())\(words.after)").lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(index == viewer.match ? Color.accentColor.opacity(0.2) : nil)
                }
                .onChange(of: viewer.match) { list.scrollTo(viewer.match) }
            }
        }
    }
}

struct Comments: View {
    let viewer: Viewer

    var body: some View {
        let _ = viewer.doc.revision
        let comments = viewer.doc.comments.map(\.annotation)
        if comments.isEmpty {
            ContentUnavailableView("No Comments", systemImage: "text.bubble")
        } else {
            List(comments, id: \.self) { CommentRow(viewer: viewer, annotation: $0) }
        }
    }
}

struct CommentRow: View {
    let viewer: Viewer
    let annotation: PDFAnnotation
    @State private var text = ""
    @FocusState private var editing: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Image(systemName: Self.symbols[annotation.type ?? ""] ?? "questionmark")
                .foregroundStyle(annotation.type == "FreeText" ? annotation.fontColor.map { Color(cgColor: $0.cgColor) } ?? .primary
                                                               : Color(cgColor: annotation.color.cgColor))
            VStack(alignment: .leading, spacing: 2) {
                if let number = viewer.doc.pdf.number(of: annotation.page) {
                    Text("Page \(number)").font(.caption).foregroundStyle(.secondary)
                }
                TextField("Comment", text: $text, axis: .vertical)
                    .textFieldStyle(.plain)
                    .focused($editing)
                    .onSubmit(commit)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { if let page = annotation.page { viewer.canvas.go(to: annotation.bounds, on: page) } }
        .onChange(of: viewer.doc.revision, initial: true) { if !editing { text = annotation.contents ?? "" } }
        // While the words are typed, settling the document commits them too.
        .onChange(of: editing) { if editing { viewer.comment = (annotation, commit) } else { stop() } }
        .onDisappear(perform: stop)
        .task(id: viewer.focusNote) { if viewer.focusNote === annotation { editing = true } }
    }

    private func commit() {
        // Off its page, another has taken its place, words and all.
        if annotation.page != nil, text != annotation.contents ?? "" { viewer.doc.setWords(text, of: annotation, name: "Edit Comment") }
    }

    /// Commits the words as the typing ends or the row goes, and leaves settling to the next comment typed.
    private func stop() {
        commit()
        if viewer.comment?.note === annotation { viewer.comment = nil }
    }

    static let symbols = ["Text": "note.text", "FreeText": "character.textbox", "Highlight": "highlighter", "Underline": "underline",
                          "StrikeOut": "strikethrough", "Square": "rectangle", "Circle": "circle", "Line": "line.diagonal",
                          "Ink": "pencil.tip"]
}

/// What the window says over the pages: the password a file needs, work in progress, and short messages.
struct Bars: View {
    let viewer: Viewer
    @State private var password = ""
    @State private var wrong = false

    var body: some View {
        let doc = viewer.doc, _ = viewer.doc.revision
        VStack(spacing: 8) {
            if !doc.canEdit {
                let lock = HStack {
                    Image(systemName: "lock.fill")
                    Text(doc.pdf.isLocked ? "This document is protected." : "Editing is restricted by the author.")
                }
                let field = HStack {
                    SecureField(doc.pdf.isLocked ? "Password" : "Permissions password", text: $password)
                        .frame(width: 180)
                        .onSubmit(unlock)
                    Button("Unlock", action: unlock)
                    if wrong { Text("Wrong password").foregroundStyle(.red) }
                }
                // On one line where it fits, as on the Mac; on two on a phone.
                ViewThatFits(in: .horizontal) {
                    HStack { lock; field }
                    VStack { lock; field }
                }
                .pill()
            }
            #if os(iOS)
            if !viewer.query.isEmpty {
                HStack(spacing: 16) {
                    Button("Previous", systemImage: "chevron.left") { viewer.step(-1) }
                    Text(viewer.matchLabel).monospacedDigit()
                    Button("Next", systemImage: "chevron.right") { viewer.step(1) }
                    Button("Matches", systemImage: "list.bullet") { viewer.show(.matches) }.disabled(viewer.matches.isEmpty)
                }
                .labelStyle(.iconOnly)
                .pill()
            }
            #endif
            if let busy = viewer.busy {
                HStack { ProgressView().controlSize(.small); Text(busy) }.pill()
            }
            if let message = viewer.message { Text(message).pill() }
        }
        .padding(.top, 12)
    }

    private func unlock() {
        wrong = !viewer.doc.unlock(password)
        if !wrong { password = "" }
    }
}

private extension View {
    func pill() -> some View {
        padding(.horizontal, 14).padding(.vertical, 8).background(.regularMaterial, in: .capsule).shadow(radius: 2)
    }
}
