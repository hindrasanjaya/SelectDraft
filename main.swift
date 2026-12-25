import Cocoa
import ServiceManagement

final class Popup: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class Controller: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let panel = Popup(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                      backing: .buffered, defer: false)
    let helper = HelperClient()
    var helperError: String?
    var selectionPoint = NSPoint.zero
    var monitor: Any?
    var pending: DispatchWorkItem?
    var generation = 0
    var selected = ""
    var paused = false
    var trusted = false
    var initialAccess = true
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
        panel.configureActions(self)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(dismiss),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
        helper.onMessage = { [weak self] in self?.receive($0) }
        helper.onError = { [weak self] reason in
            if CommandLine.arguments.contains("--check-helper") {
                print("Connection failed: " + reason)
                NSApp.terminate(nil)
            }
            self?.trusted = false
            self?.dismiss()
            self?.helperError = reason
            self?.status.button?.toolTip = reason
        }
        installMonitor()
        helper.start()
        if CommandLine.arguments.contains("--sample") { sample() }
    }

    func installMonitor() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged,
            .leftMouseUp, .rightMouseDown, .scrollWheel]) { [weak self] event in
            guard let self, !self.paused else { return }
            switch event.type {
            case .leftMouseDragged: self.dragged = true
            case .leftMouseDown: self.dragged = false; self.dismiss()
            case .leftMouseUp:
                if self.dragged || event.clickCount >= 2 { self.checkSelection() }
                self.dragged = false
            default: self.dismiss()
            }
        }
    }

    func checkSelection() {
        dismiss()
        guard trusted, let app = NSWorkspace.shared.frontmostApplication,
              let id = app.bundleIdentifier, !excluded.contains(id),
              id != Bundle.main.bundleIdentifier else { return }
        let pid = app.processIdentifier, token = generation
        selectionPoint = NSEvent.mouseLocation
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.generation == token else { return }
            self.helper.channel?.send(.read(pid, token))
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(90), execute: work)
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
        if let helperError { add(helperError, nil) }
        else if helper.channel == nil { add("Connecting to SelectDraft Helper…", nil) }
        else if !trusted { add("Enable Accessibility for SelectDraft Helper…", #selector(requestAccess)) }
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

    @objc func refresh() {
        if let channel = helper.channel { channel.send(.refresh) }
        else { helper.start() }
    }

    @objc func requestAccess() { helper.channel?.send(.prompt) }

    func applicationWillTerminate(_ notification: Notification) { helper.stop() }

    func receive(_ message: Message) {
        switch message {
        case .access(let allowed):
            if CommandLine.arguments.contains("--check-helper") {
                print("Connected to SelectDraft Helper. Accessibility: " + (allowed ? "enabled" : "disabled"))
                NSApp.terminate(nil)
                return
            }
            if initialAccess && !allowed && CommandLine.arguments.contains("--enable-helper") {
                requestAccess()
            }
            initialAccess = false
            helperError = nil
            if trusted && !allowed { dismiss() }
            trusted = allowed
            status.button?.toolTip = allowed ? "SelectDraft" : "Enable Accessibility for SelectDraft Helper"
        case .selection(let pid, let token, let text):
            guard trusted, !paused, generation == token,
                  NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return }
            show(text, at: selectionPoint)
        case .key(let select):
            guard !paused else { return }
            if select { checkSelection() } else { dismiss() }
        case .fallback(let reason): manualPaste(reason)
        default: break
        }
    }

    @objc func sendCurrent() {
        guard !selected.isEmpty else { return }
        copyText()
        guard let channel = helper.channel, trusted else {
            manualPaste("SelectDraft Helper needs Accessibility access.")
            return
        }
        channel.send(.paste(NSPasteboard.general.changeCount))
    }

    func manualPaste(_ reason: String) {
        let alert = NSAlert()
        alert.messageText = "Text copied"
        alert.informativeText = reason + " Click in your current chat and press ⌘V to paste."
        alert.runModal()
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
