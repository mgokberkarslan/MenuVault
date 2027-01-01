import ServiceManagement
import SwiftUI

struct PanelView: View {
    @ObservedObject var store: VaultStore
    @ObservedObject var updates: UpdateStore

    var body: some View {
        VStack(spacing: 0) {
            HeaderView(store: store, updates: updates)
            Divider()
            if updates.state != .idle {
                UpdateBanner(updates: updates)
                Divider()
            }
            if let version = updates.newAppVersion {
                AppUpdateBanner(updates: updates, version: version)
                Divider()
            }
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .id(store.language) // Rebuilds all text when the language changes.
        .frame(width: 360, height: 480)
        .onExitCommand { NotificationCenter.default.post(name: .panelShouldClose, object: nil) }
    }

    @ViewBuilder private var content: some View {
        switch store.phase {
        case .checking:
            ProgressView()
        case .needsLogin:
            LoginView(store: store)
        case .missingCLI, .brokenCLI:
            let step = store.setupStep
            CommandHelpView(store: store, title: step.title, detail: step.detail, command: step.command)
        case .locked, .unlocking:
            PasswordPrompt(title: S.vaultLocked, button: S.unlock, busy: store.phase == .unlocking, error: store.error,
                           hint: store.touchIDEnabled && !store.touchIDReady ? S.touchIDHint : nil) { password in
                Task { await store.unlock(password: password) }
            }
        case .unlocked:
            if let pending = store.pendingItem {
                PasswordPrompt(title: S.passwordRequired(pending.name), button: S.verify, busy: store.verifying, error: store.error, cancel: store.cancelPending) { password in
                    Task { await store.confirmPending(password: password) }
                }
            } else if store.draft != nil {
                ItemForm(store: store)
            } else if let item = store.openItem {
                DetailView(store: store, item: item).id(item.id)
            } else {
                VaultListView(store: store)
            }
        }
    }
}

private struct AppUpdateBanner: View {
    @ObservedObject var updates: UpdateStore
    let version: String

    var body: some View {
        HStack(spacing: 8) {
            Text(S.appUpdateAvailable(version)).font(.callout).lineLimit(2)
            Spacer(minLength: 4)
            Button(S.download) { NSWorkspace.shared.open(UpdateStore.appPage) }.help(UpdateStore.appPage.absoluteString)
            Button { updates.dismissApp() } label: { Image(systemName: "xmark") }
                .buttonStyle(.borderless).help(S.close).accessibilityLabel(S.close)
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(.quaternary.opacity(0.5))
    }
}

private struct UpdateBanner: View {
    @ObservedObject var updates: UpdateStore

