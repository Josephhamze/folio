import PDFKit

/// The page view, where the tools draw.
final class Canvas: PDFView {
    typealias Field = (value: String?, state: PDFWidgetCellState)

    unowned let viewer: Viewer
    /// The annotation the select tool picked, shown highlighted.
    var selected: PDFAnnotation? {
        didSet {
            oldValue?.isHighlighted = false
            selected?.isHighlighted = true
            outlineSelection()
            viewer.mark = selected
            #if os(macOS)
            // So the Fonts panel shows, and changes, the selected text box's font.
            if selected?.type == "FreeText", let font = selected?.font { NSFontManager.shared.setSelectedFont(font, isMultiple: false) }
            #endif
        }
    }
    // A frame around the selection, with its handles: PDFKit draws `isHighlighted` only on form fields.
    #if os(macOS)
    private let outline: NSView = {
        let view = NSView()
        view.wantsLayer = true
        view.layer?.borderColor = NSColor.controlAccentColor.cgColor
        view.layer?.borderWidth = 1.5
        return view
    }()
    #else
    private let outline: UIView = {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.layer.borderColor = UIColor.tintColor.cgColor
        view.layer.borderWidth = 1.5
        return view
    }()
    #endif
    #if os(macOS)
    private let accent = NSColor.controlAccentColor.cgColor
    /// How wide a handle is, and how near a press takes it: the pointer is finer than a finger.
    private let handleSize: CGFloat = 9, reach: CGFloat = 10
    #else
    private let accent = UIColor.tintColor.cgColor
    private let handleSize: CGFloat = 13, reach: CGFloat = 22
    #endif
    private lazy var handles = (0..<4).map { _ in
        let handle = CALayer()
        (handle.backgroundColor, handle.borderColor) = (CGColor(gray: 1, alpha: 1), accent)
        #if os(macOS)
        outline.layer?.addSublayer(handle)
        #else
        outline.layer.addSublayer(handle)
        #endif
        return handle
    }
    /// Where the drag began, in its page's space.
    private(set) var start: (point: CGPoint, page: PDFPage)?
    /// The selected annotation's bounds when the drag began.
    private var origin: CGRect?
    /// The selected annotation the drag took hold of by a handle, and its look then.
    private var pulled: (handle: Int, mark: PDFAnnotation, from: Look)?
    /// The pen's points so far, and what the drag would add, shown without undo until the mouse goes up.
    private var stroke: [CGPoint] = []
    private var draft: PDFAnnotation?
    /// The page in view, and its number, as the pages began to change.
    private var inView: (page: PDFPage, number: Int)?
    /// Each form field's text and state when last committed.
    private var fields: [PDFAnnotation: Field] = [:]
    /// The words over a text box being typed into. A box `adding` names isn't on its page yet.
    private(set) var editor: (field: Typing, box: PDFAnnotation, page: PDFPage, adding: String?)?
    #if os(macOS)
    /// The window's document, which has the typing committed before it saves, duplicates or closes.
    private weak var editing: NSDocument?
    /// What watches the scroll wheel for ⌘, to zoom.
    private var wheel: Any?
    #endif
    private static var warned = false
    #if os(iOS)
    /// The one-finger drag the tools take, the tap, and a finger landing on the navigation bar: see Touch.swift.
    let pan = UIPanGestureRecognizer(), tap = UITapGestureRecognizer(), press = UILongPressGestureRecognizer()
    private lazy var gestures = Gestures(canvas: self)
    #endif

