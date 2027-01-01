import CryptoKit
import Foundation

/// RFC 6238 codes; supports plain keys and the otpauth:// and steam:// formats.
struct TOTP {
    enum Algorithm { case sha1, sha256, sha512 }

    let secret: Data
    var digits = 6
    var period = 30
    var algorithm = Algorithm.sha1
    var steam = false

    init(secret: Data, digits: Int = 6, period: Int = 30, algorithm: Algorithm = .sha1) {
        self.secret = secret
        self.digits = digits
        self.period = period
        self.algorithm = algorithm
    }

    init?(_ raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        var key = text
        if text.lowercased().hasPrefix("steam://") {
            key = String(text.dropFirst("steam://".count))
            steam = true
            digits = 5
        } else if text.lowercased().hasPrefix("otpauth://") {
            guard let parts = URLComponents(string: text), parts.host?.lowercased() == "totp" else { return nil }
            var query: [String: String] = [:]
            for item in parts.queryItems ?? [] { query[item.name.lowercased()] = item.value }
            guard let secret = query["secret"] else { return nil }
            key = secret
            if let value = query["digits"].flatMap(Int.init), (1...10).contains(value) { digits = value }
            if let value = query["period"].flatMap(Int.init), value > 0 { period = value }
            switch query["algorithm"]?.lowercased() {
            case "sha256": algorithm = .sha256
            case "sha512": algorithm = .sha512
            default: break
            }
        }
        guard let data = Self.base32(key), !data.isEmpty else { return nil }
        secret = data
    }

    func code(at date: Date = Date()) -> String {
        var counter = UInt64(date.timeIntervalSince1970 / Double(period)).bigEndian
        let message = Data(bytes: &counter, count: 8)
        let key = SymmetricKey(data: secret)
        let mac: [UInt8]
        switch algorithm {
        case .sha1: mac = Array(HMAC<Insecure.SHA1>.authenticationCode(for: message, using: key))
        case .sha256: mac = Array(HMAC<SHA256>.authenticationCode(for: message, using: key))
        case .sha512: mac = Array(HMAC<SHA512>.authenticationCode(for: message, using: key))
        }
        let offset = Int(mac[mac.count - 1] & 0x0f)
        var value = UInt64(mac[offset] & 0x7f) << 24 | UInt64(mac[offset + 1]) << 16
            | UInt64(mac[offset + 2]) << 8 | UInt64(mac[offset + 3])
        if steam {
            let alphabet = Array("23456789BCDFGHJKMNPQRTVWXY")
            return String((0..<digits).map { _ in
                defer { value /= UInt64(alphabet.count) }
                return alphabet[Int(value % UInt64(alphabet.count))]
            })
        }
        let modulus = (0..<digits).reduce(UInt64(1)) { result, _ in result * 10 }
        let text = String(value % modulus)
        return String(repeating: "0", count: digits - text.count) + text
    }

    func secondsLeft(at date: Date = Date()) -> Int {
        period - Int(date.timeIntervalSince1970) % period
    }

    static func base32(_ text: String) -> Data? {
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
        var buffer = 0, bits = 0
        var output = Data()
        for character in text.uppercased() where !"= -".contains(character) {
            guard let value = alphabet.firstIndex(of: character) else { return nil }
            buffer = (buffer << 5 | value) & 0xfff
            bits += 5
            if bits >= 8 {
                bits -= 8
                output.append(UInt8(buffer >> bits & 0xff))
            }
        }
        return output
    }
}
