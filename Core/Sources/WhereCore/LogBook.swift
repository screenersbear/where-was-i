import Foundation

/// The game's own log, rebuilt with the answers the game leaves out.
/// Like the game's log, it lists what he has found: the story so far and what's open now.
/// Story steps further on stay hidden (only counted); side quests that open later are listed apart.
/// In replay mode he knows the story, so everything shows.
public enum LogState: String, Hashable {
    case started, open, later, done
}

public struct LogEntry: Identifiable, Hashable {
    public var id: String
    public var title: String
    public var isStory: Bool
    public var kind: String
    public var area: String
    public var state: LogState
    /// Where it happens: the area and the spot in it.
    public var whereText: String
    /// The first thing to do, which the game's log doesn't say.
    public var next: String?
    /// What it needs before it opens, or before it can be done.
    public var needs: String?
    /// When it can be missed, in a few words ("Gone after Day 7", "Only in Chapter 3").
    public var missable: String?
    public var hours: Hours?
    /// Quests only: whether it's open now, closing, paused, opening later or gone, from the story so far.
    public var timing: QuestTiming?
}

public struct LogGroup: Identifiable, Hashable {
    public var id: String
    public var title: String
    public var entries: [LogEntry]
    /// Story steps further on, counted but not named.
    public var hidden: Int

    /// Everything in it is done and nothing further on is hidden: a finished chapter or region, which the
    /// log folds away until he opens it.
    public var finished: Bool { !entries.isEmpty && hidden == 0 && entries.allSatisfy { $0.state == .done } }
    /// In chapter games, the story chapter this group is (nil for anything else).
    public var chapter: Int? = nil
    /// Whether this is the chapter he's in now.
    public var current = false

    /// How the log first shows it: a finished group folded, and in chapter games every chapter but the one
    /// he's in, so the story list is one line a chapter with his own chapter open.
    public var startsFolded: Bool { finished || (chapter != nil && !current) }
}

public extension Pack {
    /// The pack's log layout, or one built from what it holds: the story, then each kind of quest.
    var logLayout: LogLayout {
        if let log { return log }
        var tabs: [LogTab] = steps.isEmpty ? [] : [LogTab(id: "story", title: "Main story", show: ["story"])]
        var seen: [String] = []
        for q in quests where !seen.contains(q.kind) { seen.append(q.kind) }
        tabs += seen.map { LogTab(id: $0, title: $0.prefix(1).uppercased() + $0.dropFirst(), show: [$0]) }
        return LogLayout(regions: has("linear"), tabs: tabs)
    }
}

public extension Engine {
    /// The log's entries he's on right now: story steps he's on and quests he started, from every tab.
    func logStarted(_ progress: GameProgress) -> [LogEntry] {
        let story = pack.steps.filter { progress.active.contains($0.id) && !progress.done.contains($0.id) }
        let quests = pack.quests.filter { progress.active.contains($0.id) && !progress.done.contains($0.id) }
        return story.map { entry($0, progress, state: .started) } + quests.map { entry($0, progress) }
    }

    /// One tab of the log, in groups: by chain or chapter for the story, by area for quests.
    /// With a region given, only that region's quests (the story always shows whole).
    func log(_ tab: LogTab, _ progress: GameProgress, region: String? = nil) -> [LogGroup] {
        var groups: [LogGroup] = []
        if tab.show.contains("story") { groups += storyGroups(progress) }
        let kinds = Set(tab.show.filter { $0 != "story" })
        if !kinds.isEmpty {
            let reached = reachedAreas(progress)
            let now = currentChapter(progress)
            for area in pack.areas where (region == nil || area.id == region) && (reached?.contains(area.id) ?? true) {
                let quests = pack.quests.filter { q in
                    guard kinds.contains(q.kind), q.area == area.id else { return false }
                    // A first run never lists what belongs to chapters still ahead of him.
                    if !progress.isReplay, let now, (q.fromChapter ?? 1) > now { return false }
                    return true
                }
                    .sorted { $0.title.lowercased() < $1.title.lowercased() }
                guard !quests.isEmpty else { continue }
                // Started, closing, open, paused, later, gone, done; by name within each.
                let entries = quests.map { entry($0, progress) }
                    .sorted { (Engine.logRank($0), $0.title.lowercased()) < (Engine.logRank($1), $1.title.lowercased()) }
                groups.append(LogGroup(id: "\(tab.id)-\(area.id)", title: area.name, entries: entries, hidden: 0))
            }
        }
        return groups
    }

