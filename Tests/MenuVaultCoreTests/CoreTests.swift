import AppKit
import SwiftUI
import XCTest
@testable import MenuVaultCore

/// Kept in a temporary folder; named settings would pile up in the user's Preferences folder.
private func testDefaults() -> UserDefaults {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MenuVaultTests/\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return UserDefaults(suiteName: folder.appendingPathComponent("settings").path)!
}

final class TOTPTests: XCTestCase {
    func testRFC6238Vectors() {
        let cases: [(TOTP.Algorithm, String, [(TimeInterval, String)])] = [
            (.sha1, "12345678901234567890", [(59, "94287082"), (1111111109, "07081804"), (20000000000, "65353130")]),
            (.sha256, "12345678901234567890123456789012", [(59, "46119246"), (1111111109, "68084774")]),
            (.sha512, "1234567890123456789012345678901234567890123456789012345678901234", [(59, "90693936"), (1111111109, "25091201")]),
        ]
        for (algorithm, secret, vectors) in cases {
            let totp = TOTP(secret: Data(secret.utf8), digits: 8, algorithm: algorithm)
            for (time, code) in vectors { XCTAssertEqual(totp.code(at: Date(timeIntervalSince1970: time)), code) }
        }
    }

    func testFormats() {
        XCTAssertEqual(TOTP("gezd gnbv gy3t qojq gezd gnbv gy3t qojq")?.code(at: Date(timeIntervalSince1970: 59)), "287082")
        let uri = TOTP("otpauth://totp/A:b?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&digits=8&period=60&algorithm=SHA1")
        XCTAssertEqual(uri?.digits, 8)
        XCTAssertEqual(uri?.period, 60)
        XCTAssertEqual(uri?.code(at: Date(timeIntervalSince1970: 119)), "94287082")
        XCTAssertEqual(TOTP("steam://GEZDGNBVGY3TQOJQ")?.code().count, 5)
        XCTAssertNil(TOTP("invalid!"))
        XCTAssertNil(TOTP(""))
    }
}

