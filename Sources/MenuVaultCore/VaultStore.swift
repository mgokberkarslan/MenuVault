import Foundation

@MainActor
final class VaultStore: ObservableObject {
    enum Phase: Equatable { case checking, missingCLI, brokenCLI, needsLogin, locked, unlocking, unlocked }
    enum Field { case username, password, totp, cardholder, cardNumber, cardExpiry, cardCode, custom(VaultItem.CustomField) }
    enum Filter: CaseIterable {
        case all, logins, cards, notes

        var title: String {
            switch self {
            case .all: S.filterAll
            case .logins: S.filterLogins
            case .cards: S.filterCards
            case .notes: S.filterNotes
            }
        }
    }

    @Published private(set) var phase = Phase.checking
    @Published private(set) var items: [VaultItem] = []
    @Published private(set) var syncing = false
    @Published private(set) var verifying = false
    @Published private(set) var notice: String?
    @Published var error: String?
    @Published private(set) var touchIDEnabled: Bool
    /// A `bw` outside Homebrew's folders is being looked for or checked.
    @Published private(set) var findingTool = false
    @Published private(set) var toolError: String?
    /// What the login screen asks for; nil is the email and password form.
    @Published private(set) var loginStep: LoginProcess.Step?
    @Published private(set) var loginBusy = false
    @Published private(set) var loginError: String?
    /// The server set in `bw`; nil is bitwarden.com.
    @Published private(set) var server: String?
    private var login: LoginProcess?
    /// An encrypted session key is stored; the vault can be unlocked with a fingerprint.
    @Published private(set) var touchIDReady: Bool
    /// The item waiting for master password confirmation.
    @Published var pendingItem: VaultItem?
    /// The item that is currently open.
    @Published private(set) var openItem: VaultItem?
    /// The form for a new or an edited item. It stays while the window is closed, because values are often copied from another app;
    /// locking discards it.
    @Published var draft: NewItem? { didSet { touch() } }
    @Published private(set) var draftError: String?
    @Published private(set) var savingDraft = false
    @Published var selectedID: String?
    @Published var query = "" {
        didSet {
            guard query != oldValue else { return }
            touch()
            selectedID = results.first?.id
        }
    }
    @Published var filter = Filter.all {
        didSet {
            guard filter != oldValue else { return }
            touch()
            selectedID = results.first?.id
        }
    }
    static let autoLockChoices = [0, 5, 15, 30, 60, 15 * 60, 60 * 60]
    /// Counted from the moment the panel closes. 0: lock right away.
    @Published var autoLockSeconds: Int { didSet { defaults.set(autoLockSeconds, forKey: "autoLockSeconds"); touch() } }
    @Published var showIcons: Bool { didSet { defaults.set(showIcons, forKey: "showIcons") } }
    @Published var language: AppLanguage {
        didSet {
            defaults.set(language.rawValue, forKey: "language")
            AppLanguage.current = language
            // Do not leave messages written in the previous language on screen.
            notice = nil
            error = nil
            toolError = nil
        }
    }
    /// 0: never clear.
    @Published var clipboardSeconds: Int { didSet { defaults.set(clipboardSeconds, forKey: "clipboardSeconds") } }

    private let client: BWClient
    private let clipboard: SecretClipboard
    private let defaults: UserDefaults
    private let vault: SessionVault
    let icons: SiteIcons
    private var session: String?
    private var sealedItems: SealedItems?
    /// Incremented on lock, so that results of work started earlier are discarded.
    private var generation = 0
    /// Password entries whose session is not settled yet. Each one replaces the previous `bw` session.
    private var pendingUnlocks = 0
    /// A session created by a discarded password entry still has to be revoked.
    private var revokeLater = false
    /// The session of a discarded password entry that finished while Touch ID was unlocking.
    private var renewedSession: String?
    /// Messages set by `checkStatus` and by loading the list; only their owner clears them.
    private var statusMessage: String?
    private var loadMessage: String?
    /// A save that failed after locking; shown again after the next unlock.
    private var unsavedMessage: String?
    /// Changes when the window closes or the question is canceled, so that a confirmation does not outlive it.
    private var confirmation = 0
    private var lastActivity = Date()
    private var panelIsOpen = false
    private var lockTask: Task<Void, Never>?
    private var lastSync = Date.distantPast
    private var noticeTask: Task<Void, Never>?
    private let syncInterval: TimeInterval = 15 * 60