    var body: some View {
        HStack(spacing: 8) {
            if updates.isBusy { ProgressView().controlSize(.small) }
            Text(text).font(.callout).lineLimit(3)
            Spacer(minLength: 4)
            if case .available = updates.state, updates.canUpdate {
                Button(S.update) { Task { await updates.update() } }
                    .help(S.updateHelp)
            }
            if !updates.isBusy {
                Button { updates.dismiss() } label: { Image(systemName: "xmark") }
                    .buttonStyle(.borderless).help(S.close).accessibilityLabel(S.close)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(.quaternary.opacity(0.5))
    }

    private var text: String {
        switch updates.state {
        case .idle: ""
        case .checking: S.checkingUpdates
        case .updating: S.updating
        case .upToDate(let version): S.upToDate(version)
        case .available(let version): S.updateAvailable(version) + (updates.canUpdate ? "" : "\n" + S.updateYourself)
        case .updated(let version): S.updated(version)
        case .failed(let message): message
        }
    }
}

private struct HeaderView: View {
    @ObservedObject var store: VaultStore
    @ObservedObject var updates: UpdateStore
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        HStack(spacing: 10) {
            Text(S.appName).font(.headline)
            Spacer()
            if store.phase == .unlocked {
                Button { store.startDraft() } label: { Image(systemName: "plus") }
                    .help(S.newItem).accessibilityLabel(S.newItem).disabled(store.draft != nil)
                if store.syncing {
                    ProgressView().controlSize(.small)
                } else {
                    Button { Task { await store.sync() } } label: { Image(systemName: "arrow.clockwise") }
                        .help(S.syncNow).accessibilityLabel(S.syncNow)
                }
                Button {
                    store.lock()
                    // The fingerprint is requested when the panel opens; if it stayed open, it would be requested right after locking.
                    if store.touchIDReady { NotificationCenter.default.post(name: .panelShouldClose, object: nil) }
                } label: { Image(systemName: "lock") }
                    .help(S.lock).accessibilityLabel(S.lock)
            }
            Menu {
                Picker(S.autoLock, selection: $store.autoLockSeconds) {
                    Text(S.whenWindowCloses).tag(0)
                    Text(S.after5Seconds).tag(5)
                    Text(S.after15Seconds).tag(15)
                    Text(S.after30Seconds).tag(30)
                    Text(S.after1Minute).tag(60)
                    Text(S.after15Minutes).tag(15 * 60)
                    Text(S.after1Hour).tag(60 * 60)
                }
                Picker(S.clearClipboard, selection: $store.clipboardSeconds) {
                    Text(S.after15Seconds).tag(15)
                    Text(S.after30Seconds).tag(30)
                    Text(S.after1Minute).tag(60)
                    Text(S.never).tag(0)
                }
                Toggle(S.unlockWithTouchID, isOn: Binding(get: { store.touchIDEnabled }, set: store.setTouchID))
                    .disabled(!store.touchIDEnabled && !store.touchIDAvailable)
                Toggle(S.showIcons, isOn: $store.showIcons)
                Toggle(S.openAtLogin, isOn: Binding(get: { launchAtLogin }, set: setLaunchAtLogin))
                Picker(S.language, selection: $store.language) {
                    ForEach(AppLanguage.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Divider()
                Button(S.checkForUpdates) { Task { await updates.check(manual: true) } }.disabled(updates.isBusy)
                Button(S.quit) { NSApp.terminate(nil) }
            } label: { Image(systemName: "gearshape") }
                .menuIndicator(.hidden).fixedSize()
                .help(S.settings).accessibilityLabel(S.settings)
        }
        .buttonStyle(.borderless)
        .menuStyle(.borderlessButton)
        .padding(.horizontal, 14).padding(.vertical, 10)
        .onAppear { launchAtLogin = SMAppService.mainApp.status == .enabled }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            store.error = S.loginItemFailed(error.localizedDescription)
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
        if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }
}

private struct CommandHelpView: View {
    @ObservedObject var store: VaultStore
    let title: String, detail: String, command: String
    var note: String?

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "terminal").font(.system(size: 34)).foregroundStyle(.secondary)
            Text(title).font(.title3.weight(.semibold))
            Text(detail).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Text(command).font(.callout.monospaced()).textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 7))
            Button(S.copy) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(command, forType: .string)
            }
            Button(S.checkAgain) { Task { await store.checkStatus() } }.padding(.top, 8)
            if store.phase == .missingCLI { findTool }
            if let note {
                Text(note).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .textSelection(.enabled).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
            }
        }
        .padding(24)
    }
}

