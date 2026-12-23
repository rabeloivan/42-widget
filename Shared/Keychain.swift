import Foundation
import IntraAPI
import Security

/// Intra UID, secret and token. Shared by the app and the widget (same Keychain
/// group in the signature) and never copied to other devices.
struct KeychainStore: SecretStore {
    private enum Item: String { case credentials, token }

    func loadCredentials() -> Credentials? { read(.credentials) }
    func loadToken() -> Token? { read(.token) }
    func save(_ credentials: Credentials) throws { try write(credentials, to: .credentials) }
    func save(_ token: Token) throws { try write(token, to: .token) }

    func deleteAll() {
        for item in [Item.credentials, .token] { SecItemDelete(query(item) as CFDictionary) }
    }

    private func query(_ item: Item) -> [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: "\(appIdentifier).intra",
            kSecAttrAccount: item.rawValue,
            kSecUseDataProtectionKeychain: true,
        ]
    }

    private func read<T: Decodable>(_ item: Item) -> T? {
        var query = query(item)
        query[kSecReturnData] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private func write(_ value: some Encodable, to item: Item) throws {
        let attributes: [CFString: Any] = [
            kSecValueData: try JSONEncoder().encode(value),
            // The widget also refreshes while the screen is locked.
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        var status = SecItemUpdate(query(item) as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(query(item).merging(attributes) { $1 } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    }
}