    init(viewer: Viewer) {
        self.viewer = viewer
        super.init(frame: .zero)
        autoScales = true
        displayMode = .singlePageContinuous
        #if os(macOS)
        backgroundColor = .underPageBackgroundColor
        for name in [NSControl.textDidEndEditingNotification, NSText.didEndEditingNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(endedEditing), name: name, object: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(typed), name: NSText.didChangeNotification, object: nil)
        // ⌘ and the scroll wheel zoom around the pointer, as a pinch does. The pages' scroll view takes the wheel before the
        // page view would see it, so the app's events are watched for it.
        wheel = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self, event.modifierFlags.contains(.command), let window, event.window === window,
                  bounds.contains(convert(event.locationInWindow, from: nil)), let scroll = documentView?.enclosingScrollView else { return event }
            // A wheel's notch is a line, a trackpad's swipe many points; away from you zooms in, whichever way the pages scroll.
            let away = event.scrollingDeltaY * (event.isDirectionInvertedFromDevice ? -1 : 1) / (event.hasPreciseScrollingDeltas ? 200 : 10)
            // PDFKit zooms by its scroll view's magnification. Left on, its fit to the window would undo the zoom on a resize.
            autoScales = false
            scroll.setMagnification(scroll.magnification * exp(away), centeredAt: scroll.contentView.convert(event.locationInWindow, from: nil))
            return nil
        }
        #else
        backgroundColor = .secondarySystemBackground
        pan.maximumNumberOfTouches = 1
        pan.addTarget(gestures, action: #selector(Gestures.dragged))
        tap.addTarget(gestures, action: #selector(Gestures.touched))
        press.addTarget(gestures, action: #selector(Gestures.landed))
        press.minimumPressDuration = 0
        press.cancelsTouchesInView = false
        for recognizer in [pan, tap, press] { recognizer.delegate = gestures }
        [pan, tap].forEach(addGestureRecognizer)
        for name in [UITextField.textDidEndEditingNotification, UITextView.textDidEndEditingNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(endedEditing), name: name, object: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(typed), name: UITextView.textDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(revealTyping), name: UIResponder.keyboardDidShowNotification, object: nil)
        #endif
        NotificationCenter.default.addObserver(self, selector: #selector(pageChanged), name: .PDFViewPageChanged, object: self)
        for name in [Notification.Name.PDFViewScaleChanged, .PDFViewDisplayModeChanged] {
            NotificationCenter.default.addObserver(self, selector: #selector(outlineSelection), name: name, object: self)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(markSwapped), name: .markSwapped, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(pagesChanging), name: .pagesChanging, object: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    #if os(macOS)
    deinit { wheel.map(NSEvent.removeMonitor) }
    #endif

    #if os(iOS)
    /// The press watches the whole window. And the window's view controller, which the page and the search field both answer
    /// to, asks for Edit › Find's keys, ⌘F, ⌘G and ⇧⌘G, ahead of the system: on iPadOS 26 the system keeps them otherwise,
    /// and the menu never hears them.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        darken()
        press.view?.removeGestureRecognizer(press)
        window?.addGestureRecognizer(press)
        guard window != nil, let top = sequence(first: self as UIResponder, next: \.next).compactMap({ $0 as? UIViewController }).last,
              top.keyCommands?.contains(where: { $0.action == #selector(UIResponder.find(_:)) }) != true else { return }
        for (input, modifiers, action) in [("f", UIKeyModifierFlags.command, #selector(UIResponder.find(_:))),
                                           ("g", .command, #selector(UIResponder.findNext(_:))),
                                           ("g", [.command, .shift], #selector(UIResponder.findPrevious(_:)))] {
            let command = UIKeyCommand(input: input, modifierFlags: modifiers, action: action)
            command.wantsPriorityOverSystemBehavior = true
            top.addKeyCommand(command)
        }
    }

    /// The document browser, which shows in the window next, is as light or dark as the device.
    override func willMove(toWindow new: UIWindow?) {
        super.willMove(toWindow: new)
        if new == nil { window?.overrideUserInterfaceStyle = .unspecified }
    }
    #endif

    /// Whether the pages show light on dark, which the SwiftUI view around this one does by turning its colours over.
    var dark = false { didSet { if dark != oldValue { darken() } } }

    /// This view stays light, as what's around the pages is turned over too. On iOS it's also what makes the window dark, as
    /// white bars beside dark pages would glare: there a document's preferredColorScheme does nothing.
    private func darken() {
        #if os(macOS)
        appearance = dark ? NSAppearance(named: .aqua) : nil
        #else
        overrideUserInterfaceStyle = dark ? .light : .unspecified
        window?.overrideUserInterfaceStyle = dark ? .dark : .unspecified
        #endif
    }

    /// PDFKit registers its own undo for each form field it changes, which would sit beside "Fill Form".
    override var undoManager: UndoManager? { nil }

    /// A page's tiles are drawn at the zoom once its annotations have their layers: the moment to sharpen those.
    override func draw(_ page: PDFPage, to context: CGContext) {
        super.draw(page, to: context)
        sharpenAnnotations()
    }

    /// PDFKit draws each annotation into a layer of its own at one pixel a point, and stretches it with the zoom, so on a Retina
    /// screen annotations look pixelated. This redraws those layers at the pixels they cover, a turn of the run loop from now,
    /// when an annotation just added has its layer. Never past 4096 pixels a side, so a page-sized box at 20× still fits in memory.
    func sharpenAnnotations() {
        DispatchQueue.main.async { [self] in
            guard let window else { return }
            #if os(macOS)
            let screen = window.backingScaleFactor
            #else
            let screen = window.traitCollection.displayScale
            #endif
            func sharpen(_ layer: CALayer) {
                // PDFKit's own class: if it is ever renamed, annotations are only as blurry as before.
                if NSStringFromClass(type(of: layer)) == "PDFPageLayerAnnotationEffect" {
                    let scale = min(scaleFactor * screen, 4096 / max(layer.bounds.width, layer.bounds.height, 1))
                    if layer.contentsScale != scale {
                        layer.contentsScale = scale
                        layer.setNeedsDisplay()
                    }
                }
                layer.sublayers?.forEach(sharpen)
            }
            #if os(macOS)
            layer.map(sharpen)
            #else
            sharpen(layer)
            #endif
        }
    }

    /// The page a press at `point`, in view coordinates, is on: the selected mark's when it takes one of its handles, which can
    /// be past the page's edge.
    func pressed(at point: CGPoint) -> PDFPage? {
        viewer.tool == .select && handle(at: point) != nil ? selected?.page : page(for: point, nearest: false)
    }

    /// The selected mark's handle a press at `point`, in view coordinates, takes: the nearest in reach. From inside the mark
    /// the reach is a third of its shorter side at most, so a small one can still be dragged by its middle.
    func handle(at point: CGPoint) -> Int? {
        guard let selected, let page = selected.page else { return nil }
        let handles = selected.look.handles.map { convert($0, from: page) }, apart = { (a: CGPoint, b: CGPoint) in hypot(a.x - b.x, a.y - b.y) }
        let side = zip(handles, handles.dropFirst()).map(apart).min() ?? 0
        let reach = convert(selected.bounds, from: page).contains(point) ? min(reach, side / 3) : reach
        return handles.indices.filter { apart(handles[$0], point) <= reach }.min { apart(handles[$0], point) < apart(handles[$1], point) }
    }

    /// What the tool does where a press lands, at `point` in the page's space. False when the press is PDFKit's: on a file
    /// that can't be edited or while the document is busy, with a markup tool, whose drag selects text, and with Select on
    /// no mark.
    func begin(at point: CGPoint, on page: PDFPage) -> Bool {
        guard viewer.doc.canEdit, viewer.busy == nil else { return false }
        start = (point, page)
        stroke = [point]
        switch viewer.tool {
        case .select:
            let hit = page.annotation(at: point)
            #if os(iOS)
            let picks = viewer.markingUp   // reading, marks stay where they are: Markup moves them
            #else
            let picks = true
            #endif
            if let selected, let handle = handle(at: convert(point, from: page)) {
                pulled = (handle, selected, selected.look)
                return true
            }
            if let hit, hit.isMark, picks {
                selected = hit
                origin = hit.bounds
                return true
            }
            selected = nil
            if hit?.type == "Widget" { snapshotFields(on: page) }
            return false
        case .highlight, .underline, .strike:
            return false
        case .note:
            let note = PDFAnnotation(bounds: CGRect(x: point.x - 12, y: point.y - 12, width: 24, height: 24), forType: .text, withProperties: nil)
            note.color = viewer.ink.color
            viewer.doc.add(note, to: page, name: "Add Note")
            viewer.show(.comments)
            viewer.focusNote = note
            viewer.tool = .select
            selected = note
        case .text:
            // Placing is one-shot, so the press that ends the typing selects rather than starting another box.
            viewer.tool = .select
            edit(textBox(at: point, on: page), on: page, adding: "Add Text")
        case .date:
            // Today's date as the Text Box tool would type it, then selected, to drag into place.
            viewer.tool = .select
            let date = textBox(at: point, on: page)
            date.look = look(of: date, on: page).holding(Date.now.formatted(date: .numeric, time: .omitted))
            viewer.doc.add(date, to: page, name: "Add Date")
            selected = date
        case .editText:
            guard let cover = coverLine(at: point, on: page) else { return true }
            if !Self.warned {
                Self.warned = true
                viewer.message = String(localized: "The original text stays underneath in the file.")
            }
            edit(cover, on: page, adding: "Edit Text")
        case .sign, .initial, .stamp:
            if Signature[viewer.tool] == nil {
                start = nil
                viewer.sheet = .signature(viewer.tool)
            }
        case .rect, .oval, .line, .arrow, .pen, .redact:
            break
        }
        return true
    }

    /// Carries the press on to `point`, in its page's space: moves the picked mark or pulls its handle, or redraws what the drag
    /// draws. False when the tool drags nothing.
    func extend(to point: CGPoint) -> Bool {
        guard let (from, page) = start else { return false }
        switch viewer.tool {
        case .select:
            guard let selected else { return false }
            if let pulled {
                // A copy is pulled in place of a mark as its file draws it, which stays that way.
                let mark = selected.isDrawnByFile ? selected.copy() as! PDFAnnotation : selected
                mark.look = pulled.from.pulling(pulled.handle, by: CGVector(dx: point.x - from.x, dy: point.y - from.y))
                if mark !== selected { page.swap(selected, for: mark) }
                sharpenAnnotations()
            } else if let origin {
                selected.bounds = origin.offsetBy(dx: point.x - from.x, dy: point.y - from.y)
            } else {
                return false
            }
            outlineSelection()
        case .rect, .oval, .line, .arrow, .redact, .pen, .sign, .initial, .stamp:
            stroke.append(point)
            draft.map(page.removeAnnotation)
            let ink = viewer.ink
            draft = switch viewer.tool {
            case .pen: Folio.ink([stroke], color: ink.color, width: ink.width)
            // As ink while it's sized: iOS's PDFKit leaves the picture of each stamp taken off a page on the screen.
            case .sign, .initial, .stamp: Signature[viewer.tool]?.annotation(in: CGRect(origin: from, size: .zero).union(CGRect(origin: point, size: .zero)),
                                                                             turned: page.rotation, type: .ink, color: ink.color)
            default: shape(viewer.tool, from: from, to: point, color: ink.color, width: ink.width)
            }
            draft.map(page.addAnnotation)
            sharpenAnnotations()
        default:
            return false
        }
        return true
    }

    /// Ends the press at `point`, in its page's space: a moved or resized mark, a drawn shape or a placed signature becomes one
    /// change.
    /// A signature placed without a drag gets the usual size, as does one dragged less than 20 points, as a finger's tap
    /// often slips: 180 by 45 points, or 120 a side for a stamp, about the size of a company's rubber stamp. It's then
    /// selected, to move or delete straight away.
    func end(at point: CGPoint) {
        defer { (start, origin, pulled, draft) = (nil, nil, nil, nil) }
        guard let (from, page) = start else { return }
        switch viewer.tool {
        case .select:
            if let selected, let pulled {
                // Back as it was, for the change to do, and undo.
                let new = selected.look
                if selected !== pulled.mark { page.swap(selected, for: pulled.mark) } else if point != from { selected.look = pulled.from }
                if point != from { viewer.doc.set(new, of: pulled.mark, name: "Resize") }
                return
            }
            guard let selected, let origin, selected.bounds != origin else { return }
            let moved = selected.bounds
            viewer.doc.change("Move", do: { selected.bounds = moved }, undo: { selected.bounds = origin })
        case .rect, .oval, .line, .arrow, .redact, .pen:
            draft.map(page.removeAnnotation)
            // The pen put down without a drag makes a dot, as for an i.
            guard let draft = draft ?? (viewer.tool == .pen ? ink([stroke], color: viewer.ink.color, width: viewer.ink.width) : nil) else { return }
            viewer.doc.add(draft, to: page, name: viewer.tool == .pen ? "Draw" : viewer.tool == .redact ? "Mark for Redaction" : "Add Shape")
            // A mark alone hides nothing in the file.
            if viewer.tool == .redact { viewer.message = String(localized: "Tools › Apply Redactions takes out what's under the marks") }
        case .sign, .initial, .stamp:
            guard let signature = Signature[viewer.tool] else { return }
            draft.map(page.removeAnnotation)
            let sized = hypot(point.x - from.x, point.y - from.y) < 20 ? nil : draft?.bounds
            let usual = (viewer.tool == .stamp ? CGRect(x: -60, y: -60, width: 120, height: 120) : CGRect(x: -90, y: -22.5, width: 180, height: 45))
                .applying(page.turn).offsetBy(dx: point.x, dy: point.y)
            let placed = signature.annotation(in: sized ?? usual, turned: page.rotation, color: viewer.ink.color)
            viewer.doc.add(placed, to: page, name: viewer.tool.name)
            viewer.tool = .select
            selected = placed
        default:
            break
        }
    }

    /// One highlight, underline or strike-through for each line of the selection, in the tool's colour, as one change.
    func markUp(_ selection: PDFSelection) {
        let type: PDFAnnotationSubtype = viewer.tool == .highlight ? .highlight : viewer.tool == .underline ? .underline : .strikeOut
        let marks = markups(selection, type: type, color: viewer.ink.color)
        guard !marks.isEmpty else { return }
        viewer.doc.change(viewer.tool.name, quick: true, do: { marks.forEach { $0.page.addAnnotation($0.annotation) } },
                          undo: { marks.forEach { $0.page.removeAnnotation($0.annotation) } })
    }

    /// Deletes the selected mark, once the words being typed are in: the tool bar's Delete, and on the Mac the Delete key,
    /// Edit › Delete and a mark's menu.
    #if os(macOS)
    @objc(delete:)
    #endif
    func deleteMark(_ sender: Any? = nil) {
        viewer.settle()
        guard let selected else { return }
        viewer.doc.remove(selected)
        self.selected = nil
    }

    #if os(macOS)
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.tabbingMode = .preferred
    }

    override func mouseDown(with event: NSEvent) {
        // PDFView takes the keys only in its own mouseDown, which the tools often skip.
        window?.makeFirstResponder(self)
        finishEditing()
        commitFields()
        start = nil
        let tool = viewer.tool, point = convert(event.locationInWindow, from: nil)
        guard let page = pressed(at: point), begin(at: convert(point, to: page), on: page) else {
            super.mouseDown(with: event)
            return commitFields()
        }
        if event.clickCount == 2, tool == .select, let selected, selected.type == "FreeText" { edit(selected, on: page) }
    }

    override func mouseDragged(with event: NSEvent) {
        if let page = start?.page, extend(to: convert(convert(event.locationInWindow, from: nil), to: page)) { return }
        super.mouseDragged(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        guard let page = start?.page else { return super.mouseUp(with: event) }
        if [.highlight, .underline, .strike].contains(viewer.tool) {
            super.mouseUp(with: event)
            if let selection = currentSelection {
                markUp(selection)
                clearSelection()
            }
        } else if viewer.tool == .select, selected == nil || origin == nil && pulled == nil {
            super.mouseUp(with: event)
            commitFields()
        }
        end(at: convert(convert(event.locationInWindow, from: nil), to: page))
    }
    #endif

    @objc private func pageChanged() {
        viewer.pageIndex = (document?.number(of: currentPage) ?? 1) - 1
    }

    /// Stays on the page in view as others come and go, or on the one that takes its place: PDFKit would go to the end of the
    /// document, or on iOS its start.
    @objc private func pagesChanging(_ note: Notification) {
        guard inView == nil, note.object as? PDFDocument === document, let page = currentPage, let number = document?.number(of: page) else { return }
        inView = (page, number)
        // Once they have, and PDFKit has laid them out.
        DispatchQueue.main.async { [self, viewer] in
            inView = nil
            viewer.go(toPage: viewer.doc.pdf.number(of: page) ?? number)
        }
    }

    /// Follows a mark that has taken the place of the one selected, or being typed into.
    @objc private func markSwapped(_ note: Notification) {
        guard let old = note.object as? PDFAnnotation, let new = note.userInfo?["new"] as? PDFAnnotation else { return }
        if selected === old { selected = new }
        if editor?.box === old {
            editor?.box = new
            viewer.typing = new
        }
    }

    #if os(macOS)
    /// With a mark selected, the arrows nudge it a point, or ten with Shift, and Delete deletes it. Esc puts down the mark
    /// or the tool; with neither it falls through, to leave Read Mode. A letter picks its tool.
    override func keyDown(with event: NSEvent) {
        guard viewer.isIdle, !viewer.readMode, event.modifierFlags.isDisjoint(with: [.command, .option, .control]) else {
            return super.keyDown(with: event)
        }
        let step: CGFloat = event.modifierFlags.contains(.shift) ? 10 : 1
        let nudges: [UInt16: CGVector] = [123: CGVector(dx: -step, dy: 0), 124: CGVector(dx: step, dy: 0),
                                          125: CGVector(dx: 0, dy: -step), 126: CGVector(dx: 0, dy: step)]
        if let selected, let by = nudges[event.keyCode] {
            let from = selected.bounds, to = from.offsetBy(dx: by.dx, dy: by.dy)
            viewer.doc.change("Move", do: { selected.bounds = to }, undo: { selected.bounds = from })
        } else if selected != nil, [51, 117].contains(event.keyCode) {
            deleteMark()
        } else if event.keyCode == 53, selected != nil || viewer.tool != .select {
            selected = nil
            viewer.tool = .select
        } else if let tool = event.charactersIgnoringModifiers.flatMap({ Tool(key: $0.lowercased()) }) {
            viewer.tool = tool
        } else {
            super.keyDown(with: event)
        }
    }

    /// A right click on a mark selects it, with the Select tool whatever the tool was, and puts Delete first in the page
    /// view's menu, then Add to Every Page when there are other pages.
    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = super.menu(for: event) ?? NSMenu(), point = convert(event.locationInWindow, from: nil)
        guard viewer.doc.canEdit, let page = page(for: point, nearest: false), let mark = page.annotation(at: convert(point, to: page)),
              mark.isMark else { return menu }
        viewer.settle()
        viewer.tool = .select
        selected = mark
        // Its own target: sent down the responder chain, Delete would go to a text field that has the keys.
        let items = [NSMenuItem(title: String(localized: "Delete"), action: #selector(deleteMark), keyEquivalent: "")]
            + (viewer.doc.pdf.pageCount > 1 ? [NSMenuItem(title: String(localized: "Add to Every Page"), action: #selector(addToEveryPage), keyEquivalent: "")] : [])
        for (index, item) in (items + [.separator()]).enumerated() {
            item.target = self
            menu.insertItem(item, at: index)
        }
        return menu
    }

    @objc private func addToEveryPage(_ sender: Any?) { viewer.addToEveryPage() }

    /// Edit › Delete is on only while a mark is selected.
    override func responds(to selector: Selector!) -> Bool {
        selector == #selector(deleteMark) ? selected != nil : super.responds(to: selector)
    }
    #endif

    /// Puts the outline around the selected annotation, with its handles, or takes it away when there is none on a page.
    @objc func outlineSelection() {
        guard let selected, let page = selected.page, let documentView else { return outline.removeFromSuperview() }
        outline.frame = convert(convert(selected.bounds, from: page), to: documentView).insetBy(dx: -3, dy: -3)
        // The page view zooms what's in it, so the frame is drawn thinner by the same amount, to stay one width.
        let zoom = scaleFactor
        #if os(macOS)
        outline.layer?.borderWidth = 1.5 / zoom
        #else
        outline.layer.borderWidth = 1.5 / zoom
        #endif
        if outline.superview !== documentView { documentView.addSubview(outline) }
        let points = selected.look.handles.map { outline.convert(convert(convert($0, from: page), to: documentView), from: documentView) }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (i, handle) in handles.enumerated() {
            handle.isHidden = i >= points.count
            guard i < points.count else { continue }
            let size = handleSize / zoom
            handle.frame = CGRect(x: points[i].x - size / 2, y: points[i].y - size / 2, width: size, height: size)
            (handle.cornerRadius, handle.borderWidth) = (size / 2, 1.5 / zoom)
        }
        CATransaction.commit()
    }

    /// The text box's look on `page`, which it may not have joined yet.
    private func look(of box: PDFAnnotation, on page: PDFPage) -> Look {
        var look = box.look
        look.page = page
        return look
    }

    /// Puts the text box's words over it to be edited, set as PDFKit will set them. A box `adding` names isn't on the page yet:
    /// it joins it under that name when the typing ends.
    func edit(_ box: PDFAnnotation, on page: PDFPage, adding name: String? = nil) {
        guard let documentView, let font = box.look.font else { return }
        // shortcut: a line with letters from another font, such as Chinese in Helvetica, gets its taller height once the typing
        // ends. Give each line its own as it's typed if that jump is ever a bother.
        let lines = NSMutableParagraphStyle()
        lines.minimumLineHeight = room(for: "", in: font).height
        lines.maximumLineHeight = lines.minimumLineHeight
        let style: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: box.look.color, .paragraphStyle: lines]
        let field = Typing(frame: .zero), words = NSAttributedString(string: box.contents ?? "", attributes: style)
        // The page view zooms what's in it: the words take the page's size, and the frame stays one width.
        #if os(macOS)
        field.isRichText = false
        field.isVerticallyResizable = false
        field.allowsUndo = true
        field.textContainerInset = CGSize(width: 2, height: 3)
        field.textContainer?.lineFragmentPadding = 0
        field.textStorage?.setAttributedString(words)
        field.wantsLayer = true
        field.layer?.borderColor = accent
        field.layer?.borderWidth = 1 / scaleFactor
        #else
        field.isScrollEnabled = false
        field.textContainerInset = UIEdgeInsets(top: 3, left: 2, bottom: 0, right: 2)
        field.textContainer.lineFragmentPadding = 0
        field.attributedText = words
        field.layer.borderColor = accent
        field.layer.borderWidth = 1 / scaleFactor
        #endif
        field.typingAttributes = style
        // A cover's white hides the line it replaces; a text box shows the page through.
        field.backgroundColor = box.color
        documentView.addSubview(field)
        editor = (field, box, page, name)
        viewer.typing = box
        sizeTyping()
        #if os(macOS)
        window?.makeFirstResponder(field)
        editing = window?.windowController?.document as? NSDocument
        editing?.objectDidBeginEditing(self)
        // The words would take the Fonts panel's choice for themselves.
        NSFontManager.shared.target = self
        #else
        if dark { field.keyboardAppearance = .dark }
        field.becomeFirstResponder()
        #endif
    }

    /// Makes the words being typed the size their box will be.
    private func sizeTyping() {
        guard let (field, box, page, _) = editor, let documentView else { return }
        field.frame = convert(convert(look(of: box, on: page).holding(field.string).box, from: page), to: documentView)
    }

    @objc private func typed(_ note: Notification) {
        guard note.object as? NSView === editor?.field else { return }
        sizeTyping()
        #if os(iOS)
        revealTyping()
        #endif
    }

    #if os(iOS)
    /// Scrolls to where the words are being typed, clear of the keyboard.
    @objc private func revealTyping() {
        guard let field = editor?.field, let caret = field.selectedTextRange?.end,
              let scroll = sequence(first: field as UIView, next: \.superview).dropFirst().compactMap({ $0 as? UIScrollView }).first else { return }
        scroll.scrollRectToVisible(field.convert(field.caretRect(for: caret).insetBy(dx: -8, dy: -8), to: scroll), animated: true)
    }
    #endif

    @objc private func endedEditing(_ note: Notification) {
        guard let view = note.object as? NSView, view.isDescendant(of: self) else { return }
        if view === editor?.field { finishEditing() } else { commitFields() }
    }

    /// Writes the edited words into the text box as one change, and grows the box to fit them. A box not on its page yet joins
    /// it only if its words changed: a text box left empty is never added, and an emptied cover blanks out its line. With the
    /// Select tool the box is then selected, for the Fonts panel.
    @objc func finishEditing() {
        guard let (field, box, page, adding) = editor else { return }
        editor = nil
        viewer.typing = nil
        #if os(macOS)
        editing?.objectDidEndEditing(self)
        NSFontManager.shared.target = nil
        if window?.firstResponder === field { window?.makeFirstResponder(self) }
        #endif
        let text = field.string, changed = text != box.contents ?? ""
        field.removeFromSuperview()
        if changed, let adding {
            box.look = look(of: box, on: page).holding(text)
            viewer.doc.add(box, to: page, name: adding)
        }
        if box.page != nil, viewer.tool == .select { selected = box }
        // Once it's selected, as another may take its place.
        if changed, adding == nil { viewer.doc.setWords(text, of: box, name: "Edit Text") }
    }

    #if os(macOS)
    /// The Fonts panel's choice, for the selected text box, or the one being typed once its words are in.
    @objc func changeFont(_ sender: NSFontManager?) {
        finishEditing()
        guard let sender, let box = selected, box.type == "FreeText", viewer.doc.canEdit else { return }
        viewer.doc.setFont(sender.convert(box.font ?? NSFont(name: "Helvetica", size: 12)!), of: box)
    }
    #endif

    /// Remembers the page's form fields, so the fill that follows can be undone as one change.
    func snapshotFields(on page: PDFPage) {
        for field in page.annotations where field.type == "Widget" && fields[field] == nil {
            fields[field] = (field.widgetStringValue, field.buttonWidgetState)
        }
    }

    /// Records what the remembered form fields gained since, as one "Fill Form" change.
    func commitFields() {
        let old = fields
        let new = Dictionary(uniqueKeysWithValues: old.keys.map { ($0, Field($0.widgetStringValue, $0.buttonWidgetState)) })
        guard new.contains(where: { $0.value != old[$0.key]! }) else { return }
        let fill = { (values: [PDFAnnotation: Field]) in
            for (field, value) in values {
                if field.widgetStringValue != value.value { field.widgetStringValue = value.value }
                if field.buttonWidgetState != value.state { field.buttonWidgetState = value.state }
            }
            self.fields = values
        }
        viewer.doc.change("Fill Form", quick: true, do: { fill(new) }, undo: { fill(old) })
    }
}

/// The words of a text box while they're typed, over it on the page. Return starts a line, and Esc ends the typing.
#if os(macOS)
final class Typing: NSTextView {
    /// Its own, for ⌘Z to take back the typing: the page view gives it none.
    private let typing = UndoManager()
    override var undoManager: UndoManager? { typing }

    override func cancelOperation(_ sender: Any?) { tryToPerform(#selector(Canvas.finishEditing), with: nil) }
}
#else
final class Typing: UITextView {
    override var keyCommands: [UIKeyCommand]? { [UIKeyCommand(input: UIKeyCommand.inputEscape, modifierFlags: [], action: #selector(Canvas.finishEditing))] }
}
#endif

#if os(macOS)
/// NSDocument has the editors registered with it commit before it saves, duplicates or closes, by any route: the close
/// button, the menus or quitting.
extension Canvas: NSEditor {
    func commitEditing() -> Bool {
        finishEditing()
        return true
    }

    func commitEditingWithoutPresentingError() throws { finishEditing() }

    func discardEditing() { finishEditing() }

    func commitEditing(withDelegate delegate: Any?, didCommit selector: Selector?, contextInfo: UnsafeMutableRawPointer?) {
        finishEditing()
        guard let delegate = delegate as? NSObject, let selector else { return }
        typealias DidCommit = @convention(c) (NSObject, Selector, AnyObject, ObjCBool, UnsafeMutableRawPointer?) -> Void
        unsafeBitCast(delegate.method(for: selector), to: DidCommit.self)(delegate, selector, self, true, contextInfo)
    }
}
#endif
