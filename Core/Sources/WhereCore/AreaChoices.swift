import Foundation

extension Engine {
    /// When the next step starts a chain he hasn't touched (a new area in Lightning Returns), the other
    /// untouched chains he could start instead: the first open step of each, one per chain. Empty otherwise.
    public func otherStarts(_ progress: GameProgress) -> [Step] {
        let ranked = nextUp(progress)
        let touched = Set((progress.done.union(progress.active)).compactMap { stepsByID[$0]?.chain })
        guard let first = ranked.first, let chain = first.chain, !touched.contains(chain),
              !progress.active.contains(first.id) else { return [] }
        var seen: Set<String> = [chain]
        var out: [Step] = []
        for step in ranked {
            guard let c = step.chain, !touched.contains(c), !seen.contains(c) else { continue }
            seen.insert(c)
            out.append(step)
        }
        return out
    }
}

extension Engine {
    /// The step to make current after he finishes one: the next in the area he's in, or the only way on.
    /// Nil when his area is done and several others are open, because then the order is his to pick.
    public func nextToMakeCurrent(_ progress: GameProgress) -> Step? {
        otherStarts(progress).isEmpty ? nextUp(progress).first : nil
    }
}
