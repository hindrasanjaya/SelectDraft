import Cocoa

final class HelperClient {
    let helper = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("SelectDraft Helper.app")
    private var listener: Int32 = -1
    private var session: UUID?
    private(set) var channel: Bridge?
    var onMessage: ((Message) -> Void)?
    var onError: ((String) -> Void)?

    func stop() {
        if let session { unlink(Bridge.address(session)) }
        session = nil
        if listener >= 0 {
            shutdown(listener, SHUT_RDWR)
            close(listener)
            listener = -1
        }
        channel?.stop()
        channel = nil
    }

    func start() {
        stop()
        let id = UUID()
        let fd = Bridge.socketFD()
        guard fd >= 0, Bridge.withAddress(id, { bind(fd, $0, $1) }) == 0 else {
            if fd >= 0 { close(fd) }
            onError?("Could not start the helper connection.")
            return
        }
        session = id
        listener = fd
        func fail(_ reason: String) {
            guard session == id else { return }
            stop()
            onError?(reason)
        }
        guard chmod(Bridge.address(id), 0o600) == 0, listen(fd, 1) == 0 else {
            fail("Could not secure the helper connection.")
            return
        }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        config.createsNewApplicationInstance = true
        config.arguments = [id.uuidString]
        let expected = helper.appendingPathComponent("Contents/MacOS/SelectDraftHelper")
        NSWorkspace.shared.openApplication(at: helper, configuration: config) { app, error in
            if let error { DispatchQueue.main.async { fail(error.localizedDescription) } }
        }
        DispatchQueue.global().async {
            var p = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
            let ready = poll(&p, 1, 10000) > 0 && p.revents & Int16(POLLIN) != 0
            DispatchQueue.main.async {
                guard self.session == id else { return }
                guard ready else { fail("Helper connection timed out."); return }
                _ = fcntl(fd, F_SETFL, O_NONBLOCK)
                let client = accept(fd, nil, nil)
                close(fd)
                self.listener = -1
                unlink(Bridge.address(id))
                guard client >= 0, Bridge.peer(client, matches: expected) else {
                    if client >= 0 { close(client) }
                    fail("Could not verify the helper.")
                    return
                }
                _ = fcntl(client, F_SETFL, 0)
                let channel = Bridge(client)
                self.channel = channel
                channel.receive({ if self.session == id { self.onMessage?($0) } },
                                ended: { fail("Helper disconnected. Choose Refresh Selection Detection.") })
            }
        }
    }
}
