import AppKit
import QuartzCore
import SwiftUI

/// Selectable text that is meant to appear as a white box in screen recordings and screenshots.
/// A single click calls `onClick`; copying the selection (⌘C) calls `onCopy`. With `onEdit` it is a one-line text field.
struct ProtectedText: NSViewRepresentable {
    let text: String
    var monospaced = false
    var highlighted = false
    var onClick: (() -> Void)?
    let onCopy: (String) -> Void
    var onEdit: ((String) -> Void)?

    func makeNSView(context: Context) -> ProtectedTextView { ProtectedTextView() }

    func updateNSView(_ view: ProtectedTextView, context: Context) {
        view.textView.onClick = onClick
        view.textView.onCopy = onCopy
        view.textView.onEdit = onEdit
        view.textView.isEditable = onEdit != nil
        let size = NSFont.preferredFont(forTextStyle: .body).pointSize
        view.update(text: text, font: monospaced ? .monospacedSystemFont(ofSize: size, weight: .regular) : .systemFont(ofSize: size), highlighted: highlighted)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: ProtectedTextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        return CGSize(width: width, height: nsView.height(for: width))
    }
}

/// The panel holds a white box and a text view that does not draw itself. The visible text is in a separate window
/// right above the box that is excluded from screen capture (`sharingType = .none`), so captures show the white box.
///
/// `AVSampleBufferDisplayLayer.preventsCapture` is not used: it also hides the value from the user while recording.
final class ProtectedTextView: NSView {
    let textView = MirroredTextView(usingTextLayoutManager: false)
    private(set) var overlay: NSWindow?
    /// What captures show. Slightly smaller than the text above it, so that it never shows around the edges.
    private let blank = CALayer()
    private let picture = CALayer()
    /// Cuts the picture to the part of the box that is not scrolled away.
    private let clip = CALayer()
    /// The part of the screen where the text is visible.
    private(set) var shownFrame = NSRect.zero
    /// Keeps the text view fully transparent. Blocking `draw` is not enough: NSTextView draws selected text
    /// without going through it. A transparent view still receives clicks and selection.
    private let veil = NSView()
    private var highlighted = false
    private var closing = false
    private var link: CADisplayLink?
    private var observers: [NSObjectProtocol] = []

