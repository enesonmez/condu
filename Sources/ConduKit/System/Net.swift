// The few requests Condu makes to the internet, each for something the user
// asked for (docs/PRIVACY.md, "What goes online", has them all). No cookies, no
// cache on disk, no sign-in kept, only https, and never more than a set size:
// the rest of an answer that is too long is not read. What is kept, the
// callers keep in the data folder.
//
// The calls block, so they are made on a background queue (`Work`), never
// on the main thread. The address is never written to the log: a calendar's
// link is a secret.

import ConduCore
import Foundation

public protocol NetSource: AnyObject {
    /// The answer's bytes, when the server gave one of at most `most` bytes;
    /// nil for "not found", no answer, or one that is too long. `got` hears how much of it is here (0 to 1), on any
    /// thread, at most once for each percent; never when the server doesn't say how long it is.
    func bytes(_ address: String, most: Int, _ got: ((Double) -> Void)?) -> Data?
}

public extension NetSource {
    func bytes(_ address: String, most: Int) -> Data? { bytes(address, most: most, nil) }

    /// What the answer holds, when it is JSON.
    func json(_ address: String) -> Any? {
        guard let data = bytes(address, most: 8 * 1024 * 1024) else { return nil }
        return try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    }
}

/// Answers nothing: what the end-to-end tests get unless they bring a stub.
public final class NoNet: NetSource {
    public init() {}
    public func bytes(_ address: String, most: Int, _ got: ((Double) -> Void)?) -> Data? { nil }
}

public final class URLNet: NSObject, NetSource, URLSessionDataDelegate {
    private final class Job {
        var data = Data()
        var most = 0
        /// How long the server says it is; 0 when it doesn't.
        var length = 0
        var percent = 0
        var got: ((Double) -> Void)?
        var failed = false
        let done = DispatchSemaphore(value: 0)
    }

    /// Set only by the end-to-end tests: every request goes there instead.
    private let stub: String?
    private let lock = NSLock()
    private var jobs: [Int: Job] = [:]
    private var made: URLSession?

    public init(stub: String? = nil) {
        self.stub = stub
    }

    private var session: URLSession {
        lock.lock()
        defer { lock.unlock() }
        if let s = made { return s }
        let c = URLSessionConfiguration.ephemeral
        c.httpCookieStorage = nil
        c.httpShouldSetCookies = false
        c.httpCookieAcceptPolicy = .never
        c.urlCache = nil
        c.urlCredentialStorage = nil
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        c.timeoutIntervalForRequest = NetRules.patience
        c.timeoutIntervalForResource = 120
        c.waitsForConnectivity = false
        // Said outright, or macOS would put the user's own list of languages on every request.
        c.httpAdditionalHeaders = ["User-Agent": NetRules.userAgent, "Accept-Language": "en", "Accept": "*/*"]
        let s = URLSession(configuration: c, delegate: self, delegateQueue: nil)
        made = s
        return s
    }

    public func bytes(_ address: String, most: Int, _ got: ((Double) -> Void)?) -> Data? {
        if Thread.isMainThread {
            Log.debug("a request was made on the main thread: refused")
            return nil
        }
        // Under test nothing ever goes past the stub, whatever the address.
        let target: String?
        if let stub = stub { target = NetRules.rewritten(address, stub: stub) } else { target = NetRules.allowed(address) ? address : nil }
        guard let text = target, let url = URL(string: text) else { return nil }
        let job = Job()
        job.most = most
        job.got = got
        let task = session.dataTask(with: url)
        lock.lock()
        jobs[task.taskIdentifier] = job
        lock.unlock()
        task.resume()
        job.done.wait()
        lock.lock()
        jobs[task.taskIdentifier] = nil
        lock.unlock()
        return job.failed ? nil : job.data
    }

    private func job(_ task: URLSessionTask) -> Job? {
        lock.lock()
        defer { lock.unlock() }
        return jobs[task.taskIdentifier]
    }

    public func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                           completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        // Refused before reading, when the server says how long it is.
        guard let job = job(dataTask), (200..<300).contains(status), response.expectedContentLength <= Int64(job.most) else {
            job(dataTask)?.failed = true
            completionHandler(.cancel)
            return
        }
        job.length = max(0, Int(response.expectedContentLength))
        completionHandler(.allow)
    }

    public func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard let job = job(dataTask), !job.failed else { return }
        job.data.append(data)
        if job.data.count > job.most {
            job.failed = true
            job.data = Data()
            dataTask.cancel()
            return
        }
        guard let got = job.got, job.length > 0 else { return }
        let percent = min(100, job.data.count * 100 / job.length)
        if percent > job.percent {
            job.percent = percent
            got(Double(percent) / 100)
        }
    }

    public func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let job = job(task) else { return }
        if error != nil { job.failed = true }
        job.done.signal()
    }

    public func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                           newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        let to = request.url?.absoluteString ?? ""
        completionHandler(NetRules.mayRedirect(to: to, stub: stub) ? request : nil)
    }

    /// No name and password is ever sent, whoever asks.
    public func urlSession(_ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge,
                           completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let method = challenge.protectionSpace.authenticationMethod
        completionHandler(method == NSURLAuthenticationMethodServerTrust ? .performDefaultHandling : .cancelAuthenticationChallenge, nil)
    }
}

/// Where slow work is done, and how its result comes back. Tests make both
/// run at once, on the spot.
public final class Work {
    static let queue = DispatchQueue(label: "dev.condu.mac.work", qos: .utility, attributes: .concurrent)

    /// One at a time, in the order asked: for work that changes the desktop or deletes files.
    static let line = DispatchQueue(label: "dev.condu.mac.line", qos: .utility)

    public var run: (@escaping () -> Void) -> Void = { job in Work.queue.async(execute: job) }
    public var inTurn: (@escaping () -> Void) -> Void = { job in Work.line.async(execute: job) }
    public var main: (@escaping () -> Void) -> Void = { job in DispatchQueue.main.async(execute: job) }
    /// Waits this many seconds, in the middle of slow work (never on the main thread).
    public var pause: (TimeInterval) -> Void = { Thread.sleep(forTimeInterval: $0) }

    /// Set by tests: nothing is sent to another thread, not even to the main one.
    private var onTheSpot = false

    public init() {}

    /// For tests: everything happens where it is asked for.
    public static var inline: Work {
        let w = Work()
        w.run = { $0() }
        w.inTurn = { $0() }
        w.main = { $0() }
        w.pause = { _ in }
        w.onTheSpot = true
        return w
    }

    /// Does `body` on the main thread and waits for it: for the few things
    /// AppKit wants there (the screens, the desktop) in the middle of slow work.
    public func onMain<T>(_ body: () -> T) -> T {
        onTheSpot || Thread.isMainThread ? body() : DispatchQueue.main.sync(execute: body)
    }
}

public extension Services {
    var net: NetSource { self.get("net") { URLNet() as NetSource } }
    var work: Work { self.get("work") { Work() } }
}
