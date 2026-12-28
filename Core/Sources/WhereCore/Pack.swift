import Foundation

/// A game pack: everything the app knows about one game, read from its pack.json.
public struct Pack: Codable, Identifiable, Hashable {
    public var format: Int
    public var id: String
    public var title: String
    public var fullTitle: String
    public var platform: String
    public var line: String?
    public var theme: PackTheme
    public var cover: String?
    public var coverPage: String?
    public var clock: Clock?
    public var features: [String]
    public var startDone: [String]?
    public var stats: [Stat]
    public var areas: [Area]
    public var chains: [Chain]
    public var steps: [Step]
    public var quests: [Quest]
    public var facts: [Fact]
    public var spoilerWords: [String]
    /// For story games told in chapters (no clock): which regions each chapter lets you roam.
    public var chapters: [Chapter]?
    /// How the game's own log is laid out (tabs, and whether it goes region by region).
    /// Packs without one get a log built from what they hold.
    public var log: LogLayout?
    /// The game's own difficulty choices, asked once when the pack is first opened. nil means the game has none.
    public var difficulties: [String]?
    /// In-depth pages: boss fights, character builds, gear and upgrade paths.
    public var guides: [GuidePage]?
    /// Why the pack doesn't ask, when the game has no difficulty setting worth asking about.
    public var difficultyNote: String?
    /// Region map pictures, and where quests and story steps sit on them (Maps.swift).
    public var maps: [RegionMap]?
    /// Don't-miss hints: hidden fights, things that can be missed, places to come back to.
    public var hints: [Hint]?
    public var pins: [MapPin]?
    /// The game's own words for where you are, when it isn't told in chapters. nil means chapters and a quest log.
    public var story: StoryWords?

    public static func load(from url: URL) throws -> Pack {
        try JSONDecoder().decode(Pack.self, from: Data(contentsOf: url))
    }

    public func has(_ feature: String) -> Bool { features.contains(feature) }
    public func area(_ id: String) -> Area? { areas.first { $0.id == id } }
    public func step(_ id: String) -> Step? { steps.first { $0.id == id } }
    public func quest(_ id: String) -> Quest? { quests.first { $0.id == id } }
    public func title(of id: String) -> String { step(id)?.title ?? quest(id)?.title ?? id }
    public func chapter(_ number: Int) -> Chapter? { chapters?.first { $0.number == number } }
    /// "Chapter 3", or the game's own name for it, like "Epilogue Part 1".
    public func chapterName(_ number: Int) -> String { chapter(number)?.label ?? "Chapter \(number)" }
    /// The chapter's title, or nil when its name already says it (a world visit is just the world's name).
    public func chapterTitle(_ number: Int) -> String? {
        guard let title = chapter(number)?.title, title != chapterName(number) else { return nil }
        return title
    }
    /// "Chapter 3: The Isle", or only the name when there's no separate title.
    public func chapterHeading(_ number: Int) -> String {
        chapterName(number) + (chapterTitle(number).map { ": \($0)" } ?? "")
    }
    /// What one stretch of the story is called: "chapter", or the game's own word, like "world".
    public var storyUnit: String { story?.unit ?? "chapter" }
}

/// How a game without chapters says where you are, so the app asks in those words.
public struct StoryWords: Codable, Hashable {
    /// One word for a stretch of the story, like "world".
    public var unit: String
    /// Find my spot's first question, like "Which world are you in?".
    public var ask: String
    /// Where in the game to look for the answer.
    public var help: String?
    /// What he can type instead of a quest name, for a game with no quest log: "Place or boss".
    public var typeField: String
    public var typeHelp: String

    public init(unit: String, ask: String, help: String? = nil, typeField: String, typeHelp: String) {
        self.unit = unit
        self.ask = ask
        self.help = help
        self.typeField = typeField
        self.typeHelp = typeHelp
    }
}

public struct LogLayout: Codable, Hashable {
    /// Region by region, like Rebirth's quest log: a strip of regions over the quests.
    public var regions: Bool?
    public var tabs: [LogTab]
}

public struct LogTab: Codable, Hashable, Identifiable {
    public var id: String
    public var title: String
    /// "story" for the main story's steps, otherwise quest kinds like "side" or "canvas".
    public var show: [String]
}

public struct Chapter: Codable, Hashable, Identifiable {
    public var number: Int
    public var title: String
    public var area: String
    public var openAreas: [String]
    /// What the game calls it when that isn't "Chapter N", like "Epilogue Part 1".
    public var label: String?
    /// The parts of the chapter when he can roam, for chapters where a region only opens partway through
    /// or shuts before the end. nil means its open areas can be reached the whole chapter.
    public var roam: [RoamWindow]?
    /// How to tell this visit from another to the same place, in what the game shows ("Battle level 35").
    public var cue: String?
    public var id: Int { number }
}

/// A stretch of one chapter, from one main story part to another (both included), when he can roam some areas.
public struct RoamWindow: Codable, Hashable {
    public var from: String
    public var until: String
    /// The areas he can roam then. nil means all of the chapter's open areas.
    public var areas: [String]?
    public init(from: String, until: String, areas: [String]? = nil) {
        self.from = from
        self.until = until
        self.areas = areas
    }
}

