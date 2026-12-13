import Foundation

/// Something he flagged from a page: a missing quest, wrong info, a bug, an idea.
public struct Flag: Codable, Hashable, Identifiable {
    public static let categories = ["Missing quest", "Wrong info", "App bug", "Feature idea", "Other"]

    public var id: UUID
    public var packID: String
    public var page: String
    public var category: String
    public var note: String
    public var createdAt: Date
    public var appVersion: String

    public init(packID: String, page: String, category: String, note: String, appVersion: String,
                createdAt: Date = Date()) {
        id = UUID()
        self.packID = packID
        self.page = page
        self.category = category
        self.note = note
        self.appVersion = appVersion
        self.createdAt = createdAt
    }

    /// GitHub label for the category, e.g. "Missing quest" -> "missing-quest".
    public var label: String { category.lowercased().replacingOccurrences(of: " ", with: "-") }

    public var issueTitle: String {
        let gist = note.split(separator: "\n").first.map(String.init) ?? ""
        let short = gist.count > 60 ? String(gist.prefix(57)) + "..." : gist
        return "[\(category)] \(page)" + (short.isEmpty ? "" : ": \(short)")
    }

    public var issueBody: String {
        """
        **Category:** \(category)
        **Game pack:** \(packID)
        **Page:** \(page)
        **App version:** \(appVersion)
        **Flagged:** \(ISO8601DateFormatter().string(from: createdAt))

        \(note.isEmpty ? "_No note._" : note)

        _Sent from the Where Was I flag button._
        """
    }
}

/// Flags wait here, saved on the phone, until they reach GitHub. Nothing is dropped while offline.
public final class FlagQueue {
    public let file: URL
    public private(set) var waiting: [Flag] = []

    public init(file: URL) {
        self.file = file
        if let bytes = try? Data(contentsOf: file) {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            waiting = (try? decoder.decode([Flag].self, from: bytes)) ?? []
        }
    }

    public func add(_ flag: Flag) throws {
        waiting.append(flag)
        try persist()
    }

    public func remove(_ id: UUID) throws {
        waiting.removeAll { $0.id == id }
        try persist()
    }

    private func persist() throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(waiting).write(to: file, options: [.atomic])
    }

    /// Sends every waiting flag with `send`; keeps the ones that fail for next time. Returns how many went.
    public func sendAll(_ send: (Flag) async -> Bool) async -> Int {
        var sent = 0
        for flag in waiting {
            let ok = await send(flag)
            if ok {
                try? remove(flag.id)
                sent += 1
            }
        }
        return sent
    }
}
