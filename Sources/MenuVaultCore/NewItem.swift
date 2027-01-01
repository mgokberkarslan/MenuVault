import Foundation

/// What the user types into the form for a new or an edited item.
struct NewItem: Equatable {
    enum Kind: Int, CaseIterable { case login = 1, card = 3, note = 2 }

    var kind = Kind.login
    var name = ""
    var username = ""
    var password = ""
    var website = ""
    /// The 2FA setup key or an otpauth address.
    var totp = ""
    var cardholder = ""
    var cardNumber = ""
    /// MM/YY
    var cardExpiry = ""
    var cardCode = ""
    var notes = ""
    var fields: [Field] = []
    /// The item being edited; nil for a new one.
    private(set) var original: VaultItem?

    struct Field: Identifiable, Equatable {
        enum Kind: Int { case text, hidden, boolean, linked }

        let id = UUID()
        var kind = Kind.text
        var name = ""
        var value = ""
        var linkedId: Int?
    }

    init(kind: Kind = .login) { self.kind = kind }

    init(_ item: VaultItem) {
        original = item
        kind = Kind(rawValue: item.type) ?? .login
        name = item.name
        username = item.username
        password = item.login?.password ?? ""
        website = item.login?.uris?.first?.uri ?? ""
        totp = item.login?.totp ?? ""
        cardholder = item.card?.cardholderName ?? ""
        cardNumber = item.card?.number ?? ""
        cardExpiry = item.card?.expiry ?? ""
        cardCode = item.card?.code ?? ""
        notes = item.notes ?? ""
        fields = (item.fields ?? []).map {
            Field(kind: Field.Kind(rawValue: $0.type ?? 0) ?? .text, name: $0.name ?? "", value: $0.value ?? "", linkedId: $0.linkedId)
        }
    }

    /// The custom fields without the ones left empty.
    struct FieldValue: Equatable {
        let kind: Field.Kind, name: String, value: String, linkedId: Int?

        var json: [String: Any] {
            ["type": kind.rawValue, "name": name.isEmpty ? NSNull() : name, "value": value.isEmpty ? NSNull() : value, "linkedId": linkedId ?? NSNull()] as [String: Any]
        }
    }

    var fieldValues: [FieldValue] {
        fields.compactMap { field in
            let name = Self.trim(field.name) ?? ""
            switch field.kind {
            case .text, .hidden: return name.isEmpty && field.value.isEmpty ? nil : FieldValue(kind: field.kind, name: name, value: field.value, linkedId: nil)
            case .boolean: return FieldValue(kind: field.kind, name: name, value: field.value == "true" ? "true" : "false", linkedId: nil)
            case .linked: return FieldValue(kind: field.kind, name: name, value: field.value, linkedId: field.linkedId)
            }
        }
    }

    var isChanged: Bool {
        guard let original else { return true }
        var before = NewItem(original), now = self
        guard before.fieldValues == now.fieldValues else { return true }
        before.fields = []
        now.fields = []
        return before != now
    }

    /// What has to be corrected before saving; nil if nothing.
    var problem: String? {
        if Self.trim(name) == nil { return S.nameMissing }
        // A value that was already like this must not keep the rest from being saved.
        let before = original.map(NewItem.init)
        if kind == .login, totp != before?.totp, let key = Self.trim(totp), TOTP(key) == nil { return S.totpUnreadable }
        if kind == .card, cardExpiry != before?.cardExpiry, Self.trim(cardExpiry) != nil, expiry == nil { return S.cardExpiryInvalid }
        return nil
    }

    var expiry: (month: String, year: String)? {
        let parts = cardExpiry.split(separator: "/").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 2, parts.allSatisfy({ $0.allSatisfy(\.isASCII) }), let month = Int(parts[0]), (1...12).contains(month),
              let year = Int(parts[1]), year >= 0, [2, 4].contains(parts[1].count) else { return nil }
        return ("\(month)", "\(parts[1].count == 2 ? 2000 + year : year)")
    }

