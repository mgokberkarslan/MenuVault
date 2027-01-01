import AppKit
import Combine
import ServiceManagement
import SwiftUI

extension Notification.Name {
    static let panelDidOpen = Notification.Name("panelDidOpen")
    static let panelShouldClose = Notification.Name("panelShouldClose")
    static let chooseTool = Notification.Name("chooseTool")
    static let panelDidClose = Notification.Name("panelDidClose")
}

/// macOS would turn quotes and dashes into others, capitalize words or expand text shortcuts, which spoils passwords
/// and recovery codes. Applies only to this process; the settings of the Mac stay as they are.
func turnOffTextChanges() {
    var values = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
    for name in ["QuoteSubstitution", "DashSubstitution", "PeriodSubstitution", "SpellingCorrection", "Capitalization", "TextCompletion"] {
        values["NSAutomatic\(name)Enabled"] = false
    }
    values["NSUserDictionaryReplacementItemsEnabled"] = false
    UserDefaults.standard.setVolatileDomain(values, forName: UserDefaults.argumentDomain)
}

@MainActor
public func runMenuVault() {
    signal(SIGPIPE, SIG_IGN)
    turnOffTextChanges()
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let store: VaultStore
    private let updates: UpdateStore
    private let popover = NSPopover()
    private var statusItem: NSStatusItem!
    private var timer: Timer?
    private var lastClose = -TimeInterval.infinity
    private var lastUnlockEnd = -TimeInterval.infinity
    private var unlocking = false
    private var clickMonitor: Any?
    private var phaseObserver: AnyCancellable?
    private var languageObserver: AnyCancellable?
    private var screenLock: ScreenLockWatcher?

    override init() {
        // One client is shared so that updates and vault commands never overlap.
        let client = BWClient(otherFolders: BWClient.commonFolders(), shell: ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh", defaults: .standard)
        store = VaultStore(client: client)
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        updates = UpdateStore(client: client, app: version.map { .init(version: $0) })
        super.init()
        updates.willUpdate = { [store] in store.lock() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMainMenu()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusItemClicked)
        statusItem.button?.sendAction(on: [.leftMouseDown, .rightMouseUp])

        popover.behavior = .applicationDefined
        watchOutsideInteraction()
        popover.animates = false
        popover.delegate = self
        popover.contentSize = NSSize(width: 360, height: 480)
        popover.contentViewController = NSHostingController(rootView: PanelView(store: store, updates: updates))

        phaseObserver = store.$phase.sink { [weak self] phase in self?.phaseChanged(to: phase) }
        // @Published fires before the change; wait one turn so the icon label uses the new language.
        languageObserver = store.$language.dropFirst().receive(on: RunLoop.main).sink { [weak self] _ in
            guard let self else { return }
            self.updateIcon(self.store.phase)
        }
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.store.tick()
                self?.updates.tick()
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(willSleep), name: NSWorkspace.willSleepNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(userSwitched), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        screenLock = ScreenLockWatcher { [weak self] in
            self?.store.cancelLogin()
            self?.store.lock()
            self?.closePanel()
        }

        NotificationCenter.default.addObserver(self, selector: #selector(closePanel), name: .panelShouldClose, object: nil)

        NotificationCenter.default.addObserver(self, selector: #selector(chooseTool), name: .chooseTool, object: nil)

        registerLoginItemOnce()
        Task { await store.checkStatus() }
        showPanelOnFirstLaunch()
    }

    /// Without this, only a small icon appears in the menu bar and the app seems not to have opened.
    private func showPanelOnFirstLaunch() {
        let key = "didShowPanelOnce"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        Task {
            // The icon reaches its place in the menu bar shortly after launch; the panel is positioned relative to it.
            try? await Task.sleep(for: .milliseconds(500))
            showPanel()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.cancelLogin()
        store.clearClipboard()
    }

    /// Show the panel when the app is reopened from Finder.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPanel()
        return false
    }

    @objc private func willSleep() {
        store.cancelLogin()
        store.lock()
    }

    /// Fast user switching: another user's desktop is in front now.
    @objc private func userSwitched() {
        store.cancelLogin()
        store.lock()
        closePanel()
    }

    @objc private func statusItemClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showContextMenu()
        } else if popover.isShown {
            closePanel()
        } else if ProcessInfo.processInfo.systemUptime - lastClose > 0.4 {
            // Clicking the icon while the panel is open counts as an outside click and closes it just before this action;
            // the same click must not open it again.
            showPanel()
        }
    }

    private func showPanel() {
        guard let button = statusItem.button, !popover.isShown else { return }
        store.panelOpened()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        NSApp.activate(ignoringOtherApps: true)
        popover.contentViewController?.view.window?.makeKey()
        NotificationCenter.default.post(name: .panelDidOpen, object: nil)
        Task {
            if store.phase != .locked { await store.checkStatus() }
            guard popover.isShown, store.phase == .locked else { return }
            if store.touchIDReady { await store.unlockWithTouchID() } else { await store.checkStatus() }
        }
    }

    /// The Touch ID dialog takes focus; when it ends, the panel comes forward and focuses the password field.
    private func phaseChanged(to phase: VaultStore.Phase) {
        updateIcon(phase)
        let ended = unlocking && phase != .unlocking
        unlocking = phase == .unlocking
        guard ended else { return }
        lastUnlockEnd = ProcessInfo.processInfo.systemUptime
        focusPanel()
        // The closing system dialog may hand focus to the previous app; take it back once more.
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            if !unlocking { focusPanel() }
        }
    }

    private func focusPanel() {
        guard popover.isShown, let window = popover.contentViewController?.view.window, !window.isKeyWindow || !NSApp.isActive else { return }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKey()
        NotificationCenter.default.post(name: .panelDidOpen, object: nil)
    }

    /// The panel closes on an outside click or when another app is activated. NSPopover's own `.transient`
    /// behavior is not used because it also treats clicks in the Touch ID dialog as outside clicks.
    private func watchOutsideInteraction() {
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.popover.isShown, !self.unlocking else { return }
                self.closePanel()
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(otherAppActivated), name: NSWorkspace.didActivateApplicationNotification, object: nil)
    }

    @objc private func otherAppActivated(_ notification: Notification) {
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        guard popover.isShown, !unlocking, let app, app.activationPolicy == .regular,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              ProcessInfo.processInfo.systemUptime - lastUnlockEnd > 1 else { return }
        closePanel()
    }

    @objc private func closePanel() { popover.close() }

    func popoverDidClose(_ notification: Notification) {
        lastClose = ProcessInfo.processInfo.systemUptime
        store.panelClosed()
        NotificationCenter.default.post(name: .panelDidClose, object: nil)
    }

    private func showContextMenu() {
        let menu = NSMenu()
        if store.phase == .unlocked {
            menu.addItem(withTitle: S.lock, action: #selector(lockVault), keyEquivalent: "").target = self
            menu.addItem(.separator())
        }
        menu.addItem(withTitle: S.checkForUpdates, action: #selector(checkForUpdates), keyEquivalent: "").target = self
        menu.addItem(withTitle: S.quit, action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func checkForUpdates() {
        showPanel()
        Task { await updates.check(manual: true) }
    }

    @objc private func lockVault() { store.lock() }

    private func updateIcon(_ phase: VaultStore.Phase) {
        let unlocked = phase == .unlocked
        let label = unlocked ? S.iconUnlocked : S.iconLocked
        let image = NSImage(systemSymbolName: unlocked ? "key.fill" : "key", accessibilityDescription: label)
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.toolTip = label
    }

    /// Only the installed copy adds itself to the login items, on first launch; after that it is the user's setting.
    private func registerLoginItemOnce() {
        let key = "didRegisterLoginItem"
        guard Bundle.main.bundlePath.hasPrefix("/Applications/"), !UserDefaults.standard.bool(forKey: key) else { return }
        do {
            try SMAppService.mainApp.register()
            UserDefaults.standard.set(true, forKey: key)
        } catch {
            NSLog("Could not add to login items: \(error.localizedDescription)")
        }
    }

    /// The panel would close on a click in the file dialog, so it is closed first and comes back with the result.
    @objc private func chooseTool() {
        closePanel()
        let dialog = NSOpenPanel()
        dialog.message = S.chooseToolMessage
        dialog.showsHiddenFiles = true
        dialog.resolvesAliases = false
        dialog.treatsFilePackagesAsDirectories = false
        NSApp.activate(ignoringOtherApps: true)
        let path = dialog.runModal() == .OK ? dialog.url?.path : nil
        if let path { Task { await store.useTool(path) } }
        showPanel()
    }

    /// The menu is invisible, but shortcuts such as ⌘V do not work in text fields without it.
    /// ⌘Q deliberately closes only the panel instead of quitting.
    private func makeMainMenu() -> NSMenu {
        let main = NSMenu()
        let app = NSMenu()
        for key in ["q", "w"] {
            app.addItem(withTitle: "Close Panel", action: #selector(closePanel), keyEquivalent: key).target = self
        }
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        for submenu in [app, edit] {
            let item = NSMenuItem()
            item.submenu = submenu
            main.addItem(item)
        }
        return main
    }
}
