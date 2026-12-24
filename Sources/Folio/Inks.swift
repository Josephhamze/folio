import PDFKit
import SwiftUI

/// The colour and thickness something is drawn with.
struct Ink {
    var color: NSColor
    var width: CGFloat = 2

    static let black = NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 1), red = NSColor(srgbRed: 1, green: 0.23, blue: 0.19, alpha: 1)
    static let yellow = NSColor(srgbRed: 1, green: 0.8, blue: 0, alpha: 1), blue = NSColor(srgbRed: 0, green: 0.48, blue: 1, alpha: 1)
    /// The colours a click away, by their names. Any other takes the system's colour picker.
    static let colors: [(name: LocalizedStringKey, color: NSColor)] = [
        ("Black", black), ("Grey", NSColor(srgbRed: 0.56, green: 0.56, blue: 0.58, alpha: 1)), ("Red", red),
        ("Orange", NSColor(srgbRed: 1, green: 0.58, blue: 0, alpha: 1)), ("Yellow", yellow),
        ("Green", NSColor(srgbRed: 0.2, green: 0.78, blue: 0.35, alpha: 1)), ("Blue", blue),
        ("Purple", NSColor(srgbRed: 0.69, green: 0.32, blue: 0.87, alpha: 1)), ("Pink", NSColor(srgbRed: 1, green: 0.18, blue: 0.33, alpha: 1)),
    ]
    static let widths: [CGFloat] = [1, 2, 4, 7, 12]
}

/// Each tool's colour and thickness, the same in every window and kept for next time.
@Observable final class Inks {
    static let shared = Inks()
    /// By the tool's name: red, green, blue, opacity and thickness.
    private var saved = UserDefaults.standard.dictionary(forKey: "inks") as? [String: [Double]] ?? [:]

    subscript(tool: Tool) -> Ink {
        get {
            if let ink = saved[tool.rawValue], ink.count == 5 {
                return Ink(color: NSColor(srgbRed: ink[0], green: ink[1], blue: ink[2], alpha: ink[3]), width: ink[4])
            }
            return switch tool {
            case .highlight, .note: Ink(color: Ink.yellow)
            case .underline, .strike, .rect, .oval, .line, .arrow: Ink(color: Ink.red)
            case .pen: Ink(color: Ink.blue)
            default: Ink(color: Ink.black)
            }
        }
        set {
            saved[tool.rawValue] = (newValue.color.shares + [newValue.width]).map(Double.init)
            UserDefaults.standard.set(saved, forKey: "inks")
        }
    }
}

extension NSColor {
    /// Its red, green, blue and opacity in sRGB, whatever space it comes in: a text box hands its colour back in another than
    /// it was given in.
    var shares: [CGFloat] {
        cgColor.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil)?.components ?? [0, 0, 0, 1]
    }

    /// The same colour in sRGB. PDFKit writes a colour's numbers down as they are, so one the picker gives in another space
    /// would come out as another colour.
    var srgb: NSColor {
        let c = shares
        return NSColor(srgbRed: c[0], green: c[1], blue: c[2], alpha: c[3])
    }
}

extension Tool {
    var hasWidth: Bool { [.rect, .oval, .line, .arrow, .pen].contains(self) }

    /// Whether it draws in its colour. A text box takes the colour of the text beside it, a redaction has its own, and a
    /// signature or stamp from a picture the picture's.
    var hasColor: Bool {
        switch self {
        case .select, .text, .date, .editText, .redact: return false
        case .sign, .initial, .stamp: if case .image = Signature[self] { return false } else { return true }
        default: return true
        }
    }
}

extension PDFAnnotation {
    var hasWidth: Bool { ["Square", "Circle", "Line", "Ink"].contains(type ?? "") && !isRedaction }

    /// Whether it shows its colour: not a redaction, a picture, or a stamp read from a file, which is a picture too. Nor a
    /// kind of mark Folio doesn't make, such as a polygon: PDFKit has no drawing of its own for it, so it would vanish.
    var hasColor: Bool { (self as? SignatureAnnotation).map { $0.picture == nil } ?? isComment }
}

extension Viewer {
    /// The colour and thickness to show and change: the selected mark's or the words' being typed, whose typing goes on, or
    /// else the tool's, which it keeps.
    var ink: Ink {
        get {
            _ = doc.revision   // a mark changes without telling
            guard let look = (mark ?? typing)?.look else { return Inks.shared[tool] }
            return Ink(color: look.color, width: look.width)
        }
        set {
            guard let mark = mark ?? typing else {
                if tool.hasColor { Inks.shared[tool] = newValue }
                return
            }
            var look = mark.look
            let thickness = look.width != newValue.width
            (look.color, look.width) = (newValue.color, newValue.width)
            if mark === typing { canvas.editor?.field.textColor = newValue.color }
            // A new text box isn't on its page until it has words, so there's nothing to undo yet.
            if mark.page == nil { mark.look = look } else { doc.set(look, of: mark, name: thickness ? "Change Thickness" : "Change Colour") }
        }
    }