@MainActor
final class StoreTests: XCTestCase {
    private var pasteboard: NSPasteboard!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        pasteboard = NSPasteboard.withUniqueName()
        defaults = testDefaults()
        defaults.set("tr", forKey: "language") // Text checks must not depend on the language of the Mac running the tests.
    }

    override func tearDown() async throws { pasteboard.releaseGlobally() }

    nonisolated private static let sampleIcon: Data = {
        let image = NSImage(systemSymbolName: "globe", accessibilityDescription: nil)!
        return image.tiffRepresentation!
    }()

    private func makeStore(vault: SessionVault = FakeVault()) -> VaultStore {
        let path = Bundle.module.url(forResource: "Fixtures/fake-bw", withExtension: nil)!.path
        return VaultStore(client: BWClient(executable: path), clipboard: SecretClipboard(pasteboard: pasteboard), defaults: defaults, vault: vault,
                          icons: ProcessInfo.processInfo.environment["LIVE_CHECK"] != nil ? SiteIcons() : SiteIcons { _ in (Self.sampleIcon, 200) })
    }

    private func unlockedStore() async -> VaultStore {
        let store = makeStore()
        await store.checkStatus()
        await store.unlock(password: "test-password")
        XCTAssertEqual(store.phase, .unlocked)
        return store
    }

    func testWrongPassword() async {
        let store = makeStore()
        await store.checkStatus()
        await store.unlock(password: "wrong")
        XCTAssertEqual(store.phase, .locked)
        XCTAssertEqual(store.error, "Ana parola yanlış.")
    }

    func testSessionIsNotVisibleToOtherProcesses() async throws {
        guard ["/opt/homebrew/bin/node", "/usr/local/bin/node"].contains(where: FileManager.default.isExecutableFile) else { throw XCTSkip("node not found") }
        let path = Bundle.module.url(forResource: "Fixtures/node-bw", withExtension: nil)!.path
        let list = try await BWClient(executable: path).items(session: "SECRET-KEY/+==")
        XCTAssertEqual(list.items.first?.id, "SECRET-KEY/+==")
        XCTAssertEqual(list.items.first?.name, "hidden")
    }

    /// The helper of the desktop app is started by `bw` and would inherit the master password.
    func testPasswordIsNotPassedToOtherPrograms() async throws {
        guard let node = ["/opt/homebrew/bin/node", "/usr/local/bin/node"].first(where: FileManager.default.isExecutableFile) else { throw XCTSkip("node not found") }
        let path = Bundle.module.url(forResource: "Fixtures/node-login", withExtension: nil)!.path
        let environment = ["PATH": URL(fileURLWithPath: node).deletingLastPathComponent().path + ":/usr/bin:/bin"]
        let step = try await LoginProcess(executable: path, environment: environment, email: "a@x.com", password: "SECRET-PASSWORD").next()
        XCTAssertEqual(step, .done("login a@x.com read=true children=clean,clean,clean"))
    }

    func testErrorMapping() {
        XCTAssertEqual(BWClient.error(from: "INVALID master password."), .wrongPassword)
        XCTAssertEqual(BWClient.error(from: "You are not logged in."), .notLoggedIn)
        XCTAssertEqual(BWClient.error(from: "warning\nAnother error\n"), .failed("Another error"))
        let crash = "node:fs:1\n  throw err;\n  ^\n\nError: EACCES: permission denied\n    at mkdir (node:fs:1)\n  code: 'EACCES'\n}\n\nNode.js v26.15.0\n"
        XCTAssertEqual(BWClient.error(from: crash), .failed("Error: EACCES: permission denied"))
        XCTAssertEqual(BWClient.error(from: "}\n\nNode.js v26.15.0\n"), .failed(""))
        XCTAssertEqual(BWClient.error(from: "Syncing failed: Stamp has changed"), .notLoggedIn)
        XCTAssertEqual(BWClient.error(from: "Syncing failed: request to https://api.bitwarden.com failed, reason: getaddrinfo ENOTFOUND api.bitwarden.com"), .offline)
        XCTAssertEqual(BWClient.error(from: "FetchError: ENOTFOUND\nInvalid master password."), .wrongPassword)
        XCTAssertEqual(BWClient.error(from: "env: node: No such file or directory"), .brokenCLI)
    }

    func testListAndSearch() async {
        let store = await unlockedStore()
        XCTAssertNil(store.error)
        XCTAssertEqual(store.items.map(\.name), ["Işık Bankası", "Apple", "Demo Card", "Empty Card", "GitHub", "Secure note"])
        for (query, name) in [("isik", "Işık Bankası"), ("IŞIK", "Işık Bankası"), ("github.com demo", "GitHub")] {
            store.query = query
            XCTAssertEqual(store.results.map(\.name), [name], query)
        }
    }

    func testSystemLanguage() {
        for (preferred, expected) in [(["tr-TR"], AppLanguage.turkish), (["en-US", "tr-TR"], .english), (["de-AT"], .german), (["fr-CA"], .french), (["es-419"], .spanish),
                                      (["ru-RU"], .english), (["ru-RU", "tr-TR"], .english), ([], .english)] {
            XCTAssertEqual(AppLanguage.system.resolved(preferred: preferred), expected, "\(preferred)")
        }
        for language in AppLanguage.allCases where language != .system {
            XCTAssertEqual(language.resolved(preferred: ["ru-RU"]), language)
        }
    }

    func testLanguageSetting() async throws {
        let store = await unlockedStore()
        let github = try XCTUnwrap(store.items.first { $0.name == "GitHub" })
        store.copy(.username, of: github)
        XCTAssertEqual(store.notice, "Kullanıcı adı kopyalandı")
        store.language = .english
        XCTAssertNil(store.notice)
        store.copy(.username, of: github)
        XCTAssertEqual(store.notice, "Username copied")
        XCTAssertEqual(VaultStore.Filter.logins.title, "Logins")
        XCTAssertEqual(BWError.wrongPassword.localizedDescription, "Wrong master password.")
        XCTAssertEqual(makeStore().language, .english)
        for (language, text) in [(AppLanguage.german, "Passwort"), (.french, "Mot de passe"), (.spanish, "Contraseña")] {
            store.language = language
            XCTAssertEqual(S.password, text)
            XCTAssertTrue(S.passwordRequired("GitHub").contains("GitHub"))
        }
        store.language = .turkish
        XCTAssertEqual(BWError.wrongPassword.localizedDescription, "Ana parola yanlış.")
        defaults.removeObject(forKey: "language")
        XCTAssertEqual(makeStore().language, .system)
    }

    func testFilter() async {
        let store = await unlockedStore()
        store.filter = .cards
        XCTAssertEqual(store.results.map(\.name), ["Demo Card", "Empty Card"])
        XCTAssertEqual(store.selectedID, "5")
        store.query = "visa 1111"
        XCTAssertEqual(store.results.map(\.name), ["Demo Card"])
        store.query = "github"
        XCTAssertTrue(store.results.isEmpty)
        store.filter = .logins
        XCTAssertEqual(store.results.map(\.name), ["GitHub"])
        store.query = ""
        XCTAssertEqual(store.results.count, 3)
        store.lock()
        XCTAssertEqual(store.filter, .all)
    }

    func testCopyCard() async throws {
        let store = await unlockedStore()
        let card = try XCTUnwrap(store.items.first { $0.id == "5" })
        XCTAssertEqual(card.subtitle, "Visa · •••• 1111")
        store.copy(.cardNumber, of: card)
        XCTAssertEqual(pasteboard.string(forType: .string), "4111111111111111")
        store.copy(.cardExpiry, of: card)
        XCTAssertEqual(pasteboard.string(forType: .string), "03/30")
        store.copy(.cardCode, of: card)
        XCTAssertEqual(pasteboard.string(forType: .string), "123")

        let protected = try XCTUnwrap(store.items.first { $0.id == "6" })
        XCTAssertEqual(protected.subtitle, "•••• 4444")
        pasteboard.clearContents()
        store.copy(.cardNumber, of: protected)
        XCTAssertNil(pasteboard.string(forType: .string))
        store.open(protected)
        await store.confirmPending(password: "test-password")
        store.copy(.cardNumber, of: protected)
        XCTAssertEqual(pasteboard.string(forType: .string), "5555555555554444")
    }

    func testCopyAndClear() async throws {
        let store = await unlockedStore()
        let github = try XCTUnwrap(store.items.first { $0.name == "GitHub" })
        store.copy(.username, of: github)
        XCTAssertEqual(pasteboard.string(forType: .string), "demo@example.com")
        store.copy(.totp, of: github)
        XCTAssertEqual(pasteboard.string(forType: .string)?.count, 6)
        store.clipboardSeconds = 1
        store.copy(.password, of: github)
        XCTAssertEqual(pasteboard.string(forType: .string), "gh-password")
        try await Task.sleep(for: .seconds(1.5))
        XCTAssertNil(pasteboard.string(forType: .string))
    }

    func testOpenItem() async throws {
        let store = await unlockedStore()
        XCTAssertTrue(store.items.filter(\.isLogin).allSatisfy(\.subtitle.isEmpty))
        XCTAssertEqual(store.items.filter(\.hasNotes).map(\.id), ["2", "1", "3"])
        store.query = "github"
        store.openSelected()
        XCTAssertEqual(store.openItem?.id, "1")
        XCTAssertNil(pasteboard.string(forType: .string), "opening must not copy")
        let github = try XCTUnwrap(store.openItem)
        XCTAssertEqual(github.notes, "Recovery codes:\n1111-aaaa\n2222-bbbb")
        await store.sync()
        XCTAssertEqual(store.openItem?.id, "1")
        store.closeItem()
        XCTAssertNil(store.openItem)
        store.open(github)
        store.panelClosed()
        XCTAssertNil(store.openItem)
        store.open(github)
        store.lock()
        XCTAssertNil(store.openItem)
    }

    func testWebURL() {
        for (uri, url) in [("https://github.com/login", "https://github.com/login"), ("example.com/a", "https://example.com/a"),
                           ("192.168.1.1", "http://192.168.1.1"), ("http://nas.local:5000", "http://nas.local:5000")] {
            XCTAssertEqual(VaultItem.webURL(uri)?.absoluteString, url, uri)
        }
        for uri in ["androidapp://com.example.app", "file:///etc/passwd", "javascript:alert(1)", "ssh://example.com", ""] {
            XCTAssertNil(VaultItem.webURL(uri), uri)
        }
    }

    func testIconHosts() {
        for (uri, host) in [("https://GitHub.com/login", "github.com"), ("www.example.co.uk:8443/a", "www.example.co.uk"), ("example.com", "example.com")] {
            XCTAssertEqual(SiteIcons.host(from: uri), host, uri)
        }
        for uri in ["http://192.168.1.1", "http://localhost:3000", "https://nas.local", "androidapp://com.example.app", "http://[::1]/", "router", ""] {
            XCTAssertNil(SiteIcons.host(from: uri), uri)
        }
        XCTAssertEqual(SiteIcons.base(for: nil).absoluteString, "https://icons.bitwarden.net")
        XCTAssertEqual(SiteIcons.base(for: "https://vault.bitwarden.eu").absoluteString, "https://icons.bitwarden.eu")
        XCTAssertEqual(SiteIcons.base(for: "https://vault.example.com").absoluteString, "https://vault.example.com/icons")
    }

    func testIconCaching() async {
        final class Counter: @unchecked Sendable { let lock = NSLock(); var urls: [String] = []
            func add(_ url: URL) -> Int { lock.withLock { urls.append(url.absoluteString); return urls.count } } }
        let counter = Counter()
        let icons = SiteIcons { url in
            if counter.add(url) == 1 { throw URLError(.notConnectedToInternet) }
            return url.path().contains("missing") ? (Data(), 404) : (Self.sampleIcon, 200)
        }
        let first = await icons.image(for: "example.com"), second = await icons.image(for: "example.com"), third = await icons.image(for: "example.com")
        XCTAssertNil(first)
        XCTAssertNotNil(second)
        XCTAssertNotNil(third)
        let missing = await icons.image(for: "missing.com"), again = await icons.image(for: "missing.com")
        XCTAssertNil(missing)
        XCTAssertNil(again)
        XCTAssertEqual(counter.urls, ["example.com", "example.com", "missing.com"].map { "https://icons.bitwarden.net/\($0)/icon.png" })
    }

    func testNeverClear() async throws {
        let store = await unlockedStore()
        let github = try XCTUnwrap(store.items.first { $0.name == "GitHub" })
        store.clipboardSeconds = 1
        store.copy(.password, of: github)
        store.clipboardSeconds = 0
        store.copy(.password, of: github)
        XCTAssertEqual(store.notice, "Parola kopyalandı")
        try await Task.sleep(for: .seconds(1.5))
        store.clearClipboard()
        XCTAssertEqual(pasteboard.string(forType: .string), "gh-password")
        XCTAssertTrue(pasteboard.types?.contains(.init("org.nspasteboard.ConcealedType")) ?? false)
        XCTAssertEqual(makeStore().clipboardSeconds, 0)
    }

    func testClipboardKeepsNewerContent() async throws {
        let clipboard = SecretClipboard(pasteboard: pasteboard)
        clipboard.copySecret("secret", clearAfter: 60)
        pasteboard.clearContents()
        pasteboard.setString("other", forType: .string)
        clipboard.clearIfOwned()
        XCTAssertEqual(pasteboard.string(forType: .string), "other")
    }

    func testReprompt() async throws {
        let store = await unlockedStore()
        let bank = try XCTUnwrap(store.items.first { $0.id == "2" })
        store.open(bank)
        XCTAssertNotNil(store.pendingItem)
        XCTAssertNil(store.openItem)
        for field in [VaultStore.Field.username, .password] { store.copy(field, of: bank) }
        XCTAssertNil(pasteboard.string(forType: .string))
        await store.confirmPending(password: "wrong")
        XCTAssertNil(store.openItem)
        await store.confirmPending(password: "test-password")
        XCTAssertNil(store.pendingItem)
        XCTAssertEqual(store.openItem?.id, "2")
        store.copy(.password, of: bank)
        XCTAssertEqual(pasteboard.string(forType: .string), "bank-password")
        store.closeItem()
        pasteboard.clearContents()
        store.copy(.password, of: bank)
        XCTAssertNil(pasteboard.string(forType: .string))
        store.open(bank)
        XCTAssertNotNil(store.pendingItem)
    }

    func testAutoLock() async {
        let store = await unlockedStore()
        store.tick(now: Date().addingTimeInterval(14 * 60))
        XCTAssertEqual(store.phase, .unlocked)
        store.tick(now: Date().addingTimeInterval(16 * 60))
        XCTAssertEqual(store.phase, .locked)
        XCTAssertTrue(store.items.isEmpty)
    }

    func testAutoLockChoices() async throws {
        XCTAssertEqual(makeStore().autoLockSeconds, 15 * 60)
        // Choices of earlier versions, in minutes.
        for (minutes, seconds) in [(0, 0), (5, 60), (15, 900), (60, 3600), (240, 3600)] {
            defaults.set(minutes, forKey: "autoLockMinutes")
            XCTAssertEqual(makeStore().autoLockSeconds, seconds)
        }
        for choice in VaultStore.autoLockChoices {
            let store = await unlockedStore()
            store.autoLockSeconds = choice
            XCTAssertEqual(makeStore().autoLockSeconds, choice)
            store.panelOpened()
            store.tick(now: Date().addingTimeInterval(Double(max(choice, 300) - 1)))
            XCTAssertEqual(store.phase, .unlocked, "an open panel stays unlocked for at least 5 minutes")
            store.panelClosed()
            if choice > 0 {
                store.tick(now: Date().addingTimeInterval(Double(choice) - 1))
                XCTAssertEqual(store.phase, .unlocked)
                store.tick(now: Date().addingTimeInterval(Double(choice)))
            }
            XCTAssertEqual(store.phase, .locked)
        }
    }

    /// The screen lock notification locks the vault right away, even in the background (while notifications are suspended).
    func testLockWhenScreenLocks() async throws {
        XCTAssertEqual(ScreenLockWatcher.screenIsLocked.rawValue, "com.apple.screenIsLocked")
        let store = await unlockedStore()
        // The real name is not used; it would also lock other running apps.
        let name = Notification.Name("io.github.mgokberkarslan.menuvault.test.\(UUID().uuidString)")
        let watcher = ScreenLockWatcher(name: name) { store.lock() }
        let center = DistributedNotificationCenter.default()
        let suspended = center.suspended
        center.suspended = true
        defer { center.suspended = suspended }
        center.postNotificationName(name, object: nil, userInfo: nil, deliverImmediately: false)
        for _ in 0..<40 where store.phase != .locked { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertEqual(store.phase, .locked)
        XCTAssertTrue(store.items.isEmpty)
        withExtendedLifetime(watcher) {}
    }

    func testLockWhenPanelCloses() async throws {
        let store = await unlockedStore()
        store.panelClosed()
        XCTAssertEqual(store.phase, .unlocked)
        store.autoLockSeconds = 5
        let github = try XCTUnwrap(store.items.first { $0.name == "GitHub" })
        store.copy(.password, of: github)
        // Reopening in time cancels the lock.
        store.panelOpened()
        store.panelClosed()
        try await Task.sleep(for: .seconds(2))
        store.panelOpened()
        try await Task.sleep(for: .seconds(4))
        XCTAssertEqual(store.phase, .unlocked)
        store.panelClosed()
        try await Task.sleep(for: .seconds(4.5))
        XCTAssertEqual(store.phase, .unlocked)
        try await Task.sleep(for: .seconds(0.8))
        XCTAssertEqual(store.phase, .locked)
        XCTAssertTrue(store.items.isEmpty)
        XCTAssertEqual(pasteboard.string(forType: .string), "gh-password")

        await store.unlock(password: "test-password")
        store.panelOpened()
        store.tick(now: Date().addingTimeInterval(4 * 60))
        XCTAssertEqual(store.phase, .unlocked)
        store.tick(now: Date().addingTimeInterval(6 * 60))
        XCTAssertEqual(store.phase, .locked)
    }

    func testPanelClosedDuringPasswordUnlockKeepsTouchID() async {
        let vault = FakeVault()
        let store = makeStore(vault: vault)
        store.setTouchID(true)
        await store.checkStatus()
        await store.unlock(password: "test-password")
        store.lock()
        vault.stored = "OLD-SESSION"
        let task = Task { await store.unlock(password: "test-password") }
        while store.phase != .unlocking { await Task.yield() }
        store.panelClosed()
        store.lock()
        await task.value
        XCTAssertEqual(store.phase, .locked)
        XCTAssertEqual(vault.stored, "FAKE-SESSION")
        XCTAssertTrue(store.touchIDReady)
    }

    func testLockDuringUnlockDiscardsResult() async {
        let store = makeStore()
        await store.checkStatus()
        let task = Task { await store.unlock(password: "test-password") }
        while store.phase != .unlocking { await Task.yield() }
        store.lock()
        await task.value
        XCTAssertEqual(store.phase, .locked)
        XCTAssertTrue(store.items.isEmpty)
    }

    func testMissingCLIAndTimeout() async {
        let store = VaultStore(client: BWClient(executable: nil), defaults: defaults, vault: FakeVault())
        await store.checkStatus()
        XCTAssertEqual(store.phase, .missingCLI)
        let slow = Bundle.module.url(forResource: "Fixtures/slow-bw", withExtension: nil)!.path
        do {
            _ = try await BWClient(executable: slow, timeout: 0.3).status()
            XCTFail("expected a timeout")
        } catch { XCTAssertEqual(error as? BWError, .timedOut) }
    }

    /// Homebrew, then `bw`, get installed while the app is running; "Check Again" must find them.
    func testFindsToolsInstalledLater() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let bw = folder.appendingPathComponent("fake-bw").path, brew = folder.appendingPathComponent("fake-brew").path
        func find(_ path: String) -> String? { FileManager.default.isExecutableFile(atPath: path) ? path : nil }
        func install(_ name: String) throws {
            try FileManager.default.copyItem(at: Bundle.module.url(forResource: "Fixtures/\(name)", withExtension: nil)!, to: folder.appendingPathComponent(name))
        }
        let store = VaultStore(client: BWClient(executable: find(bw), brew: find(brew)), defaults: defaults, vault: FakeVault())
        await store.checkStatus()
        XCTAssertEqual(store.phase, .missingCLI)
        XCTAssertEqual(store.setupStep.command, VaultStore.brewInstaller)
        try install("fake-brew")
        await store.checkStatus()
        XCTAssertEqual(store.phase, .missingCLI)
        XCTAssertEqual(store.setupStep.command, "\(brew) install bitwarden-cli")
        try "#!/bin/bash\necho '{\"status\":\"unauthenticated\"}'\n".write(toFile: bw, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bw)
        await store.checkStatus()
        XCTAssertEqual(store.phase, .needsLogin)
        XCTAssertEqual(store.setupStep.command, "\(bw) login")
        try FileManager.default.removeItem(atPath: bw)
        try install("fake-bw")
        await store.checkStatus()
        XCTAssertEqual(store.phase, .locked)
    }

    /// Writes images of the panel if SNAPSHOT_DIR is set.
    func testRenderPanels() async throws {
        guard let directory = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { throw XCTSkip("SNAPSHOT_DIR not set") }
        for (name, brew) in [("no-brew", nil), ("no-bw", "/opt/homebrew/bin/brew")] as [(String, String?)] {
            let missing = VaultStore(client: BWClient(executable: nil, brew: brew), defaults: defaults, vault: FakeVault())
            await missing.checkStatus()
            for language in AppLanguage.allCases where language != .system {
                missing.language = language
                await missing.useTool(nil)
                try await render(missing, to: "\(directory)/\(name)-\(language.rawValue).png")
            }
        }
        let tool = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try "#!/no/such/node\n".write(to: tool, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool.path)
        defer { try? FileManager.default.removeItem(at: tool) }
        let broken = VaultStore(client: BWClient(executable: tool.path, brew: "/opt/homebrew/bin/brew"), defaults: defaults, vault: FakeVault())
        await broken.checkStatus()
        for language in AppLanguage.allCases where language != .system {
            broken.language = language
            try await render(broken, to: "\(directory)/broken-\(language.rawValue).png")
        }
        defaults.set("tr", forKey: "language")
        let store = makeStore()
        await store.checkStatus()
        try await render(store, to: directory + "/locked.png")
        store.setTouchID(true)
        await store.unlock(password: "test-password")
        store.lock()
        try await render(store, to: directory + "/touchid.png")
        await store.unlock(password: "test-password")
        store.selectedID = "1"
        try await render(store, to: directory + "/list.png")
        try await render(store, to: directory + "/list-dark.png", dark: true)
        store.open(try XCTUnwrap(store.items.first { $0.id == "1" }))
        try await render(store, to: directory + "/detail.png", dark: true)
        store.open(try XCTUnwrap(store.items.first { $0.id == "5" }))
        try await render(store, to: directory + "/card.png")
        let loggedOut = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try "#!/bin/bash\necho '{\"status\":\"unauthenticated\"}'\n".write(to: loggedOut, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: loggedOut.path)
        defer { try? FileManager.default.removeItem(at: loggedOut) }
        let newApp = UpdateStore(client: BWClient(executable: nil), fetchLatest: { "x" }, app: .init(version: "1.0", fetchLatest: { "1.1" }), defaults: defaults)
        await newApp.check(manual: false)
        let needsLogin = VaultStore(client: BWClient(executable: loggedOut.path), defaults: defaults, vault: FakeVault())
        await needsLogin.checkStatus()
        for language in AppLanguage.allCases where language != .system {
            needsLogin.language = language
            try await render(needsLogin, newApp, to: "\(directory)/login-\(language.rawValue).png")
        }
        let fake = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: fake, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: fake) }
        try FileManager.default.copyItem(at: Bundle.module.url(forResource: "Fixtures/login-bw", withExtension: nil)!, to: fake.appendingPathComponent("bw"))
        let login = VaultStore(client: BWClient(executable: fake.appendingPathComponent("bw").path), defaults: defaults, vault: FakeVault())
        await login.checkStatus()
        for language in AppLanguage.allCases where language != .system {
            login.language = language
            for name in ["both", "code", "device"] {
                await login.logIn(server: VaultStore.servers.us, email: name + "@x.com", password: "x")
                try await render(login, to: "\(directory)/login-\(name)-\(language.rawValue).png")
                login.cancelLogin()
            }
            await login.logIn(server: "https://vault.example.com", email: "a@x.com", password: "wrong")
            try await render(login, to: "\(directory)/login-error-\(language.rawValue).png")
        }
        store.language = .turkish
        let unreadable = VaultItem.Login(username: "demo", password: "x", totp: "invalid!", uris: nil)
        store.open(VaultItem(id: "9", type: 1, name: "2FA", favorite: nil, reprompt: nil, login: unreadable, card: nil, notes: nil))
        try await render(store, to: directory + "/totp-unreadable.png")
        store.closeItem()
        store.filter = .cards
        try await render(store, to: directory + "/cards.png")
        store.filter = .all
        let updates = UpdateStore(client: BWClient(executable: nil)) { "x" }
        await updates.check(manual: true)
        try await render(store, updates, to: directory + "/failed.png")
        let path = Bundle.module.url(forResource: "Fixtures/fake-bw", withExtension: nil)!.path
        let available = UpdateStore(client: BWClient(executable: path)) { "2027.1.0" }
        await available.check(manual: true)
        try await render(store, available, to: directory + "/update.png")

        let item = try XCTUnwrap(store.items.first { $0.id == "1" }), card = try XCTUnwrap(store.items.first { $0.id == "5" })
        for language in [AppLanguage.english, .german, .french, .spanish] {
            let prefix = directory + "/" + language.rawValue
            store.language = language
            store.closeItem()
            try await render(store, available, to: prefix + "-list.png")
            store.open(item)
            store.copy(.password, of: item)
            try await render(store, to: prefix + "-detail.png", dark: true)
            store.open(card)
            store.copy(.cardNumber, of: card)
            try await render(store, to: prefix + "-card.png")
        }
        store.lock()
        for language in [AppLanguage.english, .german, .french, .spanish] {
            store.language = language
            store.error = S.touchIDInvalid
            try await render(store, to: directory + "/" + language.rawValue + "-locked.png")
        }
        store.language = .turkish
    }

    /// If DOCS_DIR is set, writes the README images in every language with made-up items: DOCS_DIR/<language>/*.png
    func testRenderNewItem() async throws {
        guard let directory = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { throw XCTSkip("SNAPSHOT_DIR not set") }
        let store = makeStore()
        await store.checkStatus()
        await store.unlock(password: "test-password")
        for language in AppLanguage.allCases where language != .system {
            store.language = language
            try await render(store, to: "\(directory)/new-list-\(language.rawValue).png")
            for kind in NewItem.Kind.allCases {
                store.startDraft()
                store.draft?.kind = kind
                if kind == .card { await store.saveDraft() }
                try await render(store, to: "\(directory)/new-\(kind)-\(language.rawValue).png")
                store.discardDraft()
            }
            // Without the values above them, the custom fields are in view.
            let fields = store.items.first { $0.id == "1" }?.fields
            store.open(VaultItem(id: "f", type: 2, name: "Demo", favorite: nil, reprompt: nil, login: nil, card: nil, notes: "text", fields: fields))
            try await render(store, to: "\(directory)/new-fields-\(language.rawValue).png")
            store.startDraft()
            store.draft?.kind = .note
            store.draft?.notes = "-"
            store.discardDraft()
            store.open(VaultItem(id: "f", type: 2, name: "Demo", favorite: nil, reprompt: nil, login: nil, card: nil, notes: nil, fields: fields))
            store.startEditing()
            try await render(store, to: "\(directory)/new-edit-\(language.rawValue).png", scrolled: true)
            store.discardDraft()
            store.closeItem()
        }
    }

    func testRenderDocs() async throws {
        guard let docs = ProcessInfo.processInfo.environment["DOCS_DIR"] else { throw XCTSkip("DOCS_DIR not set") }
        let fixtures = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.copyItem(at: Bundle.module.url(forResource: "Fixtures", withExtension: nil)!, to: fixtures)
        defer { try? FileManager.default.removeItem(at: fixtures) }
        // Per language: email, photos, bank, store, library, card, note.
        let texts: [(AppLanguage, [String])] = [
            (.english, ["Email", "Photo Archive", "Bank", "Online Store", "City Library", "Travel Card", "Recovery codes:\n1111-aaaa\n2222-bbbb"]),
            (.turkish, ["E-posta", "Fotoğraf Arşivi", "Banka", "Alışveriş", "Şehir Kütüphanesi", "Seyahat Kartı", "Kurtarma kodları:\n1111-aaaa\n2222-bbbb"]),
            (.german, ["E-Mail", "Fotoarchiv", "Bank", "Onlineshop", "Stadtbibliothek", "Reisekarte", "Wiederherstellungscodes:\n1111-aaaa\n2222-bbbb"]),
            (.french, ["E-mail", "Archives photo", "Banque", "Boutique en ligne", "Bibliothèque", "Carte de voyage", "Codes de récupération :\n1111-aaaa\n2222-bbbb"]),
            (.spanish, ["Correo", "Archivo de fotos", "Banco", "Tienda en línea", "Biblioteca", "Tarjeta de viaje", "Códigos de recuperación:\n1111-aaaa\n2222-bbbb"]),
        ]
        for (language, text) in texts {
            var items: [[String: Any]] = (0..<5).map { index in
                ["id": "\(index)", "type": 1, "name": text[index], "favorite": index == 0, "reprompt": 0, "notes": text[6],
                 "login": ["username": "demo@example.com", "password": "demo", "totp": "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ", "uris": [["uri": "https://example.com"]]]]
            }
            items.append(["id": "5", "type": 3, "name": text[5], "favorite": false, "reprompt": 0,
                          "card": ["cardholderName": "Alex Demo", "brand": "Visa", "number": "4111111111111111", "expMonth": "3", "expYear": "2030", "code": "123"]])
            try JSONSerialization.data(withJSONObject: items).write(to: fixtures.appendingPathComponent("items.json"))
            let store = VaultStore(client: BWClient(executable: fixtures.appendingPathComponent("fake-bw").path), clipboard: SecretClipboard(pasteboard: pasteboard),
                                   defaults: testDefaults(), vault: FakeVault(), icons: SiteIcons { _ in (Data(), 404) })
            store.language = language
            await store.checkStatus()
            let folder = docs + "/" + language.rawValue
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            try await render(store, to: folder + "/locked.png", dark: true, docs: true)
            await store.unlock(password: "test-password")
            try await render(store, to: folder + "/list.png", dark: true, docs: true)
            let item = try XCTUnwrap(store.items.first { $0.id == "0" })
            store.open(item)
            store.copy(.password, of: item)
            try await render(store, to: folder + "/item.png", dark: true, docs: true)
            try await render(store, to: folder + "/recording.png", dark: true, docs: true, captured: true)
            store.closeItem()
            store.startDraft()
            store.draft?.name = text[3]
            store.draft?.username = "demo@example.com"
            store.draft?.password = String(repeating: "x", count: 20)
            store.draft?.website = "https://example.com"
            try await render(store, to: folder + "/new.png", dark: true, docs: true)
            store.discardDraft()
            store.open(try XCTUnwrap(store.items.first { $0.id == "5" }))
            store.startEditing()
            try await render(store, to: folder + "/edit.png", dark: true, docs: true)
        }
    }

    /// Protected text is in a separate window, so it is missing from the image. For the README it is drawn in place to
    /// show what the user sees; `captured` keeps the white boxes of a screen recording.
    private func render(_ store: VaultStore, _ updates: UpdateStore? = nil, to path: String, dark: Bool = false, docs: Bool = false, captured: Bool = false, scrolled: Bool = false) async throws {
        let view = NSHostingView(rootView: PanelView(store: store, updates: updates ?? UpdateStore(client: BWClient(executable: nil))).background(Color(nsColor: .windowBackgroundColor))
            .environment(\.controlActiveState, docs ? .key : .inactive))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 360, height: 480), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        // Wait instead of spinning the RunLoop, so that main actor tasks (icon loading) can run.
        try await Task.sleep(for: .seconds(0.6))
        view.layoutSubtreeIfNeeded()
        if scrolled {
            func find(_ view: NSView) -> NSScrollView? {
                if let scroll = view as? NSScrollView, (scroll.documentView?.frame.height ?? 0) > scroll.frame.height + 1, !(scroll.documentView is NSTextView) { return scroll }
                return view.subviews.lazy.compactMap(find).first
            }
            let scroll = try XCTUnwrap(find(view))
            scroll.contentView.scroll(to: NSPoint(x: 0, y: (scroll.documentView?.frame.height ?? 0) - scroll.contentView.bounds.height))
            try await Task.sleep(for: .seconds(0.2))
        }
        // A form opens with its first field selected.
        if docs, let editor = window.firstResponder as? NSTextView { editor.setSelectedRange(NSRange(location: editor.string.utf16.count, length: 0)) }
        let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        guard docs else {
            return try XCTUnwrap(bitmap.representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: path))
        }
        let size = view.bounds.size, scale = CGFloat(2)
        let context = try XCTUnwrap(CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.scaleBy(x: scale, y: scale)
        let panel = CGPath(roundedRect: CGRect(origin: .zero, size: size).insetBy(dx: 0.5, dy: 0.5), cornerWidth: 12, cornerHeight: 12, transform: nil)
        context.saveGState()
        context.addPath(panel)
        context.clip()
        context.draw(try XCTUnwrap(bitmap.cgImage), in: CGRect(origin: .zero, size: size))
        func protectedViews(_ view: NSView) -> [ProtectedTextView] { (view as? ProtectedTextView).map { [$0] } ?? view.subviews.flatMap(protectedViews) }
        for box in captured ? [] : protectedViews(view) {
            var frame = box.convert(box.bounds, to: view)
            if view.isFlipped { frame.origin.y = size.height - frame.maxY }
            context.saveGState()
            context.addPath(CGPath(roundedRect: frame, cornerWidth: 7, cornerHeight: 7, transform: nil))
            context.clip()
            context.draw(try XCTUnwrap(box.makeImage()), in: frame)
            context.restoreGState()
        }
        context.restoreGState()
        context.addPath(panel)
        context.setStrokeColor(CGColor(gray: 0.5, alpha: 0.5))
        context.setLineWidth(1)
        context.strokePath()
        try XCTUnwrap(NSBitmapImageRep(cgImage: try XCTUnwrap(context.makeImage())).representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: path))
    }
}

