#if os(iOS)
import UIKit

// The shared code names AppKit's types. On iOS, PDFKit takes UIKit's, which do the same jobs under these names.
typealias NSColor = UIColor
typealias NSFont = UIFont
typealias NSImage = UIImage
typealias NSBezierPath = UIBezierPath
typealias NSView = UIView

extension UIColor {
    convenience init(srgbRed red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }
}

extension UITextView {
    var string: String {
        get { text }
        set { text = newValue }
    }
}
#endif
