import Cocoa
import Carbon.HIToolbox

private func element(_ node: AXUIElement, _ key: String) -> AXUIElement? {
    guard let raw = attribute(node, key), CFGetTypeID(raw) == AXUIElementGetTypeID() else { return nil }
    return (raw as! AXUIElement)
}

private func editorInfo(_ node: AXUIElement) -> Composer? {
    guard let role = attribute(node, kAXRoleAttribute) as? String, role == "AXTextArea",
          attribute(node, kAXSubroleAttribute) as? String != "AXSecureTextField",
          attribute(node, "AXProtectedContent") as? Bool != true else { return nil }
    var length: Int?
    if let value = attribute(node, kAXSelectedTextRangeAttribute), CFGetTypeID(value) == AXValueGetTypeID() {
        var range = CFRange()
        if AXValueGetValue(value as! AXValue, .cfRange, &range) { length = range.length }
    }
    if length == nil { length = (attribute(node, kAXSelectedTextAttribute) as? String)?.utf16.count }
    var markers = attribute(node, "AXDOMClassList") as? [String] ?? []
    if let id = attribute(node, "AXDOMIdentifier") as? String { markers.append(id) }
    var current = node
    for _ in 0..<36 {
        guard let parent = element(current, kAXParentAttribute) else { return nil }
        current = parent
        let parentRole = attribute(current, kAXRoleAttribute) as? String
        if parentRole == "AXDialog" || parentRole == "AXSheet" { return nil }
        if parentRole == "AXWebArea" {
            let url = attribute(current, kAXURLAttribute)
            let webURL = (url as? URL)?.absoluteString ?? url as? String
            return Composer(role: role, markers: markers, protected: false,
                            selectionLength: length, webURL: webURL)
        }
    }
    return nil
}

// Search only the front window. Chromium can answer a text-field search in one IPC.
private func candidates(in window: AXUIElement) -> [AXUIElement] {
    var queue = [window]
    var found: [AXUIElement] = []
    let until = ProcessInfo.processInfo.systemUptime + 1.5
    while let node = queue.popLast() {
        guard ProcessInfo.processInfo.systemUptime < until else { return [] }
        let role = attribute(node, kAXRoleAttribute) as? String
        if role == "AXTextArea" {
            found.append(node)
            continue
        }
        if ["AXStaticText", "AXButton", "AXLink", "AXImage", "AXMenu", "AXToolbar",
            "AXSheet", "AXDialog", "AXTextField", "AXList", "AXTable"].contains(role) { continue }
        if role == "AXWebArea" {
            let query: [String: Any] = ["AXSearchKey": "AXTextFieldSearchKey",
                "AXDirection": "AXDirectionNext", "AXResultsLimit": 64, "AXVisibleOnly": true]
            var result: CFTypeRef?
            if AXUIElementCopyParameterizedAttributeValue(node, "AXUIElementsForSearchPredicate" as CFString,
                query as CFDictionary, &result) == .success, let fields = result as? [AXUIElement],
               fields.contains(where: { attribute($0, kAXRoleAttribute) as? String == "AXTextArea" }) {
                queue.append(contentsOf: fields)
                continue
            }
        }
        let children = (attribute(node, kAXVisibleChildrenAttribute) as? [AXUIElement])
            ?? (attribute(node, kAXChildrenAttribute) as? [AXUIElement]) ?? []
        queue.append(contentsOf: children)
    }
    return found
}

private func prepareEditor(_ app: AXUIElement, _ window: AXUIElement, _ active: () -> Bool) -> AXUIElement? {
    chooseEditor(focused: element(app, kAXFocusedUIElementAttribute),
                 candidates: { candidates(in: window) }, info: editorInfo) { editor in
        guard active(), let current = element(app, kAXFocusedWindowAttribute), CFEqual(current, window)
        else { return false }
        return AXUIElementSetAttributeValue(editor, kAXFocusedAttribute as CFString, kCFBooleanTrue) == .success
    }
}

extension Controller {
    @objc func sendCurrent() {
        guard !selected.isEmpty else { return }
        copyText()
        let change = NSPasteboard.general.changeCount
        guard let target = NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.codex")
            .first(where: { $0.activationPolicy == .regular }) else {
            manualPaste("No running Codex window found.")
            return
        }
        let pid = target.processIdentifier
        target.activate(options: [])
        guard trusted else { manualPaste("SelectDraft needs Accessibility access to paste."); return }
        reader.async {
            let app = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(app, 0.2)
            func active() -> Bool {
                NSRunningApplication(processIdentifier: pid)?.isActive == true &&
                    DispatchQueue.main.sync { NSPasteboard.general.changeCount == change }
            }
            _ = AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
            for _ in 0..<12 {
                Thread.sleep(forTimeInterval: 0.08)
                if active() { break }
            }
            if active(), let window = element(app, kAXFocusedWindowAttribute),
               let editor = prepareEditor(app, window, active) {
                for _ in 0..<8 {
                    Thread.sleep(forTimeInterval: 0.06)
                    guard active(), let current = element(app, kAXFocusedWindowAttribute),
                          CFEqual(window, current) else { break }
                    guard let focused = element(app, kAXFocusedUIElementAttribute), CFEqual(editor, focused),
                          editorInfo(focused)?.acceptsPaste == true else { continue }
                    guard let down = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
                          let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false),
                          let final = element(app, kAXFocusedUIElementAttribute), CFEqual(final, editor),
                          active() else { break }
                    down.flags = .maskCommand
                    up.flags = .maskCommand
                    down.postToPid(pid)
                    up.postToPid(pid)
                    return
                }
            }
            DispatchQueue.main.async {
                if NSPasteboard.general.changeCount == change {
                    self.manualPaste("Couldn’t safely focus a single Codex chat input.")
                }
            }
        }
    }

    func manualPaste(_ reason: String) {
        let alert = NSAlert()
        alert.messageText = "Text copied"
        alert.informativeText = reason + " Click in your current chat and press ⌘V to paste."
        alert.runModal()
    }
}