private extension CommandHelpView {
    /// For a `bw` that is installed somewhere the app did not look.
    var findTool: some View {
        VStack(spacing: 8) {
            Divider()
            if store.findingTool {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(S.checkingTool).font(.callout).foregroundStyle(.secondary)
                }
            } else {
                Text(S.installedElsewhere).font(.callout).foregroundStyle(.secondary)
                HStack {
                    Button(S.chooseTool) { NotificationCenter.default.post(name: .chooseTool, object: nil) }
                    Button(S.askShell) { Task { await store.useTool(nil) } }.help(S.askShellHelp)
                }
            }
            if let message = store.toolError {
                Text(message).font(.callout).foregroundStyle(.red).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct LoginView: View {
    private enum Server: Hashable { case us, eu, own }
    private enum Field { case address, email, password, code }

    @ObservedObject var store: VaultStore
    @State private var server = Server.us
    @State private var address = ""
    @State private var email = ""
    @State private var password = ""
    @State private var code = ""
    @State private var inTerminal = false
    @FocusState private var focused: Field?

    var body: some View {
        Group {
            if inTerminal {
                let step = store.setupStep
                VStack(spacing: 0) {
                    CommandHelpView(store: store, title: step.title, detail: step.detail, command: step.command, note: S.loginServerNote)
                    Button(S.loginHere) { inTerminal = false }.buttonStyle(.link)
                }
            } else {
                VStack(spacing: 12) { content }.padding(28)
            }
        }
        .onAppear(perform: prepare)
        .onChange(of: store.loginStep) { _, _ in
            code = ""
            password = ""
            prepareFocus()
        }
        .onChange(of: store.loginError) { _, error in if error != nil { prepareFocus() } }
        .onReceive(NotificationCenter.default.publisher(for: .panelDidOpen)) { _ in prepareFocus() }
        .onReceive(NotificationCenter.default.publisher(for: .panelDidClose)) { _ in password = "" }
    }

    @ViewBuilder private var content: some View {
        switch store.loginStep {
        case .method(let names):
            title(S.loginMethodTitle, icon: "lock.shield")
            ForEach(Array(names.enumerated()), id: \.offset) { index, name in
                Button { Task { await store.chooseLoginMethod(index) } } label: { Text(S.loginMethod(name)).frame(maxWidth: .infinity) }
                    .controlSize(.large).disabled(store.loginBusy)
            }
            if store.loginBusy { ProgressView().controlSize(.small) }
            cancelButton
        case .code: codeForm(S.loginCodeTitle, detail: S.loginCodeDetail)
        case .newDeviceCode: codeForm(S.loginDeviceTitle, detail: S.loginDeviceDetail)
        case .done, nil: form
        }
    }

    @ViewBuilder private var form: some View {
        title(S.loginFormTitle, icon: "person.crop.circle")
        Picker(S.loginServer, selection: $server) {
            Text("bitwarden.com").tag(Server.us)
            Text("bitwarden.eu").tag(Server.eu)
            Text(S.loginOwnServer).tag(Server.own)
        }
        .disabled(store.loginBusy)
        Group {
            if server == .own {
                TextField("https://vault.example.com", text: $address).focused($focused, equals: .address).onSubmit { focused = .email }
            }
            TextField(S.loginEmail, text: $email).textContentType(.username).focused($focused, equals: .email).onSubmit { focused = .password }
            SecureField(S.masterPassword, text: $password).focused($focused, equals: .password).onSubmit(logIn)
        }
        .textFieldStyle(.roundedBorder).controlSize(.large).disabled(store.loginBusy)
        errorText
        Button(action: logIn) { label(S.logIn) }
            .buttonStyle(.borderedProminent).controlSize(.large)
            .disabled(store.loginBusy || email.isEmpty || password.isEmpty || (server == .own && address.isEmpty))
        Button(S.loginInTerminal) { inTerminal = true }.buttonStyle(.link).disabled(store.loginBusy).help(S.loginInTerminalHelp)
    }

    @ViewBuilder private func codeForm(_ text: String, detail: String) -> some View {
        title(text, icon: "lock.shield")
        Text(detail).foregroundStyle(.secondary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        TextField(S.loginCode, text: $code).textContentType(.oneTimeCode)
            .textFieldStyle(.roundedBorder).controlSize(.large)
            .focused($focused, equals: .code).onSubmit(sendCode).disabled(store.loginBusy)
        errorText
        HStack {
            cancelButton
            Button(action: sendCode) { label(S.verify) }
                .buttonStyle(.borderedProminent).disabled(store.loginBusy || code.isEmpty)
        }
        .controlSize(.large)
    }

    private func title(_ text: String, icon: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 34)).foregroundStyle(.secondary)
            Text(text).font(.title3.weight(.semibold)).multilineTextAlignment(.center)
        }
    }

    @ViewBuilder private var errorText: some View {
        if let error = store.loginError {
            Text(error).font(.callout).foregroundStyle(.red).multilineTextAlignment(.center).lineLimit(4).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var cancelButton: some View { Button(S.cancel) { store.cancelLogin() }.keyboardShortcut(.cancelAction) }

    @ViewBuilder private func label(_ text: String) -> some View {
        if store.loginBusy { ProgressView().controlSize(.small) } else { Text(text) }
    }

    private func prepare() {
        switch store.server {
        case nil, "", "https://bitwarden.com", VaultStore.servers.us: server = .us
        case VaultStore.servers.eu: server = .eu
        case let other?:
            server = .own
            address = other
        }
        prepareFocus()
    }

    private func prepareFocus() {
        switch store.loginStep {
        case .code, .newDeviceCode: focused = .code
        case .method: focused = nil
        case .done, nil: focused = email.isEmpty ? .email : .password
        }
    }

    private func logIn() {
        let chosen = switch server {
        case .us: VaultStore.servers.us
        case .eu: VaultStore.servers.eu
        case .own: address
        }
        Task { await store.logIn(server: chosen, email: email, password: password) }
    }

    private func sendCode() { Task { await store.submitLoginCode(code) } }
}

private struct PasswordPrompt: View {
    let title: String, button: String
    let busy: Bool
    let error: String?
    var hint: String?
    var cancel: (() -> Void)?
    let submit: (String) -> Void

    @State private var password = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "lock.fill").font(.system(size: 34)).foregroundStyle(.secondary)
            Text(title).font(.title3.weight(.semibold)).multilineTextAlignment(.center)
            SecureField(S.masterPassword, text: $password)
                .textFieldStyle(.roundedBorder).controlSize(.large)
                .focused($focused).onSubmit(send).disabled(busy)
            if let error {
                Text(error).font(.callout).foregroundStyle(.red).multilineTextAlignment(.center).lineLimit(4)
            }
            HStack {
                if let cancel { Button(S.cancel, action: cancel).keyboardShortcut(.cancelAction) }
                Button(action: send) {
                    if busy { ProgressView().controlSize(.small) } else { Text(button) }
                }
                .buttonStyle(.borderedProminent).disabled(busy || password.isEmpty)
            }
            .controlSize(.large)
            if let hint { Text(hint).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center) }
        }
        .padding(28)
        .onAppear { focused = true }
        .onChange(of: busy) { _, isBusy in if !isBusy { focused = true } }
        .onReceive(NotificationCenter.default.publisher(for: .panelDidOpen)) { _ in focused = true }
        .onReceive(NotificationCenter.default.publisher(for: .panelDidClose)) { _ in password = "" }
    }

    private func send() {
        guard !busy, !password.isEmpty else { return }
        submit(password)
        password = ""
    }
}

