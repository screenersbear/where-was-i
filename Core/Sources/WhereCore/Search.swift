import Foundation

/// Finds what a typed or spoken question is about, inside the pack. Works fully offline.
public struct Search {
    public struct Hit: Hashable {
        public enum Kind: Hashable { case step, quest, fact, guide }
        public var kind: Kind
        public var id: String
        public var title: String
        public var text: String
        public var score: Int
    }

    private static let skip: Set<String> = [
        "the", "and", "for", "where", "what", "how", "who", "when", "can", "does", "with", "that", "this",
        "next", "find", "get", "you", "are", "was", "there", "from", "have", "has", "into", "about", "which",
    ]

    public static func words(_ text: String) -> [String] {
        text.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count >= 3 && !skip.contains($0) }
    }

    /// Up to `limit` best matches. A word in the title counts three times.
    public static func run(_ query: String, in pack: Pack, limit: Int = 5) -> [Hit] {
        let terms = words(query)
        guard !terms.isEmpty else { return [] }
        func score(title: String, body: String) -> Int {
            let t = title.lowercased(), b = body.lowercased()
            return terms.reduce(0) { $0 + (t.contains($1) ? 3 : 0) + (b.contains($1) ? 1 : 0) }
        }
        var hits: [Hit] = []
        for s in pack.steps {
            let body = ([s.place, s.boss, s.recap].compactMap { $0 } + s.directions + s.meet).joined(separator: " ")
            hits.append(Hit(kind: .step, id: s.id, title: s.title, text: body, score: score(title: s.title, body: body)))
        }
        for q in pack.quests {
            let body = ([q.giver, q.place, q.reward, q.requiresText, q.chain].compactMap { $0 } + q.directions)
                .joined(separator: " ")
            hits.append(Hit(kind: .quest, id: q.id, title: q.title, text: body, score: score(title: q.title, body: body)))
        }
        for f in pack.facts {
            hits.append(Hit(kind: .fact, id: f.id, title: f.topic.capitalized, text: f.text,
                            score: score(title: f.topic, body: f.text)))
        }
        return Array(hits.filter { $0.score > 0 }.sorted { $0.score > $1.score }.prefix(limit))
    }

    /// The plain answer the app gives without any AI: where it is and the first direction.
    public static func scriptedAnswer(_ hit: Hit, in pack: Pack) -> String {
        switch hit.kind {
        case .fact, .guide:
            return hit.text
        case .step:
            guard let s = pack.step(hit.id) else { return hit.title }
            let place = s.place.map { " It starts at \($0)." } ?? ""
            let first = s.directions.first.map { " \($0)" } ?? ""
            return "\(s.title) is in \(pack.area(s.area)?.name ?? s.area).\(place)\(first)"
        case .quest:
            guard let q = pack.quest(hit.id) else { return hit.title }
            let who = q.giver.map { " Talk to \($0)" } ?? ""
            let place = q.place.map { who.isEmpty ? " Go to \($0)." : " at \($0)." } ?? (who.isEmpty ? "" : ".")
            let hours = q.hours.map { " Open \($0.text)." } ?? ""
            return "\(q.title) is in \(pack.area(q.area)?.name ?? q.area).\(who)\(place)\(hours)"
        }
    }
}
