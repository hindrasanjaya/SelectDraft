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
            Composer(role: role, markers: [marker], protected: secure,
                     selectionLength: length, webURL: url).acceptsPaste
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
            chooseEditor(focused: focused, candidates: { fields }, info: { name in
                Composer(role: "AXTextArea", markers: [name == "selected" ? "ProseMirror" : name],
                         protected: false, selectionLength: name == "selected" ? 3 : nil,
                         webURL: "app://local/")
            }, focus: { _ in canFocus })
        }
        precondition(pick("search", ["search", "ProseMirror"]) == "ProseMirror")
        precondition(pick(nil, ["composer-input"]) == "composer-input")
        precondition(pick("ProseMirror", [], false) == "ProseMirror")
        precondition(pick(nil, ["ProseMirror", "composer-input"]) == nil)
        precondition(pick(nil, ["search"]) == nil)
        precondition(pick(nil, ["selected"]) == nil)
        precondition(pick(nil, ["ProseMirror"], false) == nil)
        print("6 draft tests, 8 composer checks and 7 focus checks passed")
    }
}
