import Foundation
@main enum Tests {
    static func main() {
        precondition(Draft.url(" \n") == nil)
        for input in ["hello", "  indent\n\tmore\n", "C++ & # ? % %20 / = 📝", "a&mode=chatgpt&prompt=x#y", String(repeating: "abc", count: 10000)] {
            let url = Draft.url(input)!
            let parts = URLComponents(url: url, resolvingAgainstBaseURL: false)!
            precondition(parts.scheme == "codex" && parts.host == "threads" && parts.path == "/new")
            precondition(parts.queryItems == [URLQueryItem(name: "mode", value: "codex"), URLQueryItem(name: "prompt", value: input)])
            precondition(parts.fragment == nil && !url.absoluteString.contains("+"))
        }
        func accepts(_ marker: String = "ProseMirror", role: String = "AXTextArea",
                     secure: Bool = false, length: Int? = 0, url: String? = "app://local/") -> Bool {
            Integrations.codexInput.acceptsPaste(EditorInfo(role: role, markers: [marker], protected: secure,
                     selectionLength: length, webScheme: url.flatMap { URL(string: $0)?.scheme }, inWebArea: true))
        }
        precondition(accepts())
        precondition(accepts("composer-input"))
        precondition(!accepts("search"))
        precondition(!accepts(role: "AXTextField"))
        precondition(!accepts(secure: true))
        precondition(!accepts(length: 4))
        precondition(!accepts(length: nil))
        precondition(!accepts(url: "https://example.com"))
        func pick(_ focused: String?, _ fields: [String], _ canFocus: Bool = true) -> String? {
            Integrations.codexInput.choose(focused: focused, candidates: { fields }, info: { name in
                EditorInfo(role: "AXTextArea", markers: [name == "selected" ? "ProseMirror" : name],
                         protected: false, selectionLength: name == "selected" ? 3 : nil,
                         webScheme: "app", inWebArea: true)
            }, focus: { _ in canFocus })
        }
        precondition(pick("search", ["search", "ProseMirror"]) == "ProseMirror")
        precondition(pick(nil, ["composer-input"]) == "composer-input")
        precondition(pick("ProseMirror", [], false) == "ProseMirror")
        precondition(pick(nil, ["ProseMirror", "composer-input"]) == nil)
        precondition(pick(nil, ["search"]) == nil)
        precondition(pick(nil, ["selected"]) == nil)
        precondition(pick(nil, ["ProseMirror"], false) == nil)
        func copy(_ value: String?, after: Int = 11, current: Int = 11, front: pid_t? = 22) -> String? {
            BubbleCopy.validate(value, before: 10, after: after, current: current, frontmost: front, source: 22)
        }
        precondition(copy("a\nb") == "a\nb")
        precondition(copy("old", after: 10, current: 10) == nil)
        precondition(copy("changed", current: 12) == nil)
        precondition(copy("twice", after: 12, current: 12) == nil)
        precondition(copy("other app", front: 23) == nil)
        precondition(copy("  ") == nil)
        precondition(copy(nil) == nil)
        precondition(Integrations.usePointer("net.whatsapp.WhatsApp", mouse: true))
        precondition(!Integrations.usePointer("net.whatsapp.WhatsApp", mouse: false))
        precondition(!Integrations.canCopy("com.apple.TextEdit"))
        let target = Target(pid: 33, bundle: "test.app")
        precondition(target.matches(33, "test.app"))
        precondition(!target.matches(34, "test.app"))
        precondition(!target.matches(33, "other.app"))
        let alternate = EditorRule(roles: ["AXTextField"], markers: ["example-editor"],
                                   prefixes: [], webSchemes: [], allowNative: true)
        let field = EditorInfo(role: "AXTextField", markers: ["example-editor"], protected: false,
                               selectionLength: 0, webScheme: nil, inWebArea: false)
        precondition(!Integrations.codexInput.matches(field))
        let request = Message.paste(target, 42, alternate)
        let bytes = try! JSONEncoder().encode(request)
        guard case .paste(let decoded, 42, let rule) = try! JSONDecoder().decode(Message.self, from: bytes)
        else { fatalError("Editor rule did not round-trip") }
        precondition(decoded == target && rule.acceptsPaste(field))
        precondition(!rule.acceptsPaste(EditorInfo(role: field.role, markers: field.markers, protected: true,
                                                  selectionLength: 0, webScheme: nil, inWebArea: false)))
        print("28 existing checks and 9 integration and protocol checks passed")
    }
}