    /// The card brand under the name Bitwarden uses; nil if it is not one of the common ones.
    var brand: String? {
        let digits = cardNumber.filter(\.isNumber)
        guard let two = Int(digits.prefix(2)), let four = Int(digits.prefix(4)), digits.count >= 12 else { return nil }
        if digits.hasPrefix("4") { return "Visa" }
        if (51...55).contains(two) || (2221...2720).contains(four) { return "Mastercard" }
        return [34, 37].contains(two) ? "Amex" : nil
    }

    /// The JSON that `bw` expects. For an edited item, `current` is the whole item as `bw` has it: only values changed in
    /// the form are replaced, so that what the form does not show (folder, passkeys, further addresses) is kept.
    func json(over current: Data? = nil) throws -> Data {
        let before = original.map(NewItem.init)
        var item: [String: Any] = ["type": kind.rawValue, "favorite": false, "reprompt": 0, "fields": [Any]()]
        if let current {
            guard let whole = try JSONSerialization.jsonObject(with: current) as? [String: Any] else { throw BWError.failed("") }
            item = whole
        }
        func changed<T: Equatable>(_ value: KeyPath<NewItem, T>) -> Bool { before.map { $0[keyPath: value] != self[keyPath: value] } ?? true }
        func set(_ key: String, _ value: String?, in values: inout [String: Any]) { values[key] = value ?? (before == nil ? nil : NSNull()) }

        if changed(\.name) { set("name", Self.trim(name), in: &item) }
        if changed(\.notes) { set("notes", Self.trim(notes) == nil ? nil : notes, in: &item) }
        if changed(\.fieldValues) { item["fields"] = fieldValues.map(\.json) }
        switch kind {
        case .login:
            var login = item["login"] as? [String: Any] ?? ["uris": [Any]()]
            if changed(\.username) { set("username", Self.trim(username), in: &login) }
            // Spaces can be part of a password.
            if changed(\.password) { set("password", password.isEmpty ? nil : password, in: &login) }
            if changed(\.totp) { set("totp", Self.trim(totp), in: &login) }
            if changed(\.website) {
                // The form shows the first address; the others stay as they are.
                var addresses = login["uris"] as? [[String: Any]] ?? []
                var first = addresses.isEmpty ? [:] : addresses.removeFirst()
                if let website = Self.trim(website) {
                    first["uri"] = website
                    addresses.insert(first, at: 0)
                }
                login["uris"] = addresses
            }
            item["login"] = login
        case .card:
            var card = item["card"] as? [String: Any] ?? [:]
            if changed(\.cardholder) { set("cardholderName", Self.trim(cardholder), in: &card) }
            if changed(\.cardNumber) {
                set("number", Self.trim(cardNumber.filter { !$0.isWhitespace && $0 != "-" }), in: &card)
                set("brand", brand, in: &card)
            }
            if changed(\.cardExpiry) {
                set("expMonth", expiry?.month, in: &card)
                set("expYear", expiry?.year, in: &card)
            }
            if changed(\.cardCode) { set("code", Self.trim(cardCode), in: &card) }
            item["card"] = card
        case .note:
            if current == nil { item["secureNote"] = ["type": 0] }
        }
        return try JSONSerialization.data(withJSONObject: item)
    }

    private static func trim(_ text: String) -> String? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    /// 20 characters with at least one of each kind. Look-alike characters such as l and 1 are left out.
    static func randomPassword() -> String {
        let kinds = ["abcdefghijkmnopqrstuvwxyz", "ABCDEFGHJKLMNPQRSTUVWXYZ", "23456789", "!@#$%^&*"]
        // The system generator is cryptographically secure.
        var random = SystemRandomNumberGenerator()
        let all = kinds.joined()
        var characters = kinds.map { $0.randomElement(using: &random)! }
        while characters.count < 20 { characters.append(all.randomElement(using: &random)!) }
        return String(characters.shuffled(using: &random))
    }
}