private struct VaultListView: View {
    @ObservedObject var store: VaultStore
    @FocusState private var searching: Bool

    private var emptyText: String {
        guard store.query.isEmpty else { return S.noResults }
        switch store.filter {
        case .all: return S.noItems
        case .logins: return S.noLogins
        case .cards: return S.noCards
        case .notes: return S.noNotes
        }
    }

    var body: some View {
        let results = store.results
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField(S.searchVault, text: $store.query)
                    .textFieldStyle(.plain).focused($searching)
                    .onSubmit { store.openSelected(); searching = true }
                    .onKeyPress(.downArrow) { store.moveSelection(1); return .handled }
                    .onKeyPress(.upArrow) { store.moveSelection(-1); return .handled }
                if !store.query.isEmpty {
                    Button { store.query = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.borderless).foregroundStyle(.secondary).accessibilityLabel(S.clearSearch)
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            Picker(S.filter, selection: $store.filter) {
                ForEach(VaultStore.Filter.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented).labelsHidden()
            .padding(.horizontal, 14).padding(.bottom, 10)
            Divider()
            if results.isEmpty {
                Text(emptyText)
                    .foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(results) { ItemRow(store: store, item: $0, selected: $0.id == store.selectedID) }
                        }
                        .padding(6)
                    }
                    .onChange(of: store.selectedID) { _, id in if let id { proxy.scrollTo(id) } }
                }
            }
            if let text = store.notice ?? store.error {
                Divider()
                Text(text).font(.callout).lineLimit(2)
                    .foregroundStyle(store.notice == nil ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .onAppear { searching = true }
        .onReceive(NotificationCenter.default.publisher(for: .panelDidOpen)) { _ in searching = true }
    }
}

private struct OpenSiteButton: View {
    let url: URL