    /// Main story: finished steps, the ones he's on and the ones open now. The rest is only counted.
    private func storyGroups(_ progress: GameProgress) -> [LogGroup] {
        let open = Set(nextUp(progress).map(\.id))
        let showAll = progress.isReplay
        // Groups in story order: by chapter in chapter games, else by chain (a step with no chain goes by its area).
        let byChapter = pack.chapters != nil && pack.has("linear")
        var keys: [(id: String, title: String)] = []
        var stepsFor: [String: [Step]] = [:]
        for step in pack.steps.sorted(by: { $0.order < $1.order }) {
            let key: (id: String, title: String)
            if byChapter, let n = step.chapter {
                key = ("ch\(n)", pack.chapterName(n) + (pack.chapter(n).map { ": \($0.title)" } ?? ""))
            } else if let id = step.chain, let chain = pack.chains.first(where: { $0.id == id }) {
                key = (id, "\(chain.number) \(chain.name)".trimmingCharacters(in: .whitespaces))
            } else {
                key = ("area-\(step.area)", pack.area(step.area)?.name ?? step.area)
            }
            if stepsFor[key.id] == nil { keys.append(key) }
            stepsFor[key.id, default: []].append(step)
        }
        // A replay tracks its own story: parts before the one he loaded are done, the rest still to play,
        // whatever the first run finished. After the credits (no chapter loaded) the whole story is done.
        let here = progress.isReplay ? storyStep(progress) : nil
        let nowChapter = byChapter ? currentChapter(progress) : nil
        var groups: [LogGroup] = []
        for key in keys {
            let steps = stepsFor[key.id] ?? []
            var entries: [LogEntry] = []
            var hidden = 0
            for step in steps {
                let state: LogState
                if let here {
                    state = step.order < here.order ? .done : step.id == here.id ? .started : .later
                } else {
                    state = progress.done.contains(step.id) ? .done
                        : progress.active.contains(step.id) ? .started : open.contains(step.id) ? .open : .later
                }
                if state == .later && !showAll { hidden += 1; continue }
                entries.append(entry(step, progress, state: state))
            }
            // A chapter or chain he hasn't reached stays out entirely, title and all.
            if entries.isEmpty { continue }
            var group = LogGroup(id: "story-\(key.id)", title: key.title, entries: entries, hidden: hidden)
            if byChapter, let n = steps.first?.chapter {
                group.chapter = n
                group.current = n == nowChapter
            }
            groups.append(group)
        }
        return groups
    }

    /// Chapter games on a first run: the regions the chapters so far have let him reach. Nil means every region.
    func reachedAreas(_ progress: GameProgress) -> Set<String>? {
        guard !progress.isReplay, let chapters = pack.chapters, let now = currentChapter(progress) else { return nil }
        var areas = Set<String>()
        for c in chapters where c.number <= now { areas.formUnion(c.openAreas); areas.insert(c.area) }
        for s in pack.steps where progress.done.contains(s.id) || progress.active.contains(s.id) { areas.insert(s.area) }
        return areas
    }

    /// Whether the log already shows this story step: done, under way, or open now.
    private func storyKnown(_ id: String, _ progress: GameProgress) -> Bool {
        progress.done.contains(id) || progress.active.contains(id) || nextUp(progress).contains { $0.id == id }
    }

    /// Where an entry sits in its group: started, closing, open, paused, later, gone, done.
    static func logRank(_ e: LogEntry) -> Int {
        if e.state == .started { return 0 }
        if e.state == .done { return 6 }
        if e.timing?.isGone == true { return 5 }
        if e.state == .later { return 4 }
        if e.timing?.isClosing == true { return 1 }
        return e.timing?.isPausing == true ? 3 : 2
    }

    func entry(_ step: Step, _ progress: GameProgress, state: LogState) -> LogEntry {
        let area = pack.area(step.area)?.name ?? step.area
        return LogEntry(id: step.id, title: step.title, isStory: true, kind: "story", area: step.area, state: state,
                        whereText: [area, step.place].compactMap { $0 }.joined(separator: " · "),
                        next: state == .done ? nil : step.directions.first,
                        needs: nil, missable: nil, hours: state == .done ? nil : step.hours)
    }

    func entry(_ quest: Quest, _ progress: GameProgress) -> LogEntry {
        let area = pack.area(quest.area)?.name ?? quest.area
        let lock = lockReason(quest, progress)
        var reason = lock.map(describe)
        if !progress.isReplay, case .after(let id)? = lock, pack.step(id) != nil, !storyKnown(id, progress) {
            reason = "Later in the main story"
        }
        if let to = quest.days?.to, progress.day > to, reason == nil { reason = "Ended after Day \(to)" }
        let state: LogState = progress.done.contains(quest.id) ? .done
            : progress.active.contains(quest.id) ? .started : reason == nil ? .open : .later
        var missable: String?
        if quest.missable || quest.chapterOnly == true {
            if let to = quest.days?.to { missable = "Gone after Day \(to)" }
            else if let until = quest.until { missable = "Do it by the \(until.prefix(1).lowercased() + until.dropFirst())" }
            else if quest.chapterOnly == true { missable = "Only in Chapter \(quest.fromChapter ?? 1)" }
            else { missable = "Can be missed" }
        }
        let needs = state == .later ? reason : quest.requiresText
        return LogEntry(id: quest.id, title: quest.title, isStory: false, kind: quest.kind, area: quest.area, state: state,
                        whereText: [area, quest.place ?? quest.giver].compactMap { $0 }.joined(separator: " · "),
                        next: state == .done || state == .later ? nil : (quest.questSteps?.first?.text ?? quest.directions.first),
                        needs: state == .done ? nil : needs,
                        missable: state == .done ? nil : missable, hours: state == .done ? nil : quest.hours,
                        timing: state == .done ? nil : timing(quest, progress))
    }
}