    override var isFlipped: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        blank.cornerRadius = 6
        blank.backgroundColor = NSColor.white.cgColor
        layer?.addSublayer(blank)
        clip.masksToBounds = true
        clip.addSublayer(picture)
        picture.cornerRadius = 7
        picture.masksToBounds = true
        picture.borderWidth = 1
        picture.contentsGravity = .resize

        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = false
        // Nothing may change what is typed, or show it in a window of its own.
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticTextCompletionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.inlinePredictionType = .no
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 10, height: 7)
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainer?.widthTracksTextView = true
        textView.isVerticallyResizable = false
        textView.onChange = { [weak self] in self?.render() }
        veil.wantsLayer = true
        veil.alphaValue = 0
        veil.addSubview(textView)
        addSubview(veil)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func update(text: String, font: NSFont, highlighted: Bool) {
        guard textView.string != text || textView.font != font || self.highlighted != highlighted else { return }
        if textView.string != text { textView.string = text }
        textView.font = font
        textView.textColor = .labelColor
        self.highlighted = highlighted
        invalidateIntrinsicContentSize()
        render()
    }

    func height(for width: CGFloat) -> CGFloat {
        Self.height(of: textView.string, font: textView.font ?? .systemFont(ofSize: 13), width: width)
    }

    /// The height of the whole box, including the space around the text.
    static func height(of string: String, font: NSFont, width: CGFloat) -> CGFloat {
        let box = NSSize(width: max(width - 20, 1), height: .greatestFiniteMagnitude)
        // An empty last line is not measured otherwise.
        let text = NSAttributedString(string: string.isEmpty || string.last?.isNewline == true ? string + " " : string, attributes: [.font: font])
        return ceil(text.boundingRect(with: box, options: [.usesLineFragmentOrigin, .usesFontLeading]).height) + 14
    }

    override func layout() {
        super.layout()
        veil.frame = bounds
        textView.frame = veil.bounds
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        blank.frame = bounds.insetBy(dx: 1, dy: 1)
        CATransaction.commit()
        render()
        syncOverlay()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        render()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        tearDown()
        guard let window else { return }
        let center = NotificationCenter.default
        func observe(_ name: Notification.Name, _ object: Any?, _ action: @escaping @MainActor (ProtectedTextView) -> Void) {
            observers.append(center.addObserver(forName: name, object: object, queue: nil) { [weak self] _ in
                MainActor.assumeIsolated { if let self { action(self) } }
            })
        }
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification, NSWindow.didChangeBackingPropertiesNotification] {
            observe(name, window) { $0.render() }
        }
        // The text must not stay on screen by itself, even briefly, while the panel closes.
        observe(NSPopover.willCloseNotification, nil) { $0.closing = true; $0.syncOverlay() }
        observe(NSPopover.willShowNotification, nil) { $0.closing = false }
        if let clip = enclosingScrollView?.contentView {
            clip.postsBoundsChangedNotifications = true
            observe(NSView.boundsDidChangeNotification, clip) { $0.syncOverlay() }
        }
        // The position is compared on every frame to catch all scrolling, moving and resizing.
        link = displayLink(target: LinkTarget(self), selector: #selector(LinkTarget.step))
        link?.add(to: .main, forMode: .common)
        render()
        syncOverlay()
    }

    private func tearDown() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        link?.invalidate()
        link = nil
        closing = false
        hideOverlay()
        overlay = nil
    }

    private func hideOverlay() {
        guard let overlay else { return }
        overlay.parent?.removeChildWindow(overlay)
        overlay.orderOut(nil)
    }

    /// Places the text over the visible part of the box (the part not clipped by scrolling). The text window covers the
    /// whole scroll area and stays still while the text moves inside it: windows only move by whole points, so a
    /// moving window would uncover a line of the white box whenever scrolling slows down.
    func syncOverlay() {
        let visible = visibleRect.intersection(bounds)
        guard let window, window.isVisible, !closing, !isHiddenOrHasHiddenAncestor, visible.width >= 1, visible.height >= 1 else { return hideOverlay() }
        let panel = overlay ?? makeOverlay()
        overlay = panel
        let frame = window.convertToScreen(convert(visible, to: nil))
        let scrollArea = enclosingScrollView.map { window.convertToScreen($0.contentView.convert($0.contentView.bounds, to: nil)) }
        let area = (scrollArea?.union(frame) ?? frame).integral
        shownFrame = frame
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if panel.frame != area { panel.setFrame(area, display: false) }
        let part = frame.offsetBy(dx: -area.minX, dy: -area.minY)
        if clip.frame != part { clip.frame = part }
        let position = CGRect(x: -visible.minX, y: visible.maxY - bounds.height, width: bounds.width, height: bounds.height)
        if picture.frame != position { picture.frame = position }
        CATransaction.commit()
        if panel.alphaValue != window.alphaValue { panel.alphaValue = window.alphaValue }
        if panel.parent !== window || !panel.isVisible { window.addChildWindow(panel, ordered: .above) }
    }

    private func makeOverlay() -> NSWindow {
        let panel = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1, height: 1), styleMask: .borderless, backing: .buffered, defer: false)
        panel.sharingType = .none
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.animationBehavior = .none
        panel.ignoresMouseEvents = true // Clicks and selection go to the text view below.
        panel.setAccessibilityElement(false)
        let content = NSView()
        content.wantsLayer = true
        content.layer?.addSublayer(clip)
        panel.contentView = content
        return panel
    }

    /// Draws the text view's image into the window that is excluded from capture.
    private func render() {
        guard window != nil, let image = makeImage() else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.contents = image
        effectiveAppearance.performAsCurrentDrawingAppearance {
            picture.borderColor = NSColor.textColor.withAlphaComponent(0.14).cgColor
        }
        CATransaction.commit()
    }

    func makeImage() -> CGImage? {
        guard bounds.width >= 1, bounds.height >= 1 else { return nil }
        // Keep very long notes within the hardware limit.
        let scale = min(window?.backingScaleFactor ?? 2, 16000 / bounds.height)
        let area = CGRect(x: 0, y: 0, width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        guard let mirror = textView.mirror(), let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: Int(area.width), height: Int(area.height), bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let base = NSColor.windowBackgroundColor.usingColorSpace(.sRGB) ?? .black
            let ink = (NSColor.textColor.usingColorSpace(.sRGB) ?? .white).withAlphaComponent(1)
            context.setFillColor((base.blended(withFraction: highlighted ? 0.11 : 0.06, of: ink) ?? base).cgColor)
        }
        context.fill(area)
        context.draw(mirror, in: area)
        return context.makeImage()
    }
}

/// Retained by CADisplayLink in place of the view, so that the view itself does not leak.
@MainActor
private final class LinkTarget: NSObject {
    private weak var view: ProtectedTextView?
    init(_ view: ProtectedTextView) { self.view = view }
    @objc func step() { view?.syncOverlay() }
}