    var body: some View {
        Button {
            NotificationCenter.default.post(name: .panelShouldClose, object: nil)
            NSWorkspace.shared.open(url)
        } label: { Image(systemName: "globe").frame(width: 20, height: 20) }
            .buttonStyle(.borderless)
            .help(S.openSiteAt(url.host() ?? "")).accessibilityLabel(S.openSite)
    }
}

/// All details of a single item. Clicking a value copies it; the eye button shows or hides it.
private struct DetailView: View {
    @ObservedObject var store: VaultStore
    let item: VaultItem

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button { store.closeItem() } label: { Image(systemName: "chevron.left").frame(width: 20, height: 20) }
                    .buttonStyle(.borderless).keyboardShortcut(.cancelAction)
                    .help(S.backToList).accessibilityLabel(S.backToList)
                ItemIcon(store: store, item: item)
                Text(item.name).font(.body.weight(.medium)).lineLimit(1)
                Spacer(minLength: 4)
                Button { store.startEditing() } label: { Image(systemName: "pencil").frame(width: 20, height: 20) }
                    .buttonStyle(.borderless).help(S.editItem).accessibilityLabel(S.editItem)
                if let url = item.webURL { OpenSiteButton(url: url) }
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) { fields }
                    .padding(14)
            }
            if let text = store.notice ?? store.error {
                Divider()
                Text(text).font(.callout).lineLimit(2)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder private var fields: some View {
        if !item.username.isEmpty { FieldRow(label: S.username, value: item.username, copySelection: copyPlainSelection) { copy(.username) } }
        if item.hasPassword { FieldRow(label: S.password, value: item.login?.password ?? "", monospaced: true, copySelection: copySecretSelection) { copy(.password) } }
        if let totp = item.login?.totp.flatMap(TOTP.init) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                FieldRow(label: S.totp, value: totp.code(at: context.date), monospaced: true, hidden: false,
                         trailing: S.seconds(totp.secondsLeft(at: context.date)), copySelection: copySecretSelection) { copy(.totp) }
            }
        } else if item.hasTOTP {
            VStack(alignment: .leading, spacing: 5) {
                Text(S.totp).font(.callout).foregroundStyle(.secondary)
                Label(S.totpUnreadable, systemImage: "exclamationmark.triangle").font(.callout)
            }
        }
        if let card = item.card {
            if let name = card.cardholderName, !name.isEmpty {
                FieldRow(label: S.cardholder, value: name, hidden: false, copySelection: copyPlainSelection) { copy(.cardholder) }
            }
            if !card.digits.isEmpty { FieldRow(label: S.cardNumber, value: card.digits, monospaced: true, copySelection: copySecretSelection) { copy(.cardNumber) } }
            if let expiry = card.expiry { FieldRow(label: S.cardExpiry, value: expiry, monospaced: true, hidden: false, copySelection: copyPlainSelection) { copy(.cardExpiry) } }
            if let code = card.code, !code.isEmpty { FieldRow(label: S.cardCode, value: code, monospaced: true, copySelection: copySecretSelection) { copy(.cardCode) } }
        }
        ForEach(Array((item.fields ?? []).enumerated()), id: \.offset) { customField($1) }
        if item.hasNotes {
            VStack(alignment: .leading, spacing: 5) {
                Text(S.note).font(.callout).foregroundStyle(.secondary)
                ProtectedText(text: item.notes ?? "", onCopy: copySecretSelection)
                    .fieldBorder().accessibilityLabel(S.note)
            }
        }
    }

    @ViewBuilder private func customField(_ field: VaultItem.CustomField) -> some View {
        if field.isBoolean || field.isLinked {
            VStack(alignment: .leading, spacing: 5) {
                Text(field.title).font(.callout).foregroundStyle(.secondary)
                if field.isBoolean {
                    Label(field.value == "true" ? S.yes : S.no, systemImage: field.value == "true" ? "checkmark.square" : "square")
                } else {
                    Label(field.linkedTitle.map(S.linkedTo) ?? S.linkedField, systemImage: "link")
                }
            }
            .accessibilityElement(children: .combine)
        } else if let value = field.value, !value.isEmpty {
            FieldRow(label: field.title, value: value, monospaced: field.isHidden, hidden: field.isHidden,
                     copySelection: field.isHidden ? copySecretSelection : copyPlainSelection) { copy(.custom(field)) }
        }
    }

    private func copySecretSelection(_ text: String) { store.copySelection(text, secret: true) }
    private func copyPlainSelection(_ text: String) { store.copySelection(text, secret: false) }
    private func copy(_ field: VaultStore.Field) { store.copy(field, of: item) }
}

