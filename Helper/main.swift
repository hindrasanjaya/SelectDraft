import Cocoa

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

final class Controller: NSObject {
    let channel: Bridge
    let reader = DispatchQueue(label: "SelectDraft.selection")
    let permissions = DispatchQueue(label: "SelectDraft.access")
    var checking = false
    var trusted = false
    var monitor: Any?
    var pending: DispatchWorkItem?

    init(_ channel: Bridge) { self.channel = channel }

    func installMonitor() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
            if event.cgEvent?.getIntegerValueField(.eventSourceUserData) == copyEventTag { return }
            if event.type == .keyDown { self?.channel.send(.key(false)) }
            else if (123...126).contains(event.keyCode) && event.modifierFlags.contains(.shift)
                || event.keyCode == 0 && event.modifierFlags.contains(.command) {
                self?.channel.send(.key(true))
            }
        }
    }

    func receive(_ message: Message) {
        switch message {
        case .prompt: requestAccess()
        case .refresh: refresh()
        case .read(let target, let token):
            read(target, token) {
                selection(target.pid).map(SelectionResult.text) ?? .blocked
            }
        case .readAt(let target, let token, let x, let y):
            guard x.isFinite, y.isFinite else { return }
            read(target, token) { selectionAtPoint(target.pid, x: x, y: y) }
        case .copy(let target, let token, let before):
            guard trusted, target.isFrontmost, NSPasteboard.general.changeCount == before else { return }
            if copySelection(target) { channel.send(.copyStarted(target.pid, token, before)) }
        case .paste(let target, let change, let rule):
            guard trusted, target.isFrontmost, NSPasteboard.general.changeCount == change else {
                channel.send(.pasteFailed(change))
                return
            }
            paste(target, change, rule)
        default: break
        }
    }

    private func read(_ target: Target, _ token: Int, operation: @escaping () -> SelectionResult) {
        pending?.cancel()
        guard trusted, target.isFrontmost else { return }
        let work = DispatchWorkItem { [weak self] in
            guard target.isFrontmost else { return }
            let result = operation()
            DispatchQueue.main.async {
                guard let self, self.trusted, target.isFrontmost else { return }
                switch result {
                case .text(let text): self.channel.send(.selection(target.pid, token, text))
                case .deferred: self.channel.send(.unavailable(target.pid, token))
                case .blocked: break
                }
            }
        }
        pending = work
        reader.async(execute: work)
    }

    func checkAccess() {
        guard !checking else { return }
        checking = true
        permissions.async {
            let allowed = AXIsProcessTrusted()
            DispatchQueue.main.async {
                self.checking = false
                self.channel.send(.access(allowed))
                if allowed != self.trusted || (allowed && self.monitor == nil) {
                    self.trusted = allowed
                    self.pending?.cancel()
                    if installed && allowed { self.installMonitor() }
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
}

let app = NSApplication.shared
let mainExecutable = Bundle.main.bundleURL.deletingLastPathComponent()
    .appendingPathComponent("SelectDraft.app/Contents/MacOS/SelectDraft")
let fd = Bridge.socketFD()
guard let id = CommandLine.arguments.dropFirst().compactMap({ UUID(uuidString: $0) }).first,
      fd >= 0, Bridge.withAddress(id, { connect(fd, $0, $1) }) == 0,
      Bridge.peer(fd, matches: mainExecutable) else { exit(1) }
// A copied helper must never serve an arbitrary look-alike app beside it.
// Outside the installation directory only the connectivity check is available.
let installation = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications")
let installed = Bundle.main.bundleURL.resolvingSymlinksInPath().path ==
    installation.appendingPathComponent("SelectDraft Helper.app").resolvingSymlinksInPath().path
let channel = Bridge(fd)
let controller = Controller(channel)
channel.receive({ if installed { controller.receive($0) } }, ended: { app.terminate(nil) })
controller.checkAccess()
let timer = Timer(timeInterval: 3, repeats: true) { _ in controller.checkAccess() }
RunLoop.main.add(timer, forMode: .common)
app.run()
