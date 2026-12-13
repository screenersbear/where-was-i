import Foundation

/// What he told Find my spot.
public struct SpotAnswers: Codable, Hashable {
    public var day: Int
    public var chains: [String: ChainAnswer]
    public init(day: Int, chains: [String: ChainAnswer] = [:]) {
        self.day = day
        self.chains = chains
    }
}

public struct ChainAnswer: Codable, Hashable {
    public var status: String        // "notYet", "started" or "done"
    public var pick: String?
    public var pieces: [String]?
    public init(status: String, pick: String? = nil, pieces: [String]? = nil) {
        self.status = status
        self.pick = pick
        self.pieces = pieces
    }
}

/// His place in one game. Saved on the phone and in the backups.
public struct GameProgress: Codable, Hashable {
    public var day: Int
    public var time: String?
    public var done: Set<String>
    public var active: Set<String>
    public var stats: [String: String]
    public var statsCheckedAt: Date?
    public var answers: SpotAnswers?
    public var updatedAt: Date
    /// "replay" once he has finished the game and is going back for what he missed. nil means first run.
    public var mode: String?
    /// How many of a counted group he has done, like 4 of 6 towers.
    public var counts: [String: Int]?
    /// In a replay, the chapter he has loaded with Chapter Select. nil means after the credits.
    public var replayChapter: Int?

    public init(day: Int = 1, time: String? = nil, done: Set<String> = [], active: Set<String> = [],
                stats: [String: String] = [:], answers: SpotAnswers? = nil, updatedAt: Date = Date()) {
        self.day = day
        self.time = time
        self.done = done
        self.active = active
        self.stats = stats
        self.answers = answers
        self.updatedAt = updatedAt
    }

    public var isEmpty: Bool { done.isEmpty && active.isEmpty && answers == nil && mode == nil }
    public var isReplay: Bool { mode == "replay" }
}

/// Everything the app saves: one progress per game plus the last game he used.
public struct SavedData: Codable, Hashable {
    public var version: Int = 1
    public var lastPackID: String?
    public var games: [String: GameProgress] = [:]
    public var savedAt: Date = Date()
    public init() {}
}
