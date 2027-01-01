import Foundation

/// One `bw login` that stays open while the user looks up a code. Starting again for each code would make
/// the server send a new one by email.
final class LoginProcess: @unchecked Sendable {
    enum Step: Equatable {
        /// Names of the two-step login methods, as `bw` lists them.
        case method([String])
        case code
        case newDeviceCode
        /// The vault is open; the new session key.
        case done(String)
    }

    /// The email and password arrive through standard input, so they are not in the process list. The rest of the
    /// input answers the questions of `bw`. Organizations that require single sign-on would open a browser; that is
    /// left to Terminal. Other programs may start: `bw` talks to the Bitwarden desktop app through a helper.
    /// `child` comes from `BWClient.loader`.
    static let loader = BWClient.loader("""
        import{readSync}from'node:fs';delete process.env.NODE_OPTIONS;\
        const spawn=child.spawn;\
        child.spawn=(...a)=>{if(a[0]!=='open')return spawn(...a);process.stderr.write('\(browserMark)');process.exit(1)};\
        const byte=Buffer.alloc(1),line=[];while(readSync(0,byte,0,1)===1&&byte[0]!==10)line.push(byte[0]);\
        const login=JSON.parse(Buffer.from(line).toString());process.env.MENUVAULT_LOGIN=login.password;\
        process.argv.push('login','--raw','--passwordenv','MENUVAULT_LOGIN','--',login.email)
        """)
    private static let browserMark = "MENUVAULTBROWSER"

    private let process = Process()
    private let input = Pipe()
    private let lock = NSLock()
    private let replyTimeout: TimeInterval
    private let userTimeout: TimeInterval
    private var output = Data()
    private var errors = Data()
    /// `bw` redraws a question while it is answered, so each one counts only once and in this order.
    private var asked = 0
    private var finished = false
    private var timedOut = false
    private var waiting: CheckedContinuation<Step, Error>?
    private var watchdog: DispatchWorkItem?

    init(executable: String, environment: [String: String], email: String, password: String,
         replyTimeout: TimeInterval = 90, userTimeout: TimeInterval = 10 * 60) throws {
        self.replyTimeout = replyTimeout
        self.userTimeout = userTimeout
        process.executableURL = URL(fileURLWithPath: executable)
        process.environment = environment.merging(["NODE_OPTIONS": Self.loader]) { $1 }
        let output = Pipe(), errors = Pipe()
        process.standardInput = input
        process.standardOutput = output
        process.standardError = errors
        do { try process.run() } catch { throw BWError.brokenCLI }

        let group = DispatchGroup()
        for (pipe, isError) in [(output, false), (errors, true)] {
            DispatchQueue.global().async(group: group) { [self] in
                while case let data = pipe.fileHandleForReading.availableData, !data.isEmpty {
                    lock.withLock { if isError { self.errors.append(data) } else { self.output.append(data) } }
                    advance()
                }
            }
        }
        group.notify(queue: .global()) { [self] in
            process.waitUntilExit()
            lock.withLock { finished = true }
            advance()
        }
        startWatchdog(replyTimeout)
        send(try JSONEncoder().encode(["email": email, "password": password]) + Data("\n".utf8))
    }

    /// Waits for the next question or the end.
    func next() async throws -> Step {
        try await withCheckedThrowingContinuation { continuation in
            lock.withLock { waiting = continuation }
            advance()
        }
    }

    func answer(_ text: String) {
        startWatchdog(replyTimeout)
        send(Data((text + "\n").utf8))
    }

    /// The list of methods is operated with the arrow keys.
    func choose(_ index: Int) { answer(String(repeating: "\u{1B}[B", count: index)) }

    func cancel() { if process.isRunning { process.terminate() } }

    private func send(_ data: Data) { try? input.fileHandleForWriting.write(contentsOf: data) }

    private func startWatchdog(_ seconds: TimeInterval) {
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            lock.withLock { self.timedOut = true }
            cancel()
        }
        lock.withLock {
            watchdog?.cancel()
            watchdog = item
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + seconds, execute: item)
    }

    private func advance() {
        let result: (CheckedContinuation<Step, Error>, Result<Step, Error>)? = lock.withLock {
            guard let waiting, let result = currentStep() else { return nil }
            self.waiting = nil
            return (waiting, result)
        }
        guard let (continuation, step) = result else { return }
        if case .success(.done) = step {} else if case .success = step { startWatchdog(userTimeout) }
        continuation.resume(with: step)
    }

    private func currentStep() -> Result<Step, Error>? {
        let text = Self.plain(String(decoding: errors, as: UTF8.self))
        if finished {
            watchdog?.cancel()
            if timedOut { return .failure(BWError.timedOut) }
            guard process.terminationStatus == 0 else { return .failure(Self.error(from: text)) }
            let key = String(decoding: output, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            return key.isEmpty ? .failure(BWError.failed("")) : .success(.done(key))
        }
        if asked < 1, let methods = Self.methods(in: text) {
            asked = 1
            return .success(.method(methods))
        }
        if asked < 2, text.contains("Two-step login code:") {
            asked = 2
            return .success(.code)
        }
        if asked < 3, text.contains("New device verification required") {
            asked = 3
            return .success(.newDeviceCode)
        }
        return nil
    }

    static func methods(in text: String) -> [String]? {
        guard let start = text.range(of: "Two-step login method:"), let end = text.range(of: "Cancel", range: start.upperBound..<text.endIndex) else { return nil }
        let names = text[start.upperBound..<end.lowerBound].split(whereSeparator: \.isNewline).dropFirst().map {
            $0.trimmingCharacters(in: CharacterSet(charactersIn: "❯> ").union(.whitespaces))
        }
        return names.filter { $0.contains(where: \.isLetter) }
    }

    /// Without colors and cursor movements.
    static func plain(_ text: String) -> String { text.replacing(#/\u{1B}\[[0-9;?]*[A-Za-z]/#, with: "") }

    static func error(from text: String) -> BWError {
        let lower = text.lowercased()
        if text.contains(browserMark) || lower.contains("no providers available") { return .failed(S.loginNeedsTerminal) }
        if lower.contains("two-step token is invalid") || lower.contains("invalid new device otp") || lower.contains("code is required") {
            return .failed(S.loginWrongCode)
        }
        let error = BWClient.error(from: text)
        return error == .wrongPassword ? .failed(S.loginWrongPassword) : error
    }
}
