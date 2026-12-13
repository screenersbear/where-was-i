import Foundation

/// Placing him from a name he can read off his game screen, like a quest in his quest log.
extension Engine {
    /// His Find my spot answers, moved on so that `id` (a story step or a quest) is where he is now,
    /// or just behind him when `finished` is true. Everything the guide says comes before it counts as done.
    /// Answers already further on are kept: this only ever moves him forward.
    public func place(_ id: String, finished: Bool, into answers: SpotAnswers) -> SpotAnswers {
        var a = answers
        var seen = Set<String>()

        func chainOf(_ step: Step) -> Chain? { step.chain.flatMap { c in pack.chains.first { $0.id == c } } }

        func advance(_ step: Step, done: Bool) {
            guard let chain = chainOf(step) else { return }
            var answer = a.chains[chain.id] ?? ChainAnswer(status: "notYet")
            if answer.status == "done" { return }
            let steps = chainSteps(chain.id)
            if chain.ask == "pieces" {
                var pieces = answer.pieces ?? []
                if done && !pieces.contains(step.id) { pieces.append(step.id) }
                answer.pieces = steps.map(\.id).filter { pieces.contains($0) }
                answer.status = (done && step.final) ? "done" : "started"
            } else {
                let order = done ? step.order + 1 : step.order
                let current = answer.pick.flatMap { p in steps.first { $0.id == p } }?.order ?? Int.min
                if let next = steps.first(where: { $0.order >= order }) {
                    if answer.status != "started" || next.order > current { answer.pick = next.id }
                    answer.status = "started"
                } else {
                    answer = ChainAnswer(status: "done")
                }
            }
            a.chains[chain.id] = answer
            if let day = step.fromDay { a.day = max(a.day, day) }
        }

        func walk(_ id: String, done: Bool) {
            guard seen.insert(id + (done ? "+" : "-")).inserted else { return }
            if let step = pack.step(id) {
                advance(step, done: done)
                for req in step.requires { walk(req.id, done: req.state == "done") }
            } else if let quest = pack.quest(id) {
                if let from = quest.days?.from { a.day = max(a.day, from) }
                for req in quest.requires { walk(req.id, done: req.state == "done") }
            }
        }

        walk(id, done: finished)
        return a
    }

    /// Quests the guide says must be finished before `id`, all the way back.
    public func questsBefore(_ id: String) -> Set<String> {
        var found = Set<String>()
        func walk(_ id: String) {
            let reqs = pack.step(id)?.requires ?? pack.quest(id)?.requires ?? []
            for req in reqs where req.state == "done" {
                if pack.quest(req.id) != nil, found.insert(req.id).inserted { walk(req.id) }
                else if pack.step(req.id) != nil { walk(req.id) }
            }
        }
        walk(id)
        return found
    }
}

/// Answers a question about one quest or story step, from that page's own guide notes only.
extension Search {
    public static func answer(_ question: String, about id: String, in pack: Pack) -> String {
        let q = " " + question.lowercased() + " "
        func has(_ words: String...) -> Bool { words.contains { q.contains($0) } }
        let area = { (a: String) in pack.area(a)?.name ?? a }
        if let quest = pack.quest(id) {
            var parts: [String] = []
            if has("who", "talk", "giver", "give") { parts.append(quest.giver.map { "It's from \($0)." } ?? "The guide names no one who gives it.") }
            if has("where", "find", "location", "go ") {
                parts.append("It's in \(area(quest.area))\(quest.place.map { ", at \($0)" } ?? "").")
                if let places = quest.places, !places.isEmpty { parts.append("Look at: \(places.joined(separator: "; ")).") }
            }
            if has("when", "time", "hour", "open", "day") {
                if let h = quest.hours { parts.append("It's open \(h.text).") }
                if let d = quest.days, d.from != nil || d.to != nil {
                    parts.append([d.from.map { "From Day \($0)" }, d.to.map { "until Day \($0)" }].compactMap { $0 }.joined(separator: " ") + ".")
                }
                if quest.hours == nil && quest.days == nil { parts.append("The guide gives no hours for it.") }
            }
            if has("reward", "get ", "earn", "prize") { parts.append(quest.reward.map { "You get \($0)." } ?? "The guide lists no reward.") }
            if has("unlock", "start", "need", "require", "can't", "cant", "locked", "missing") {
                parts.append(quest.requiresText.map { "It opens: \($0)." } ?? "The guide lists nothing it waits on.")
            }
            if has("fight", "boss", "beat", "enemy", "kill", "hard") {
                if let f = quest.fight, let enemy = f.enemy { parts.append("You fight \(enemy).\(f.note.map { " \($0)" } ?? "")") }
                if let hard = quest.hard { parts.append("On Hard: \(hard)") }
            }
            if has("miss", "lose", "close") {
                parts.append(quest.missable ? "Yes, it can close for good, so do it soon." : "It doesn't close for good.")
            }
            if parts.isEmpty || has("how", "what do", "next", "do i", "step") {
                parts.append(quest.directions.isEmpty ? "The guide has no steps for this one." : quest.directions.joined(separator: " "))
            }
            return parts.joined(separator: " ")
        }
        if let step = pack.step(id) {
            var parts: [String] = []
            if has("where", "find", "location", "go ") { parts.append("It's in \(area(step.area))\(step.place.map { ", at \($0)" } ?? "").") }
            if has("who", "meet") { parts.append(step.meet.isEmpty ? "The guide names no one to meet." : "You'll meet \(step.meet.joined(separator: ", ")).") }
            if has("when", "time", "hour", "open") { parts.append(step.hours.map { "It's open \($0.text)." } ?? "The guide gives no hours for it.") }
            if has("fight", "boss", "beat") { parts.append(step.boss.map { "The fight is \($0)." } ?? "The guide lists no boss here.") }
            if parts.isEmpty || has("how", "what do", "next", "do i", "step") {
                parts.append(step.directions.isEmpty ? "The guide has no steps for this one." : step.directions.joined(separator: " "))
            }
            return parts.joined(separator: " ")
        }
        return "I couldn't find that page in this guide."
    }

    /// Story steps and quests whose names match what he typed from his game's quest log, best first.
    public static func names(_ typed: String, in pack: Pack, limit: Int = 6) -> [Hit] {
        run(typed, in: pack, limit: 40).filter { $0.kind != .fact }
            .sorted { a, b in
                let ta = a.title.lowercased().contains(typed.lowercased()), tb = b.title.lowercased().contains(typed.lowercased())
                return ta != tb ? ta : a.score > b.score
            }
            .prefix(limit).map { $0 }
    }
}