    init(client: BWClient = BWClient(), clipboard: SecretClipboard? = nil, defaults: UserDefaults = .standard,
         vault: SessionVault = TouchIDVault(), icons: SiteIcons? = nil) {
        self.client = client
        self.clipboard = clipboard ?? SecretClipboard()
        self.defaults = defaults
        self.vault = vault
        self.icons = icons ?? SiteIcons()
        let language = defaults.string(forKey: "language").flatMap(AppLanguage.init) ?? .system
        self.language = language
        AppLanguage.current = language
        showIcons = defaults.object(forKey: "showIcons") as? Bool ?? true
        let enabled = defaults.bool(forKey: "touchIDEnabled")
        touchIDEnabled = enabled
        touchIDReady = enabled && vault.hasStored
        // Earlier versions saved minutes. A time that is no longer offered becomes the next shorter one.
        let saved = defaults.object(forKey: "autoLockSeconds") as? Int ?? (defaults.object(forKey: "autoLockMinutes") as? Int).map { $0 * 60 } ?? 15 * 60
        autoLockSeconds = Self.autoLockChoices.last { $0 <= saved } ?? Self.autoLockChoices[0]
        clipboardSeconds = defaults.object(forKey: "clipboardSeconds") as? Int ?? 30
    }

    var results: [VaultItem] {
        let words = VaultItem.fold(query).split(separator: " ").map(String.init)
        return items.filter { item in
            switch filter {
            case .all: break
            case .logins: guard item.isLogin else { return false }
            case .cards: guard item.isCard else { return false }
            case .notes: guard item.isNote else { return false }
            }
            return words.isEmpty || item.matches(words)
        }
    }

    func touch() { lastActivity = Date() }

    /// What to run in Terminal while `bw` is missing or not logged in. Full paths are used because Terminal
    /// does not know a newly installed Homebrew yet.
    var setupStep: (title: String, detail: String, command: String) {
        if phase == .needsLogin { return (S.loginTitle, S.loginDetail, "\(client.executable ?? "bw") login") }
        if phase == .brokenCLI, let brew = client.brew {
            return (S.cliBrokenTitle, S.cliBrokenDetail, "\(brew) reinstall node bitwarden-cli")
        }
        if let brew = client.brew { return (S.cliMissingTitle, S.cliMissingDetail, "\(brew) install bitwarden-cli") }
        return (S.brewMissingTitle, S.brewMissingDetail, Self.brewInstaller)
    }

    /// The official command from https://brew.sh.
    static let brewInstaller = #"/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)""#

    func checkStatus() async {
        guard session == nil, phase != .unlocking, !findingTool, !loginBusy, login == nil else { return }
        if client.executable == nil {
            findingTool = true
            _ = await client.searchOtherFolders()
            findingTool = false
        }
        do {
            let result = try await client.status()
            icons.use(server: result.serverUrl)
            server = result.serverUrl
            let status = result.status
            guard session == nil, phase != .unlocking else { return }
            phase = status == "unauthenticated" ? .needsLogin : .locked
            setMessage(nil, owner: \.statusMessage)
        } catch {
            guard session == nil, phase != .unlocking else { return }
            phase = Self.phase(after: error)
            if phase == .brokenCLI, client.usesSavedTool {
                // The repair command is for Homebrew; look for another `bw` instead.
                client.forgetSavedTool()
                phase = .missingCLI
            }
            setMessage(phase == .locked ? error.localizedDescription : nil, owner: \.statusMessage)
        }
    }

    /// The file chosen by the user; nil asks the user's shell where `bw` is.
    func useTool(_ path: String?) async {
        guard phase == .missingCLI, !findingTool else { return }
        findingTool = true
        toolError = nil
        do {
            if let path { try await client.use(path) } else { try await client.useToolFromShell() }
        } catch {
            toolError = error.localizedDescription
        }
        findingTool = false
        if toolError == nil { await checkStatus() }
    }