/// A text view that handles selection and the keyboard but draws nothing on screen.
final class MirroredTextView: NSTextView {
    var onChange: () -> Void = {}
    var onClick: (() -> Void)?
    var onCopy: (String) -> Void = { _ in }
    var onEdit: ((String) -> Void)?
    private var mirroring = false
    private var focused = false
    /// A press that may become a click; cleared if anything gets selected meanwhile.
    private var press: NSEvent?

    override func draw(_ dirtyRect: NSRect) {
        guard mirroring else { return }
        super.draw(dirtyRect)
        // The system draws the insertion point in a view of its own, which is hidden together with this one.
        guard isEditable, focused, selectedRange().length == 0, let window else { return }
        let caret = convert(window.convertFromScreen(firstRect(forCharacterRange: selectedRange(), actualRange: nil)), from: nil)
        NSColor.controlAccentColor.setFill()
        NSRect(x: min(caret.minX, bounds.maxX - 2), y: caret.minY, width: 2, height: caret.height).fill()
    }

    // MARK: Editing

    override func didChangeText() {
        super.didChangeText()
        onEdit?(string)
        onChange()
    }

    override func insertNewline(_ sender: Any?) {}
    override func insertTab(_ sender: Any?) { window?.selectNextKeyView(sender) }
    override func insertBacktab(_ sender: Any?) { window?.selectPreviousKeyView(sender) }

    override func paste(_ sender: Any?) {
        guard isEditable, let text = NSPasteboard.general.string(forType: .string) else { return }
        insertText(text.filter { !$0.isNewline }, replacementRange: selectedRange())
    }

    /// Goes through `onCopy`, which clears the clipboard later; the standard command would not.
    override func cut(_ sender: Any?) {
        guard isEditable, selectedRange().length > 0 else { return }
        copy(sender)
        insertText("", replacementRange: selectedRange())
    }

    func mirror() -> CGImage? {
        guard let bitmap = bitmapImageRepForCachingDisplay(in: bounds) else { return nil }
        mirroring = true
        defer { mirroring = false }
        cacheDisplay(in: bounds, to: bitmap)
        return bitmap.cgImage
    }

    override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool) {
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
        if ranges.contains(where: { $0.rangeValue.length > 0 }) { press = nil }
        onChange()
    }

    override func becomeFirstResponder() -> Bool {
        focused = super.becomeFirstResponder()
        onChange()
        return focused
    }

    override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned {
            focused = false
            setSelectedRange(NSRange(location: 0, length: 0))
        }
        return resigned
    }

    override func mouseDown(with event: NSEvent) {
        // A double click, or a click that clears an existing selection, does not copy.
        press = event.clickCount == 1 && selectedRange().length == 0 ? event : nil
        super.mouseDown(with: event) // Normally returns only after the mouse button is released.
        if NSEvent.pressedMouseButtons & 1 == 0 { release(NSApp.currentEvent) }
    }

    override func mouseUp(with event: NSEvent) {
        super.mouseUp(with: event)
        release(event)
    }

    /// Only a short press in place is a click. A drag is an attempt to select, even if nothing ends up selected.
    private func release(_ event: NSEvent?) {
        guard let down = press else { return }
        press = nil
        guard let event, event.type == .leftMouseUp, selectedRange().length == 0 else { return }
        let distance = hypot(event.locationInWindow.x - down.locationInWindow.x, event.locationInWindow.y - down.locationInWindow.y)
        if distance < 4, event.timestamp - down.timestamp < 0.5 { onClick?() }
    }

    override func copy(_ sender: Any?) {
        let range = selectedRange()
        guard range.length > 0 else { return }
        onCopy((string as NSString).substring(with: range))
    }

    /// Only offers copying, instead of the standard menu items that send text elsewhere (search, share).
    override func menu(for event: NSEvent) -> NSMenu? {
        guard selectedRange().length > 0 else { return nil }
        let menu = NSMenu()
        menu.addItem(withTitle: S.copySelection, action: #selector(copy(_:)), keyEquivalent: "").target = self
        return menu
    }

    /// The Look Up window and the find indicator would show the text in an unprotected window.
    override func quickLook(with event: NSEvent) {}
    override func quickLookPreviewItems(_ sender: Any?) {}
    override func showFindIndicator(for charRange: NSRange) {}

    override func dragSelection(with event: NSEvent, offset mouseOffset: NSSize, slideBack: Bool) -> Bool { false }
    override func validRequestor(forSendType sendType: NSPasteboard.PasteboardType?, returnType: NSPasteboard.PasteboardType?) -> Any? { nil }
}
