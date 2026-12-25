import Cocoa
import Darwin

// One private, local, bidirectional stream. Never send selection text in launch
// arguments, distributed notifications, or files.
enum Message: Codable {
    case access(Bool), prompt, refresh, key(Bool)
    case read(pid_t, Int), selection(pid_t, Int, String)
    case paste(Int), fallback(String)
}

final class Bridge {
    private let handle: FileHandle
    private let writer = DispatchQueue(label: "SelectDraft.write")
    private static let limit = 16 * 1024 * 1024
    private static let socketName = "SelectDraft-\(getuid())-"
    static func address(_ id: UUID) -> String { "/tmp/" + socketName + id.uuidString }

    static func socketFD() -> Int32 { socket(AF_UNIX, SOCK_STREAM, 0) }

    static func withAddress(_ id: UUID, _ call: (UnsafePointer<sockaddr>, socklen_t) -> Int32) -> Int32 {
        var value = sockaddr_un()
        value.sun_family = sa_family_t(AF_UNIX)
        value.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        let bytes = Array(address(id).utf8) + [UInt8(0)]
        withUnsafeMutableBytes(of: &value.sun_path) { $0.copyBytes(from: bytes) }
        return withUnsafePointer(to: &value) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { call($0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
    }

    static func peer(_ fd: Int32, matches expected: URL) -> Bool {
        var pid: pid_t = 0
        var size = socklen_t(MemoryLayout.size(ofValue: pid))
        var uid = uid_t.max, gid = gid_t.max
        guard getpeereid(fd, &uid, &gid) == 0, uid == getuid(),
              getsockopt(fd, SOL_LOCAL, LOCAL_PEERPID, &pid, &size) == 0, pid > 0,
              let executable = NSRunningApplication(processIdentifier: pid)?.executableURL else { return false }
        return executable.resolvingSymlinksInPath().path == expected.standardizedFileURL.path
    }

    init(_ fd: Int32) {
        var one: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout.size(ofValue: one)))
        handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    }

    func stop() { shutdown(handle.fileDescriptor, SHUT_RDWR) }

    func send(_ message: Message) {
        writer.async {
            guard var data = try? JSONEncoder().encode(message), data.count <= Self.limit else { return }
            data.append(10)
            do { try self.handle.write(contentsOf: data) } catch { self.stop() }
        }
    }

    func receive(_ action: @escaping (Message) -> Void, ended: @escaping () -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            defer { self.stop(); DispatchQueue.main.async { ended() } }
            var buffer = Data()
            while true {
                let part = self.handle.availableData
                if part.isEmpty { return }
                buffer.append(part)
                while let end = buffer.firstIndex(of: 10) {
                    guard let message = try? JSONDecoder().decode(Message.self, from: buffer[..<end]) else { return }
                    buffer.removeSubrange(...end)
                    DispatchQueue.main.async { action(message) }
                }
                if buffer.count > Self.limit { return }
            }
        }
    }
}