    // MARK: Login

    static let servers = (us: "https://vault.bitwarden.com", eu: "https://vault.bitwarden.eu")

    /// The address in the form `bw` expects; nil if it is not usable. `bw` accepts only https.
    static func serverAddress(_ text: String) -> String? {
        var text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.contains("://") { text = "https://" + text }
        while text.hasSuffix("/") { text.removeLast() }
        guard let url = URL(string: text), url.scheme?.lowercased() == "https", let host = url.host(), !host.isEmpty else { return nil }
        return text
    }

    private static func sameServer(_ one: String?, _ other: String?) -> Bool {
        func plain(_ text: String?) -> String { [nil, "", "https://bitwarden.com"].contains(text) ? servers.us : text! }
        return plain(one) == plain(other)
    }

    func logIn(server address: String, email: String, password: String) async {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard phase == .needsLogin, !loginBusy, login == nil, !password.isEmpty else { return }
        guard email.contains("@") else { return loginError = S.loginEmailInvalid }
        guard let address = Self.serverAddress(address) else { return loginError = S.loginServerInvalid }
        loginBusy = true
        loginError = nil
        let started = generation
        do {
            if !Self.sameServer(address, server) {
                try await client.setServer(address == Self.servers.us ? "https://bitwarden.com" : address)
                server = address
                icons.use(server: address)
            }
            guard started == generation else { return loginBusy = false }
            login = try client.startLogin(email: email, password: password)
        } catch {
            loginBusy = false
            loginError = error.localizedDescription
            return
        }
        await continueLogin(started)
    }

    func submitLoginCode(_ code: String) async {
        let code = code.filter { !$0.isWhitespace }
        guard let login, !loginBusy, loginStep == .code || loginStep == .newDeviceCode, !code.isEmpty else { return }
        loginBusy = true
        login.answer(code)
        await continueLogin(generation)
    }

    func chooseLoginMethod(_ index: Int) async {
        guard let login, !loginBusy, case .method(let names) = loginStep, names.indices.contains(index) else { return }
        loginBusy = true
        login.choose(index)
        await continueLogin(generation)
    }

    /// Also called when the screen is locked or the app quits, because `bw` holds the password during login.
    func cancelLogin() {
        guard let login else {
            // The server is still being set; `bw login` must not start after that.
            if loginBusy { generation += 1 }
            return
        }
        generation += 1
        login.cancel()
        self.login = nil
        loginStep = nil
        loginBusy = false
        loginError = nil
    }

    private func continueLogin(_ started: Int) async {
        guard let login else { return }
        do {
            let step = try await login.next()
            guard case .done(let key) = step else {
                guard self.login === login else { return }
                loginStep = step
                loginBusy = false
                return
            }
            // The account is logged in from here on, even if the vault must not be shown any more.
            endLogin()
            phase = .locked
            guard started == generation else { return revokeSession() }
            await openAfterLogin(key)
        } catch {
            guard self.login === login else { return }
            endLogin()
            loginError = error.localizedDescription
        }
    }

    private func endLogin() {
        login = nil
        loginStep = nil
        loginBusy = false
    }

    private func openAfterLogin(_ key: String) async {
        phase = .unlocking
        error = nil
        let started = generation
        do {
            let loaded = try await client.items(session: key)
            guard started == generation else { return revokeSession() }
            session = key
            show(loaded.items)
            phase = .unlocked
            touch()
            // `bw login` has just synced.
            lastSync = Date()
            storeForTouchID(key)
            setMessage(Self.warning(for: loaded), owner: \.loadMessage)
        } catch {
            revokeSession()
            guard started == generation else { return }
            phase = Self.phase(after: error)
            self.error = error.localizedDescription
        }
    }

    private static func phase(after error: Error) -> Phase {
        switch error as? BWError {
        case .notLoggedIn: .needsLogin
        case .missingCLI: .missingCLI
        case .brokenCLI: .brokenCLI
        default: .locked
        }
    }

