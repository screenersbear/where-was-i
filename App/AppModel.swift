import Foundation
import SwiftUI

/// A pack as found inside the app, with the folder its pictures live in.
struct LoadedPack: Identifiable, Hashable {
    var pack: Pack
    var folder: URL
    var id: String { pack.id }

    func image(_ relative: String?) -> UIImage? {
        guard let relative else { return nil }
        return UIImage(contentsOfFile: folder.appendingPathComponent(relative).path)
    }

    /// A step's picture, fetched onto the Mac at install time (art/steps/<id>.jpg).
    func picture(for step: Step) -> UIImage? { image("art/steps/\(step.id).jpg") }
}

/// Holds the packs and his progress, and saves after every change.
@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var packs: [LoadedPack] = []
    @Published private(set) var saved = SavedData()
    @Published var currentPackID: String?
    @Published var notice: String?

    let store: ProgressStore
    private let isUITest = ProcessInfo.processInfo.arguments.contains("-uiTest")

    static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    init() {
        store = ProgressStore(folder: Self.documents)
        store.mirror = { Keychain.save($0, key: "progress") }
        store.mirrorLoad = { Keychain.load(key: "progress") }
        packs = Self.loadPacks(includeDemo: isUITest)
        let (data, source) = store.load()
        saved = data
        switch source {
        case .backup(let name): notice = "Your progress was restored from the backup \(name)."
        case .mirror: notice = "Your progress was restored from the copy kept in the Keychain."
        default: break
        }
        if !store.setAside.isEmpty {
            notice = "Part of your save couldn't be read, so I kept a copy of it in Files, under Where Was I, Unreadable saves. Nothing was deleted."
        }
        if ProcessInfo.processInfo.arguments.contains("-seedDemoProgress") { seedDemo() }
        currentPackID = saved.lastPackID.flatMap { id in packs.contains { $0.id == id } ? id : nil }
        Self.forgetFlags()
    }

    /// Every pack folder inside the app's Packs folder. The made-up demos show only when they're alone.
    static func loadPacks(includeDemo: Bool) -> [LoadedPack] {
        guard let root = Bundle.main.url(forResource: "Packs", withExtension: nil) else { return [] }
        let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        var found = folders.compactMap { folder -> LoadedPack? in
            guard let pack = try? Pack.load(from: folder.appendingPathComponent("pack.json")) else { return nil }
            return LoadedPack(pack: includeDemo ? LookPreview.apply(pack) : pack, folder: folder)
        }
        found.sort { $0.pack.title < $1.pack.title }
        let real = found.filter { !$0.id.hasPrefix("demo") }
        if includeDemo {
            // Screen tests use one made-up pack at a time: the chapter demo only when asked for,
            // or both together when a test looks at the shelf itself.
            if ProcessInfo.processInfo.arguments.contains("-shelfDemo") { return found.filter { $0.id.hasPrefix("demo") } }
            let args = ProcessInfo.processInfo.arguments
            let want = args.contains("-demoWorlds") ? "demo-worlds" : args.contains("-chapterDemo") ? "demo-chapters" : "demo"
            return found.filter { $0.id == want }
        }
        return real.isEmpty ? found : real
    }

    var currentPack: LoadedPack? { packs.first { $0.id == currentPackID } }

    /// A part of the guide to open straight away, from a tab on the shelf's front book.
    @Published var startRoute: Route?

    func open(_ id: String, route: Route? = nil) {
        startRoute = route
        currentPackID = id
        saved.lastPackID = id
        save()
    }

    func backToShelf() { currentPackID = nil }

    func progress(_ packID: String) -> GameProgress { saved.games[packID] ?? GameProgress() }

    func update(_ packID: String, _ change: (inout GameProgress) -> Void) {
        var p = progress(packID)
        change(&p)
        p.updatedAt = Date()
        saved.games[packID] = p
        save()
    }

    /// He opened a quest in the log, so it loses its NEW tag. Leaves updatedAt alone: opening isn't progress.
    func markOpened(_ id: String, packID: String) {
        var p = progress(packID)
        var seen = p.opened ?? []
        guard !seen.contains(id) else { return }
        seen.insert(id)
        p.opened = seen
        saved.games[packID] = p
        save()
    }

    /// Find my spot's answers become his progress.
    func applySpot(_ answers: SpotAnswers, time: String?, pack: Pack) {
        let spot = Engine(pack: pack).findSpot(answers)
        update(pack.id) { p in
            p.day = answers.day
            p.time = time
            p.answers = answers
            p.done = p.done.filter { pack.quest($0) != nil }.union(spot.done)
            // Quests he marked as started stay started; the story's place comes from his answers.
            p.active = spot.active.union(p.active.filter { pack.quest($0) != nil && !spot.done.contains($0) })
        }
    }

    /// Places him from a name on his game screen: `id` is where he is now, or just behind him when finished.
    func place(_ id: String, finished: Bool, pack: Pack) {
        let p = progress(pack.id)
        // In a replay the story stays finished: "I'm here" on a story step loads that step's chapter.
        if p.isReplay, pack.step(id)?.chapter != nil {
            setPart(id, pack: pack)
            return
        }
        let engine = Engine(pack: pack)
        let base = p.answers ?? SpotAnswers(day: p.day)
        let answers = engine.place(id, finished: finished, into: base)
        // Story lines the placing moved: their old "current" step gives way to the new one.
        let moved = Set(answers.chains.keys.filter { answers.chains[$0] != base.chains[$0] })
        applySpot(answers, time: p.time, pack: pack)
        update(pack.id) { q in
            // Nothing he ticked before is lost: placing only ever adds.
            q.done.formUnion(p.done)
            q.done.formUnion(engine.questsBefore(id))
            let kept = p.active.filter { a in pack.step(a)?.chain.map { !moved.contains($0) } ?? true }
            q.active.formUnion(kept)
            if finished { q.done.insert(id); q.active.remove(id) } else if !q.done.contains(id) { q.active.insert(id) }
            q.active.subtract(q.done)
            if pack.step(id) != nil, q.active.allSatisfy({ pack.step($0) == nil }), let next = engine.nextToMakeCurrent(q) {
                q.active.insert(next.id)
            }
        }
        Feedback.success()
    }

    /// "Done, what's next": marks it done and makes the next main step the current one.
    func markDone(_ id: String, pack: Pack) {
        update(pack.id) { p in
            p.done.insert(id)
            p.active.remove(id)
            if let total = pack.quest(id)?.count {   // a counted group ticked as a whole: all of it is done
                var counts = p.counts ?? [:]
                counts[id] = total
                p.counts = counts
            }
            if pack.step(id) != nil, p.active.allSatisfy({ pack.step($0) == nil }), let next = Engine(pack: pack).nextToMakeCurrent(p) {
                p.active.insert(next.id)
            }
        }
        Feedback.success()
    }

    /// "I'm on this part" of the main story, in a game with chapters. A replay keeps the story finished and loads
    /// that part of its chapter. A first run moves his place to it, backwards too: the parts before it count as done,
    /// the ones from it on as not yet. Side quests he ticked stay ticked.
    func setPart(_ id: String, pack: Pack) {
        guard let step = pack.step(id), step.chapter != nil else { return }
        let p = progress(pack.id)
        if p.isReplay {
            update(pack.id) { q in
                q.replayChapter = step.chapter
                q.replayStep = id
            }
            Feedback.success()
            return
        }
        let engine = Engine(pack: pack)
        applySpot(engine.place(id, finished: false, into: p.answers ?? SpotAnswers(day: p.day)), time: p.time, pack: pack)
        update(pack.id) { q in
            q.done.formUnion(p.done.filter { pack.quest($0) != nil })
            for s in pack.steps where s.chapter != nil {
                if s.order < step.order { q.done.insert(s.id) } else { q.done.remove(s.id) }
            }
            q.active = q.active.filter { pack.step($0) == nil }
            q.active.insert(id)
        }
        Feedback.success()
    }

    /// First playthrough or replay. Switching keeps everything he has told the app.
    func setReplay(_ on: Bool, pack: Pack) {
        let story = Set(pack.steps.map(\.id))
        update(pack.id) { p in
            if on {
                // A new playthrough starts at the first chapter, not after the credits, so its story isn't all done.
                let fresh = !p.isReplay
                p.startReplay(storySteps: story)
                if fresh, p.replayChapter == nil, let first = pack.chapters?.first?.number {
                    p.replayChapter = first
                    p.replayStep = nil
                }
            } else {
                p.endReplay(storySteps: story)
            }
        }
        Feedback.success()
    }

    /// Replaying from a chapter he loads with Chapter Select (nil: after the credits). Starts a replay if he
    /// wasn't in one; his first-run place is kept aside for when he switches back.
    func setReplayChapter(_ chapter: Int?, pack: Pack) {
        let story = Set(pack.steps.map(\.id))
        update(pack.id) { p in
            p.startReplay(storySteps: story)
            if p.replayChapter != chapter { p.replayStep = nil }
            p.replayChapter = chapter
        }
        Feedback.success()
    }

    /// Replay check-in: the chapter he loaded and what he has already done.
    func applyReplay(chapter: Int?, done: Set<String>, counts: [String: Int], pack: Pack) {
        let story = Set(pack.steps.map(\.id))
        update(pack.id) { p in
            p.startReplay(storySteps: story)
            p.replayChapter = chapter
            p.replayStep = nil
            p.done = story.union(done)
            p.counts = counts
        }
    }

    func setCount(_ id: String, to value: Int, pack: Pack) {
        update(pack.id) { p in
            var counts = p.counts ?? [:]
            counts[id] = value
            p.counts = counts
            if let total = pack.quest(id)?.count {
                if value >= total { p.done.insert(id) } else { p.done.remove(id) }
            }
        }
    }

    /// "I've started it": a quest he has accepted in the game but not finished. Kept with his progress.
    func setStarted(_ id: String, _ on: Bool, pack: Pack) {
        update(pack.id) { p in
            if on { p.active.insert(id); p.done.remove(id) } else { p.active.remove(id) }
        }
        Feedback.success()
    }

    /// Quests he has started and not finished, in the guide's order.
    func startedQuests(_ pack: Pack) -> [Quest] {
        let p = progress(pack.id)
        return pack.quests.filter { p.active.contains($0.id) && !p.done.contains($0.id) }
    }

    /// One box on an entry's checklist, ticked or cleared. The entry itself is finished with Done on its panel.
    func toggleTick(_ id: String, _ i: Int, pack: Pack) {
        update(pack.id) { $0.toggleTick(id, i) }
    }

    func undoDone(_ id: String, pack: Pack) {
        update(pack.id) { p in
            p.done.remove(id)
            if pack.quest(id)?.count != nil, let total = pack.quest(id)?.count, (p.counts?[id] ?? 0) >= total {
                p.counts?[id] = total - 1   // "not done after all": one is still left
            }
        }
    }

    func save() {
        saved.savedAt = Date()
        do {
            try store.save(saved)
        } catch {
            notice = "I couldn't save just now: \(error.localizedDescription). Your last save is still safe."
        }
    }

    /// Copies the save to the folder he picked in Files (for example iCloud Drive), if he picked one.
    func backUpOutside() {
        guard let bytes = try? ProgressStore.encode(saved) else { return }
        OutsideBackup.write(bytes)
    }

    func restore(from url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            saved = try store.restore(from: url)
            if saved.lastPackID == nil { saved.lastPackID = currentPackID }
            save()
            notice = "Restored. Your progress before this was kept as a backup too."
            Feedback.success()
        } catch {
            notice = "That file couldn't be restored: \(error.localizedDescription)"
            Feedback.warning()
        }
    }

    /// Flags were taken out of the app. Anything an earlier version left behind (a flag waiting to send,
    /// the GitHub key) is cleared quietly. His progress is kept elsewhere and isn't touched.
    private static func forgetFlags() {
        let folder = documents.appendingPathComponent("Flags")
        try? FileManager.default.removeItem(at: folder.appendingPathComponent("waiting.json"))
        if (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.isEmpty == true {
            try? FileManager.default.removeItem(at: folder)
        }
        Keychain.delete(key: "github-token")
    }

    private func seedDemo() {
        var p = GameProgress(day: 2, done: ["town-0", "river-1"], active: ["river-2"])
        if ProcessInfo.processInfo.arguments.contains("-seedAreaDone") {   // the river finished: pick the next area
            p = GameProgress(day: 3, time: "12:00", done: ["town-0", "river-1", "river-2", "river-3"], active: [])
        }
        p.stats = ["level": "7"]
        saved.games["demo"] = p
        saved.lastPackID = "demo"
        try? store.save(saved)
    }
}
