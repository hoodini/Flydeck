import Foundation
import Security

/// One Mac the user has saved. The password is NOT stored here; it lives in the Keychain.
struct SavedMac: Identifiable, Codable, Equatable, Hashable {
    var id: UUID = UUID()
    var name: String = ""
    /// Hostname or IP. A Tailscale IP / MagicDNS name, a LAN address, or any VPN address works.
    var host: String = ""
    var port: Int = 5900
    /// macOS account short name used by Screen Sharing.
    var username: String = ""

    var displayName: String {
        name.isEmpty ? host : name
    }
}

/// Persists the list of saved Macs (without passwords) in UserDefaults.
final class MacStore: ObservableObject {
    @Published private(set) var macs: [SavedMac] = []

    private let defaults: UserDefaults
    private let key = "savedMacs.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        load()
    }

    func save(_ mac: SavedMac, password: String?) {
        if let index = macs.firstIndex(where: { $0.id == mac.id }) {
            macs[index] = mac
        } else {
            macs.append(mac)
        }
        if let password, !password.isEmpty {
            KeychainStore.setPassword(password, for: mac.id)
        }
        persist()
    }

    func delete(_ mac: SavedMac) {
        macs.removeAll { $0.id == mac.id }
        KeychainStore.deletePassword(for: mac.id)
        persist()
    }

    private func load() {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode([SavedMac].self, from: data) else {
            return
        }
        macs = decoded
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(macs) else { return }
        defaults.set(data, forKey: key)
    }
}

/// Minimal Keychain wrapper. Passwords stay on this device only (no iCloud sync).
enum KeychainStore {
    private static let service = "ai.yuv.foldremote.mac-password"

    private static func baseQuery(for id: UUID) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: id.uuidString
        ]
    }

    @discardableResult
    static func setPassword(_ password: String, for id: UUID) -> Bool {
        deletePassword(for: id)
        var query = baseQuery(for: id)
        query[kSecValueData as String] = Data(password.utf8)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    static func password(for id: UUID) -> String? {
        var query = baseQuery(for: id)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func deletePassword(for id: UUID) -> Bool {
        let status = SecItemDelete(baseQuery(for: id) as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}
