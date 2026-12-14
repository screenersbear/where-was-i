import Foundation

/// Where he is in the main story, part by part: the chapter and the part of it he's on, on a first run
/// and on a replay, and what that opens. Side quests that wait on a story part open once he's past it,
/// and regions that only open partway through a chapter follow the chapter's roam windows.
public extension Engine {
    /// The main story parts of one chapter, in order.
    func chapterSteps(_ chapter: Int) -> [Step] {
        pack.steps.filter { $0.chapter == chapter }.sorted { $0.order < $1.order }
    }

    /// The main story part after this one, into the next chapter when this is a chapter's last (nil at the end).
    func partAfter(_ id: String) -> String? {
        guard let step = pack.step(id), step.chapter != nil else { return nil }
        return pack.steps.filter { $0.chapter != nil && $0.order > step.order }.min { $0.order < $1.order }?.id
    }

    /// The story part he's on. First run: the step he's on, else the first story step not done (nil once the
    /// story is finished). Replay: the part he set in the chapter he loaded, its first part when he hasn't
    /// said (nil after the credits). Games without chapters have no parts: nil.
    func storyStep(_ progress: GameProgress) -> Step? {
        guard pack.chapters != nil else { return nil }
        if progress.isReplay {
            guard let chapter = progress.replayChapter else { return nil }
            let parts = chapterSteps(chapter)
            return parts.first { $0.id == progress.replayStep } ?? parts.first
        }
        let ordered = pack.steps.sorted { $0.order < $1.order }
        if let on = ordered.last(where: { progress.active.contains($0.id) }), on.chapter != nil { return on }
        return ordered.first { !progress.done.contains($0.id) }
    }

    /// Which part of its chapter a story step is: part 3 of 8.
    func partNumber(_ step: Step) -> (part: Int, of: Int)? {
        guard let chapter = step.chapter else { return nil }
        let parts = chapterSteps(chapter)
        guard let i = parts.firstIndex(where: { $0.id == step.id }) else { return nil }
        return (i + 1, parts.count)
    }

    /// "Part 3 of 8" for the part he's on, or nil when the game has no chapter parts (or he's past the credits).
    func partLabel(_ progress: GameProgress) -> String? {
        guard let step = storyStep(progress), step.chapter != nil, step.chapter == currentChapter(progress),
              let n = partNumber(step) else { return nil }
        return "Part \(n.part) of \(n.of)"
    }

    /// Whether the story is past this step where he is now. "active" asks only that he has reached it.
    /// A first run goes by what he has done; a replay by the part he has loaded (everything after the credits).
    func storyPassed(_ step: Step, _ progress: GameProgress, reached: Bool = false) -> Bool {
        guard progress.isReplay, pack.chapters != nil, step.chapter != nil else {
            return progress.done.contains(step.id) || (reached && progress.active.contains(step.id))
        }
        guard let chapter = progress.replayChapter else { return true }
        guard let on = storyStep(progress) else { return (step.chapter ?? 0) < chapter }
        return reached ? step.order <= on.order : step.order < on.order
    }

    /// Whether one requirement is met where he is now. Story parts count by his place in the story,
    /// so a replay of Chapter 2 doesn't count the rest of the story as done.
    func met(_ req: Requirement, _ progress: GameProgress) -> Bool {
        if let step = stepsByID[req.id], progress.isReplay {
            return storyPassed(step, progress, reached: req.state == "active")
        }
        return progress.done.contains(req.id) || (req.state == "active" && progress.active.contains(req.id))
    }

    /// The latest main story part a quest waits on, in a game with chapters.
    func storyGate(_ quest: Quest) -> Step? {
        guard pack.chapters != nil else { return nil }
        return quest.requires.compactMap { stepsByID[$0.id] }.filter { $0.chapter != nil }.max { $0.order < $1.order }
    }

    /// The roam windows of this chapter that cover the quest's area. nil when the whole chapter is open to it
    /// (no windows, none that name its area, or a thing tied to this one chapter).
    func roamWindows(_ quest: Quest, chapter: Int) -> [RoamWindow]? {
        guard quest.chapterOnly != true, let c = pack.chapter(chapter), let roam = c.roam, !roam.isEmpty else { return nil }
        let covering = roam.filter { ($0.areas ?? c.openAreas).contains(quest.area) }
        return covering.isEmpty ? nil : covering
    }

    /// The parts (as story orders) a window covers.
    func span(_ w: RoamWindow) -> ClosedRange<Int>? {
        guard let a = stepsByID[w.from]?.order, let b = stepsByID[w.until]?.order, a <= b else { return nil }
        return a...b
    }

    /// Whether he can reach the quest at this part of the chapter (the chapter must already let him roam it).
    func openAt(_ quest: Quest, chapter: Int, step: Step?) -> Bool {
        guard openIn(quest, chapter: chapter) else { return false }
        guard let step, step.chapter == chapter, let windows = roamWindows(quest, chapter: chapter) else { return true }
        return windows.contains { span($0)?.contains(step.order) ?? true }
    }

    /// Whether the quest is reachable where he is now: chapter and part.
    func reachableNow(_ quest: Quest, _ progress: GameProgress) -> Bool {
        guard let chapter = currentChapter(progress) else { return quest.chapterOnly != true }
        return openAt(quest, chapter: chapter, step: storyStep(progress))
    }

    /// Where a quest's region stands at this part of the chapter, when the chapter opens it only for some parts.
    enum PartState: Equatable {
        case inside(closesAfter: Int, backAt: Int?)   // reachable now, but shuts after a part before the chapter ends
        case before(opensAt: Int, again: Bool)        // not yet (or not again) in this chapter
        case shutRest(closedAfter: Int)                // shut for the rest of this chapter
    }

    /// nil when the region is open from here to the end of the chapter, or the chapter has no windows for it.
    func partState(_ q: Quest, chapter now: Int, step: Step?) -> PartState? {
        guard let step, step.chapter == now, let windows = roamWindows(q, chapter: now) else { return nil }
        let spans = windows.compactMap(span).sorted { $0.lowerBound < $1.lowerBound }
        guard !spans.isEmpty else { return nil }
        let parts = chapterSteps(now)
        let lastOrder = parts.last?.order ?? step.order
        let partOf = { (order: Int) -> Int in (parts.firstIndex { $0.order >= order } ?? 0) + 1 }
        if let inside = spans.first(where: { $0.contains(step.order) }) {
            if inside.upperBound >= lastOrder { return nil }
            let back = spans.first { $0.lowerBound > inside.upperBound }.map { partOf($0.lowerBound) }
            return .inside(closesAfter: partOf(inside.upperBound), backAt: back)
        }
        if let next = spans.first(where: { $0.lowerBound > step.order }) {
            return .before(opensAt: partOf(next.lowerBound), again: spans.contains { $0.upperBound < step.order })
        }
        return .shutRest(closedAfter: partOf(spans.last!.upperBound))
    }
}