    /// Replaces the owner's previous message; a message from another source stays on screen.
    private func setMessage(_ text: String?, owner: ReferenceWritableKeyPath<VaultStore, String?>) {
        if let previous = self[keyPath: owner], error == previous { error = nil }
        self[keyPath: owner] = text
        if let text, error == nil { error = text }
    }

    func unlock(password: String) async {
        guard phase == .locked, !password.isEmpty else { return }
        phase = .unlocking
        error = nil
        let started = generation
        do {
            guard let (key, loaded) = try await newSession(password, started, load: client.items) else { return }
            session = key
            show(loaded.items)
            phase = .unlocked
            touch()
            storeForTouchID(key)
            setMessage(Self.warning(for: loaded), owner: \.loadMessage)
            showUnsaved()
        } catch {
            guard started == generation else { return }
            phase = Self.phase(after: error)
            self.error = error.localizedDescription
            return
        }
        await syncAfterUnlock()
    }

    /// Creates a session with the password and loads what is needed with it. Returns nil if the vault was locked meanwhile.
    private func newSession<T>(_ password: String, _ started: Int, load: (String) async throws -> T) async throws -> (String, T)? {
        pendingUnlocks += 1
        var created: String?
        do {
            let key = try await client.unlock(password: password)
            created = key
            if started == generation {
                let value = try await load(key)
                if started == generation {
                    pendingUnlocks -= 1
                    revokeLater = false
                    return (key, value)
                }
            }
            pendingUnlocks -= 1
            discardLateSession(key)
            return nil
        } catch {
            pendingUnlocks -= 1
            if let created { discardLateSession(created) } else if revokeLater, pendingUnlocks == 0 { revokeSession() }
            throw error
        }
    }

    /// Waits for password entries that are about to replace the session.
    private func waitForPendingUnlocks() async {
        while pendingUnlocks > 0 || verifying { try? await Task.sleep(for: .milliseconds(20)) }
    }

    func unlockWithTouchID() async {
        guard phase == .locked, touchIDReady else { return }
        phase = .unlocking
        error = nil
        renewedSession = nil
        defer { renewedSession = nil }
        let started = generation
        do {
            let stored = try await vault.load()
            guard started == generation else { return }
            await waitForPendingUnlocks()
            guard started == generation else { return }
            let key = renewedSession ?? stored
            // If the encrypted list is in memory, `bw` is not needed; after a fresh launch the list comes from it.
            let loaded: ItemList
            if let cached = sealedItems?.open(session: stored) {
                loaded = ItemList(items: cached)
            } else {
                loaded = try await client.items(session: key)
            }
            guard started == generation else { return }
            session = key
            show(loaded.items)
            phase = .unlocked
            touch()
            setMessage(Self.warning(for: loaded), owner: \.loadMessage)
            showUnsaved()
        } catch {
            guard started == generation else { return }
            phase = .locked
            switch error {
            case SessionVaultError.cancelled:
                break
            case SessionVaultError.denied:
                self.error = S.touchIDDenied
            case SessionVaultError.invalid, BWError.sessionExpired:
                forgetTouchID()
                self.error = S.touchIDInvalid
            case BWError.notLoggedIn:
                forgetTouchID()
                phase = .needsLogin
            default:
                phase = Self.phase(after: error)
                self.error = error.localizedDescription
            }
            return
        }
        await syncAfterUnlock()
    }

    func panelOpened() {
        panelIsOpen = true
        lockTask?.cancel()
        touch()
    }

    func panelClosed() {
        panelIsOpen = false
        confirmation += 1
        touch()
        openItem = nil
        // The confirmation ends with the window, but what was typed is kept.
        pendingItem = draft?.original.flatMap { $0.needsReprompt ? $0 : nil }
        error = nil
        toolError = nil
        vault.cancel()
        // A login waiting for a code goes on, because the code is usually looked up in another app.
        if !loginBusy { loginError = nil }
        lockTask?.cancel()
        if autoLockSeconds == 0 {
            // A login that ends after closing must not leave the vault open.
            if loginBusy { generation += 1 }
            return lock()
        }
        // The timer alone would be up to 5 seconds late.
        lockTask = Task { [weak self, autoLockSeconds] in
            try? await Task.sleep(for: .seconds(autoLockSeconds))
            if !Task.isCancelled { self?.tick() }
        }
    }

