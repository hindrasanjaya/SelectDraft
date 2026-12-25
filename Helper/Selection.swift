import Cocoa
import Carbon.HIToolbox

enum SelectionResult { case text(String), deferred, blocked }

extension Target {
    var isFrontmost: Bool {
        let app = NSWorkspace.shared.frontmostApplication
        return matches(app?.processIdentifier, app?.bundleIdentifier)
    }
}

func selectionAtPoint(_ pid: pid_t, x: Double, y: Double) -> SelectionResult {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.2)
    var hit: AXUIElement?
    AXUIElementCopyElementAtPosition(app, Float(x), Float(y), &hit)
    for _ in 0..<6 {
        guard let node = hit else { break }
        if isProtected(node) { return .blocked }
        if let text = attribute(node, kAXSelectedTextAttribute) as? String,
           !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .text(text) }
        let role = attribute(node, kAXRoleAttribute) as? String
        if ["AXScrollBar", "AXToolbar", "AXMenuItem"].contains(role) { return .blocked }
        if role == "AXWindow" || role == "AXApplication" { break }
        guard let parent = attribute(node, kAXParentAttribute), CFGetTypeID(parent) == AXUIElementGetTypeID()
        else { break }
        hit = (parent as! AXUIElement)
    }
    return .deferred
}

let copyEventTag: Int64 = 0x53444350

func copySelection(_ target: Target) -> Bool {
    let pid = target.pid
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.2)
    if let focused = element(app, kAXFocusedUIElementAttribute), isProtected(focused) { return false }
    guard target.isFrontmost,
          let down = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: true),
          let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: false)
    else { return false }
    down.setIntegerValueField(.eventSourceUserData, value: copyEventTag)
    up.setIntegerValueField(.eventSourceUserData, value: copyEventTag)
    down.flags = .maskCommand
    up.flags = .maskCommand
    down.postToPid(pid)
    up.postToPid(pid)
    return true
}