private struct ItemForm: View {
    @ObservedObject var store: VaultStore
    @FocusState private var nameFocused: Bool

    var body: some View {
        // Locking removes the form; the view may still be updated once after that.
        let item = Binding(get: { store.draft ?? NewItem() }, set: { if store.draft != nil { store.draft = $0 } })
        VStack(spacing: 0) {
            Group {
                if item.wrappedValue.original != nil {
                    Text(S.editItem).font(.body.weight(.medium))
                } else {
                    Picker(S.newItem, selection: item.kind) {
                        Text(S.kindLogin).tag(NewItem.Kind.login)
                        Text(S.kindCard).tag(NewItem.Kind.card)
                        Text(S.note).tag(NewItem.Kind.note)
                    }
                    .pickerStyle(.segmented).labelsHidden()
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) { fields(item) }
                    .textFieldStyle(.roundedBorder).controlSize(.large)
                    .padding(14)
            }
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                if let error = store.draftError {
                    Text(error).font(.callout).foregroundStyle(.red).lineLimit(4).fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Spacer()
                    Button(S.cancel) { store.discardDraft() }
                    Button { Task { await store.saveDraft() } } label: {
                        if store.savingDraft { ProgressView().controlSize(.small) } else { Text(S.save) }
                    }
                    .buttonStyle(.borderedProminent).keyboardShortcut("s").help("⌘S")
                }
                .controlSize(.large)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
        }
        .disabled(store.savingDraft)
        .onAppear { nameFocused = true }
    }

    @ViewBuilder private func fields(_ item: Binding<NewItem>) -> some View {
        row(S.itemName) { TextField("", text: item.name).focused($nameFocused).accessibilityLabel(S.itemName) }
        switch item.wrappedValue.kind {
        case .login:
            row(S.username) { TextField("", text: item.username).accessibilityLabel(S.username) }
            SecretEntry(store: store, label: S.password, text: item.password, canGenerate: true)
            row(S.website) { TextField("example.com", text: item.website).accessibilityLabel(S.website) }
            SecretEntry(store: store, label: S.totpKey, text: item.totp)
        case .card:
            row(S.cardholder) { TextField("", text: item.cardholder).accessibilityLabel(S.cardholder) }
            SecretEntry(store: store, label: S.cardNumber, text: item.cardNumber)
            row(S.cardExpiry) { TextField(S.cardExpiryFormat, text: item.cardExpiry).accessibilityLabel(S.cardExpiry) }
            SecretEntry(store: store, label: S.cardCode, text: item.cardCode)
        case .note:
            EmptyView()
        }
        row(S.note) {
            NoteBox(text: item.wrappedValue.notes, minHeight: item.wrappedValue.kind == .note ? 190 : 110) {
                // The box is as tall as its text, so the form scrolls instead of the box.
                TextEditor(text: item.notes)
                    .font(.body).scrollContentBackground(.hidden).scrollDisabled(true).padding(.horizontal, 5).padding(.vertical, 7)
            }
                .fieldBox().accessibilityLabel(S.note)
                .onReceive(NotificationCenter.default.publisher(for: NSTextView.didChangeSelectionNotification)) { change in
                    guard let text = change.object as? NSTextView else { return }
                    Task {
                        // The box first has to grow to its new height.
                        try? await Task.sleep(for: .milliseconds(30))
                        NoteBox.showCursor(of: text)
                    }
                }
        }
        ForEach(item.wrappedValue.fields) { customField($0, in: item) }
        Button { item.wrappedValue.fields.append(NewItem.Field()) } label: { Label(S.addField, systemImage: "plus") }
            .buttonStyle(.borderless).controlSize(.regular)
    }

