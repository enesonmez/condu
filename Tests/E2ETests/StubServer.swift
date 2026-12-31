// A small web server on this Mac that stands in for the internet: the
// tests' Condu sends every request here (`CONDU_NET`), as
// `/<the real host>/<path>?<query>`. It answers what the test says, and
// remembers what was asked, so a test can also say what was *not* asked.

import Foundation

final class StubServer {
    struct Request {
        var method: String
        /// "/host/path?query", as the app asked.
        var target: String
        var headers: [String: String]

        /// The real host the app meant.
        var host: String { target.split(separator: "/").first.map(String.init) ?? "" }
        /// The path and query at that host.
        var path: String { String(target.dropFirst(host.count + 1)) }
    }

    struct Response {
        var status = 200
        var headers: [String: String] = [:]
        var body = Data()
        /// Without it the answer just ends when the connection does.
        var saysLength = true
        /// Seconds the body takes, in twenty pieces.
        var lasts: TimeInterval = 0

        static func text(_ s: String, type: String = "application/json") -> Response {
            Response(headers: ["Content-Type": type], body: Data(s.utf8))
        }

        static func bytes(_ d: Data, type: String = "image/jpeg") -> Response {
            Response(headers: ["Content-Type": type], body: d)
        }

        static let notFound = Response(status: 404, body: Data("not found".utf8))
    }

    let port: UInt16
    private let fd: Int32
    private let lock = NSLock()
    private var handler: (Request) -> Response = { _ in .notFound }
    private var seen: [Request] = []
    private var running = true

    var address: String { "http://127.0.0.1:\(port)" }

    init() throws {
        let sock = socket(AF_INET, SOCK_STREAM, 0)
        guard sock >= 0 else { throw E2EError(description: "no socket for the stub server") }
        var on: Int32 = 1
        setsockopt(sock, SOL_SOCKET, SO_REUSEADDR, &on, socklen_t(MemoryLayout<Int32>.size))
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = 0
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        let size = socklen_t(MemoryLayout<sockaddr_in>.size)
        let bound = withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(sock, $0, size) } }
        guard bound == 0, listen(sock, 16) == 0 else {
            close(sock)
            throw E2EError(description: "the stub server couldn't listen")
        }
        var got = sockaddr_in()
        var gotSize = size
        _ = withUnsafeMutablePointer(to: &got) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(sock, $0, &gotSize) } }
        fd = sock
        port = UInt16(bigEndian: got.sin_port)
        let thread = Thread { [weak self] in self?.serve() }
        thread.name = "stub server"
        thread.start()
    }

    deinit { stop() }

    func stop() {
        lock.lock()
        let was = running
        running = false
        lock.unlock()
        if was { close(fd) }
    }

    /// What every request from now on is answered with.
    func answer(_ handler: @escaping (Request) -> Response) {
        lock.lock()
        self.handler = handler
        lock.unlock()
    }

    var requests: [Request] {
        lock.lock()
        defer { lock.unlock() }
        return seen
    }

    func forget() {
        lock.lock()
        seen = []
        lock.unlock()
    }

    private func serve() {
        while true {
            let client = accept(fd, nil, nil)
            if client < 0 {
                lock.lock()
                let go = running
                lock.unlock()
                if go { continue } else { return }
            }
            var tv = timeval(tv_sec: 5, tv_usec: 0)
            setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
            var noPipe: Int32 = 1
            setsockopt(client, SOL_SOCKET, SO_NOSIGPIPE, &noPipe, socklen_t(MemoryLayout<Int32>.size))
            handle(client)
            close(client)
        }
    }

    private func handle(_ client: Int32) {
        var head = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        while head.range(of: Data("\r\n\r\n".utf8)) == nil, head.count < 65_536 {
            let n = read(client, &chunk, chunk.count)
            if n <= 0 { return }
            head.append(chunk, count: n)
        }
        let lines = String(decoding: head, as: UTF8.self).components(separatedBy: "\r\n")
        let first = lines.first?.split(separator: " ") ?? []
        guard first.count >= 2 else { return }
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            headers[line[..<colon].lowercased()] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        }
        let request = Request(method: String(first[0]), target: String(first[1]), headers: headers)
        lock.lock()
        seen.append(request)
        let handler = self.handler
        lock.unlock()
        let response = handler(request)
        var out = "HTTP/1.1 \(response.status) \(response.status == 200 ? "OK" : "Other")\r\n"
        var all = response.headers
        if response.saysLength, all["Content-Length"] == nil { all["Content-Length"] = String(response.body.count) }
        all["Connection"] = "close"
        for (k, v) in all { out += "\(k): \(v)\r\n" }
        var data = Data((out + "\r\n").utf8)
        data.append(response.body)
        data.withUnsafeBytes { raw in
            var sent = 0
            while sent < raw.count {
                let piece = response.lasts > 0 ? max(1, raw.count / 20) : raw.count
                let n = write(client, raw.baseAddress! + sent, min(piece, raw.count - sent))
                if n <= 0 { break }
                sent += n
                if response.lasts > 0 { Thread.sleep(forTimeInterval: response.lasts / 20) }
            }
        }
    }
}