    var hasColor: Bool { (mark ?? typing)?.hasColor ?? tool.hasColor }
    var hasWidth: Bool { (mark ?? typing)?.hasWidth ?? tool.hasWidth }
}

/// The colour in use, on a button that opens the choice of colours and thicknesses.
struct InkButton: View {
    let viewer: Viewer
    @State private var choosing = false

    var body: some View {
        Button { choosing = true } label: {
            Label { Text("Colour") } icon: { Dot(color: viewer.ink.color).frame(width: 22, height: 22) }
        }
        .help("Colour")
        .disabled(!viewer.hasColor)
        .popover(isPresented: $choosing) { InkPicker(viewer: viewer).presentationCompactAdaptation(.popover) }
    }
}

/// A colour as a dot, with an edge so white shows.
private struct Dot: View {
    let color: NSColor

    var body: some View {
        Circle().fill(Color(cgColor: color.cgColor)).overlay { Circle().strokeBorder(.primary.opacity(0.2), lineWidth: 1) }
    }
}

struct InkPicker: View {
    let viewer: Viewer
    #if os(macOS)
    private let cell: CGFloat = 34
    #else
    private let cell: CGFloat = 48
    #endif

    var body: some View {
        let ink = viewer.ink
        VStack(spacing: 8) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(cell), spacing: 0), count: 5), spacing: 0) {
                ForEach(Array(Ink.colors.enumerated()), id: \.offset) { _, choice in
                    let picked = zip(choice.color.shares, ink.color.shares).allSatisfy { abs($0 - $1) < 0.01 }
                    Button { viewer.ink.color = choice.color } label: { Dot(color: choice.color).padding(cell * 0.17).modifier(Picked(picked)) }
                        .accessibilityLabel(choice.name)
                        .accessibilityAddTraits(picked ? .isSelected : [])
                        .help(choice.name)
                }
                other
            }
            if viewer.hasWidth {
                Divider()
                HStack(spacing: 0) {
                    ForEach(Ink.widths, id: \.self) { width in
                        Button { viewer.ink.width = width } label: {
                            Capsule().fill(.primary).frame(height: width).padding(.horizontal, cell * 0.2)
                                .frame(width: cell, height: cell).modifier(Picked(width == ink.width))
                        }
                        .accessibilityLabel("Thickness \(Int(width))")
                        .accessibilityAddTraits(width == ink.width ? .isSelected : [])
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .labelStyle(.iconOnly)
        .frame(width: cell * 5)
        .padding(12)
    }

    /// Any other colour, from the system's picker.
    @ViewBuilder private var other: some View {
        #if os(macOS)
        // Not a ColorPicker: the popover closes at the first click in its panel, and takes it along.
        Button { ColorPanel.shared.show(for: viewer) } label: {
            Circle().fill(AngularGradient(colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red], center: .center))
                .padding(cell * 0.17).frame(width: cell, height: cell).contentShape(.circle)
        }
        .accessibilityLabel("Other Colour…")
        .help("Other Colour…")
        #else
        ColorPicker("Other Colour…", selection: Binding { viewer.ink.color.cgColor } set: { viewer.ink.color = NSColor(cgColor: $0).srgb })
            .labelsHidden()
        #endif
    }
}

/// A ring around what's in use.
private struct Picked: ViewModifier {
    let picked: Bool
    init(_ picked: Bool) { self.picked = picked }

    func body(content: Content) -> some View {
        content.contentShape(.rect).overlay { if picked { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.accentColor, lineWidth: 2) } }
    }
}

#if os(macOS)
/// The system's colours, for Other Colour…. Their panel outlives the windows, and holds on to nothing it tells of a choice,
/// so it tells this, which passes it on to the window that asked last while there is one.
private final class ColorPanel: NSObject {
    static let shared = ColorPanel()
    private weak var viewer: Viewer?

    func show(for viewer: Viewer) {
        let panel = NSColorPanel.shared
        self.viewer = nil   // showing the colour in use is no choice
        // Once a colour is chosen, not all along the way to it, each a change to undo.
        (panel.color, panel.isContinuous) = (viewer.ink.color, false)
        self.viewer = viewer
        panel.setTarget(self)
        panel.setAction(#selector(chosen))
        panel.orderFront(nil)
    }

    @objc private func chosen(_ panel: NSColorPanel) {
        if let viewer, viewer.isIdle, viewer.hasColor { viewer.ink.color = panel.color.srgb }
    }
}
#endif