    /// With a short auto-lock time, syncing on every unlock would delay the next one; sync only when it is due.
    private func syncAfterUnlock() async {
        if autoLockSeconds > 60 || Date().timeIntervalSince(lastSync) >= syncInterval { await sync() }
    }

    var touchIDAvailable: Bool { vault.isAvailable }

    func setTouchID(_ enabled: Bool) {
        touchIDEnabled = enabled
        defaults.set(enabled, forKey: "touchIDEnabled")
        if enabled {
            if let session { storeForTouchID(session) }
        } else {
            vault.cancel()
            forgetTouchID()
            // The session stored while locked is revoked together with the access it gives.
            if session == nil { Task { try? await client.lock() } }
        }
    }

    private func storeForTouchID(_ key: String) {
        guard touchIDEnabled else { return }
        do {
            try vault.save(key)
            touchIDReady = true
        } catch {
            forgetTouchID()
            self.error = S.touchIDSetupFailed
        }
    }

    private func forgetTouchID() {
        vault.clear()
        touchIDReady = false
        sealedItems = nil
    }

    /// A password entry that finishes during locking has created a new session. The old Touch ID data no longer
    /// works, so it is renewed; if Touch ID is not in use, the session is revoked.
    private func discardLateSession(_ key: String) {
        if touchIDReady {
            if phase == .unlocking { renewedSession = key }
            storeForTouchID(key)
        } else if pendingUnlocks > 0 {
            // `bw lock` now would also revoke the session of the newer entry, which replaces this one if it succeeds.
            revokeLater = true
        } else {
            revokeSession()
        }
    }

    private func revokeSession() {
        revokeLater = false
        Task { try? await client.lock() }
    }

    /// Runs a command with the current session. If a password entry replaced the session in the meantime, it is
    /// repeated with the new one; only a session that is still current counts as expired.
    private func withSession<T>(_ started: Int, _ command: (String) async throws -> T) async throws -> T {
        while true {
            guard started == generation, let key = session else { throw CancellationError() }
            do {
                return try await command(key)
            } catch BWError.sessionExpired {
                await waitForPendingUnlocks()
                guard started == generation else { throw CancellationError() }
                if session == key { throw BWError.sessionExpired }
            }
        }
    }

    private static func warning(for list: ItemList) -> String? {
        list.unreadable > 0 ? S.itemsUnreadable(list.unreadable) : nil
    }

    func sync() async {
        guard session != nil, !syncing else { return }
        syncing = true
        let previousSync = lastSync
        lastSync = Date()
        defer { syncing = false }
        let started = generation
        do {
            try await withSession(started, client.sync)
            let loaded = try await withSession(started, client.items)
            guard started == generation else {
                lastSync = previousSync
                return
            }
            show(loaded.items)
            setMessage(Self.warning(for: loaded), owner: \.loadMessage)
        } catch {
            guard started == generation else {
                lastSync = previousSync
                return
            }
            if !sessionEnded(error) {
                setMessage(S.syncFailed(error.localizedDescription), owner: \.loadMessage)
            }
        }
    }

    /// The session was revoked elsewhere; the list in memory must not be shown either.
    private func sessionEnded(_ error: Error) -> Bool {
        guard let failure = error as? BWError, failure == .sessionExpired || failure == .notLoggedIn else { return false }
        forgetTouchID()
        lock()
        phase = Self.phase(after: failure)
        self.error = failure.localizedDescription
        return true
    }

    // MARK: New and edited items

    func startDraft() {
        guard phase == .unlocked, draft == nil else { return }
        openItem = nil
        pendingItem = nil
        error = nil
        draftError = nil
        draft = NewItem(kind: filter == .cards ? .card : filter == .notes ? .note : .login)
    }

    /// Only for the open item, so the master password was already confirmed if the item asks for it.
    func startEditing() {
        guard phase == .unlocked, draft == nil, let item = openItem else { return }
        openItem = nil
        error = nil
        draftError = nil
        draft = NewItem(item)
    }