    private func customField(_ field: NewItem.Field, in item: Binding<NewItem>) -> some View {
        // Looked up by id, because a text field can report its text once more after the field was removed.
        func value<T>(_ path: WritableKeyPath<NewItem.Field, T>) -> Binding<T> {
            Binding(get: { (item.wrappedValue.fields.first { $0.id == field.id } ?? field)[keyPath: path] }, set: { new in
                if let index = item.wrappedValue.fields.firstIndex(where: { $0.id == field.id }) { item.wrappedValue.fields[index][keyPath: path] = new }
            })
        }
        return VStack(alignment: .leading, spacing: 6) {
            Divider().padding(.bottom, 4)
            HStack(spacing: 8) {
                TextField(S.fieldName, text: value(\.name)).accessibilityLabel(S.fieldName)
                if field.kind != .linked {
                    Picker(S.fieldKind, selection: value(\.kind)) {
                        Text(S.fieldText).tag(NewItem.Field.Kind.text)
                        Text(S.fieldHidden).tag(NewItem.Field.Kind.hidden)
                        Text(S.fieldBoolean).tag(NewItem.Field.Kind.boolean)
                    }
                    .labelsHidden().fixedSize().controlSize(.regular)
                }
                Button { item.wrappedValue.fields.removeAll { $0.id == field.id } } label: { Image(systemName: "minus.circle").frame(width: 24, height: 20) }
                    .buttonStyle(.borderless).help(S.removeField).accessibilityLabel(S.removeField)
            }
            switch field.kind {
            case .text: TextField(S.fieldValue, text: value(\.value)).accessibilityLabel(S.fieldValue)
            case .hidden: SecretEntry(store: store, label: S.fieldValue, text: value(\.value), showsLabel: false)
            case .boolean: Toggle(S.yes, isOn: Binding(get: { value(\.value).wrappedValue == "true" }, set: { value(\.value).wrappedValue = $0 ? "true" : "false" }))
            case .linked: Label(VaultItem.CustomField.linkedTitle(field.linkedId).map(S.linkedTo) ?? S.linkedField, systemImage: "link").foregroundStyle(.secondary)
            }
        }
    }

    private func row(_ label: String, @ViewBuilder _ field: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label).font(.callout).foregroundStyle(.secondary).accessibilityHidden(true)
            field()
        }
    }
}

/// Grows with the note, like the box of an opened item.
private struct NoteBox: Layout {
    let text: String
    let minHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        let font = NSFont.systemFont(ofSize: NSFont.preferredFont(forTextStyle: .body).pointSize)
        return CGSize(width: width, height: max(minHeight, width.isFinite ? ProtectedTextView.height(of: text, font: font, width: width) : 0))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }

    /// Scrolls the form to the cursor; the editor itself only does this for its own scroll view.
    @MainActor static func showCursor(of text: NSTextView) {
        guard text.window?.firstResponder === text, text.selectedRange().length == 0,
              let form = text.enclosingScrollView?.superview?.enclosingScrollView?.documentView,
              let layout = text.textLayoutManager, let content = layout.textContentManager,
              let location = content.location(content.documentRange.location, offsetBy: text.selectedRange().location) else { return }
        layout.ensureLayout(for: content.documentRange)
        layout.enumerateTextSegments(in: NSTextRange(location: location), type: .standard) { _, frame, _, _ in
            let origin = text.textContainerOrigin
            form.scrollToVisible(text.convert(frame.offsetBy(dx: origin.x, dy: origin.y), to: form).insetBy(dx: 0, dy: -12))
            return false
        }
    }
}

/// A field whose text is hidden while typing. The eye button shows it in a field that stays blank in screen recordings.
private struct SecretEntry: View {
    @ObservedObject var store: VaultStore
    let label: String
    @Binding var text: String
    var canGenerate = false
    var showsLabel = true
    @State private var revealed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if showsLabel { Text(label).font(.callout).foregroundStyle(.secondary).accessibilityHidden(true) }
            HStack(spacing: 8) {
                if revealed {
                    ProtectedText(text: text, monospaced: true, onCopy: copy, onEdit: { text = $0 })
                        .fieldBorder().accessibilityLabel(label)
                } else {
                    SecureField(showsLabel ? "" : label, text: $text).accessibilityLabel(label)
                }
                if canGenerate {
                    Button { copy(text) } label: { Image(systemName: "doc.on.doc").frame(width: 24, height: 20) }
                        .help(S.copy).disabled(text.isEmpty).accessibilityLabel(S.copyField(label))
                    Button {
                        text = NewItem.randomPassword()
                        revealed = true
                    } label: { Image(systemName: "dice").frame(width: 24, height: 20) }
                        .help(S.generatePassword).accessibilityLabel(S.generatePassword)
                }
                Button { revealed.toggle() } label: { Image(systemName: revealed ? "eye.slash" : "eye").frame(width: 24, height: 20) }
                    .help(revealed ? S.hide : S.show).disabled(text.isEmpty && !revealed)
                    .accessibilityLabel(revealed ? S.hideField(label) : S.showField(label))
            }
            .buttonStyle(.borderless)
        }
    }

    private func copy(_ text: String) { store.copySelection(text, secret: true) }
}

