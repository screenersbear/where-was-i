import Foundation

/// Saves his progress so it is never lost.
///
/// 1. progress.json in the app's Documents folder, written in one step so a crash can't leave half a file.
///    Documents is kept when the app is reinstalled over itself (the weekly refresh) and is in the iPhone backup.
/// 2. A rolling set of copies in Documents/Backups, which the Files app shows under "Where Was I".
/// 3. An extra copy handed to `mirror` (the app keeps one in the Keychain and one in a folder he picks in Files).
/// Loading tries the main file, then the newest good backup, then the mirror.
public final class ProgressStore {
    public let folder: URL
    public var mirror: ((Data) -> Void)?
    public var mirrorLoad: (() -> Data?)?
    public var keepBackups = 20
    public var backupEvery: TimeInterval = 5 * 60

    public init(folder: URL) {
        self.folder = folder
    }

    public var mainFile: URL { folder.appendingPathComponent("progress.json") }
    public var backupFolder: URL { folder.appendingPathComponent("Backups", isDirectory: true) }

    public static func encode(_ data: SavedData) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(data)
    }

    public static func decode(_ bytes: Data) throws -> SavedData {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(SavedData.self, from: bytes)
    }

    /// Where the data came from, so the app can say "restored from a backup".
    public enum Source: Equatable { case main, backup(String), mirror, fresh }

    /// Saves the app couldn't read, moved here so nothing overwrites or rotates them away.
    public var keptFolder: URL { folder.appendingPathComponent("Unreadable saves", isDirectory: true) }
    /// Files set aside during the last load, so the app can say so.
    public private(set) var setAside: [URL] = []

    public func load() -> (SavedData, Source) {
        setAside = []
        if let bytes = try? Data(contentsOf: mainFile) {
            if let data = try? Self.decode(bytes) { return (data, .main) }
            keepAside(bytes, name: "progress")
        }
        for url in backups() {
            if let bytes = try? Data(contentsOf: url), let data = try? Self.decode(bytes) {
                return (data, .backup(url.lastPathComponent))
            }
        }
        if let bytes = mirrorLoad?() {
            if let data = try? Self.decode(bytes) { return (data, .mirror) }
            keepAside(bytes, name: "mirror")
        }
        return (SavedData(), .fresh)
    }

    /// Keeps a copy of a save that couldn't be read, outside the rolling backups, so a newer app
    /// (or a person) can still get it back.
    private func keepAside(_ bytes: Data, name: String, now: Date = Date()) {
        try? FileManager.default.createDirectory(at: keptFolder, withIntermediateDirectories: true)
        let url = keptFolder.appendingPathComponent("\(name)-\(Self.stamp(now)).json")
        if (try? bytes.write(to: url, options: [.atomic])) != nil { setAside.append(url) }
    }

    public func save(_ data: SavedData, now: Date = Date()) throws {
        var data = data
        data.savedAt = now
        let bytes = try Self.encode(data)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try bytes.write(to: mainFile, options: [.atomic])
        let age = now.timeIntervalSince(lastBackupDate() ?? .distantPast)
        if abs(age) >= backupEvery { try backUp(bytes, now: now) }
        mirror?(bytes)
    }

    /// Writes a dated copy into Backups and keeps the newest `keepBackups`.
    @discardableResult
    public func backUp(_ bytes: Data, now: Date = Date()) throws -> URL {
        try FileManager.default.createDirectory(at: backupFolder, withIntermediateDirectories: true)
        let stamp = Self.stamp(now)
        let url = backupFolder.appendingPathComponent("progress-\(stamp).json")
        try bytes.write(to: url, options: [.atomic])
        for old in backups().dropFirst(keepBackups) { try? FileManager.default.removeItem(at: old) }
        return url
    }

    public func backUpNow() throws -> URL {
        let bytes = try Data(contentsOf: mainFile)
        return try backUp(bytes)
    }

    /// Backup files, newest first. The name holds the time, so sorting by name sorts by time.
    public func backups() -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: backupFolder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.lastPathComponent.hasPrefix("progress-") && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    /// Puts a backup back as the main file. The current main file is backed up first, so nothing is lost.
    public func restore(from url: URL) throws -> SavedData {
        let bytes = try Data(contentsOf: url)
        let data = try Self.decode(bytes)
        if let current = try? Data(contentsOf: mainFile) { try backUp(current, now: Date().addingTimeInterval(-1)) }
        try bytes.write(to: mainFile, options: [.atomic])
        return data
    }

    /// When the newest backup was made, read from its file name.
    public func lastBackupDate() -> Date? {
        guard let name = backups().first?.deletingPathExtension().lastPathComponent else { return nil }
        return Self.formatter.date(from: String(name.dropFirst("progress-".count)))
    }

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyyMMdd-HHmmss"
        return f
    }()

    public static func stamp(_ date: Date) -> String { formatter.string(from: date) }
}