    func discardDraft() {
        guard !savingDraft else { return }
        let edited = draft?.original
        draft = nil
        draftError = nil
        openItem = items.first { $0.id == edited?.id }
    }

    /// Closes the master password question; a form waiting behind it is discarded too.
    func cancelPending() {
        confirmation += 1
        pendingItem = nil
        error = nil
        guard draft?.original != nil, !savingDraft else { return }
        draft = nil
        draftError = nil
    }

    /// Goes on in the background if the window closes or the vault locks meanwhile.
    func saveDraft() async {
        guard let item = draft, !savingDraft, session != nil else { return }
        guard item.isChanged else { return discardDraft() }
        draftError = item.problem
        guard draftError == nil else { return }
        savingDraft = true
        let started = generation, shown = confirmation
        do {
            let saved = try await withSession(started) { try await client.save(item, session: $0) }
            guard started == generation else {
                // Locked meanwhile; the list kept for Touch ID does not have the change yet.
                lastSync = .distantPast
                // Touch ID may already have opened that list.
                if phase == .unlocked { await sync() }
                return
            }
            savingDraft = false
            draft = nil
            if item.original == nil {
                query = ""
                filter = .all
            }
            announce(item.original == nil ? S.itemCreated : S.itemSaved)
            guard let saved else { return await sync() }
            show(items.filter { $0.id != saved.id } + [saved])
            selectedID = saved.id
            // If the window was closed meanwhile, it opens with the list, and the item may ask for the master password again.
            if shown == confirmation { openItem = saved } else { pendingItem = nil }
        } catch {
            guard started == generation else {
                let message = error as? BWError == .timedOut ? S.itemMaybeSaved : S.itemNotSaved
                self.error = message
                if phase != .unlocked { unsavedMessage = message }
                return
            }
            savingDraft = false
            if sessionEnded(error) { return }
            // The list then shows the item as it is now.
            if error as? BWError == .itemChanged { Task { await sync() } }
            draftError = error as? BWError == .timedOut ? S.itemMaybeSaved : error.localizedDescription
        }
    }

    private func showUnsaved() {
        guard let message = unsavedMessage else { return }
        unsavedMessage = nil
        error = message
    }

    func lock() {
        guard phase == .unlocked || phase == .unlocking else { return }
        generation += 1
        if !touchIDReady {
            sealedItems = nil
        } else if let session {
            sealedItems = SealedItems(items, session: session)
        }
        session = nil
        items = []
        query = ""
        filter = .all
        selectedID = nil
        pendingItem = nil
        openItem = nil
        draft = nil
        draftError = nil
        savingDraft = false
        verifying = false
        error = nil
        notice = nil
        phase = .locked
        vault.cancel()
        // `bw lock` revokes the session key; the key must stay valid for unlocking with Touch ID.
        if !touchIDReady { Task { try? await client.lock() } }
    }

    /// Called by the timer.
    func tick(now: Date = Date()) {
        guard phase == .unlocked else { return }
        // A short time must not lock the vault while an item is being read, but a panel left open still locks after 5 minutes.
        let limit = panelIsOpen ? max(autoLockSeconds, 5 * 60) : autoLockSeconds
        if now.timeIntervalSince(lastActivity) >= Double(limit) {
            lock()
        } else if now.timeIntervalSince(lastSync) >= syncInterval {
            Task { await sync() }
        }
    }

    func moveSelection(_ step: Int) {
        let list = results
        guard !list.isEmpty else { return }
        touch()
        let current = list.firstIndex { $0.id == selectedID } ?? (step > 0 ? -1 : list.count)
        selectedID = list[min(max(current + step, 0), list.count - 1)].id
    }

    func openSelected() {
        if let item = results.first(where: { $0.id == selectedID }) { open(item) }
    }

    /// Opens the item. If "master password re-prompt" is on, the password is requested first;
    /// the confirmation is valid until the item is closed.
    func open(_ item: VaultItem) {
        touch()
        selectedID = item.id
        error = nil
        if item.needsReprompt { pendingItem = item } else { openItem = item }
    }

