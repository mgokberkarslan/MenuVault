import Foundation

enum BWError: LocalizedError, Equatable {
    case missingCLI, brokenCLI, offline, wrongPassword, notLoggedIn, sessionExpired, timedOut, itemChanged, failed(String)

    var errorDescription: String? {
        switch self {
        case .missingCLI: S.cliMissing
        case .brokenCLI: S.cliBroken
        case .offline: S.offline
        case .wrongPassword: S.wrongPassword
        case .notLoggedIn: S.notLoggedIn
        case .sessionExpired: S.sessionExpired
        case .timedOut: S.timedOut
        case .itemChanged: S.itemChanged
        case .failed(let text): text.isEmpty ? S.commandFailed : text
        }
    }
}

/// The logins and cards in the vault, and how many of them could not be read.
struct ItemList {
    var items: [VaultItem]
    var unreadable = 0
}

/// Runs the official `bw` tool. Commands run one at a time because they all use the same data file.
final class BWClient: @unchecked Sendable {
    private let queue = DispatchQueue(label: "menuvault.bw")
    private let findTool: () -> String?
    private let findInstaller: () -> String?
    /// Looked up on every use, so tools installed while the app is running are found.
    var executable: String? { findTool() ?? savedTool }
    private let otherFolders: () -> [String]
    private let shell: String?
    private let defaults: UserDefaults?
    var brew: String? { findInstaller() }
    private let timeout: TimeInterval
    /// How long a running sync may keep a password entry waiting.
    private let syncGrace: TimeInterval
    private let runningSync = RunningSync()

    init(executable: @autoclosure @escaping () -> String? = BWClient.findExecutable(),
         brew: @autoclosure @escaping () -> String? = BWClient.findBrew(), timeout: TimeInterval = 90, syncGrace: TimeInterval = 10,
         otherFolders: @autoclosure @escaping () -> [String] = [], shell: String? = nil, defaults: UserDefaults? = nil) {
        findTool = executable
        findInstaller = brew
        self.timeout = timeout
        self.syncGrace = syncGrace
        self.otherFolders = otherFolders
        self.shell = shell
        self.defaults = defaults
    }

    static func findExecutable() -> String? {
        #if DEBUG
        if let path = ProcessInfo.processInfo.environment["MENUVAULT_BW"] { return path }
        #endif
        return ["/opt/homebrew/bin/bw", "/usr/local/bin/bw"].first(where: FileManager.default.isExecutableFile)
    }

    static func findBrew() -> String? {
        ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"].first(where: FileManager.default.isExecutableFile)
    }

    // MARK: A `bw` outside Homebrew's folders. It gets the master password, so it is used only after `verify`.

    private static let toolKey = "bwPath", nodeKey = "bwNodeFolder"

