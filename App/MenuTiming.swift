import SwiftUI

/// When a replay's quests can be done, as parts of the list: open now, closing soon, opens later,
/// too late this run, then done. Each part sits under a small heading; each row keeps its short tag.
enum TimingBucket: String, CaseIterable {
    case open, closing, later, gone, done

    var title: String {
        switch self {
        case .open: return "Open now"
        case .closing: return "Closing soon"
        case .later: return "Opens later"
        case .gone: return "Too late this run"
        case .done: return "Done"
        }
    }

    init(_ e: LogEntry) {
        if e.state == .done { self = .done }
        else if e.timing?.isGone == true { self = .gone }
        else if e.timing?.isClosing == true { self = .closing }
        else if e.state == .later || e.timing?.isLater == true { self = .later }
        else { self = .open }
    }

    /// The entries in heading order, the log's own order kept inside each part. nil when there's nothing
    /// to split: no entry has a timing, or they all fall in one part.
    static func split(_ entries: [LogEntry]) -> [TimingPart]? {
        guard entries.contains(where: { $0.timing?.text != nil }) else { return nil }
        let parts = allCases.map { b in TimingPart(bucket: b, entries: entries.filter { TimingBucket($0) == b }) }
            .filter { !$0.entries.isEmpty }
        return parts.count > 1 ? parts : nil
    }
}

struct TimingPart: Identifiable {
    let bucket: TimingBucket
    let entries: [LogEntry]
    var id: String { bucket.rawValue }
}

/// The small heading over one part of the list, in the look's section-head letters.
struct TimingHeading: View {
    @Environment(\.packStyle) private var style
    let part: TimingPart

    var body: some View {
        HStack(spacing: 6) {
            Text(part.bucket.title.uppercased()).font(LookText.headFont(style)).tracking(1)
            Text("\(part.entries.count)").font(LookText.headFont(style))
        }
        .foregroundStyle(LookText.headInk(style))
        .padding(.top, 8).padding(.bottom, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("timing-group-\(part.bucket.rawValue)")
    }
}
