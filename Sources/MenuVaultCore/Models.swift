import Foundation

struct VaultItem: Codable, Identifiable, Equatable {
    struct Login: Codable, Equatable {
        struct URI: Codable, Equatable { let uri: String? }
        let username: String?
        let password: String?
        let totp: String?
        let uris: [URI]?
    }

    struct Card: Codable, Equatable {
        let cardholderName: String?
        let brand: String?
        let number: String?
        let expMonth: String?
        let expYear: String?
        let code: String?

        var digits: String { (number ?? "").filter { !$0.isWhitespace && $0 != "-" } }

        /// MM/YY; nil if the month or year is missing.
        var expiry: String? {
            guard let month = expMonth.flatMap(Int.init), let year = expYear, year.count >= 2 else { return nil }
            return (month < 10 ? "0" : "") + "\(month)/\(year.suffix(2))"
        }

        var summary: String {
            let ending = digits.count > 4 ? "•••• \(digits.suffix(4))" : ""
            return [brand ?? "", ending].filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    /// A custom field. Types: 0 text, 1 hidden, 2 yes or no, 3 linked to another value of the item.
    struct CustomField: Codable, Equatable {
        let name: String?
        let value: String?
        let type: Int?
        let linkedId: Int?

        var title: String { (name ?? "").isEmpty ? S.customField : name! }
        var isHidden: Bool { type == 1 }
        var isBoolean: Bool { type == 2 }
        var isLinked: Bool { type == 3 }

        /// The value this field is linked to. The numbers are Bitwarden's.
        var linkedTitle: String? { Self.linkedTitle(linkedId) }

        static func linkedTitle(_ id: Int?) -> String? {
            switch id {
            case 100: S.username
            case 101: S.password
            case 300: S.cardholder
            case 301, 302: S.cardExpiry
            case 303: S.cardCode
            case 305: S.cardNumber
            default: nil
            }
        }
    }

    let id: String
    let type: Int
    let name: String
    let favorite: Bool?
    let reprompt: Int?
    let login: Login?
    let card: Card?
    let notes: String?
    var fields: [CustomField]?

    var username: String { login?.username ?? "" }
    var hasPassword: Bool { !(login?.password ?? "").isEmpty }
    var hasTOTP: Bool { !(login?.totp ?? "").isEmpty }
    var needsReprompt: Bool { reprompt == 1 }

    var isLogin: Bool { type == 1 && login != nil }
    var isCard: Bool { type == 3 && card != nil }
    var isNote: Bool { type == 2 }
    var hasNotes: Bool { !(notes ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var iconHost: String? { (login?.uris ?? []).lazy.compactMap(\.uri).compactMap(SiteIcons.host).first }
    /// The first web address to open in the browser; app links and other schemes are not opened.
    var webURL: URL? { (login?.uris ?? []).lazy.compactMap(\.uri).compactMap(Self.webURL).first }

    static func webURL(_ uri: String) -> URL? {
        let text = uri.trimmingCharacters(in: .whitespaces)
        // Local addresses without a scheme usually do not serve https.
        let full = text.contains("://") ? text : (SiteIcons.host(from: text) == nil ? "http://" : "https://") + text
        guard let url = URL(string: full), ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              let host = url.host(), !host.isEmpty else { return nil }
        return url
    }

    /// Shown below the name in the list. Usernames are left out so they are not exposed on screen.
    var subtitle: String { card?.summary ?? "" }

    func matches(_ words: [String]) -> Bool {
        let haystack = ([name, username, card?.brand ?? "", card?.cardholderName ?? "", String(card?.digits.suffix(4) ?? "")]
            + (login?.uris ?? []).compactMap(\.uri)).map(Self.fold)
        return words.allSatisfy { word in haystack.contains { $0.contains(word) } }
    }

    /// Ignores case, accents and the Turkish ı/i difference.
    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US"))
            .replacingOccurrences(of: "ı", with: "i")
    }
}

struct VaultStatus: Decodable {
    let status: String
    let serverUrl: String?
}
