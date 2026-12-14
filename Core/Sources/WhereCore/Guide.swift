import Foundation

/// Answers a question from the whole pack: how the game works, quests, their steps and the story.
/// It finds the passages that fit best and gives the plain answer; the phone's own model can word it shorter.
public enum Guide {
    public struct Answer: Hashable {
        /// The plain answer, from the guide's own words.
        public var text: String
        /// The passages it came from, best first, for the on-device model to answer from.
        public var notes: [Search.Hit]
        /// A quest or story step to open, only when that page is the answer.
        public var link: Search.Hit?
        /// A boss, build or gear page the answer came from.
        public var page: String?
    }

    /// Words that mean the same thing to a player, by their stem.
    static let alike: [String: [String]] = [
        "strong": ["strength", "stat", "level", "power", "boost", "upgrade", "grow"],
        "strength": ["strong", "stat", "level", "power"],
        "level": ["stat", "strong", "strength", "exp", "experience", "grow"],
        "stat": ["strength", "level", "strong"],
        "power": ["strong", "stat", "level"],
        "time": ["day", "clock", "hour", "extend", "chronostasi"],
        "day": ["time", "clock", "extend"],
        "clock": ["time", "day", "hour"],
        "buy": ["shop", "store", "vendor", "merchant", "sell", "purchase"],
        "shop": ["buy", "store", "vendor", "merchant"],
        "store": ["shop", "buy", "vendor"],
        "potion": ["heal", "recovery", "restore", "tonic"],
        "heal": ["potion", "recover", "restore", "health", "tonic"],
        "money": ["gil", "cash", "earn", "dollar", "sell"],
        "gil": ["money", "cash"],
        "save": ["saving"],
        "die": ["death", "health", "dead"],
        "fight": ["combat", "battle"],
        "battle": ["combat", "fight"],
        "combat": ["battle", "fight"],
        "hard": ["difficulty"],
        "easy": ["difficulty"],
    ]

    static let skip: Set<String> = [
        "the", "and", "for", "where", "what", "how", "who", "when", "can", "does", "with", "that", "this",
        "find", "get", "you", "are", "was", "there", "from", "have", "has", "into", "about", "which",
        "should", "would", "could", "any", "way", "need", "want", "make", "some", "game", "much", "many", "why",
        "do", "is", "it", "to", "of", "in", "on", "my", "me", "an", "or", "at", "be", "so", "up", "am", "if", "go",
    ]

    /// A word without its ending, so "stronger", "potions" and "levels" meet "strong", "potion", "level".
    public static func stem(_ word: String) -> String {
        var w = word.lowercased()
        if w.hasSuffix("ies") && w.count > 4 { return String(w.dropLast(3)) + "y" }
        for end in ["ing", "ers", "est", "er", "ed", "es", "s"] where w.hasSuffix(end) && w.count - end.count >= 3 {
            w = String(w.dropLast(end.count))
            break
        }
        return w
    }

