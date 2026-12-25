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

enum Integrations {
    static let codex = "com.openai.codex"
    static let codexInput = EditorRule(roles: ["AXTextArea"],
        markers: ["ProseMirror", "composer-input", "prompt-textarea", "composer-editor"],
        prefixes: ["composer-editor-"], webSchemes: ["app", "codex", "file", "chrome-extension"],
        allowNative: false)

    static func usePointer(_ bundle: String?, mouse: Bool) -> Bool {
        mouse && bundle == "net.whatsapp.WhatsApp"
    }

    static func canCopy(_ bundle: String?) -> Bool { bundle == "net.whatsapp.WhatsApp" }
}

enum BubbleCopy {
    static func validate(_ text: String?, before: Int, after: Int, current: Int,
                         frontmost: pid_t?, source: pid_t) -> String? {
        guard source == frontmost, after == before + 1, current == after,
              let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return text
    }
}
