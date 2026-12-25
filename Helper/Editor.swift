import Cocoa
import Carbon.HIToolbox

func element(_ node: AXUIElement, _ key: String) -> AXUIElement? {
    guard let raw = attribute(node, key), CFGetTypeID(raw) == AXUIElementGetTypeID() else { return nil }
    return (raw as! AXUIElement)
}

func isProtected(_ node: AXUIElement) -> Bool {
    attribute(node, kAXSubroleAttribute) as? String == "AXSecureTextField" ||
        attribute(node, "AXProtectedContent") as? Bool == true
}

private func editorInfo(_ node: AXUIElement) -> EditorInfo? {
    guard let role = attribute(node, kAXRoleAttribute) as? String,
          ["AXTextArea", "AXTextField"].contains(role), !isProtected(node) else { return nil }
    var length: Int?
    if let value = attribute(node, kAXSelectedTextRangeAttribute), CFGetTypeID(value) == AXValueGetTypeID() {
        var range = CFRange()
        if AXValueGetValue(value as! AXValue, .cfRange, &range) { length = range.length }
    }
    if length == nil { length = (attribute(node, kAXSelectedTextAttribute) as? String)?.utf16.count }
    var markers = attribute(node, "AXDOMClassList") as? [String] ?? []
    if let id = attribute(node, "AXDOMIdentifier") as? String { markers.append(id) }
    if let id = attribute(node, kAXIdentifierAttribute) as? String { markers.append(id) }
    var current = node
    for _ in 0..<36 {
        guard let parent = element(current, kAXParentAttribute) else { return nil }
        current = parent
        let parentRole = attribute(current, kAXRoleAttribute) as? String
        if parentRole == "AXDialog" || parentRole == "AXSheet" { return nil }
        if parentRole == "AXWebArea" || parentRole == "AXWindow" {
            let url = attribute(current, kAXURLAttribute)
            let scheme = (url as? URL)?.scheme ?? (url as? String).flatMap { URL(string: $0)?.scheme }
            return EditorInfo(role: role, markers: markers, protected: false, selectionLength: length,
                              webScheme: scheme, inWebArea: parentRole == "AXWebArea")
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
        if role == "AXTextArea" || role == "AXTextField" {
            found.append(node)
            continue
        }
        if ["AXStaticText", "AXButton", "AXLink", "AXImage", "AXMenu", "AXToolbar",
            "AXSheet", "AXDialog", "AXList", "AXTable"].contains(role) { continue }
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

private func prepareEditor(_ rule: EditorRule, _ app: AXUIElement, _ window: AXUIElement, _ active: () -> Bool) -> AXUIElement? {
    rule.choose(focused: element(app, kAXFocusedUIElementAttribute),
                 candidates: { candidates(in: window) }, info: editorInfo) { editor in
        guard active(), let current = element(app, kAXFocusedWindowAttribute), CFEqual(current, window)
        else { return false }
        return AXUIElementSetAttributeValue(editor, kAXFocusedAttribute as CFString, kCFBooleanTrue) == .success
    }
}

extension Controller {
    func paste(_ target: Target, _ change: Int, _ rule: EditorRule) {
        let pid = target.pid
        reader.async {
            let app = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(app, 0.2)
            func active() -> Bool {
                target.isFrontmost && DispatchQueue.main.sync {
                    self.trusted && NSPasteboard.general.changeCount == change
                }
            }
            if active() && !rule.webSchemes.isEmpty {
                _ = AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
            }
            if active(), let window = element(app, kAXFocusedWindowAttribute),
               let editor = prepareEditor(rule, app, window, active) {
                for _ in 0..<8 {
                    Thread.sleep(forTimeInterval: 0.06)
                    guard active(), let current = element(app, kAXFocusedWindowAttribute),
                          CFEqual(window, current) else { break }
                    guard let focused = element(app, kAXFocusedUIElementAttribute), CFEqual(editor, focused),
                          let info = editorInfo(focused), rule.acceptsPaste(info) else { continue }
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
                    self.channel.send(.pasteFailed(change))
                }
            }
        }
    }

}