    func closeItem() {
        touch()
        openItem = nil
    }

    func copy(_ field: Field, of item: VaultItem) {
        touch()
        guard !item.needsReprompt || openItem?.id == item.id else { return }
        performCopy(field, of: item)
    }

    /// For items with "master password re-prompt" turned on in Bitwarden.
    func confirmPending(password: String) async {
        guard let pending = pendingItem, !verifying, !password.isEmpty else { return }
        verifying = true
        error = nil
        let started = generation, asked = confirmation
        do {
            guard let (key, _) = try await newSession(password, started, load: { _ in }) else { return }
            session = key
            verifying = false
            storeForTouchID(key)
            guard asked == confirmation, pendingItem != nil else { return }
            pendingItem = nil
            if draft == nil { openItem = items.first { $0.id == pending.id } ?? pending }
        } catch {
            guard started == generation else { return }
            verifying = false
            if asked == confirmation { self.error = error.localizedDescription }
        }
    }

    /// Text selected by hand in the item view.
    func copySelection(_ text: String, secret: Bool) {
        touch()
        if secret {
            clipboard.copySecret(text, clearAfter: clipboardSeconds > 0 ? TimeInterval(clipboardSeconds) : nil)
            announce(S.selectionCopied + (clipboardSeconds > 0 ? S.clearsIn(clipboardSeconds) : ""))
        } else {
            clipboard.copyPlain(text)
            announce(S.selectionCopied)
        }
    }

    func clearClipboard() { clipboard.clearIfOwned() }

    private func performCopy(_ field: Field, of item: VaultItem) {
        let seconds = clipboardSeconds > 0 ? TimeInterval(clipboardSeconds) : nil
        let suffix = clipboardSeconds > 0 ? S.clearsIn(clipboardSeconds) : ""
        switch field {
        case .username:
            guard !item.username.isEmpty else { return announce(S.noUsername) }
            clipboard.copyPlain(item.username)
            announce(S.usernameCopied)
        case .password:
            guard item.hasPassword, let password = item.login?.password else { return announce(S.noPassword) }
            clipboard.copySecret(password, clearAfter: seconds)
            announce(S.passwordCopied + suffix)
        case .totp:
            guard let totp = item.login?.totp.flatMap(TOTP.init) else { return announce(S.totpUnreadable) }
            clipboard.copySecret(totp.code(), clearAfter: seconds)
            announce(S.totpCopied + suffix)
        case .cardholder:
            guard let name = item.card?.cardholderName, !name.isEmpty else { return }
            clipboard.copyPlain(name)
            announce(S.fieldCopied(S.cardholder))
        case .custom(let custom):
            guard let value = custom.value, !value.isEmpty else { return }
            if custom.isHidden {
                clipboard.copySecret(value, clearAfter: seconds)
                announce(S.fieldCopied(custom.title) + suffix)
            } else {
                clipboard.copyPlain(value)
                announce(S.fieldCopied(custom.title))
            }
        case .cardNumber:
            guard let digits = item.card?.digits, !digits.isEmpty else { return announce(S.noCardNumber) }
            clipboard.copySecret(digits, clearAfter: seconds)
            announce(S.cardNumberCopied + suffix)
        case .cardExpiry:
            guard let expiry = item.card?.expiry else { return announce(S.noCardExpiry) }
            clipboard.copyPlain(expiry)
            announce(S.cardExpiryCopied)
        case .cardCode:
            guard let code = item.card?.code, !code.isEmpty else { return announce(S.noCardCode) }
            clipboard.copySecret(code, clearAfter: seconds)
            announce(S.cardCodeCopied + suffix)
        }
    }

    private func announce(_ text: String) {
        notice = text
        noticeTask?.cancel()
        noticeTask = Task {
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { notice = nil }
        }
    }

    private func show(_ loaded: [VaultItem]) {
        items = loaded.sorted {
            if ($0.favorite ?? false) != ($1.favorite ?? false) { return $0.favorite ?? false }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
        if let open = openItem { openItem = items.first { $0.id == open.id } }
        if !results.contains(where: { $0.id == selectedID }) { selectedID = results.first?.id }
    }
}