    private var savedTool: String? {
        defaults?.string(forKey: Self.toolKey).flatMap { FileManager.default.isExecutableFile(atPath: $0) ? $0 : nil }
    }
    var usesSavedTool: Bool { findTool() == nil && savedTool != nil }
    var installedByHomebrew: Bool {
        executable.map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path.contains("/Cellar/") } ?? false
    }

    func forgetSavedTool() {
        defaults?.removeObject(forKey: Self.toolKey)
        defaults?.removeObject(forKey: Self.nodeKey)
    }

    /// Where npm, Node version managers and other package managers put their commands.
    static func commonFolders(home: String = NSHomeDirectory()) -> [String] {
        let fixed = ["/opt/local/bin", "/run/current-system/sw/bin"] + [
            ".npm-global/bin", ".npm-packages/bin", ".local/bin", "bin", ".volta/bin", ".bun/bin", "Library/pnpm", "Library/pnpm/bin", ".yarn/bin",
            ".asdf/shims", ".local/share/mise/shims", ".nix-profile/bin", "n/bin",
        ].map { "\(home)/\($0)" }
        // One folder per installed Node version; newest first.
        let versioned = [(".nvm/versions/node", "bin"), (".local/share/fnm/node-versions", "installation/bin"),
                         ("Library/Application Support/fnm/node-versions", "installation/bin")].flatMap { root, bin in
            ((try? FileManager.default.contentsOfDirectory(atPath: "\(home)/\(root)")) ?? [])
                .sorted { $0.compare($1, options: .numeric) == .orderedDescending }.map { "\(home)/\(root)/\($0)/\(bin)" }
        }
        return fixed + versioned
    }

    /// Looks in the other usual folders and keeps the first `bw` that passes the check.
    func searchOtherFolders() async -> Bool {
        for path in otherFolders().map({ $0 + "/bw" }) where FileManager.default.isExecutableFile(atPath: path) {
            if (try? await use(path)) != nil { return true }
        }
        return false
    }

    /// Checks the file and, if it is a suitable `bw`, uses it from now on.
    func use(_ path: String, nodeFolder: String? = nil) async throws {
        try await verify(path, nodeFolder)
        defaults?.set(path, forKey: Self.toolKey)
        defaults?.set(nodeFolder, forKey: Self.nodeKey)
    }

    /// Asks the user's own shell, which knows the folders added in files such as `.zshrc`.
    func useToolFromShell() async throws {
        guard let shell else { throw BWError.failed(S.shellFoundNothing) }
        let text = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<String, Error>) in
            DispatchQueue.global(qos: .userInitiated).async { continuation.resume(with: Result { try Self.ask(shell) }) }
        }
        // Startup files may print text of their own; only what follows the marks counts.
        func answer(_ mark: String) -> String? {
            guard let range = text.range(of: mark + "\n") else { return nil }
            let line = text[range.upperBound...].prefix { !$0.isNewline }
            return line.hasPrefix("/") ? String(line) : nil
        }
        guard let tool = answer("MENUVAULTBW") else { throw BWError.failed(S.shellFoundNothing) }
        try await use(tool, nodeFolder: answer("MENUVAULTNODE").map { URL(fileURLWithPath: $0).deletingLastPathComponent().path })
    }

    private static func ask(_ shell: String) throws -> String {
        let process = Process(), output = try unnamedFile()
        process.executableURL = URL(fileURLWithPath: shell)
        process.arguments = ["-l", "-i", "-c", "echo MENUVAULTBW; command -v bw; echo MENUVAULTNODE; command -v node"]
        process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
        process.standardInput = FileHandle.nullDevice
        // A file, because programs started by the shell's startup files may keep a pipe open.
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { throw BWError.failed(S.shellFoundNothing) }
        // Interactive shells ignore SIGTERM.
        let watchdog = DispatchWorkItem { kill(process.processIdentifier, SIGKILL) }
        DispatchQueue.global().asyncAfter(deadline: .now() + 15, execute: watchdog)
        process.waitUntilExit()
        watchdog.cancel()
        try output.seek(toOffset: 0)
        return String(decoding: try output.readToEnd() ?? Data(), as: UTF8.self)
    }

    /// Runs the file without any secret: it must answer like Bitwarden's tool and accept the session the way `sessionLoader` sends it.
    private func verify(_ path: String, _ nodeFolder: String?) async throws {
        // Other programs, such as the Bitwarden desktop app, are not even started.
        let name = URL(fileURLWithPath: path).lastPathComponent
        guard ["bw", "bw.js"].contains(name), !path.contains(".app/"), FileManager.default.isExecutableFile(atPath: path) else {
            throw BWError.failed(S.notBitwardenCLI)
        }
        func answer(_ arguments: [String], nodeOptions: String? = nil) async throws -> Data {
            try await run(arguments, tool: path, timeout: 20, nodeOptions: nodeOptions, nodeFolder: nodeFolder)
        }
        do {
            let version = String(decoding: try await answer(["--version"]), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            let status = try JSONDecoder().decode(VaultStatus.self, from: try await answer(["status"])).status
            guard version.wholeMatch(of: #/\d{4}\.\d+\.\d+/#) != nil, ["unauthenticated", "locked", "unlocked"].contains(status) else {
                throw BWError.failed("")
            }
        } catch BWError.brokenCLI {
            throw BWError.brokenCLI
        } catch {
            throw BWError.failed(S.notBitwardenCLI)
        }
        let probe = Self.loader("process.stdout.write('MENUVAULTREADY');process.exit(0)")
        guard let reply = try? await answer(["--version"], nodeOptions: probe), String(decoding: reply, as: UTF8.self) == "MENUVAULTREADY" else {
            throw BWError.failed(S.unsupportedCLI)
        }
    }

    func version() async throws -> String {
        String(decoding: try await run(["--version"]), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Runs on the same queue, so no other `bw` command starts during an update.
    func upgradeCLI() async throws {
        guard let brew else { throw BWError.failed(S.homebrewMissing) }
        _ = try await run(["upgrade", "bitwarden-cli"], tool: brew, timeout: 15 * 60, survivesQuit: true)
    }

    /// Only possible while logged out.
    func setServer(_ address: String) async throws { _ = try await run(["config", "server", address]) }

    func startLogin(email: String, password: String) throws -> LoginProcess {
        guard let executable else { throw BWError.missingCLI }
        var environment = environment(for: executable, nodeFolder: nil)
        // The questions are answered through standard input.
        environment["BW_NOINTERACTION"] = nil
        return try LoginProcess(executable: executable, environment: environment, email: email, password: password)
    }

    func status() async throws -> VaultStatus {
        try JSONDecoder().decode(VaultStatus.self, from: await run(["status"]))
    }

    /// The password goes through standard input; it never appears in the process list, the environment or on disk.
    func unlock(password: String) async throws -> String {
        // Without this, a sync stuck on a bad connection would block unlocking until its own timeout.
        runningSync.limit(to: syncGrace)
        let output: Data
        do {
            output = try await run(["unlock", "--raw", "--passwordfile", "/dev/stdin"], input: Data((password + "\n").utf8))
        } catch BWError.failed(let text) {
            throw BWError.failed(text.isEmpty ? "" : S.unlockFailed(text))
        }
        let key = String(decoding: output, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw BWError.failed("") }
        return key
    }

    /// An item that cannot be read is left out and counted; it must not keep the rest of the vault closed.
    func items(session: String) async throws -> ItemList {
        struct Entry: Decodable {
            enum Key: CodingKey { case type }
            let item: VaultItem?
            let unreadable: Bool

            init(from decoder: Decoder) throws {
                item = try? VaultItem(from: decoder)
                let type = try? decoder.container(keyedBy: Key.self).decode(Int.self, forKey: .type)
                unreadable = item == nil && [nil, 1, 2, 3].contains(type)
            }
        }
        let entries = try JSONDecoder().decode([Entry].self, from: await run(["list", "items"], session: session))
        return ItemList(items: entries.compactMap(\.item).filter { $0.isLogin || $0.isCard || $0.isNote }, unreadable: entries.filter(\.unreadable).count)
    }

    /// Returns the new item as `bw` saved it; nil if it was saved but the reply could not be read.
    func create(_ item: NewItem, session: String) async throws -> VaultItem? {
        let input = try Data("\(session)\n".utf8) + item.json().base64EncodedData()
        let reply = try await run(["create", "item"], input: input, nodeOptions: Self.createLoader)
        return try? JSONDecoder().decode(VaultItem.self, from: reply)
    }

    /// The whole item as JSON, with the parts the app does not use.
    func item(_ id: String, session: String) async throws -> Data { try await run(["get", "item", id], session: session) }

    /// Saves an edited item. Throws `itemChanged` if the item is no longer the one the form was opened with.
    func save(_ item: NewItem, session: String) async throws -> VaultItem? {
        guard let original = item.original else { return try await create(item, session: session) }
        do {
            // One step, so that locking right after saving cannot revoke the session in between.
            let reply = try await onQueue { [self] in
                let current = try runBlocking(executable, ["get", "item", original.id], session: session)
                guard try JSONDecoder().decode(VaultItem.self, from: current) == original else { throw BWError.itemChanged }
                let input = try Data("\(session)\n".utf8) + item.json(over: current).base64EncodedData()
                return try runBlocking(executable, ["edit", "item", original.id], input: input, nodeOptions: Self.createLoader)
            }
            return try? JSONDecoder().decode(VaultItem.self, from: reply)
        } catch BWError.failed(let text) where ["not found", "cipher you are updating is out of date"].contains(where: text.lowercased().contains) {
            throw BWError.itemChanged
        }
    }

    func sync(session: String) async throws { _ = try await run(["sync"], session: session) }
    func lock() async throws { _ = try await run(["lock"]) }

    /// Processes of the same user can read each other's initial environment (`ps -E`). The session key is therefore
    /// sent through standard input; this small module sets it inside the process as `bw` starts.
    static let sessionLoader = loader("import{readFileSync}from'node:fs';delete process.env.NODE_OPTIONS;process.env.BW_SESSION=readFileSync(0,'utf8')")

    /// Like `sessionLoader`, with the item to save on the second line. It becomes an argument only inside the process, so
    /// it is not in the process list.
    static let createLoader = loader("""
        import{readFileSync}from'node:fs';delete process.env.NODE_OPTIONS;\
        const[session,item]=readFileSync(0,'utf8').split('\\n');process.env.BW_SESSION=session;process.argv.push(item)
        """)

    static func loader(_ script: String) -> String {
        "--import=data:text/javascript," + (cleanChildren + script).addingPercentEncoding(withAllowedCharacters: .alphanumerics)!
    }

    /// `bw` starts a helper of the Bitwarden desktop app if that app is installed. The helper would inherit the secrets in
    /// its initial environment, where other processes can read them. If Node ever changes here, nothing is started at all.
    private static let cleanChildren = """
        import child from'node:child_process';{const start=child.ChildProcess.prototype.spawn;\
        child.ChildProcess.prototype.spawn=function(o){\
        o.envPairs=o.envPairs.filter(pair=>!/^(BW_SESSION|MENUVAULT_LOGIN)=/.test(pair));return start.call(this,o)}};
        """

    private func run(_ arguments: [String], session: String? = nil, input: Data? = nil, tool: String? = nil, timeout: TimeInterval? = nil, survivesQuit: Bool = false,
                     nodeOptions: String? = nil, nodeFolder: String? = nil) async throws -> Data {
        try await onQueue {
            try self.runBlocking(tool ?? self.executable, arguments, session: session, input: input, timeout: timeout, survivesQuit: survivesQuit,
                                 nodeOptions: nodeOptions, nodeFolder: nodeFolder)
        }
    }

    /// Nothing else runs until `work` ends, even if it runs several commands.
    private func onQueue<T>(_ work: @escaping () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { continuation.resume(with: Result(catching: work)) }
        }
    }

    private func environment(for bw: String?, nodeFolder: String?) -> [String: String] {
        var path = ["/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"]
        if let bw {
            // Node is usually next to a `bw` that was installed with npm.
            let folders: [String?] = [URL(fileURLWithPath: bw).deletingLastPathComponent().path, nodeFolder ?? defaults?.string(forKey: Self.nodeKey)]
            path = folders.compactMap { $0 } + path
        }
        return [
            "HOME": NSHomeDirectory(),
            "TMPDIR": NSTemporaryDirectory(),
            "PATH": path.joined(separator: ":"),
            "LANG": "en_US.UTF-8",
            "BW_NOINTERACTION": "true",
        ]
    }

    private func runBlocking(_ executable: String?, _ arguments: [String], session: String? = nil, input: Data? = nil, timeout: TimeInterval? = nil,
                             survivesQuit: Bool = false, nodeOptions: String? = nil, nodeFolder: String? = nil) throws -> Data {
        guard let executable else { throw BWError.missingCLI }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        var environment = environment(for: survivesQuit ? nil : executable, nodeFolder: nodeFolder)
        environment["NODE_OPTIONS"] = session != nil ? Self.sessionLoader : nodeOptions
        let input = session.map { Data($0.utf8) } ?? input
        process.environment = environment

        let output = Pipe(), errors = Pipe(), stdin = Pipe()
        // A pipe breaks when the app quits and would stop Homebrew halfway through an update; a file does not.
        let errorFile = survivesQuit ? try Self.unnamedFile() : nil
        process.standardOutput = survivesQuit ? FileHandle.nullDevice : output
        process.standardError = errorFile ?? errors
        process.standardInput = input == nil ? FileHandle.nullDevice : stdin
        do { try process.run() } catch {
            // If the file is there, what fails to start is the Node that runs it.
            throw FileManager.default.isExecutableFile(atPath: executable) ? BWError.brokenCLI : BWError.missingCLI
        }

        let expired = Flag()
        let stop: @Sendable () -> Void = { expired.set(); process.terminate() }
        let watchdog = DispatchWorkItem(block: stop)
        DispatchQueue.global().asyncAfter(deadline: .now() + (timeout ?? self.timeout), execute: watchdog)
        defer { watchdog.cancel() }
        if arguments == ["sync"] { runningSync.start(stop) }
        if arguments.first == "unlock" { runningSync.unlockStarted() }
        defer { runningSync.end() }

        if let input {
            try? stdin.fileHandleForWriting.write(contentsOf: input)
            try? stdin.fileHandleForWriting.close()
        }
        if let errorFile {
            process.waitUntilExit()
            try? errorFile.seek(toOffset: 0)
            return try Self.result(Data(), errors: (try? errorFile.readToEnd()) ?? Data(), process, expired)
        }
        // Both pipes must be read at the same time; the process blocks if either one fills up.
        let errorBox = Box()
        let group = DispatchGroup()
        DispatchQueue.global().async(group: group) {
            errorBox.data = errors.fileHandleForReading.readDataToEndOfFile()
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        group.wait()
        process.waitUntilExit()

        return try Self.result(data, errors: errorBox.data, process, expired)
    }

    private static func result(_ data: Data, errors: Data, _ process: Process, _ expired: Flag) throws -> Data {
        if expired.isSet { throw BWError.timedOut }
        guard process.terminationStatus == 0 else { throw error(from: String(decoding: errors, as: UTF8.self)) }
        return data
    }

    /// A temporary file that is already deleted; it disappears when the last process using it ends.
    private static func unnamedFile() throws -> FileHandle {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try Data().write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        return try FileHandle(forUpdating: url)
    }

    static func error(from text: String) -> BWError {
        // Locale-aware comparison does not match "I" with "i" on a Turkish system; lowercased() is locale-independent.
        let lower = text.lowercased()
        if lower.contains("password"), ["invalid", "incorrect", "wrong"].contains(where: lower.contains) { return .wrongPassword }
        if lower.contains("env: node:") || lower.contains("library not loaded") { return .brokenCLI }
        // `bw` logs out by itself when the master password was changed on another device.
        if lower.contains("stamp has changed") || lower.contains("you have been logged out") { return .notLoggedIn }
        if lower.contains("not logged in") || lower.contains("no active account") { return .notLoggedIn }
        if lower.contains("vault is locked") { return .sessionExpired }
        if ["enotfound", "eai_again", "econnrefused", "econnreset", "enetunreach", "ehostunreach", "etimedout", "enetdown"].contains(where: lower.contains) {
            return .offline
        }
        // When `bw` crashes, Node prints a stack trace around the actual message.
        let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { line in
            line.contains(where: \.isLetter) && !["Node.js v", "(node:", "(Use `node", "at ", "code:", "errno:", "syscall:", "path:", "type:"].contains(where: line.hasPrefix)
        }
        let crash = lines.first { $0.prefixMatch(of: #/(Uncaught )?\w*Error( \[\w+\])?: /#) != nil }
        return .failed(crash ?? lines.last ?? "")
    }

    /// The sync that is running now, so that a waiting password entry can shorten it.
    private final class RunningSync: @unchecked Sendable {
        private let lock = NSLock()
        private var current: (id: UUID, started: Date, stop: @Sendable () -> Void)?

        /// Set when unlocking is requested while a sync may still be waiting to start.
        private var pendingLimit: TimeInterval?

        func start(_ stop: @escaping @Sendable () -> Void) {
            let seconds = lock.withLock {
                current = (UUID(), Date(), stop)
                return pendingLimit
            }
            if let seconds { limit(to: seconds) }
        }
        func end() { lock.withLock { current = nil } }
        /// Commands run one after another, so a sync that starts later does not delay this unlock.
        func unlockStarted() { lock.withLock { pendingLimit = nil } }

        func limit(to seconds: TimeInterval) {
            let running = lock.withLock {
                pendingLimit = seconds
                return current
            }
            guard let sync = running else { return }
            let left = max(0, seconds - Date().timeIntervalSince(sync.started))
            DispatchQueue.global().asyncAfter(deadline: .now() + left) { [self] in
                lock.withLock { if current?.id == sync.id { sync.stop() } }
            }
        }
    }

    private final class Box: @unchecked Sendable { var data = Data() }
    private final class Flag: @unchecked Sendable {
        private let lock = NSLock()
        private var value = false
        func set() { lock.withLock { value = true } }
        var isSet: Bool { lock.withLock { value } }
    }
}
