import Foundation

enum Draft {
    static func url(_ text: String) -> URL? {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let encoded = text.addingPercentEncoding(withAllowedCharacters:
                CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~"))
        else { return nil }
        return URL(string: "codex://threads/new?mode=codex&prompt=" + encoded)
    }
}

struct Composer {
    let role: String
    let markers: [String]
    let protected: Bool
    let selectionLength: Int?
    let webURL: String?

    var acceptsPaste: Bool { isEditor && selectionLength == 0 }

    var isEditor: Bool {
        guard role == "AXTextArea", !protected else { return false }
        if let webURL, let scheme = URL(string: webURL)?.scheme,
           !["app", "codex", "file", "chrome-extension"].contains(scheme) { return false }
        return markers.contains { marker in
            ["ProseMirror", "composer-input", "prompt-textarea", "composer-editor"].contains(marker)
                || marker.hasPrefix("composer-editor-")
        }
    }
}

// A missing selection range is normal before focus. Verify it again before paste.
func chooseEditor<Node>(focused: Node?, candidates: () -> [Node],
                        info: (Node) -> Composer?, focus: (Node) -> Bool) -> Node? {
    if let focused, info(focused)?.isEditor == true { return focused }
    let editors = candidates().filter { info($0)?.isEditor == true }
    guard editors.count == 1, let editor = editors.first,
          (info(editor)?.selectionLength ?? 0) == 0, focus(editor) else { return nil }
    return editor
}