public struct PackTheme: Codable, Hashable {
    public var ground: String
    public var panel: String
    public var ink: String
    public var dim: String
    public var accent: String
    public var accent2: String
    public var display: String
    /// The line drawing behind the top of each page: "clock", "streams" or "rings".
    public var motif: String?
    /// The book's spine colour on the shelf; the ground colour when left out.
    public var spine: String?
    /// Whose menus the log copies: "lr", "rebirth" or "rdr2". Left out, it keeps the plain guide-book look.
    public var look: String?
}

/// For games with a countdown, like Lightning Returns' doomsday clock.
public struct Clock: Codable, Hashable {
    public var startDays: Int
    public var maxDays: Int
    public var extraDay: Int?
    public var dayStarts: String
}

public struct Stat: Codable, Hashable, Identifiable {
    public var id: String
    public var label: String
    public var kind: String          // "number" or "choice"
    public var help: String?
    public var options: [String]?
    public var impliedBy: [String: String]?   // level -> step id that grants it
}

public struct Area: Codable, Hashable, Identifiable {
    public var id: String
    public var name: String
    public var blurb: String?
}

public struct Chain: Codable, Hashable, Identifiable {
    public var id: String
    public var number: String
    public var name: String
    public var area: String
    public var ask: String           // "scene": in order, pick the last scene; "pieces": any order, tick them
    public var fromDay: Int?
}

public struct Requirement: Codable, Hashable {
    public var id: String
    public var state: String         // "done" or "active"
}

public struct Hours: Codable, Hashable {
    public var from: String
    public var to: String
    public var text: String { "\(from)–\(to)" }
}

public struct DayRange: Codable, Hashable {
    public var from: Int?
    public var to: Int?
}

public struct Need: Codable, Hashable {
    public var stat: String
    public var atLeast: String
}

public struct Fight: Codable, Hashable {
    public var enemy: String?
    public var note: String?
}

/// One step of the main story.
public struct Step: Codable, Hashable, Identifiable {
    public var id: String
    public var chain: String?
    public var chapter: Int?
    public var order: Int
    public var area: String
    public var part: String?
    public var title: String
    public var place: String?
    public var hours: Hours?
    public var fromDay: Int?
    public var requires: [Requirement]
    public var directions: [String]
    public var meet: [String]
    public var boss: String?
    public var scene: String?
    public var pictureURL: String?
    public var picturePage: String?
    public var recap: String?
    public var final: Bool
    public var differ: Bool
    /// What closes for good once he starts this step, said before he starts it.
    public var warning: String?
}

/// A side quest or a Canvas of Prayers request.
public struct Quest: Codable, Hashable, Identifiable {
    public var id: String
    public var kind: String          // "side" or "canvas"; chapter games add world kinds like "intel"
    public var area: String
    public var title: String
    public var giver: String?
    public var place: String?
    public var hours: Hours?
    public var days: DayRange?
    public var requires: [Requirement]
    public var needs: [Need]
    public var requiresText: String?
    public var chain: String?
    public var chainNote: String?
    public var stars: Int
    public var fight: Fight?
    public var directions: [String]
    public var reward: String?
    public var missable: Bool
    public var differ: Bool
    // Chapter games only.
    public var fromChapter: Int?
    public var chapterOnly: Bool?     // can only be done during that one chapter (replay it with Chapter Select)
    public var count: Int?            // a group of the same thing in one region, like 6 towers
    public var category: String?
    public var places: [String]?
    public var hard: String?          // what Hard mode adds, like a manuscript
    /// The steps inside the quest, in order, each with where and (in clock games) when.
    public var questSteps: [QuestStep]?
    /// How many guides agree on `hours` (when the quest giver is around); 1 means only one guide gives it.
    public var hoursSources: Int?
    /// Why it can be missed, in plain words, and the last point it can be done.
    public var missableReason: String?
    public var until: String?
    /// The last chapter it can be done in, when it closes for good (chapter games). nil: read from `until`, or no end.
    public var closesAfter: Int?

    public var isSideQuest: Bool { kind == "side" || kind == "canvas" }
}

public struct QuestStep: Codable, Hashable {
    public var text: String
    public var place: String?
    public var area: String?
    public var hours: Hours?
    public var hoursSources: Int?
    public var missable: String?
}

public struct Fact: Codable, Hashable, Identifiable {
    public var id: String
    public var topic: String
    public var text: String
    /// The plain question it answers, like "How do I get stronger?". Facts with one show in How the game works.
    public var title: String?
    /// Words a player might type for it.
    public var keywords: [String]?
    /// Only true on these difficulties. nil means every difficulty.
    public var difficulty: [String]?
    /// 1 when only one guide says it.
    public var sources: Int?

    public init(id: String, topic: String, text: String, title: String? = nil, keywords: [String]? = nil,
                difficulty: [String]? = nil) {
        self.id = id
        self.topic = topic
        self.text = text
        self.title = title
        self.keywords = keywords
        self.difficulty = difficulty
    }

    /// Whether it holds for the difficulty he plays on (unknown counts as all).
    public func applies(to level: String?) -> Bool {
        guard let difficulty, let level else { return true }
        return difficulty.contains(level)
    }
}
