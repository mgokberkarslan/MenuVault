import CryptoKit
import Foundation

/// The encrypted item list kept in memory while locked. Its key is derived from the `bw` session key and is
/// not stored; the session key requires a fingerprint, so the list cannot be opened without one.
struct SealedItems {
    private let sealed: Data

    init?(_ items: [VaultItem], session: String) {
        guard let plain = try? JSONEncoder().encode(items),
              let box = try? AES.GCM.seal(plain, using: Self.key(session)), let combined = box.combined else { return nil }
        sealed = combined
    }

    func open(session: String) -> [VaultItem]? {
        guard let box = try? AES.GCM.SealedBox(combined: sealed),
              let plain = try? AES.GCM.open(box, using: Self.key(session)) else { return nil }
        return try? JSONDecoder().decode([VaultItem].self, from: plain)
    }

    private static func key(_ session: String) -> SymmetricKey {
        HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: Data(session.utf8)),
                               info: Data("MenuVault items v1".utf8), outputByteCount: 32)
    }
}
