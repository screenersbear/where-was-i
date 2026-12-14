import SwiftUI

/// When the quest giver can be found: their hours, open or closed at his time, and a note when only
/// one guide gives the time.
struct GiverHours: View {
    @Environment(\.packStyle) private var style
    let giver: String?
    let hours: Hours
    let time: String?
    var oneSource = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(giver.map { "\($0) is there" } ?? "Quest giver is there")
                .font(.footnote.weight(.semibold)).foregroundStyle(style.dim)
            HoursLine(hours: hours, time: time)
            if oneSource { OneGuide() }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("giver-hours")
    }
}

/// The steps inside a quest, in order: what to do, where, when it only works at certain hours, and
/// what can be missed.
struct QuestSteps: View {
    @Environment(\.packStyle) private var style
    let steps: [QuestStep]
    let time: String?

    var body: some View {
        Card {
            Eyebrow(text: "Steps")
            ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(i + 1)").font(.footnote.weight(.bold)).foregroundStyle(style.accent).frame(width: 18)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(step.text).foregroundStyle(style.ink).fixedSize(horizontal: false, vertical: true)
                        if let place = step.place {
                            Text(place.uppercased()).font(.system(size: 11, weight: .semibold)).tracking(1)
                                .foregroundStyle(style.dim)
                        }
                        if let hours = step.hours {
                            HoursLine(hours: hours, time: time)
                            if step.hoursSources == 1 { OneGuide() }
                        }
                        if let missable = step.missable {
                            Label(missable, systemImage: "exclamationmark.circle")
                                .font(.footnote.weight(.semibold)).foregroundStyle(style.accent2)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("quest-step-\(i + 1)")
            }
        }
    }
}

struct OneGuide: View {
    @Environment(\.packStyle) private var style
    var body: some View {
        Text("Only one guide gives this time").font(.caption).foregroundStyle(style.dim)
    }
}

/// Said before a story step that closes things for good: what to finish first.
struct PointOfNoReturn: View {
    @Environment(\.packStyle) private var style
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(style.accent2)
            VStack(alignment: .leading, spacing: 4) {
                Text("Before you start this").font(.caption.weight(.bold)).tracking(1).foregroundStyle(style.accent2)
                Text(text).foregroundStyle(style.ink).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(GuideShape().stroke(style.accent2.opacity(0.6), lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("point-of-no-return")
    }
}