    public static func stems(_ text: String) -> [String] {
        text.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count >= 2 && !skip.contains($0) }
            .map(stem)
            .filter { $0.count >= 2 }
    }

    /// "How do I...", "why", "what does...": a question about the game's rules rather than a place.
    static func asksHow(_ question: String) -> Bool {
        let q = question.lowercased().trimmingCharacters(in: .whitespaces)
        return ["how", "why", "what", "can i", "is there", "does", "do i", "should"].contains { q.hasPrefix($0) }
    }

    struct Passage {
        var hit: Search.Hit
        var strong: Set<String>   // title and keywords
        var body: Set<String>
        var title: Set<String> = []   // a fact's own question
    }

    static func passages(_ pack: Pack, difficulty: String?, hidden: Set<String> = []) -> [Passage] {
        var out: [Passage] = []
        func add(_ kind: Search.Hit.Kind, _ id: String, _ title: String, _ text: String, strong: String, body: String) {
            out.append(Passage(hit: Search.Hit(kind: kind, id: id, title: title, text: text, score: 0),
                               strong: Set(stems(strong)), body: Set(stems(body))))
        }
        for f in pack.facts where f.applies(to: difficulty) {
            let title = f.title ?? f.topic.capitalized
            add(.fact, f.id, title, f.text, strong: ([title, f.topic] + (f.keywords ?? [])).joined(separator: " "), body: f.text)
            if f.title != nil { out[out.count - 1].title = Set(stems(title)) }
        }
        for q in pack.quests {
            let body = ([q.giver, q.place, q.reward, q.requiresText].compactMap { $0 } + q.directions).joined(separator: " ")
            add(.quest, q.id, q.title, body, strong: q.title, body: body)
            for s in q.questSteps ?? [] {
                add(.quest, q.id, q.title, s.text, strong: q.title, body: ([s.text, s.place].compactMap { $0 }).joined(separator: " "))
            }
        }
        for s in pack.steps {
            let body = ([s.place, s.boss].compactMap { $0 } + s.directions + s.meet).joined(separator: " ")
            add(.step, s.id, s.title, body, strong: s.title, body: body)
        }
        // Each section of a boss, build or gear page is its own passage, so "what is X weak to" finds that section.
        for g in pack.guides ?? [] where !hidden.contains(g.id) {
            let name = ([g.title, g.who].compactMap { $0 } + (g.keywords ?? [])).joined(separator: " ")
            let kind = g.kind == "boss" ? "boss fight beat" : (g.kind == "build" ? "build setup materia equipment" : "gear upgrade")
            if let weak = g.weak, !weak.isEmpty {
                let text = "\(g.title) is weak to \(weak.joined(separator: ", "))."
                    + (g.resist.map { $0.isEmpty ? "" : " It resists \($0.joined(separator: ", "))." } ?? "")
                add(.guide, g.id, g.title, text, strong: name + " weak weakness " + kind, body: text)
            }
            for section in g.sections {
                let text = "\(g.title), \(section.title.lowercased()): " + section.lines.joined(separator: " ")
                add(.guide, g.id, g.title, text, strong: name + " " + section.title + " " + kind, body: section.lines.joined(separator: " "))
            }
        }
        // Don't-miss hints answer "anything I can miss here", "hidden boss", "come back later".
        for h in pack.hints ?? [] where !hidden.contains(h.id) {
            let text = ([h.clue] + (h.how ?? [])).joined(separator: " ")
            let place = h.area.flatMap { pack.area($0)?.name } ?? ""
            let words = h.label + " " + place
                + (h.kind == "hidden-fight" ? " hidden secret optional boss fight unlock" : "")
                + (h.kind == "missable" ? " miss missable missed lose before late" : "")
                + (h.kind == "come-back" ? " come back return later revisit" : "")
                + (h.kind == "locked-after" ? " closes locked shut leave later" : "")
            add(.fact, h.id, h.label, text, strong: words, body: text + " " + (h.quest.map { pack.title(of: $0) } ?? ""))
        }
        return out
    }

    /// The passages that fit the question, best first.
    public static func find(_ question: String, in pack: Pack, difficulty: String? = nil, hidden: Set<String> = [],
                            limit: Int = 6) -> [Search.Hit] {
        let terms = Array(Set(stems(question)))
        guard !terms.isEmpty else { return [] }
        let how = asksHow(question)
        var best: [String: Search.Hit] = [:]
        for p in passages(pack, difficulty: difficulty, hidden: hidden) {
            var score = 0
            for t in terms {
                if p.strong.contains(t) { score += 6 } else if p.body.contains(t) { score += 2 }
                for a in alike[t] ?? [] {
                    if p.strong.contains(a) { score += 3 } else if p.body.contains(a) { score += 1 }
                }
            }
            guard score > 0 else { continue }
            // The question is the fact's own question, in his words or nearly.
            if !p.title.isEmpty && p.title == Set(terms) { score += 12 } else if !p.title.isEmpty && Set(terms).isSubset(of: p.title) { score += 6 }
            if (p.hit.kind == .fact || p.hit.kind == .guide) && how { score *= 2 }
            var hit = p.hit
            hit.score = score
            let key = "\(hit.kind)-\(hit.id)-\(hit.text.prefix(40))"
            if (best[key]?.score ?? -1) < score { best[key] = hit }
        }
        return Array(best.values.sorted { $0.score != $1.score ? $0.score > $1.score : $0.id < $1.id }.prefix(limit))
    }

    /// The plain answer. A quest or step is linked only when its own name is in the question,
    /// or when nothing about how the game works fits.
    public static func answer(_ question: String, in pack: Pack, difficulty: String? = nil,
                              hidden: Set<String> = []) -> Answer? {
        let notes = find(question, in: pack, difficulty: difficulty, hidden: hidden)
        guard let top = notes.first else { return nil }
        if top.kind == .guide {
            var text = top.text
            if let second = notes.dropFirst().first(where: { $0.kind == .guide && $0.id == top.id }),
               second.score * 4 >= top.score * 3 {
                text += " " + second.text
            }
            return Answer(text: text, notes: notes, link: nil, page: top.id)
        }
        if top.kind == .fact {
            var text = top.text
            if let second = notes.dropFirst().first(where: { $0.kind == .fact && $0.id != top.id }),
               second.score * 4 >= top.score * 3 {
                text += " " + second.text
            }
            return Answer(text: text, notes: notes, link: nil)
        }
        let named = !Set(stems(top.title)).isDisjoint(with: Set(stems(question)))
        let fact = notes.first { $0.kind == .fact }
        if let fact, !named || (asksHow(question) && fact.score * 2 >= top.score) {
            return Answer(text: fact.text, notes: notes, link: nil)
        }
        var link = top
        if link.kind == .quest, let q = pack.quest(link.id) { link.text = q.directions.joined(separator: " ") }
        return Answer(text: Search.scriptedAnswer(link, in: pack), notes: notes, link: link)
    }
}
