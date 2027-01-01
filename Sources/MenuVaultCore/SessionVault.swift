import CryptoKit
import Foundation
@preconcurrency import LocalAuthentication

enum SessionVaultError: Error, Equatable {
    /// The user or the system dismissed the request.
    case cancelled
    /// The fingerprint was not recognized or Touch ID is unavailable right now; the stored data may still be valid.
    case denied
    /// The stored data cannot be read, for example because the fingerprints changed.
    case invalid
}

/// Where the `bw` session key is kept while locked.
protocol SessionVault: AnyObject {
    var isAvailable: Bool { get }
    var hasStored: Bool { get }
    func save(_ session: String) throws
    func load() async throws -> String
    func cancel()
    func clear()
}

/// Encrypts the session key with a key pair whose private key stays in the Secure Enclave.
/// Writing does not ask for a fingerprint; reading always does. The master password is never stored.
final class TouchIDVault: SessionVault, @unchecked Sendable {
    private struct Record: Codable {
        let key: Data
        let ephemeral: Data
        let sealed: Data
    }

    private let file: URL
    private let flags: SecAccessControlCreateFlags
    private let lock = NSLock()
    private var context: LAContext?

    static var defaultFile: URL {
        URL.applicationSupportDirectory.appending(path: "MenuVault/touchid.json")
    }

    /// `.biometryCurrentSet`: the key becomes invalid when a fingerprint is added or removed.
    init(file: URL = TouchIDVault.defaultFile, flags: SecAccessControlCreateFlags = [.privateKeyUsage, .biometryCurrentSet]) {
        self.file = file
        self.flags = flags
    }

    var isAvailable: Bool {
        SecureEnclave.isAvailable && LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
    }

    var hasStored: Bool { FileManager.default.fileExists(atPath: file.path) }

    func save(_ session: String) throws {
        guard let access = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, flags, nil) else {
            throw SessionVaultError.invalid
        }
        let key = try SecureEnclave.P256.KeyAgreement.PrivateKey(accessControl: access)
        let ephemeral = P256.KeyAgreement.PrivateKey()
        let publicData = ephemeral.publicKey.x963Representation
        let secret = try ephemeral.sharedSecretFromKeyAgreement(with: key.publicKey)
        let sealed = try AES.GCM.seal(Data(session.utf8), using: Self.derive(secret, publicData))
        guard let combined = sealed.combined else { throw SessionVaultError.invalid }
        let data = try JSONEncoder().encode(Record(key: key.dataRepresentation, ephemeral: publicData, sealed: combined))

        let directory = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try data.write(to: file, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }

    func load() async throws -> String {
        let context = LAContext()
        // macOS writes the rest of the dialog in the system language, so these use it too to avoid a mixed sentence.
        context.localizedReason = S.touchIDReason
        context.localizedFallbackTitle = ""
        context.localizedCancelTitle = S.touchIDFallback
        lock.withLock { self.context = context }
        defer { lock.withLock { if self.context === context { self.context = nil } } }
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(with: Result { try self.read(context) })
            }
        }
    }

    func cancel() { lock.withLock { context }?.invalidate() }
    func clear() { try? FileManager.default.removeItem(at: file) }

    private func read(_ context: LAContext) throws -> String {
        do {
            let record = try JSONDecoder().decode(Record.self, from: Data(contentsOf: file))
            let key = try SecureEnclave.P256.KeyAgreement.PrivateKey(dataRepresentation: record.key, authenticationContext: context)
            let secret = try key.sharedSecretFromKeyAgreement(with: .init(x963Representation: record.ephemeral))
            let plain = try AES.GCM.open(.init(combined: record.sealed), using: Self.derive(secret, record.ephemeral))
            return String(decoding: plain, as: UTF8.self)
        } catch {
            throw Self.classify(error)
        }
    }

    static func classify(_ error: Error) -> SessionVaultError {
        let error = error as NSError
        guard error.domain == LAErrorDomain else { return .invalid }
        switch LAError.Code(rawValue: error.code) {
        case .userCancel, .systemCancel, .appCancel, .userFallback, .invalidContext: return .cancelled
        default: return .denied
        }
    }

    private static func derive(_ secret: SharedSecret, _ salt: Data) -> SymmetricKey {
        secret.hkdfDerivedSymmetricKey(using: SHA256.self, salt: salt, sharedInfo: Data("MenuVault session v1".utf8), outputByteCount: 32)
    }
}