private struct FieldRow: View {
    let label: String, value: String
    var monospaced = false
    /// Whether the value starts hidden; hidden fields have an eye button.
    var hidden = true
    var trailing: String?
    let copySelection: (String) -> Void
    let copy: () -> Void

    @State private var revealed = false
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label).font(.callout).foregroundStyle(.secondary).accessibilityHidden(true)
            HStack(spacing: 8) {
                Group {
                    if hidden && !revealed {
                        Button(action: copy) {
                            // The number of dots is fixed so the length is not revealed.
                            Text("••••••••")
                                .padding(.horizontal, 10).padding(.vertical, 7)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .fieldBox(highlighted: hovering)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityLabel(S.copyField(label))
                    } else {
                        ProtectedText(text: value, monospaced: monospaced, highlighted: hovering, onClick: copy, onCopy: copySelection)
                            .fieldBorder().accessibilityLabel(label)
                    }
                }
                .help(S.clickToCopy)
                .onHover { hovering = $0 }
                if let trailing { Text(trailing).font(.callout.monospacedDigit()).foregroundStyle(.secondary) }
                if hidden {
                    Button { revealed.toggle() } label: { Image(systemName: revealed ? "eye.slash" : "eye").frame(width: 24, height: 20) }
                        .buttonStyle(.borderless).help(revealed ? S.hide : S.show)
                        .accessibilityLabel(revealed ? S.hideField(label) : S.showField(label))
                }
            }
        }
    }
}

private extension View {
    /// A box that looks like the master password field.
    func fieldBox(highlighted: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7)
        return background(Color.primary.opacity(highlighted ? 0.09 : 0.04), in: shape).fieldBorder()
    }

    func fieldBorder() -> some View {
        overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.primary.opacity(0.14)).allowsHitTesting(false))
    }
}

private struct ItemIcon: View {
    @ObservedObject var store: VaultStore
    let item: VaultItem
    @State private var logo: NSImage?

    var body: some View {
        let host = store.showIcons ? item.iconHost : nil
        Group {
            if host != nil, let logo {
                Image(nsImage: logo).resizable().interpolation(.high).scaledToFit().padding(4)
                    .frame(width: 30, height: 30)
                    // Keep dark logos visible in dark mode.
                    .background(.white, in: RoundedRectangle(cornerRadius: 7))
            } else {
                Group {
                    if item.isCard { Image(systemName: "creditcard") } else if item.isNote { Image(systemName: "note.text") } else { Text(item.name.prefix(1).uppercased(with: .current)) }
                }
                .font(.headline).foregroundStyle(.secondary)
                .frame(width: 30, height: 30)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 7))
            }
        }
        .accessibilityHidden(true)
        .task(id: host) {
            logo = nil
            guard let host else { return }
            let image = await store.icons.image(for: host)
            if !Task.isCancelled { logo = image }
        }
    }
}

private struct ItemRow: View {
    @ObservedObject var store: VaultStore
    let item: VaultItem
    let selected: Bool
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 10) {
            ItemIcon(store: store, item: item)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(item.name).lineLimit(1)
                    if item.favorite == true { Image(systemName: "star.fill").font(.caption2).foregroundStyle(.secondary) }
                }
                if !item.subtitle.isEmpty {
                    Text(item.subtitle).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if selected || hovering { Image(systemName: "info.circle").foregroundStyle(.secondary).accessibilityHidden(true) }
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
        .background(selected ? Color.accentColor.opacity(0.18) : hovering ? Color.primary.opacity(0.06) : .clear,
                    in: RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { store.open(item) }
        .help(S.openItem)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
    }
}