@MainActor
final class UpdateTests: XCTestCase {
    private var directory: URL!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.copyItem(at: Bundle.module.url(forResource: "Fixtures", withExtension: nil)!, to: directory)
    }

    override func tearDown() async throws { try FileManager.default.removeItem(at: directory) }

    private func makeUpdates(latest: String, brew: Bool = true) -> UpdateStore {
        let bw = directory.appendingPathComponent("fake-bw").path
        let installer = brew ? directory.appendingPathComponent("fake-brew").path : nil
        let client = BWClient(executable: bw, brew: installer)
        return UpdateStore(client: client) { latest }
    }

    func testVersionComparison() {
        XCTAssertTrue(UpdateStore.isNewer("2026.12.0", than: "2026.11.2"))
        XCTAssertTrue(UpdateStore.isNewer("2026.10.0", than: "2026.9.1"))
        XCTAssertFalse(UpdateStore.isNewer("2026.11.2", than: "2026.11.2"))
        XCTAssertFalse(UpdateStore.isNewer("2026.11.0", than: "2026.11.2"))
    }

    func testCheckAndUpdate() async {
        let updates = makeUpdates(latest: "2026.12.0")
        var locked = false
        updates.willUpdate = { locked = true }
        await updates.check(manual: false)
        XCTAssertEqual(updates.state, .available("2026.12.0"))
        XCTAssertFalse(locked)
        await updates.update()
        XCTAssertTrue(locked)
        XCTAssertEqual(updates.state, .updated("2026.12.0"))
    }

    func testUpToDateIsSilentUnlessManual() async {
        let updates = makeUpdates(latest: "2026.11.2")
        await updates.check(manual: false)
        XCTAssertEqual(updates.state, .idle)
        await updates.check(manual: true)
        XCTAssertEqual(updates.state, .upToDate("2026.11.2"))
    }

    func testFailures() async {
        let missingBrew = makeUpdates(latest: "2026.12.0", brew: false)
        await missingBrew.check(manual: false)
        await missingBrew.update()
        XCTAssertEqual(missingBrew.state, .failed("Güncellenemedi: Homebrew bulunamadı."))
        let notYet = makeUpdates(latest: "2027.1.0")
        await notYet.check(manual: false)
        await notYet.update()
        guard case .failed = notYet.state else { return XCTFail("\(notYet.state)") }
    }

    func testNewAppVersion() async {
        let defaults = testDefaults()
        let bw = directory.appendingPathComponent("fake-bw").path, client = BWClient(executable: bw)
        func make(_ latest: String?) -> UpdateStore {
            UpdateStore(client: client, fetchLatest: { "2026.11.2" }, app: .init(version: "1.0", fetchLatest: {
                guard let latest else { throw URLError(.badServerResponse) }
                return latest
            }), defaults: defaults)
        }
        for (latest, shown) in [("1.0", nil), (nil, nil), ("0.9", nil), ("1.1", "1.1")] as [(String?, String?)] {
            let updates = make(latest)
            await updates.check(manual: false)
            XCTAssertEqual(updates.newAppVersion, shown)
            XCTAssertEqual(updates.state, .idle)
            if shown != nil { updates.dismissApp() }
        }
        let again = make("1.1"), newer = make("1.2")
        await again.check(manual: false)
        XCTAssertNil(again.newAppVersion, "dismissed")
        await again.check(manual: true)
        XCTAssertEqual(again.newAppVersion, "1.1")
        await newer.check(manual: false)
        XCTAssertEqual(newer.newAppVersion, "1.2")
    }

    func testOfflineCheck() async {
        let updates = UpdateStore(client: BWClient(executable: nil)) { throw URLError(.notConnectedToInternet) }
        await updates.check(manual: true)
        XCTAssertEqual(updates.state, .failed(S.updateCheckFailed(S.offline)))
    }

    /// Reads the real Homebrew address if LIVE_CHECK=1 is set.
    func testLiveVersion() async throws {
        guard ProcessInfo.processInfo.environment["LIVE_CHECK"] != nil else { throw XCTSkip("LIVE_CHECK not set") }
        let latest = try await UpdateStore.latestFromHomebrew()
        print("Homebrew version:", latest)
        XCTAssertNotNil(latest.wholeMatch(of: #/\d{4}\.\d+\.\d+/#))
    }
}

private final class FakeVault: SessionVault {
    var stored: String?
    var failure: SessionVaultError?
    var saveFails = false
    var isAvailable = true
    var hasStored: Bool { stored != nil }
    func save(_ session: String) throws {
        if saveFails { throw SessionVaultError.invalid }
        stored = session
    }
    func load() async throws -> String {
        if let failure { throw failure }
        guard let stored else { throw SessionVaultError.invalid }
        return stored
    }
    func cancel() {}
    func clear() { stored = nil }
}

@MainActor
final class TouchIDTests: XCTestCase {
    private var directory: URL!
    private var log: URL { directory.appendingPathComponent("log") }

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.copyItem(at: Bundle.module.url(forResource: "Fixtures", withExtension: nil)!, to: directory)
        FileManager.default.createFile(atPath: log.path, contents: nil)
    }

    override func tearDown() async throws { try FileManager.default.removeItem(at: directory) }

    private func makeStore(_ vault: SessionVault) async -> VaultStore {
        let bw = directory.appendingPathComponent("fake-bw").path
        let store = VaultStore(client: BWClient(executable: bw),
                               defaults: testDefaults(), vault: vault)
        await store.checkStatus()
        return store
    }

    /// `checkStatus` goes through the same queue, so it also waits for earlier commands to finish.
    private func lockCalls(_ store: VaultStore) async throws -> Int {
        for _ in 0..<3 { await Task.yield() }
        await store.checkStatus()
        return try String(contentsOf: log, encoding: .utf8).split(separator: "\n").filter { $0 == "lock" }.count
    }

    func testOffByDefault() async throws {
        let vault = FakeVault()
        let store = await makeStore(vault)
        await store.unlock(password: "test-password")
        XCTAssertNil(vault.stored)
        store.lock()
        let calls = try await lockCalls(store)
        XCTAssertEqual(calls, 1)
        await store.unlockWithTouchID()
        XCTAssertEqual(store.phase, .locked)
    }

    func testUnlockAndDisable() async throws {
        let vault = FakeVault()
        let store = await makeStore(vault)
        await store.unlock(password: "test-password")
        store.setTouchID(true)
        XCTAssertEqual(vault.stored, "FAKE-SESSION")
        store.lock()
        XCTAssertTrue(store.items.isEmpty)
        var calls = try await lockCalls(store)
        XCTAssertEqual(calls, 0)
        await store.unlockWithTouchID()
        XCTAssertEqual(store.phase, .unlocked)
        XCTAssertFalse(store.items.isEmpty)
        store.lock()
        store.setTouchID(false)
        XCTAssertNil(vault.stored)
        calls = try await lockCalls(store)
        XCTAssertEqual(calls, 1)
    }

    func testUnlocksFromMemoryWithoutCLI() async throws {
        let vault = FakeVault()
        let store = await makeStore(vault)
        store.autoLockSeconds = 5
        store.setTouchID(true)
        await store.unlock(password: "test-password")
        let before = store.items
        store.panelClosed()
        store.lock()
        XCTAssertTrue(store.items.isEmpty)
        try Data().write(to: log)
        let start = Date()
        await store.unlockWithTouchID()
        print("Unlock from memory: \(Int(Date().timeIntervalSince(start) * 1000)) ms")
        XCTAssertEqual(store.phase, .unlocked)
        XCTAssertEqual(store.items, before)
        XCTAssertEqual(try String(contentsOf: log, encoding: .utf8), "")
    }

    func testRevokedSessionLocks() async throws {
        let vault = FakeVault()
        let store = await makeStore(vault)
        store.setTouchID(true)
        await store.unlock(password: "test-password")
        store.lock()
        try Data().write(to: directory.appendingPathComponent("revoked"))
        await store.unlockWithTouchID()
        XCTAssertEqual(store.phase, .locked)
        XCTAssertTrue(store.items.isEmpty)
        XCTAssertNil(vault.stored)
        XCTAssertNotNil(store.error)
    }

    func testSealedItems() throws {
        let data = try Data(contentsOf: directory.appendingPathComponent("items.json"))
        let some = try JSONDecoder().decode([VaultItem].self, from: data)
        let many = (0..<400).flatMap { _ in some }
        let start = Date()
        let sealed = try XCTUnwrap(SealedItems(many, session: "a"))
        XCTAssertEqual(sealed.open(session: "a"), many)
        print("\(many.count) items sealed and opened: \(Int(Date().timeIntervalSince(start) * 1000)) ms")
        XCTAssertNil(sealed.open(session: "b"))
    }

    func testFailures() async {
        let vault = FakeVault()
        let store = await makeStore(vault)
        store.setTouchID(true)
        await store.unlock(password: "test-password")
        store.lock()

        vault.failure = .cancelled
        await store.unlockWithTouchID()
        XCTAssertEqual(store.phase, .locked)
        XCTAssertNil(store.error)
        XCTAssertTrue(store.touchIDReady)

        vault.failure = .denied
        await store.unlockWithTouchID()
        XCTAssertNotNil(store.error)
        XCTAssertTrue(store.touchIDReady)

        vault.failure = nil
        vault.stored = "OLD-SESSION"
        await store.unlockWithTouchID()
        XCTAssertEqual(store.phase, .locked)
        XCTAssertFalse(store.touchIDReady)
        XCTAssertNil(vault.stored)

        await store.unlock(password: "test-password")
        XCTAssertTrue(store.touchIDReady)
        XCTAssertEqual(vault.stored, "FAKE-SESSION")
    }

    /// The real Secure Enclave, without the biometry flag so that no fingerprint is requested.
    func testEnclaveRoundTrip() async throws {
        let file = directory.appendingPathComponent("sub/touchid.json")
        let vault = TouchIDVault(file: file, flags: [.privateKeyUsage])
        XCTAssertFalse(vault.hasStored)
        try vault.save("secret-session")
        let loaded = try await vault.load()
        XCTAssertEqual(loaded, "secret-session")
        XCTAssertFalse(String(decoding: try Data(contentsOf: file), as: UTF8.self).contains("secret-session"))
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int, 0o600)
        try Data("corrupt".utf8).write(to: file)
        do { _ = try await vault.load(); XCTFail("expected an error") } catch { XCTAssertEqual(error as? SessionVaultError, .invalid) }
        vault.clear()
        XCTAssertFalse(vault.hasStored)
    }
}

