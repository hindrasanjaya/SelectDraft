import Foundation

// Version 1. Keep the wire format independent of app integrations.
struct Target: Codable, Equatable {
    let pid: pid_t
    let bundle: String

    func matches(_ pid: pid_t?, _ bundle: String?) -> Bool {
        self.pid > 0 && !self.bundle.isEmpty && self.pid == pid && self.bundle == bundle
    }
}

struct EditorInfo {
    let role: String
    let markers: [String]
    let protected: Bool
    let selectionLength: Int?
    let webScheme: String?
    let inWebArea: Bool
}

struct EditorRule: Codable {
    let roles: [String]
    let markers: [String]
    let prefixes: [String]
    let webSchemes: [String]
    let allowNative: Bool

    func matches(_ field: EditorInfo) -> Bool {
        guard !field.protected, roles.contains(field.role) else { return false }
        if field.inWebArea {
            guard !webSchemes.isEmpty else { return false }
            if let scheme = field.webScheme, !webSchemes.contains(scheme) { return false }
        } else if !allowNative { return false }
        return field.markers.contains { marker in
            markers.contains(marker) || prefixes.contains { !$0.isEmpty && marker.hasPrefix($0) }
        }
    }

    func acceptsPaste(_ field: EditorInfo) -> Bool { matches(field) && field.selectionLength == 0 }

    func choose<Node>(focused: Node?, candidates: () -> [Node],
                      info: (Node) -> EditorInfo?, focus: (Node) -> Bool) -> Node? {
        if let focused, let field = info(focused), matches(field) {
            return (field.selectionLength ?? 0) == 0 ? focused : nil
        }
        let editors = candidates().filter { info($0).map(matches) == true }
        guard editors.count == 1, let editor = editors.first,
              let field = info(editor), matches(field), (field.selectionLength ?? 0) == 0,
              focus(editor) else { return nil }
        return editor
    }
}

enum Message: Codable {
    case access(Bool), prompt, refresh, key(Bool)
    case read(Target, Int), readAt(Target, Int, Double, Double)
    case selection(pid_t, Int, String), unavailable(pid_t, Int)
    case copy(Target, Int, Int), copyStarted(pid_t, Int, Int)
    case paste(Target, Int, EditorRule), pasteFailed(Int)
}
