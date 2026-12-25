import Cocoa
import ServiceManagement

func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
    return value
}

func selection(_ pid: pid_t) -> String? {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.25)
    guard let focused = attribute(app, kAXFocusedUIElementAttribute),
          CFGetTypeID(focused) == AXUIElementGetTypeID() else { return nil }
    let element = focused as! AXUIElement
    guard attribute(element, kAXSubroleAttribute) as? String != "AXSecureTextField",
          attribute(element, "AXProtectedContent") as? Bool != true,
          let text = attribute(element, kAXSelectedTextAttribute) as? String,
          !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
    return text
}

final class Popup: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class Controller: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let panel = Popup(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                      backing: .buffered, defer: false)
    let reader = DispatchQueue(label: "SelectDraft.selection")
    var monitor: Any?
    var pending: DispatchWorkItem?
    var generation = 0
    var selected = ""
    var paused = false
    var permissionTimer: Timer?
    var trusted = false
    private let permissions = DispatchQueue(label: "SelectDraft.access")
    private var checking = false
    var dragged = false
    var source: String?
    var excluded: [String] {
        get { UserDefaults.standard.stringArray(forKey: "excluded") ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: "excluded") }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let icon = NSImage(named: "MenuTemplate")
        icon?.isTemplate = true
        icon?.size = NSSize(width: 19, height: 19)
        status.button?.image = icon ?? NSImage(systemSymbolName: "text.cursor", accessibilityDescription: "SelectDraft")
        status.button?.toolTip = "SelectDraft"
        let menu = NSMenu()
        menu.delegate = self
        status.menu = menu
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        let background = NSVisualEffectView()
        background.material = .popover
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 12
        background.layer?.masksToBounds = true
        panel.contentView = background
        let row = NSStackView()
        row.spacing = 6
        row.orientation = .horizontal
        for (title, icon, action) in [("Copy", "doc.on.doc", #selector(copyText)),
                                      ("Send to Codex", "square.and.pencil", #selector(sendDraft)),
                                      ("Current Chat", "text.bubble", #selector(sendCurrent))] {
            let button = NSButton(title: title, target: self, action: action)
            button.bezelStyle = .rounded
            button.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil)
            button.imagePosition = .imageLeading
            button.toolTip = ["Copy": "Copy selection", "Send to Codex": "Send to a new Codex draft",
                              "Current Chat": "Paste into the current Codex chat without sending"][title]
            row.addArrangedSubview(button)
        }
        background.addSubview(row)
        row.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([row.leadingAnchor.constraint(equalTo: background.leadingAnchor, constant: 8),
            row.centerYAnchor.constraint(equalTo: background.centerYAnchor)])
        panel.setContentSize(NSSize(width: row.fittingSize.width + 16, height: 44))
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(dismiss),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
        checkAccess()
        let timer = Timer(timeInterval: 3, repeats: true) { [weak self] _ in self?.checkAccess() }
        RunLoop.main.add(timer, forMode: .common)
        permissionTimer = timer
        if CommandLine.arguments.contains("--sample") { sample() }
    }

    func installMonitor() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged,
            .leftMouseUp, .rightMouseDown, .scrollWheel, .keyDown, .keyUp]) { [weak self] event in
            guard let self, !self.paused else { return }
            switch event.type {
            case .leftMouseDragged: self.dragged = true
            case .leftMouseDown: self.dragged = false; self.dismiss()
            case .leftMouseUp:
                if self.dragged || event.clickCount >= 2 { self.checkSelection() }
                self.dragged = false
            case .keyUp:
                if (123...126).contains(event.keyCode) && event.modifierFlags.contains(.shift)
                    || event.keyCode == 0 && event.modifierFlags.contains(.command) { self.checkSelection() }
            default: self.dismiss()
            }
        }
    }

    func checkSelection() {
        dismiss()
        guard trusted, let app = NSWorkspace.shared.frontmostApplication,
              let id = app.bundleIdentifier, !excluded.contains(id),
              id != Bundle.main.bundleIdentifier else { return }
        let pid = app.processIdentifier, token = generation, point = NSEvent.mouseLocation
        let work = DispatchWorkItem { [weak self] in
            guard let text = selection(pid) else { return }
            DispatchQueue.main.async {
                guard let self, self.generation == token,
                      NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return }
                self.show(text, at: point)
            }
        }
        pending = work
        reader.asyncAfter(deadline: .now() + .milliseconds(90), execute: work)
    }

    func show(_ text: String, at point: NSPoint) {
        guard let bounds = NSScreen.screens.first(where: { $0.frame.contains(point) })?.visibleFrame else { return }
        selected = text
        let size = panel.frame.size
        let x = min(max(point.x - size.width / 2, bounds.minX), bounds.maxX - size.width)
        let y = point.y + 18 + size.height <= bounds.maxY ? point.y + 18 : point.y - 24 - size.height
        panel.setFrameOrigin(NSPoint(x: x, y: max(y, bounds.minY)))
        panel.orderFrontRegardless()
    }

    @objc func dismiss() {
        pending?.cancel()
        pending = nil
        generation &+= 1
        selected = ""
        if panel.isVisible { panel.orderOut(nil) }
    }

    @objc func copyText() {
        guard !selected.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(selected, forType: .string)
        dismiss()
    }

    @objc func sendDraft() {
        guard let url = Draft.url(selected) else { return }
        copyText()
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.openai.codex")
        else { failure(); return }
        NSWorkspace.shared.open([url], withApplicationAt: app, configuration: .init()) { _, error in
            if error != nil { DispatchQueue.main.async { self.failure() } }
        }
    }

    func failure() {
        let alert = NSAlert()
        alert.messageText = "Couldn’t open Codex"
        alert.informativeText = "The selection was copied. Open a new Codex chat and paste it manually."
        alert.runModal()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        dismiss()
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector?, _ checked: Bool = false) {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
            item.state = checked ? .on : .off
        }
        add("SelectDraft", nil)
        checkAccess()
        if !trusted { add("Enable Accessibility…", #selector(requestAccess)) }
        else { add("Accessibility enabled", nil) }
        add("Refresh Selection Detection", #selector(refresh))
        add(paused ? "Resume" : "Pause", #selector(toggle))
        add("Try a sample selection", #selector(sample))
        let app = NSWorkspace.shared.frontmostApplication
        source = app?.bundleIdentifier
        if let id = source, let name = app?.localizedName {
            add("Ignore " + name, #selector(ignore), excluded.contains(id))
        }
        add("Launch at Login", #selector(login), SMAppService.mainApp.status == .enabled)
        menu.addItem(.separator())
        add("Quit SelectDraft", #selector(quit))
    }

    func checkAccess() {
        guard !checking else { return }
        checking = true
        permissions.async {
            let allowed = AXIsProcessTrusted()
            DispatchQueue.main.async {
                self.checking = false
                self.status.button?.toolTip = allowed ? "SelectDraft" : "SelectDraft — enable Accessibility"
                if allowed != self.trusted || (allowed && self.monitor == nil) {
                    self.trusted = allowed
                    self.dismiss()
                    if allowed { self.installMonitor() }
                    else if let monitor = self.monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
                }
            }
        }
    }

    @objc func refresh() {
        if trusted { installMonitor() }
        checkAccess()
    }

    @objc func requestAccess() {
        permissions.async {
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
            DispatchQueue.main.async { self.checkAccess() }
        }
    }
    @objc func toggle() { paused.toggle() }
    @objc func sample() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            self.show("SelectDraft sample + 1 & 2\nEditable draft 📝", at: NSEvent.mouseLocation)
        }
    }
    @objc func ignore() {
        guard let source else { return }
        excluded = excluded.contains(source) ? excluded.filter { $0 != source } : excluded + [source]
    }
    @objc func login() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch { NSAlert(error: error).runModal() }
    }
    @objc func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let controller = Controller()
app.delegate = controller
app.run()