@MainActor
final class ProtectedTextTests: XCTestCase {
    /// The number of different colors in the image; 1 for a flat surface.
    private func colors(_ image: CGImage) -> Int {
        let width = image.width, height = image.height
        var pixels = [UInt32](repeating: 0, count: width * height)
        pixels.withUnsafeMutableBytes { bytes in
            let context = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return Set(pixels).count
    }

    /// The image of the window that other apps would get; nil if this macOS no longer has the function.
    private func capture(_ window: NSWindow) -> CGImage? {
        typealias Capture = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return nil }
        return unsafeBitCast(symbol, to: Capture.self)(.null, 8, UInt32(window.windowNumber), 1)?.takeRetainedValue()
    }

    func testTextIsOnlyInProtectedWindow() async throws {
        let window = NSWindow(contentRect: NSRect(x: 40, y: 40, width: 200, height: 100), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 200, height: 100))
        let document = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 300))
        let view = ProtectedTextView(frame: NSRect(x: 0, y: 0, width: 200, height: 30))
        document.addSubview(view)
        scroll.documentView = document
        window.contentView = scroll
        view.update(text: "sample-value", font: .systemFont(ofSize: 13), highlighted: false)
        window.orderFrontRegardless()
        view.layoutSubtreeIfNeeded()
        view.syncOverlay()
        try await Task.sleep(for: .seconds(0.5))

        // A window right above the box that passes clicks through and is excluded from capture.
        let overlay = try XCTUnwrap(view.overlay)
        XCTAssertEqual(overlay.sharingType, .none)
        XCTAssertTrue(overlay.ignoresMouseEvents)
        XCTAssertTrue(overlay.parent === window)
        XCTAssertEqual(view.shownFrame, NSRect(x: 40, y: 40, width: 200, height: 30))
        XCTAssertEqual(overlay.frame, window.frame)

        // The text is in that window's image, but not in the panel or in a capture.
        XCTAssertGreaterThan(colors(try XCTUnwrap(view.makeImage())), 5)
        let own = try XCTUnwrap(view.textView.bitmapImageRepForCachingDisplay(in: view.textView.bounds))
        view.textView.cacheDisplay(in: view.textView.bounds, to: own)
        XCTAssertEqual(colors(try XCTUnwrap(own.cgImage)), 1)
        if let captured = capture(overlay) { XCTAssertEqual(colors(captured), 1) }

        // When scrolled it covers only the visible part, and it hides once fully out of view.
        scroll.contentView.scroll(to: NSPoint(x: 0, y: 10))
        view.syncOverlay()
        XCTAssertEqual(view.shownFrame, NSRect(x: 40, y: 40, width: 200, height: 20))
        XCTAssertEqual(overlay.frame, window.frame, "the window must not move while scrolling")
        scroll.contentView.scroll(to: NSPoint(x: 0, y: 60))
        view.syncOverlay()
        XCTAssertFalse(overlay.isVisible)
        scroll.contentView.scroll(to: .zero)
        view.syncOverlay()
        XCTAssertTrue(overlay.isVisible)

        // No text stays on screen after the panel closes or the value is hidden.
        NotificationCenter.default.post(name: NSPopover.willCloseNotification, object: nil)
        XCTAssertFalse(overlay.isVisible)
        NotificationCenter.default.post(name: NSPopover.willShowNotification, object: nil)
        view.syncOverlay()
        XCTAssertTrue(overlay.isVisible)
        view.removeFromSuperview()
        XCTAssertFalse(overlay.isVisible)
        XCTAssertNil(view.overlay)
    }

    /// Scrolling slows down in fractions of a point; the white box must not show at the edges of the text meanwhile.
    func testWhiteBoxStaysCoveredWhileScrolling() async throws {
        typealias Capture = @convention(c) (CGRect, CFArray, UInt32) -> Unmanaged<CGImage>?
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImageFromArray") else { throw XCTSkip("Windows cannot be captured on this macOS") }
        let window = NSWindow(contentRect: NSRect(x: 40, y: 40, width: 200, height: 160), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        defer { window.close() }
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 200, height: 160))
        let document = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 600))
        let view = ProtectedTextView(frame: NSRect(x: 10, y: 60, width: 180, height: 60))
        document.addSubview(view)
        scroll.documentView = document
        window.contentView = scroll
        // Blank, because the text itself is white in dark mode.
        view.update(text: " ", font: .systemFont(ofSize: 13), highlighted: false)
        window.orderFrontRegardless()
        view.layoutSubtreeIfNeeded()
        view.syncOverlay()
        let overlay = try XCTUnwrap(view.overlay)
        // Only here, so that the capture shows what the user sees.
        overlay.sharingType = .readOnly
        try await Task.sleep(for: .seconds(0.5))

        func whitePixels() throws -> Int {
            var ids: [UnsafeRawPointer?] = [overlay, window].map { UnsafeRawPointer(bitPattern: $0.windowNumber) }
            let list = try XCTUnwrap(CFArrayCreate(nil, &ids, ids.count, nil))
            let image = try XCTUnwrap(unsafeBitCast(symbol, to: Capture.self)(.null, list, 1)?.takeRetainedValue())
            var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
            pixels.withUnsafeMutableBytes { bytes in
                CGContext(data: bytes.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                    .draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            }
            return stride(from: 0, to: pixels.count, by: 4).filter { pixels[$0] > 120 && pixels[$0 + 1] > 120 && pixels[$0 + 2] > 120 }.count
        }
        func move(to y: CGFloat) {
            scroll.contentView.setBoundsOrigin(NSPoint(x: 0, y: y))
            view.syncOverlay()
            CATransaction.flush()
        }
        var resting: [Int] = [], moving: [Int] = []
        for y in [0, 0.25, 0.5, 0.75, 1, 20.5, 80.25, 80.5] as [CGFloat] {
            move(to: y)
            try await Task.sleep(for: .milliseconds(120))
            resting.append(try whitePixels())
        }
        for step in 0..<40 {
            move(to: CGFloat(step) * 1.3)
            moving.append(try whitePixels())
            try await Task.sleep(for: .milliseconds(8))
        }
        print("WHITE resting=\(resting) moving=\(moving)")
        XCTAssertEqual(resting.max(), 0)
        XCTAssertEqual(moving.max(), 0)
        overlay.sharingType = .none
    }

    /// The captured image of the panel must stay plain white during and after selecting with the mouse.
    func testSelectingDoesNotLeakIntoPanel() async throws {
        let window = NSWindow(contentRect: NSRect(x: 40, y: 40, width: 200, height: 30), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let view = ProtectedTextView(frame: NSRect(x: 0, y: 0, width: 200, height: 30))
        window.contentView = view
        view.update(text: "sample-value-long", font: .systemFont(ofSize: 13), highlighted: false)
        NSApplication.shared.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        view.layoutSubtreeIfNeeded()
        view.syncOverlay()
        try await Task.sleep(for: .seconds(0.4))

        func colorsInBox() throws -> Int {
            guard let image = capture(window) else { throw XCTSkip("Windows cannot be captured on this macOS") }
            let scale = CGFloat(image.width) / window.frame.width
            let height = CGFloat(image.height)
            // Leave out the rounded corners of the box.
            let box = CGRect(x: 8 * scale, y: height - 25 * scale, width: 184 * scale, height: 20 * scale)
            return colors(try XCTUnwrap(image.cropping(to: box)))
        }
        func mouse(_ type: NSEvent.EventType, _ x: CGFloat) -> NSEvent {
            NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: 15), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                               windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        }
        XCTAssertEqual(try colorsInBox(), 1, "before selecting")
        XCTAssertTrue(window.contentView?.superview?.hitTest(NSPoint(x: 50, y: 15)) === view.textView, "clicks must reach the text view")
        let before = colors(try XCTUnwrap(view.makeImage()))

        var steps = 0, during: [Int] = []
        let timer = Timer(timeInterval: 0.1, repeats: true) { _ in
            MainActor.assumeIsolated {
                steps += 1
                if steps > 1, let count = try? colorsInBox() { during.append(count) }
                NSApp.postEvent(mouse(steps < 8 ? .leftMouseDragged : .leftMouseUp, CGFloat(20 + steps * 10)), atStart: false)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        view.textView.mouseDown(with: mouse(.leftMouseDown, 12))
        timer.invalidate()
        XCTAssertGreaterThan(view.textView.selectedRange().length, 3)
        XCTAssertGreaterThan(during.count, 3)
        XCTAssertEqual(Set(during), [1], "while selecting")
        try await Task.sleep(for: .seconds(0.3))
        XCTAssertEqual(try colorsInBox(), 1, "after selecting")
        view.textView.selectAll(nil)
        try await Task.sleep(for: .seconds(0.3))
        XCTAssertEqual(try colorsInBox(), 1, "with everything selected")
        // What the user sees still contains both the text and the selection highlight.
        XCTAssertGreaterThan(before, 5)
        XCTAssertNotEqual(colors(try XCTUnwrap(view.makeImage())), before)
    }

    /// The shown password in the new item form can be changed, and still appears only in the protected window.
    func testEditing() async throws {
        final class Value: ObservableObject { @Published var text = "abc" }
        struct Field: View {
            @ObservedObject var value: Value
            let copied: (String) -> Void
            var body: some View { ProtectedText(text: value.text, monospaced: true, onCopy: copied, onEdit: { value.text = $0 }).frame(width: 200) }
        }
        var copies: [String] = []
        let value = Value()
        let window = NSWindow(contentRect: NSRect(x: 40, y: 40, width: 200, height: 60), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = NSHostingView(rootView: Field(value: value, copied: { copies.append($0) }))
        NSApplication.shared.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        try await Task.sleep(for: .seconds(0.4))
        func find(_ view: NSView) -> MirroredTextView? { view as? MirroredTextView ?? view.subviews.lazy.compactMap(find).first }
        let text = try XCTUnwrap(find(try XCTUnwrap(window.contentView)))
        let box = try XCTUnwrap(text.superview?.superview as? ProtectedTextView)
        let unfocused = try XCTUnwrap(box.makeImage()?.dataProvider?.data as Data?)

        func key(_ characters: String, _ code: UInt16) {
            for type in [NSEvent.EventType.keyDown, .keyUp] {
                window.sendEvent(NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                                  context: nil, characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code)!)
            }
        }
        XCTAssertTrue(window.makeFirstResponder(text))
        text.setSelectedRange(NSRange(location: 3, length: 0))
        XCTAssertNotEqual(try XCTUnwrap(box.makeImage()?.dataProvider?.data as Data?), unfocused, "the insertion point must be visible")
        key("\u{7F}", 51)
        XCTAssertEqual(value.text, "ab")
        key("x", 7)
        XCTAssertEqual(value.text, "abx")
        key("\r", 36)
        XCTAssertEqual(value.text, "abx", "one line only")
        try await Task.sleep(for: .seconds(0.2))
        XCTAssertEqual(text.selectedRange(), NSRange(location: 3, length: 0), "the insertion point must not jump after an update")
        text.insertText("\"--", replacementRange: text.selectedRange())
        XCTAssertEqual(value.text, "abx\"--")

        let own = try XCTUnwrap(text.bitmapImageRepForCachingDisplay(in: text.bounds))
        text.cacheDisplay(in: text.bounds, to: own)
        XCTAssertEqual(colors(try XCTUnwrap(own.cgImage)), 1)
        XCTAssertEqual(box.overlay?.sharingType, NSWindow.SharingType.none)

        text.selectAll(nil)
        text.cut(nil)
        XCTAssertEqual(copies, ["abx\"--"])
        XCTAssertEqual(value.text, "")
        key("n", 45)
        XCTAssertEqual(value.text, "n")
    }

    /// Only a short click in place copies; pressing and dragging to select does not.
    func testOnlyPlainClickCopies() async throws {
        var clicks = 0
        let window = NSWindow(contentRect: NSRect(x: 40, y: 40, width: 200, height: 30), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = NSHostingView(rootView: ProtectedText(text: "sample-value", onClick: { clicks += 1 }, onCopy: { _ in }).frame(width: 200, height: 30))
        NSApplication.shared.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        try await Task.sleep(for: .seconds(0.4))
        func find(_ view: NSView) -> MirroredTextView? { view as? MirroredTextView ?? view.subviews.lazy.compactMap(find).first }
        let text = try XCTUnwrap(find(try XCTUnwrap(window.contentView)))

        /// Presses at the first point, drags through the others and releases at the last one.
        func gesture(_ points: [CGFloat], step: TimeInterval = 0.04) async throws -> Int {
            clicks = 0
            text.setSelectedRange(NSRange(location: 0, length: 0))
            func mouse(_ type: NSEvent.EventType, _ x: CGFloat) -> NSEvent {
                NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: 15), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                   windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            }
            var rest = Array(points.dropFirst())
            let timer = Timer(timeInterval: step, repeats: true) { timer in
                MainActor.assumeIsolated {
                    if rest.isEmpty {
                        NSApp.postEvent(mouse(.leftMouseUp, points.last!), atStart: false)
                        timer.invalidate()
                    } else {
                        NSApp.postEvent(mouse(.leftMouseDragged, rest.removeFirst()), atStart: false)
                    }
                }
            }
            RunLoop.main.add(timer, forMode: .common)
            text.mouseDown(with: mouse(.leftMouseDown, points[0]))
            while timer.isValid { try await Task.sleep(for: .seconds(0.02)) }
            // Deliver the remaining events if the view did not wait for the release.
            while let event = NSApp.nextEvent(matching: [.leftMouseDragged, .leftMouseUp], until: Date(timeIntervalSinceNow: 0.05), inMode: .default, dequeue: true) {
                if event.type == .leftMouseUp { text.mouseUp(with: event) } else { text.mouseDragged(with: event) }
            }
            return clicks
        }

        let click = try await gesture([30]); XCTAssertEqual(click, 1, "click")
        let shaky = try await gesture([30, 31]); XCTAssertEqual(shaky, 1, "shaky click")
        let select = try await gesture([12, 30, 50, 70]); XCTAssertEqual(select, 0, "select")
        XCTAssertGreaterThan(text.selectedRange().length, 3)
        let reversed = try await gesture([150, 100, 60, 12]); XCTAssertEqual(reversed, 0, "select backwards")
        let back = try await gesture([30, 60, 30]); XCTAssertEqual(back, 0, "select and go back")
        let empty = try await gesture([120, 140, 170]); XCTAssertEqual(empty, 0, "drag over empty space")
        let hold = try await gesture([30], step: 0.8); XCTAssertEqual(hold, 0, "press and hold")
    }

    func testSelectionCopies() throws {
        let view = ProtectedTextView(frame: NSRect(x: 0, y: 0, width: 200, height: 30))
        view.update(text: "sample-value", font: .systemFont(ofSize: 13), highlighted: false)
        var copied: [String] = []
        view.textView.onCopy = { copied.append($0) }
        view.textView.copy(nil)
        view.textView.setSelectedRange(NSRange(location: 7, length: 5))
        view.textView.copy(nil)
        view.textView.selectAll(nil)
        view.textView.copy(nil)
        XCTAssertEqual(copied, ["value", "sample-value"])
        XCTAssertGreaterThan(view.height(for: 60), view.height(for: 200))
    }
}

/// Timing and failure cases, with a fake `bw` that replaces the session on every unlock like the real one.
@MainActor
final class RobustnessTests: XCTestCase {
    private var directory: URL!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.copyItem(at: Bundle.module.url(forResource: "Fixtures", withExtension: nil)!, to: directory)
    }

    override func tearDown() async throws { try FileManager.default.removeItem(at: directory) }

    private func file(_ name: String) -> URL { directory.appendingPathComponent(name) }

    private func makeStore(_ tool: String = "state-bw", vault: SessionVault = FakeVault(), syncGrace: TimeInterval = 10) async -> VaultStore {
        let defaults = testDefaults()
        defaults.set("en", forKey: "language")
        let store = VaultStore(client: BWClient(executable: self.file(tool).path, brew: "/x/brew", syncGrace: syncGrace), defaults: defaults, vault: vault,
                               icons: SiteIcons { _ in (Data(), 404) })
        await store.checkStatus()
        return store
    }

    private func sessionIsValid(_ store: VaultStore) async -> Bool {
        await store.sync()
        return store.phase == .unlocked && store.error == nil
    }

    /// The prompt for a protected item replaces the session while a sync is using the old one.
    func testConfirmDuringSync() async throws {
        for delay in [0, 100, 250, 400, 700] {
            let vault = FakeVault(), store = await makeStore(vault: vault)
            store.setTouchID(true)
            let unlock = Task { await store.unlock(password: "x") }
            while !store.syncing { try await Task.sleep(for: .milliseconds(5)) }
            try await Task.sleep(for: .milliseconds(delay))
            store.open(try XCTUnwrap(store.items.first { $0.needsReprompt }))
            async let second: Void = store.sync()
            await store.confirmPending(password: "x")
            await second
            await unlock.value
            while store.syncing { try await Task.sleep(for: .milliseconds(5)) }
            XCTAssertEqual(store.phase, .unlocked, "\(delay)")
            XCTAssertNotNil(store.openItem, "\(delay)")
            XCTAssertNil(store.error, "\(delay)")
            XCTAssertTrue(store.touchIDReady, "\(delay)")
            XCTAssertEqual(vault.stored, try String(contentsOf: file("session"), encoding: .utf8))
        }
    }

    func testSyncWhileConfirming() async throws {
        let store = await makeStore()
        await store.unlock(password: "x")
        store.open(try XCTUnwrap(store.items.first { $0.needsReprompt }))
        async let confirm: Void = store.confirmPending(password: "x")
        try await Task.sleep(for: .milliseconds(100))
        await store.sync()
        await confirm
        XCTAssertEqual(store.phase, .unlocked)
        XCTAssertNotNil(store.openItem)
        XCTAssertNil(store.error)
    }

    func testReopenWhileUnlocking() async throws {
        let store = await makeStore()
        store.autoLockSeconds = 5
        let first = Task { await store.unlock(password: "x") }
        try await Task.sleep(for: .milliseconds(150))
        store.panelClosed()
        store.lock()
        try await Task.sleep(for: .milliseconds(50))
        await store.unlock(password: "x")
        await first.value
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(store.phase, .unlocked)
        let valid = await sessionIsValid(store)
        XCTAssertTrue(valid)
    }

    /// If the newer entry fails, the session of the discarded one must still be revoked.
    func testDiscardedSessionIsRevoked() async throws {
        let store = await makeStore()
        let first = Task { await store.unlock(password: "x") }
        try await Task.sleep(for: .milliseconds(150))
        store.lock()
        await store.unlock(password: "wrong")
        await first.value
        XCTAssertEqual(store.phase, .locked)
        for _ in 0..<40 where FileManager.default.fileExists(atPath: file("session").path) { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: file("session").path))
    }

    func testTouchIDWhileOldEntryFinishes() async throws {
        let store = await makeStore()
        store.setTouchID(true)
        await store.unlock(password: "x")
        store.lock()
        let late = Task { await store.unlock(password: "x") }
        try await Task.sleep(for: .milliseconds(100))
        store.lock()
        await store.unlockWithTouchID()
        await late.value
        XCTAssertEqual(store.phase, .unlocked)
        let valid = await sessionIsValid(store)
        XCTAssertTrue(valid)
        XCTAssertTrue(store.touchIDReady)
    }

    func testStuckSyncDoesNotBlockUnlock() async throws {
        let store = await makeStore(syncGrace: 1)
        try "15".write(to: file("sync-delay"), atomically: true, encoding: .utf8)
        let first = Task { await store.unlock(password: "x") }
        while !store.syncing { try await Task.sleep(for: .milliseconds(5)) }
        store.lock()
        let start = Date()
        let second = Task { await store.unlock(password: "x") }
        while store.phase != .unlocked, Date().timeIntervalSince(start) < 10 { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(store.phase, .unlocked)
        XCTAssertLessThan(Date().timeIntervalSince(start), 5)
        try FileManager.default.removeItem(at: file("sync-delay"))
        await first.value
        await second.value
    }

    func testMessagesAreCleared() async throws {
        let store = await makeStore()
        try Data().write(to: file("status-fails"))
        await store.checkStatus()
        XCTAssertEqual(store.error, "temporary problem")
        try FileManager.default.removeItem(at: file("status-fails"))
        await store.checkStatus()
        XCTAssertNil(store.error)
        await store.unlock(password: "wrong")
        XCTAssertEqual(store.error, "Wrong master password.")
        store.panelClosed()
        XCTAssertNil(store.error)
    }

    func testTouchIDSetupWarningStays() async {
        let vault = FakeVault()
        vault.saveFails = true
        let store = await makeStore(vault: vault)
        store.setTouchID(true)
        await store.unlock(password: "x")
        XCTAssertFalse(store.syncing)
        XCTAssertEqual(store.error, "Could not set up Touch ID.")
    }

    func testUnreadableItemIsSkipped() async throws {
        var items = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file("items.json"))) as? [[String: Any]])
        items += [["id": "9", "type": 1, "name": NSNull(), "login": [:]], ["id": "10", "type": 3, "name": "x", "card": ["expMonth": 3]], ["id": "11", "type": 2]]
        try JSONSerialization.data(withJSONObject: items).write(to: file("items.json"))
        let store = await makeStore()
        await store.unlock(password: "x")
        XCTAssertEqual(store.phase, .unlocked)
        XCTAssertEqual(store.items.count, 6)
        XCTAssertEqual(store.error, "Items not shown because they could not be read: 3")
    }

    func testBrokenNode() async throws {
        try "#!/no/such/node\n".write(to: file("state-bw"), atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file("state-bw").path)
        let store = await makeStore()
        XCTAssertEqual(store.phase, .brokenCLI)
        XCTAssertEqual(store.setupStep.command, "/x/brew reinstall node bitwarden-cli")
    }

    func testPasswordChangedElsewhere() async throws {
        let store = await makeStore()
        await store.unlock(password: "x")
        try Data().write(to: file("stamp-changed"))
        await store.sync()
        XCTAssertEqual(store.phase, .needsLogin)
        XCTAssertTrue(store.items.isEmpty)
    }

    func testUpdateReportsHomebrewError() async throws {
        try "#!/bin/bash\necho 'Error: no space left' >&2\nexit 1\n".write(to: file("fake-brew"), atomically: true, encoding: .utf8)
        do {
            try await BWClient(executable: nil, brew: self.file("fake-brew").path).upgradeCLI()
            XCTFail("expected an error")
        } catch { XCTAssertEqual(error as? BWError, .failed("Error: no space left")) }
    }

    // MARK: Finding `bw` outside Homebrew's folders

    private func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
    }

    private func suitable(session: Bool = true) -> String {
        """
        #!/bin/bash
        case "$NODE_OPTIONS" in *MENUVAULTREADY*) \(session ? "printf MENUVAULTREADY" : "echo 2026.11.2"); exit ;; esac
        case "$1" in --version) echo 2026.11.2 ;; status) echo '{"status":"locked"}' ;; esac
        """
    }

    private func missingStore(folders: [URL] = [], shell: String? = nil) async -> (VaultStore, UserDefaults) {
        let defaults = testDefaults()
        defaults.set("en", forKey: "language")
        let paths = folders.map(\.path)
        let client = BWClient(executable: nil, brew: "/x/brew", otherFolders: paths, shell: shell, defaults: defaults)
        let store = VaultStore(client: client, defaults: defaults, vault: FakeVault())
        await store.checkStatus()
        return (store, defaults)
    }

    func testCommonFolders() throws {
        for version in ["v9.1.0", "v22.3.0"] { try write("", to: file(".nvm/versions/node/\(version)/bin/bw")) }
        let folders = BWClient.commonFolders(home: directory.path)
        XCTAssertEqual(folders.filter { $0.contains(".nvm") }.map { $0.contains("v22") }, [true, false])
        XCTAssertTrue(folders.contains(directory.path + "/.npm-global/bin"))
    }

    func testSearchSkipsOtherPrograms() async throws {
        try write("#!/bin/bash\necho hello\n", to: file("a/bw"))
        try write(suitable(), to: file("b/bw"))
        let (store, defaults) = await missingStore(folders: [file("none"), file("a"), file("b")])
        XCTAssertEqual(store.phase, .locked)
        XCTAssertEqual(defaults.string(forKey: "bwPath"), file("b/bw").path)
        // Once it is gone, the app asks again.
        try FileManager.default.removeItem(at: file("b/bw"))
        await store.checkStatus()
        XCTAssertEqual(store.phase, .missingCLI)
    }

    func testChosenFileIsChecked() async throws {
        let (store, defaults) = await missingStore()
        XCTAssertEqual(store.phase, .missingCLI)
        let started = file("started").path
        for name in ["other", "X.app/bw"] {
            try write("#!/bin/bash\ntouch '\(started)'\n", to: file(name))
            await store.useTool(file(name).path)
            XCTAssertEqual(store.toolError, "This file is not Bitwarden’s bw tool.")
            XCTAssertFalse(FileManager.default.fileExists(atPath: started), "must not be started")
        }
        try write("#!/bin/bash\necho 1.0\n", to: file("c/bw"))
        await store.useTool(file("c/bw").path)
        XCTAssertEqual(store.toolError, "This file is not Bitwarden’s bw tool.")
        try write(suitable(session: false), to: file("c/bw"))
        await store.useTool(file("c/bw").path)
        XCTAssertEqual(store.toolError, S.unsupportedCLI)
        XCTAssertNil(defaults.string(forKey: "bwPath"))
        XCTAssertEqual(store.phase, .missingCLI)
        try write(suitable(), to: file("c/bw"))
        await store.useTool(file("c/bw").path)
        XCTAssertNil(store.toolError)
        XCTAssertEqual(store.phase, .locked)
    }

    func testAskShell() async throws {
        try write(suitable(), to: file("d/bw"))
        try write("#!/bin/bash\necho welcome\necho MENUVAULTBW\necho '\(file("d/bw").path)'\necho MENUVAULTNODE\necho /n/bin/node\n", to: file("shell"))
        let (store, defaults) = await missingStore(shell: file("shell").path)
        await store.useTool(nil)
        XCTAssertEqual(store.phase, .locked)
        XCTAssertEqual(defaults.string(forKey: "bwNodeFolder"), "/n/bin")
        try write("#!/bin/bash\necho MENUVAULTBW\necho 'alias bw=ls'\necho MENUVAULTNODE\n", to: file("shell"))
        let (other, _) = await missingStore(shell: file("shell").path)
        await other.useTool(nil)
        XCTAssertEqual(other.phase, .missingCLI)
        XCTAssertEqual(other.toolError, "Terminal could not find bw either.")
    }

    /// Real shell and real `bw`; run only with an empty home folder (CFFIXED_USER_HOME) so that no real vault is touched.
    func testLiveShell() async throws {
        let environment = ProcessInfo.processInfo.environment
        guard environment["LIVE_BW"] != nil, environment["CFFIXED_USER_HOME"] != nil else { throw XCTSkip("LIVE_BW not set") }
        let (store, defaults) = await missingStore(shell: "/bin/zsh")
        let start = Date()
        await store.useTool(nil)
        print("LIVE:", defaults.string(forKey: "bwPath") ?? "-", store.phase, store.toolError ?? "-", Date().timeIntervalSince(start))
        XCTAssertEqual(store.phase, .needsLogin)
    }

    // MARK: Notes, custom fields and new items

    func testNotesAndCustomFields() async throws {
        let store = await makeStore()
        await store.unlock(password: "x")
        store.filter = .notes
        XCTAssertEqual(store.results.map(\.name), ["Secure note"])
        XCTAssertEqual(store.results.first?.notes, "secret")
        let fields = try XCTUnwrap(store.items.first { $0.id == "1" }?.fields)
        XCTAssertEqual(fields.map(\.isHidden), [false, true, false, false])
        XCTAssertTrue(fields[2].isBoolean)
        XCTAssertEqual(fields[3].title, S.customField)
        XCTAssertEqual(fields[3].linkedTitle, S.username)
    }

    private func created() throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file("created.json"))) as? [String: Any])
    }

    func testCreateLogin() async throws {
        let store = await makeStore()
        await store.unlock(password: "x")
        store.startDraft()
        await store.saveDraft()
        XCTAssertEqual(store.draftError, S.nameMissing)
        store.draft?.name = " Yeni \"hesap\" "
        store.draft?.totp = "not a key!"
        await store.saveDraft()
        XCTAssertEqual(store.draftError, S.totpUnreadable)
        store.draft?.totp = ""
        store.draft?.username = "demo"
        store.draft?.password = " p'ğ\\ "
        store.draft?.website = "example.com"
        store.draft?.notes = "a\nb"
        // Values are copied from another app, so the window closes in between.
        store.panelClosed()
        XCTAssertNotNil(store.draft)
        await store.saveDraft()
        XCTAssertNil(store.draft)
        XCTAssertNil(store.draftError)
        XCTAssertEqual(store.openItem?.id, "new")
        XCTAssertEqual(store.openItem?.name, "Yeni \"hesap\"")
        XCTAssertEqual(store.openItem?.login?.password, " p'ğ\\ ")
        XCTAssertEqual(store.openItem?.iconHost, "example.com")
        XCTAssertEqual(store.openItem?.notes, "a\nb")
        XCTAssertEqual(store.items.count, 7)
        XCTAssertEqual(try String(contentsOf: file("create-arguments"), encoding: .utf8), "create item\n", "the item must not be an argument")
        XCTAssertNil((try created()["login"] as? [String: Any])?["totp"])
    }

    func testCreateCardAndNote() async throws {
        let store = await makeStore()
        await store.unlock(password: "x")
        store.filter = .cards
        store.startDraft()
        XCTAssertEqual(store.draft?.kind, .card)
        store.draft?.name = "Card"
        store.draft?.cardNumber = "5555 5555 5555 4444"
        store.draft?.cardExpiry = "13/30"
        await store.saveDraft()
        XCTAssertEqual(store.draftError, S.cardExpiryInvalid)
        store.draft?.cardExpiry = "03/30"
        await store.saveDraft()
        XCTAssertEqual(store.openItem?.card?.summary, "Mastercard · •••• 4444")
        XCTAssertEqual(store.openItem?.card?.expiry, "03/30")
        XCTAssertEqual(store.openItem?.card?.expYear, "2030")
        store.closeItem()
        store.filter = .notes
        store.startDraft()
        store.draft?.name = "Note"
        store.draft?.password = "typed before switching the kind"
        store.draft?.notes = "text"
        await store.saveDraft()
        XCTAssertEqual(store.openItem?.isNote, true)
        XCTAssertNil(try created()["login"])
    }

    func testCreateFailureKeepsForm() async throws {
        let store = await makeStore()
        await store.unlock(password: "x")
        store.startDraft()
        store.draft?.name = "A"
        try "".write(to: file("create-fails"), atomically: true, encoding: .utf8)
        await store.saveDraft()
        XCTAssertEqual(store.draftError, BWError.offline.localizedDescription)
        XCTAssertEqual(store.draft?.name, "A")
        XCTAssertFalse(store.savingDraft)
        try FileManager.default.removeItem(at: file("create-fails"))
        // Locking discards the form, even while it is being saved.
        try "0.5".write(to: file("create-delay"), atomically: true, encoding: .utf8)
        let saving = Task { await store.saveDraft() }
        while !store.savingDraft { await Task.yield() }
        try await Task.sleep(for: .milliseconds(200))
        store.lock()
        XCTAssertNil(store.draft)
        await saving.value
        XCTAssertEqual(store.phase, .locked)
        XCTAssertNil(store.openItem)
        XCTAssertTrue(store.items.isEmpty)
        // The session is gone; the vault locks instead of showing old data.
        await store.unlock(password: "x")
        store.startDraft()
        store.draft?.name = "B"
        try FileManager.default.removeItem(at: file("session"))
        await store.saveDraft()
        XCTAssertEqual(store.phase, .locked)
        XCTAssertNil(store.draft)
    }

    func testCreateWithCustomFields() async throws {
        let store = await makeStore()
        await store.unlock(password: "x")
        store.startDraft()
        store.draft?.name = "A"
        store.draft?.fields = [.init(name: " Customer ", value: "42"), .init(kind: .hidden, name: "PIN", value: " 9 "), .init(kind: .boolean, name: "On", value: "text typed before"), .init()]
        await store.saveDraft()
        let fields = try XCTUnwrap(store.openItem?.fields)
        XCTAssertEqual(fields.map(\.name), ["Customer", "PIN", "On"])
        XCTAssertEqual(fields.map(\.value), ["42", " 9 ", "false"])
        XCTAssertEqual(fields.map(\.type), [0, 1, 2])
    }

    private func rawItem(_ id: String) throws -> NSMutableDictionary {
        let all = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file("items.json")), options: .mutableContainers) as? [NSMutableDictionary])
        return try XCTUnwrap(all.first { $0["id"] as? String == id })
    }

    /// Everything the form does not show has to survive an edit.
    func testEditKeepsTheRest() async throws {
        var items = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file("items.json"))) as? [[String: Any]])
        let rest: [String: Any] = ["folderId": "f", "organizationId": NSNull(), "collectionIds": ["c"], "favorite": true, "passwordHistory": [["password": "old", "lastUsedDate": "2026-01-01T00:00:00.000Z"]]]
        items[0].merge(rest) { $1 }
        items[0]["login"] = ["username": "demo", "password": "p", "totp": "unreadable!", "fido2Credentials": [["credentialId": "k", "counter": "0"]],
                             "uris": [["match": 1, "uri": "https://a.com"], ["match": NSNull(), "uri": "https://b.com"]]] as [String: Any]
        try JSONSerialization.data(withJSONObject: items).write(to: file("items.json"))
        let store = await makeStore()
        await store.unlock(password: "x")

        // Without changes nothing is sent.
        store.open(try XCTUnwrap(store.items.first { $0.id == "1" }))
        store.startEditing()
        XCTAssertNil(store.openItem)
        await store.saveDraft()
        XCTAssertNil(store.draft)
        XCTAssertEqual(store.openItem?.id, "1")
        XCTAssertFalse(FileManager.default.fileExists(atPath: file("edited.json").path))

        let expected = try rawItem("1")
        store.startEditing()
        store.draft?.username = "new user"
        store.draft?.website = "https://c.com"
        await store.saveDraft()
        XCTAssertNil(store.draftError)
        let login = try XCTUnwrap(expected["login"] as? NSMutableDictionary)
        login["username"] = "new user"
        (login["uris"] as? [NSMutableDictionary])?.first?["uri"] = "https://c.com"
        XCTAssertEqual(try rawItem("1"), expected)
        XCTAssertEqual(store.openItem?.username, "new user")
        XCTAssertEqual(store.items.count, 6)
        XCTAssertEqual(try String(contentsOf: file("edit-arguments"), encoding: .utf8), "edit item 1\n")

        // Emptied values are really removed.
        store.startEditing()
        store.draft?.password = ""
        store.draft?.notes = ""
        store.draft?.fields.removeAll { $0.name == "PIN" }
        await store.saveDraft()
        login["password"] = NSNull()
        expected["notes"] = NSNull()
        expected["fields"] = (expected["fields"] as? [NSDictionary])?.filter { $0["name"] as? String != "PIN" }
        XCTAssertEqual(try rawItem("1"), expected)
        store.startEditing()
        store.draft?.fields.removeAll()
        store.draft?.totp = "still unreadable!"
        await store.saveDraft()
        XCTAssertEqual(store.draftError, S.totpUnreadable)
        store.draft?.totp = ""
        await store.saveDraft()
        XCTAssertEqual(store.openItem?.fields, [])
        XCTAssertFalse(store.openItem?.hasTOTP ?? true)
    }

    func testEditCard() async throws {
        let store = await makeStore()
        await store.unlock(password: "x")
        store.open(try XCTUnwrap(store.items.first { $0.id == "5" }))
        let before = try rawItem("5")
        store.startEditing()
        XCTAssertEqual(store.draft?.cardExpiry, "03/30")
        store.draft?.cardCode = "999"
        await store.saveDraft()
        (before["card"] as? NSMutableDictionary)?["code"] = "999"
        XCTAssertEqual(try rawItem("5"), before)
        store.startEditing()
        store.draft?.cardNumber = "5555555555554444"
        await store.saveDraft()
        XCTAssertEqual(store.openItem?.card?.brand, "Mastercard")
    }

    func testEditConflict() async throws {
        let store = await makeStore()
        await store.unlock(password: "x")
        func startEditing() throws {
            store.open(try XCTUnwrap(store.items.first { $0.id == "1" }))
            store.startEditing()
            store.draft?.notes = "mine"
        }
        // Changed on the server, which `bw` does not know yet.
        try startEditing()
        try "".write(to: file("out-of-date"), atomically: true, encoding: .utf8)
        await store.saveDraft()
        XCTAssertEqual(store.draftError, S.itemChanged)
        XCTAssertEqual(store.draft?.notes, "mine")
        try FileManager.default.removeItem(at: file("out-of-date"))
        store.discardDraft()
        // Changed by a sync that ran while the form was open.
        try startEditing()
        let text = try String(contentsOf: file("items.json"), encoding: .utf8)
        try text.replacingOccurrences(of: "gh-password", with: "theirs").write(to: file("items.json"), atomically: true, encoding: .utf8)
        await store.saveDraft()
        XCTAssertEqual(store.draftError, S.itemChanged)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file("edited.json").path), "nothing may be overwritten")
        while store.syncing || store.items.first(where: { $0.id == "1" })?.login?.password != "theirs" { try await Task.sleep(for: .milliseconds(20)) }
        store.discardDraft()
        XCTAssertEqual(store.openItem?.login?.password, "theirs")
    }

    /// With "master password re-prompt", closing the window ends the confirmation but keeps the form.
    func testEditWithReprompt() async throws {
        let store = await makeStore()
        await store.unlock(password: "x")
        let item = try XCTUnwrap(store.items.first { $0.id == "2" })
        store.open(item)
        store.startEditing()
        XCTAssertNil(store.draft, "not before the password is confirmed")
        await store.confirmPending(password: "x")
        store.startEditing()
        store.draft?.notes = "typed"
        store.panelClosed()
        XCTAssertEqual(store.pendingItem?.id, "2")
        await store.confirmPending(password: "x")
        XCTAssertNil(store.pendingItem)
        XCTAssertNil(store.openItem)
        XCTAssertEqual(store.draft?.notes, "typed")
        await store.saveDraft()
        XCTAssertEqual(store.openItem?.notes, "typed")
        store.startEditing()
        store.draft?.notes = "again"
        store.panelClosed()
        store.cancelPending()
        XCTAssertNil(store.draft, "canceling must not lead to the form")
        XCTAssertNil(store.openItem)
    }

    func testRepromptEndsWhenClosedWhileConfirming() async throws {
        let store = await makeStore()
        await store.unlock(password: "x")
        store.open(try XCTUnwrap(store.items.first { $0.id == "2" }))
        await store.confirmPending(password: "x")
        store.startEditing()
        store.draft?.notes = "typed"
        store.panelClosed()
        for password in ["x", "wrong"] {
            let confirm = Task { await store.confirmPending(password: password) }
            while !store.verifying { await Task.yield() }
            store.panelClosed()
            await confirm.value
            XCTAssertEqual(store.pendingItem?.id, "2", "the next opening asks again")
            XCTAssertNil(store.error)
            XCTAssertEqual(store.phase, .unlocked)
        }
        await store.confirmPending(password: "x")
        XCTAssertNil(store.pendingItem)
        XCTAssertEqual(store.draft?.notes, "typed")
        // Closed and canceled while saving: the item must not open by itself.
        let save = Task { await store.saveDraft() }
        while !store.savingDraft { await Task.yield() }
        store.panelClosed()
        store.cancelPending()
        await save.value
        XCTAssertNil(store.draft)
        XCTAssertNil(store.openItem)
        XCTAssertNil(store.pendingItem)
        XCTAssertEqual(store.items.first { $0.id == "2" }?.notes, "typed")
    }

    /// Saving goes on in the background when closing the window locks the vault at the same moment.
    func testSaveGoesOnAfterLocking() async throws {
        for touchID in [false, true] {
            let vault = FakeVault(), store = await makeStore(vault: vault)
            store.autoLockSeconds = 0
            if touchID { store.setTouchID(true) }
            /// `bw lock` runs on its own after locking; a password typed by hand always comes later than that.
            func waitForLock() async throws {
                for _ in 0..<500 where !touchID && FileManager.default.fileExists(atPath: file("session").path) { try await Task.sleep(for: .milliseconds(10)) }
                XCTAssertEqual(FileManager.default.fileExists(atPath: file("session").path), touchID, "without Touch ID, locking still revokes the session")
            }
            func saveAndClose(after delay: Int) async throws {
                let save = Task { await store.saveDraft() }
                while !store.savingDraft { await Task.yield() }
                try await Task.sleep(for: .milliseconds(delay))
                store.panelClosed()
                XCTAssertEqual(store.phase, .locked)
                XCTAssertTrue(store.items.isEmpty)
                XCTAssertNil(store.draft)
                await save.value
                try await waitForLock()
            }
            for delay in [0, 30, 80] {
                await store.unlock(password: "x")
                let note = "edited \(touchID) \(delay)"
                store.open(try XCTUnwrap(store.items.first { $0.id == "1" }))
                store.startEditing()
                store.draft?.notes = note
                try await saveAndClose(after: delay)
                XCTAssertNil(store.error)
                XCTAssertEqual(try rawItem("1")["notes"] as? String, note)
                if touchID {
                    // The list kept in memory is older than the edit.
                    await store.unlockWithTouchID()
                    XCTAssertEqual(store.items.first { $0.id == "1" }?.notes, note)
                    store.lock()
                }
            }
            // Touch ID opens the older list while saving still goes on.
            if touchID {
                await store.unlock(password: "x")
                store.open(try XCTUnwrap(store.items.first { $0.id == "1" }))
                store.startEditing()
                store.draft?.notes = "late"
                let save = Task { await store.saveDraft() }
                while !store.savingDraft { await Task.yield() }
                store.panelClosed()
                await store.unlockWithTouchID()
                await save.value
                while store.syncing { try await Task.sleep(for: .milliseconds(10)) }
                XCTAssertEqual(store.items.first { $0.id == "1" }?.notes, "late")
                store.lock()
            }
            // A failure is reported when the window opens, and once more after unlocking.
            try "".write(to: file("out-of-date"), atomically: true, encoding: .utf8)
            await store.unlock(password: "x")
            store.open(try XCTUnwrap(store.items.first { $0.id == "1" }))
            store.startEditing()
            store.draft?.notes = "lost"
            try await saveAndClose(after: 0)
            XCTAssertEqual(store.error, S.itemNotSaved)
            store.panelClosed()
            await store.unlock(password: "x")
            XCTAssertEqual(store.error, S.itemNotSaved)
            store.lock()
            try await waitForLock()
            await store.unlock(password: "x")
            XCTAssertNil(store.error)
            store.lock()
            try FileManager.default.removeItem(at: file("out-of-date"))
        }
    }

    /// Passwords and recovery codes are often typed into notes; macOS must not change them.
    func testTypedTextIsNotChanged() async throws {
        let before = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
        defer { UserDefaults.standard.setVolatileDomain(before, forName: UserDefaults.argumentDomain) }
        turnOffTextChanges()
        let store = await makeStore()
        await store.unlock(password: "x")
        store.startDraft()
        let view = NSHostingView(rootView: PanelView(store: store, updates: UpdateStore(client: BWClient(executable: nil))))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 360, height: 480), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        defer { window.close() }
        try await Task.sleep(for: .milliseconds(300))
        view.layoutSubtreeIfNeeded()
        func all(_ view: NSView) -> [NSView] { [view] + view.subviews.flatMap(all) }
        let typed = "\"ab\" -- teh  kod--1.  omw i'm "
        func type(into text: NSTextView) async throws {
            XCTAssertFalse(text.isAutomaticQuoteSubstitutionEnabled || text.isAutomaticDashSubstitutionEnabled || text.isAutomaticTextReplacementEnabled
                || text.isAutomaticSpellingCorrectionEnabled)
            for character in typed {
                text.insertText(String(character), replacementRange: text.selectedRange())
                try await Task.sleep(for: .milliseconds(15))
            }
            try await Task.sleep(for: .milliseconds(600))
        }
        let note = try XCTUnwrap(all(view).compactMap { $0 as? NSTextView }.first { $0.enclosingScrollView != nil && !$0.isFieldEditor })
        window.makeFirstResponder(note)
        try await type(into: note)
        XCTAssertEqual(store.draft?.notes, typed)
        let name = try XCTUnwrap(all(view).compactMap { $0 as? NSTextField }.first(where: \.isEditable))
        window.makeFirstResponder(name)
        try await type(into: try XCTUnwrap(name.currentEditor() as? NSTextView))
        XCTAssertEqual(store.draft?.name, typed)
        XCTAssertFalse(NSSpellChecker.isAutomaticCapitalizationEnabled || NSSpellChecker.isAutomaticPeriodSubstitutionEnabled)
    }

    /// The note box grows with its text, and the form follows the cursor.
    func testNoteBoxGrows() async throws {
        let store = await makeStore()
        await store.unlock(password: "x")
        store.startDraft()
        let view = NSHostingView(rootView: PanelView(store: store, updates: UpdateStore(client: BWClient(executable: nil))))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 360, height: 480), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        defer { window.close() }
        func editor(_ view: NSView) -> NSTextView? {
            if let text = view as? NSTextView, text.enclosingScrollView != nil, !text.isFieldEditor { return text }
            return view.subviews.lazy.compactMap(editor).first
        }
        func settle() async throws {
            try await Task.sleep(for: .milliseconds(300))
            view.layoutSubtreeIfNeeded()
        }
        try await settle()
        let text = try XCTUnwrap(editor(view)), scroll = try XCTUnwrap(text.enclosingScrollView)
        XCTAssertEqual(scroll.frame.height, 96, accuracy: 1)
        let words = (1...120).map { "wörd\($0) " + String(repeating: "x", count: $0 % 17) }.joined(separator: " ")
        for note in [String(repeating: "line\n", count: 30), words, words + "\n\n" + words] {
            store.draft?.notes = note
            try await settle()
            XCTAssertEqual(text.string, note)
            let manager = try XCTUnwrap(text.textLayoutManager)
            manager.ensureLayout(for: manager.documentRange)
            let needed = manager.usageBoundsForTextContainer.height
            XCTAssertGreaterThanOrEqual(scroll.frame.height + 1, needed, "text must not be cut off")
            XCTAssertLessThan(scroll.frame.height, needed + 20)
        }
        window.makeFirstResponder(text)
        text.setSelectedRange(NSRange(location: (text.string as NSString).length, length: 0))
        for _ in 0..<5 { text.insertText("\nend", replacementRange: text.selectedRange()) }
        try await settle()
        XCTAssertTrue(store.draft?.notes.hasSuffix("end\nend") ?? false)
        // The last line ends where the text does.
        func lastLine() throws -> CGFloat { text.convert(NSPoint(x: 0, y: try XCTUnwrap(text.textLayoutManager).usageBoundsForTextContainer.maxY), to: nil).y }
        XCTAssertGreaterThan(try lastLine(), 50, "the last line must be above the buttons")
        XCTAssertLessThan(try lastLine(), 400)
        text.moveToBeginningOfDocument(nil)
        try await settle()
        let form = try XCTUnwrap(scroll.superview?.enclosingScrollView)
        let top = form.contentView.bounds.minY
        XCTAssertLessThan(try lastLine(), -500, "the form goes back to the first line")
        // With the pointer over the note, the form scrolls.
        let wheel = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: -80, wheel2: 0, wheel3: 0).flatMap(NSEvent.init(cgEvent:)))
        scroll.scrollWheel(with: wheel)
        try await settle()
        XCTAssertGreaterThan(form.contentView.bounds.minY, top + 20)
    }

    func testRandomPassword() {
        for _ in 0..<200 {
            let password = NewItem.randomPassword()
            XCTAssertEqual(password.count, 20)
            for test in [\Character.isLowercase, \.isUppercase, \.isNumber] { XCTAssertTrue(password.contains { $0[keyPath: test] }) }
            XCTAssertTrue(password.contains { "!@#$%^&*".contains($0) })
        }
        XCTAssertNotEqual(NewItem.randomPassword(), NewItem.randomPassword())
    }

    // MARK: Logging in

    private let us = VaultStore.servers.us

    func testLoginWithoutCode() async throws {
        let vault = FakeVault(), store = await makeStore("login-bw", vault: vault)
        store.setTouchID(true)
        XCTAssertEqual(store.phase, .needsLogin)
        await store.logIn(server: us, email: " plain@x.com ", password: "x")
        XCTAssertEqual(store.phase, .unlocked)
        XCTAssertEqual(store.items.count, 6)
        XCTAssertNil(store.loginStep)
        XCTAssertEqual(vault.stored, "NEW")
        let calls = try String(contentsOf: file("calls"), encoding: .utf8)
        XCTAssertFalse(calls.contains("plain@x.com"), "the email must not be an argument")
        XCTAssertFalse(calls.contains("config"), "the server did not change")
    }

    func testLoginCodes() async throws {
        for (email, step, code) in [("code@x.com", LoginProcess.Step.code, "123 456"), ("device@x.com", .newDeviceCode, "654321")] {
            try? FileManager.default.removeItem(at: file("session"))
            let store = await makeStore("login-bw")
            await store.logIn(server: us, email: email, password: "x")
            XCTAssertEqual(store.loginStep, step)
            XCTAssertFalse(store.loginBusy)
            // The code is looked up in another app, so the panel closes in between.
            store.panelClosed()
            await store.checkStatus()
            XCTAssertEqual(store.loginStep, step)
            await store.submitLoginCode("000000")
            XCTAssertEqual(store.loginError, S.loginWrongCode)
            XCTAssertNil(store.loginStep)
            XCTAssertEqual(store.phase, .needsLogin)
            await store.logIn(server: us, email: email, password: "x")
            await store.submitLoginCode(code)
            XCTAssertEqual(store.phase, .unlocked, email)
        }
    }

    func testLoginMethodChoice() async throws {
        let store = await makeStore("login-bw")
        await store.logIn(server: us, email: "both@x.com", password: "x")
        XCTAssertEqual(store.loginStep, .method(["Authenticator App", "Email"]))
        await store.chooseLoginMethod(1)
        XCTAssertEqual(try String(contentsOf: file("choice"), encoding: .utf8), "\u{1B}[B")
        XCTAssertEqual(store.loginStep, .code)
        await store.submitLoginCode("123456")
        XCTAssertEqual(store.phase, .unlocked)
    }

    func testLoginErrors() async throws {
        let store = await makeStore("login-bw")
        for (server, email, password, error) in [(us, "a@x.com", "wrong", S.loginWrongPassword), (us, "nobody", "x", S.loginEmailInvalid),
                                                 ("http://x.com", "a@x.com", "x", S.loginServerInvalid), (us, "passkey@x.com", "x", S.loginNeedsTerminal),
                                                 (us, "sso@x.com", "x", S.loginNeedsTerminal)] {
            await store.logIn(server: server, email: email, password: password)
            XCTAssertEqual(store.loginError, error, email)
            XCTAssertEqual(store.phase, .needsLogin)
            XCTAssertFalse(store.loginBusy)
        }
    }

    func testLoginServer() async throws {
        XCTAssertEqual(VaultStore.serverAddress(" vault.example.com/ "), "https://vault.example.com")
        XCTAssertNil(VaultStore.serverAddress("https://"))
        let store = await makeStore("login-bw")
        await store.logIn(server: VaultStore.servers.eu, email: "a@x.com", password: "wrong")
        XCTAssertEqual(try String(contentsOf: file("server"), encoding: .utf8), "https://vault.bitwarden.eu")
        await store.logIn(server: us, email: "a@x.com", password: "x")
        XCTAssertEqual(try String(contentsOf: file("server"), encoding: .utf8), "https://bitwarden.com")
        XCTAssertEqual(store.phase, .unlocked)
    }

    func testLoginCancelAndClose() async throws {
        let store = await makeStore("login-bw")
        await store.logIn(server: us, email: "code@x.com", password: "x")
        store.cancelLogin()
        XCTAssertNil(store.loginStep)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file("session").path))
        // Canceled while the server is being set.
        let early = Task { await store.logIn(server: VaultStore.servers.eu, email: "plain@x.com", password: "x") }
        while !store.loginBusy { await Task.yield() }
        store.cancelLogin()
        await early.value
        XCTAssertFalse(store.loginBusy)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file("session").path))
        // A login that ends after closing must not leave the vault open.
        store.autoLockSeconds = 5
        let login = Task { await store.logIn(server: us, email: "slow@x.com", password: "x") }
        try await Task.sleep(for: .milliseconds(400))
        store.panelClosed()
        await login.value
        store.tick(now: Date().addingTimeInterval(5))
        XCTAssertEqual(store.phase, .locked)
        XCTAssertTrue(store.items.isEmpty)
        // The same when the vault locks as soon as the window closes.
        try? FileManager.default.removeItem(at: file("session"))
        let second = await makeStore("login-bw")
        second.autoLockSeconds = 0
        let slow = Task { await second.logIn(server: us, email: "slow@x.com", password: "x") }
        try await Task.sleep(for: .milliseconds(400))
        second.panelClosed()
        await slow.value
        XCTAssertEqual(second.phase, .locked)
        XCTAssertTrue(second.items.isEmpty)
    }

    /// The real `bw` against a local stand-in for the server. LIVE_LOGIN: kind of account, LIVE_TOOL: `bw`, LIVE_SERVER: address.
    func testLiveLogin() async throws {
        let environment = ProcessInfo.processInfo.environment
        guard let kind = environment["LIVE_LOGIN"], let tool = environment["LIVE_TOOL"], let server = environment["LIVE_SERVER"],
              environment["CFFIXED_USER_HOME"] != nil else { throw XCTSkip("LIVE_LOGIN not set") }
        let defaults = testDefaults()
        defaults.set("en", forKey: "language")
        let store = VaultStore(client: BWClient(executable: tool), defaults: defaults, vault: FakeVault(), icons: SiteIcons { _ in (Data(), 404) })
        await store.checkStatus()
        func logIn(_ password: String = "test-password ğ\"'") async {
            await store.logIn(server: server, email: "demo@example.com", password: password)
            print("LIVE \(kind): step=\(String(describing: store.loginStep)) phase=\(store.phase) error=\(store.loginError ?? "-")")
        }
        await logIn("wrong")
        XCTAssertEqual(store.loginError, S.loginWrongPassword)
        await logIn()
        if ["passkey", "sso"].contains(kind) { return XCTAssertEqual(store.loginError, S.loginNeedsTerminal) }
        func answer(_ code: String) async {
            if kind == "both" { await store.chooseLoginMethod(1) }
            await store.submitLoginCode(code)
        }
        if let code = ["app": "123456", "mail": "222222", "both": "222222", "yubikey": "222222", "device": "333333"][kind] {
            await answer("999999")
            XCTAssertEqual(store.loginError, S.loginWrongCode)
            await logIn()
            await answer(code)
        }
        print("LIVE \(kind): end phase=\(store.phase) items=\(store.items.map(\.name)) error=\(store.loginError ?? store.error ?? "-")")
        XCTAssertEqual(store.phase, .unlocked)
        XCTAssertEqual(store.items.map(\.name), ["Sample"])
        for kind in NewItem.Kind.allCases {
            store.closeItem()
            store.startDraft()
            store.draft?.kind = kind
            store.draft?.name = "New \(kind)"
            store.draft?.password = "ğ\"' $x"
            store.draft?.totp = "GEZDGNBVGY3TQOJQ"
            store.draft?.website = "example.com"
            store.draft?.cardNumber = "4111 1111 1111 1111"
            store.draft?.cardExpiry = "3/30"
            store.draft?.notes = "line 1\nline 2"
            await store.saveDraft()
            XCTAssertNil(store.draftError)
            XCTAssertEqual(store.openItem?.name, "New \(kind)")
        }
        await store.sync()
        print("LIVE \(kind): after sync items=\(store.items.map(\.name)) error=\(store.error ?? "-")")
        XCTAssertEqual(store.items.count, 4)
        XCTAssertEqual(store.items.first { $0.name == "New login" }?.login?.password, "ğ\"' $x")
        XCTAssertEqual(store.items.first { $0.name == "New card" }?.card?.brand, "Visa")
        XCTAssertEqual(store.items.first { $0.name == "New note" }?.notes, "line 1\nline 2")
        XCTAssertEqual(store.items.first { $0.name == "Sample" }?.fields?.map(\.value), ["42", "9876", nil])
        let client = BWClient(executable: tool)
        func raw() async throws -> NSMutableDictionary {
            let key = try await client.unlock(password: "test-password ğ\"'")
            let id = try XCTUnwrap(store.items.first { $0.name.hasPrefix("Sample") }?.id)
            let data = try await client.item(id, session: key)
            return try XCTUnwrap(JSONSerialization.jsonObject(with: data, options: .mutableContainers) as? NSMutableDictionary)
        }
        let before = try await raw()
        XCTAssertNotNil(before["folderId"] as? String)
        XCTAssertEqual(((before["login"] as? NSDictionary)?["fido2Credentials"] as? [Any])?.count, 1)
        XCTAssertEqual(((before["login"] as? NSDictionary)?["uris"] as? [Any])?.count, 2)
        store.lock()
        try await Task.sleep(for: .milliseconds(200))
        await store.unlock(password: "test-password ğ\"'")
        store.open(try XCTUnwrap(store.items.first { $0.name == "Sample" }))
        store.startEditing()
        store.draft?.name = "Sample 2"
        store.draft?.password = "changed"
        store.draft?.fields.append(.init(kind: .hidden, name: "Added", value: "ğ"))
        await store.saveDraft()
        print("LIVE \(kind): edited error=\(store.draftError ?? "-")")
        XCTAssertEqual(store.openItem?.name, "Sample 2")
        await store.sync()
        XCTAssertEqual(store.items.count, 4)
        let after = try await raw()
        XCTAssertEqual((after["login"] as? NSDictionary)?["password"] as? String, "changed")
        XCTAssertEqual((after["fields"] as? [NSDictionary])?.map { $0["value"] as? String }, ["42", "9876", nil, "ğ"])
        XCTAssertEqual((after["fields"] as? [NSDictionary])?[2]["linkedId"] as? Int, 100)
        XCTAssertEqual((after["passwordHistory"] as? [NSDictionary])?.map { $0["password"] as? String }, ["pw", "older"])
        for item in [before, after] {
            for key in ["name", "fields", "revisionDate", "passwordHistory"] { item.removeObject(forKey: key) }
            for key in ["password", "passwordRevisionDate"] { (item["login"] as? NSMutableDictionary)?.removeObject(forKey: key) }
        }
        XCTAssertEqual(before, after, "everything else must be unchanged")
        store.lock()
        // `bw lock` is queued first, as it is when someone types the password.
        try await Task.sleep(for: .milliseconds(200))
        await store.unlock(password: "test-password ğ\"'")
        XCTAssertEqual(store.phase, .unlocked)
    }
}
