import Cocoa

private final class ActionButton: NSButton {
    private var hovered = false { didSet { needsDisplay = true } }
    private var tracking: NSTrackingArea?
    private let labelFont = NSFont.systemFont(ofSize: 12, weight: .medium)
    private let iconSize: CGFloat = 15
    private let gap: CGFloat = 6

    init(_ title: String, symbol: String, help: String, target: AnyObject, action: Selector) {
        super.init(frame: .zero)
        self.title = title
        self.target = target
        self.action = action
        toolTip = help
        setAccessibilityLabel(title)
        setAccessibilityHelp(help)
        isBordered = false
        setButtonType(.momentaryChange)
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 13, weight: .medium))
    }

    required init?(coder: NSCoder) { fatalError("Programmatic view") }

    override var intrinsicContentSize: NSSize {
        let width = (title as NSString).size(withAttributes: [.font: labelFont]).width
        return NSSize(width: ceil(width) + iconSize + gap + 18, height: 30)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.activeAlways, .mouseEnteredAndExited, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
        hovered = window.map { bounds.contains(convert($0.mouseLocationOutsideOfEventStream, from: nil)) } ?? false
    }

    override func mouseEntered(with event: NSEvent) { hovered = true }
    override func mouseExited(with event: NSEvent) { hovered = false }
    override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); needsDisplay = true }

    override func draw(_ dirtyRect: NSRect) {
        if hovered || isHighlighted {
            NSColor.controlAccentColor.withAlphaComponent(isHighlighted ? 0.32 : 0.17).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 7, yRadius: 7).fill()
        }
        let ink = NSColor.labelColor
        if let image {
            let ratio = iconSize / max(image.size.width, image.size.height)
            let w = image.size.width * ratio, h = image.size.height * ratio
            let rect = NSRect(x: 9 + (iconSize - w) / 2, y: (bounds.height - h) / 2, width: w, height: h)
            let tinted = NSImage(size: image.size, flipped: false) { area in
                image.draw(in: area)
                ink.setFill()
                area.fill(using: .sourceAtop)
                return true
            }
            tinted.draw(in: rect, from: .zero, operation: .sourceOver, fraction: hovered ? 1 : 0.85,
                        respectFlipped: true, hints: nil)
        }
        let attributes: [NSAttributedString.Key: Any] = [.font: labelFont, .foregroundColor: ink]
        let label = title as NSString
        let y = (bounds.height - label.size(withAttributes: attributes).height) / 2
        label.draw(at: NSPoint(x: 9 + iconSize + gap, y: y.rounded()), withAttributes: attributes)
    }
}

extension Popup {
    func configureActions(_ owner: Controller) {
        let background = NSVisualEffectView()
        background.material = .popover
        background.blendingMode = .behindWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 11
        background.layer?.cornerCurve = .continuous
        background.layer?.masksToBounds = true
        contentView = background
        acceptsMouseMovedEvents = true

        let buttons = [
            ActionButton("Copy", symbol: "doc.on.doc", help: "Copy selection", target: owner, action: #selector(Controller.copyText)),
            ActionButton("Send to Codex", symbol: "square.and.pencil", help: "Open a new Codex draft without sending", target: owner, action: #selector(Controller.sendDraft)),
            ActionButton("Current Chat", symbol: "text.bubble", help: "Paste into the current Codex chat without sending", target: owner, action: #selector(Controller.sendCurrent))
        ]
        let row = NSStackView()
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 3
        for (index, button) in buttons.enumerated() {
            if index > 0 {
                let divider = NSBox()
                divider.boxType = .separator
                divider.heightAnchor.constraint(equalToConstant: 14).isActive = true
                divider.widthAnchor.constraint(equalToConstant: 1).isActive = true
                row.addArrangedSubview(divider)
            }
            row.addArrangedSubview(button)
        }
        background.addSubview(row)
        row.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: background.leadingAnchor, constant: 4),
            row.centerYAnchor.constraint(equalTo: background.centerYAnchor)
        ])
        setContentSize(NSSize(width: row.fittingSize.width + 8, height: 38))
    }
}
