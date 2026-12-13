import Foundation
import Network
import Security

/// A copy of the save in the Keychain, which iOS keeps apart from the app's files.
enum Keychain {
    private static let service = "com.screenersbear.wherewasi"

    static func save(_ data: Data, key: String) {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: key]
        let update: [String: Any] = [kSecValueData as String: data]
        if SecItemUpdate(query as CFDictionary, update as CFDictionary) == errSecItemNotFound {
            var add = query
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            SecItemAdd(add as CFDictionary, nil)
        }
    }

    static func load(key: String) -> Data? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: key,
                                    kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess else { return nil }
        return item as? Data
    }

    static func delete(key: String) {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: key]
        SecItemDelete(query as CFDictionary)
    }

    static func loadString(key: String) -> String? {
        load(key: key).flatMap { String(data: $0, encoding: .utf8) }.flatMap { $0.isEmpty ? nil : $0 }
    }
}

/// A backup copy in a folder he picks in the Files app, such as iCloud Drive, so the save also lives
/// outside the phone. The folder is remembered with a bookmark.
enum OutsideBackup {
    private static let key = "outsideBackupFolder"
    static let fileName = "Where Was I progress.json"

    static var folderName: String? {
        resolve()?.lastPathComponent
    }

    static func setFolder(_ url: URL) -> Bool {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let bookmark = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
        else { return false }
        UserDefaults.standard.set(bookmark, forKey: key)
        return true
    }

    static func clear() { UserDefaults.standard.removeObject(forKey: key) }

    private static func resolve() -> URL? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        var stale = false
        return try? URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
    }

    @discardableResult
    static func write(_ bytes: Data) -> Bool {
        guard let folder = resolve() else { return false }
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        var ok = false
        var error: NSError?
        NSFileCoordinator().coordinate(writingItemAt: folder.appendingPathComponent(fileName), options: .forReplacing,
                                       error: &error) { url in
            ok = (try? bytes.write(to: url, options: [.atomic])) != nil
        }
        return ok
    }
}

/// Tells the app when the phone gets a connection, so waiting flags can go.
final class NetworkWatcher {
    private let monitor = NWPathMonitor()
    var onOnline: (() -> Void)?

    func start() {
        monitor.pathUpdateHandler = { [weak self] path in
            if path.status == .satisfied { self?.onOnline?() }
        }
        monitor.start(queue: DispatchQueue(label: "network-watcher"))
    }
}
