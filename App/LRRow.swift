import SwiftUI

/// One quest as a dark band under a thin rule: the white hand on the picked one (whose band goes light),
/// the title with its NEW or DONE tag, rank stars and the giver's hours.
struct LRRow: View {
    static let rankWidth: CGFloat = 50
    static let hoursWidth: CGFloat = 90
    let entry: LogEntry
    let selected: Bool
    let isNew: Bool
    let stars: Int?
    let hours: String
    let days: DayRange?
    var timing: AnyView? = nil
    @State private var sway = false

    var body: some View {
        let faded = entry.state == .done || entry.state == .later
        HStack(spacing: 6) {
            Image(systemName: "hand.point.right.fill").font(.system(size: 17)).foregroundStyle(Color(hex: "#FFFBFC"))
                .offset(x: sway ? 3 : 0).opacity(selected ? 1 : 0).frame(width: 24)
                .onAppear { withAnimation(.easeInOut(duration: 0.6).repeatForever()) { sway = true } }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                // The title and its tag share a line when they fit; a long title takes two lines and the
                // tag goes under it, so the two never run into each other.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        title.lineLimit(1)
                        badge
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        title.lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        badge
                    }
                }
                subline
                if let timing { timing }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(rank).font(.system(size: 13)).foregroundStyle(faded ? LR.dim : Color(hex: "#E8E6E0"))
                .frame(width: Self.rankWidth)
                .accessibilityLabel(stars.map { "Rank \($0) of 3" } ?? "")
            Text(hours).font(.custom("AvenirNext-Regular", size: 13)).monospacedDigit()
                .foregroundStyle(faded ? LR.dim : LR.row).lineLimit(1).minimumScaleFactor(0.75)
                .frame(width: Self.hoursWidth)
        }
        .padding(.vertical, 9)
        .frame(minHeight: 50)
        .background {
            // The band runs to the screen's edges, as the game's rows do.
            Group {
                if selected {
                    LinearGradient(colors: [.white.opacity(0.24), .white.opacity(0.08)], startPoint: .leading, endPoint: .trailing)
                } else {
                    Color.black.opacity(0.55)
                }
            }
            .overlay(alignment: .bottom) { Rectangle().fill(LR.silver.opacity(0.3)).frame(height: 1) }
            .padding(.horizontal, -14)
        }
        .contentShape(Rectangle())
    }

    private var title: Text {
        Text(entry.title).font(.custom("AvenirNext-Medium", size: 16))
            .foregroundStyle(entry.state == .done || entry.state == .later ? LR.dim : Color.white)
    }

    /// NEW on an olive plate for a quest he hasn't opened; DONE in an outline once it's cleared.
    @ViewBuilder
    private var badge: some View {
        if entry.state == .done {
            Text("DONE").font(LR.wide(8.5, .medium)).tracking(1).foregroundStyle(LR.dim)
                .padding(.horizontal, 5).padding(.vertical, 2)
                .overlay(Rectangle().strokeBorder(LR.dim, lineWidth: 1))
                .fixedSize()
        } else if isNew {
            Text("NEW").font(LR.wide(8.5, .semibold)).tracking(1).foregroundStyle(Color(hex: "#EEEBC2"))
                .padding(.horizontal, 5).padding(.vertical, 2)
                .background(Color(hex: "#5C5B1F"))
                .fixedSize()
        }
    }

    /// The small line under the title: under way, locked, missable, or the days it runs.
    @ViewBuilder
    private var subline: some View {
        switch entry.state {
        case .started:
            Text("ACTIVE").font(LR.wide(9, .heavy)).tracking(1).foregroundStyle(LR.teal)
        case .later:
            Text("LOCKED").font(LR.wide(9, .heavy)).tracking(1).foregroundStyle(LR.dim)
        case .done:
            EmptyView()
        case .open:
            if entry.missable != nil {
                Text("MISSABLE" + (dayText.map { " · " + $0 } ?? "")).font(LR.wide(9, .heavy)).tracking(1)
                    .foregroundStyle(Color(hex: "#E8A0AE"))
            } else if let text = dayText {
                Text(text).font(LR.wide(9, .bold)).tracking(1).foregroundStyle(LR.dim)
            }
        }
    }

    private var dayText: String? {
        guard let days else { return nil }
        switch (days.from, days.to) {
        case let (a?, b?): return "DAY \(a)–\(b)"
        case let (a?, nil): return "FROM DAY \(a)"
        case let (nil, b?): return "UNTIL DAY \(b)"
        default: return nil
        }
    }

    private var rank: String {
        guard let s = stars, s > 0 else { return "" }
        let n = min(s, 3)
        return String(repeating: "★", count: n) + String(repeating: "☆", count: 3 - n)
    }
}
