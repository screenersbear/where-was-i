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
    /// In a replay, the main story part he's on in the chapter he loaded. nil means its first part.
    public var replayStep: String?
    /// His first-run place, kept while he replays so switching back puts him where he was.
    public var firstRun: FirstRunPlace?
    /// The difficulty he plays on, from the pack's own list. nil until he picks.
    public var difficulty: String?
    /// Quests he has opened in the log, so the rest can carry the game's NEW tag. nil until he opens one.
    public var opened: Set<String>?
    /// Boxes he ticked on an entry's checklist, by entry id: his first run's, and the replay's own.
    public var ticks: [String: Set<Int>]?
    public var replayTicks: [String: Set<Int>]?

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

    /// The boxes he has ticked on one entry's checklist, in the playthrough he's in.
    public func ticked(_ id: String) -> Set<Int> { (isReplay ? replayTicks : ticks)?[id] ?? [] }

    /// Ticks one box on an entry's checklist, or clears it when it's ticked already.
    public mutating func toggleTick(_ id: String, _ i: Int) {
        var all = (isReplay ? replayTicks : ticks) ?? [:]
        var boxes = all[id] ?? []
        if boxes.contains(i) { boxes.remove(i) } else { boxes.insert(i) }
        all[id] = boxes.isEmpty ? nil : boxes
        if isReplay { replayTicks = all } else { ticks = all }
    }

    /// Switches to replay: the story counts as finished, and his first-run place is kept aside.
    public mutating func startReplay(storySteps: Set<String>) {
        if !isReplay { replayTicks = nil }   // a new playthrough starts with clear boxes
        if !isReplay && firstRun == nil {
            firstRun = FirstRunPlace(done: done.intersection(storySteps), active: active, answers: answers)
        }
        mode = "replay"
        done.formUnion(storySteps)
        active = active.subtracting(storySteps)   // quests he has started stay started
    }

    /// Back to the first run: his story place comes back; side content he ticked while replaying stays done.
    public mutating func endReplay(storySteps: Set<String>) {
        guard isReplay else { return }
        mode = nil
        replayChapter = nil
        replayStep = nil
        if let place = firstRun {
            done = done.subtracting(storySteps).union(place.done)
            active = place.active.intersection(storySteps).union(active.subtracting(storySteps)).subtracting(done)
            answers = place.answers
            firstRun = nil
        }
    }
}

public struct FirstRunPlace: Codable, Hashable {
    public var done: Set<String>
    public var active: Set<String>
    public var answers: SpotAnswers?
    public init(done: Set<String>, active: Set<String>, answers: SpotAnswers?) {
        self.done = done
        self.active = active
        self.answers = answers
    }
}

/// Everything the app saves: one progress per game plus the last game he used.
public struct SavedData: Codable, Hashable {
    public var version: Int = 1
    public var lastPackID: String?
    public var games: [String: GameProgress] = [:]
    public var savedAt: Date = Date()
    public init() {}
}
