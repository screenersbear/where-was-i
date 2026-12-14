import SwiftUI

// The printed-guidebook parts every page inside a game is built from: crisp corners, flat colour,
// hard-edged depth (a flat block under the raised thing, never a soft shadow), small capitals for
// section heads, numbered badges and colour-coded tabs, like a 90s strategy guide (taste.md).

/// Nearly square corners, as on a printed page.
struct GuideShape: InsettableShape {
    var radius: CGFloat = 3
    var inset: CGFloat = 0
    func path(in rect: CGRect) -> Path {
        RoundedRectangle(cornerRadius: max(0, radius - inset)).path(in: rect.insetBy(dx: inset, dy: inset))
    }
    func inset(by amount: CGFloat) -> GuideShape { GuideShape(radius: radius, inset: inset + amount) }
}

/// A raised printed button: it sits on a flat block of a darker tone and sinks onto it when pressed,
/// so every press is seen as well as felt.
struct PrintedButtonStyle: ButtonStyle {
    var fill: Color
    var depth: Color
    var stroke: Color?
    var lift: CGFloat = 3

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .background(GuideShape().fill(fill))
            .overlay { if let stroke { GuideShape().strokeBorder(stroke, lineWidth: 1.5) } }
            .offset(y: pressed ? lift : 0)
            .background(GuideShape().fill(depth).offset(y: lift))
            .animation(Motion.quick, value: pressed)
    }
}

/// A full-width button in the game's colours, at least 50 points tall. Filled for the one thing to do
/// next; outlined for the rest. Its words are set in small capitals but read out as written.
struct PackButton: View {
    @Environment(\.packStyle) private var style
    let title: String
    var icon: String?
    var filled = false
    /// Can't be used yet: drawn as an outline with a faint edge, its words still full strength so they read.
    var dimmed = false
    let action: () -> Void

    var body: some View {
        if style.lookKind != .plain {
            MenuActionButton(title: title, icon: icon ?? "chevron.right", primary: filled, action: action)
                .accessibilityLabel(title)
        } else {
            printed
        }
    }

    private var solid: Bool { filled && !dimmed }

    private var printed: some View {
        Button(action: { Feedback.tap(); action() }) {
            HStack(spacing: 10) {
                if let icon { Image(systemName: icon).font(.system(size: 15, weight: .light)) }
                Text(title.uppercased()).font(.system(size: 13, weight: .semibold)).tracking(1.1)
                    .lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 50)
            .foregroundStyle(solid ? style.ground : style.ink)
            .contentShape(GuideShape())
        }
        .buttonStyle(PrintedButtonStyle(fill: solid ? style.accent : style.ground,
                                        depth: solid ? style.accentDepth : style.depth,
                                        stroke: solid ? nil : style.accent.opacity(dimmed ? 0.3 : 0.7)))
        .accessibilityLabel(title)
    }
}

/// A printed panel: flat, crisp, lifted off the page by a hard block, with a short tab of the
/// game's colour at its top corner.
struct Card<Content: View>: View {
    @Environment(\.packStyle) private var style
    @ViewBuilder var content: Content

    var body: some View {
        if style.lookKind != .plain {
            LookPanel { content }
        } else {
            printed
        }
    }

    private var printed: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GuideShape().fill(style.panel))
            .overlay(alignment: .topLeading) { Rectangle().fill(style.accent).frame(width: 32, height: 3) }
            .background(GuideShape().fill(style.depth).offset(x: 4, y: 4))
            .padding(.trailing, 4)
    }
}

/// A section head in small capitals, in the game's colour, with a rule running on after it.
struct Eyebrow: View {
    @Environment(\.packStyle) private var style
    let text: String
    var rule = true

    var body: some View {
        // On one line with the rule beside it; when the words need two lines, the rule goes under them
        // rather than sitting between the lines.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                label.lineLimit(1).fixedSize()
                if rule { line.frame(minWidth: 12) }
            }
            VStack(alignment: .leading, spacing: 6) {
                label.fixedSize(horizontal: false, vertical: true)
                if rule { line }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var label: some View {
        Text(text.uppercased()).font(style.lookKind == .plain ? .system(size: 11, weight: .bold) : LookText.headFont(style))
            .tracking(style.lookKind == .plain ? 1.6 : 1.1)
            .foregroundStyle(style.lookKind == .plain ? style.accent : LookText.headInk(style))
    }

    private var line: some View {
        Rectangle().fill((style.lookKind == .plain ? style.accent : LookText.headInk(style)).opacity(0.3))
            .frame(height: 1)
    }
}

/// A numbered badge, as a guide numbers its walkthrough steps.
struct NumberBadge: View {
    @Environment(\.packStyle) private var style
    let text: String
    var size: CGFloat = 34

    var body: some View {
        Text(text).font(style.title(size * 0.42)).monospacedDigit()
            .foregroundStyle(style.ground).minimumScaleFactor(0.6).lineLimit(1)
            .padding(4)
            .frame(width: size, height: size)
            .background(Circle().fill(style.accent))
            .accessibilityHidden(true)
    }
}

/// A line of the guide's contents: its number, its name in the game's type, and where it goes.
struct IndexRow: View {
    @Environment(\.packStyle) private var style
    let number: Int
    let title: String
    var note: String?
    var id: String?
    let action: () -> Void

    var body: some View {
        Button { Feedback.tap(); action() } label: {
            HStack(alignment: .center, spacing: 14) {
                Text(String(format: "%02d", number)).font(style.title(22)).monospacedDigit()
                    .foregroundStyle(style.accent).frame(width: 34, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(style.title(20)).foregroundStyle(style.ink)
                    if let note { Text(note).font(.footnote).foregroundStyle(style.dim) }
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .light)).foregroundStyle(style.dim)
            }
            .padding(.vertical, 12)
            .frame(minHeight: 56)
            .overlay(alignment: .bottom) { Rectangle().fill(style.ink.opacity(0.14)).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(title)
        .accessibilityIdentifier(id ?? title)
    }
}

/// Colour-coded tabs, one picked: the picked tab is filled with the game's colour and has a notch
/// under it, so the pick shows by shape as well as colour. Each tab reads out its own name.
struct GuideTabs<Value: Hashable>: View {
    @Environment(\.packStyle) private var style
    let options: [(value: Value, label: String)]
    @Binding var selection: Value
    var id: String

    var body: some View {
        HStack(spacing: 6) {
            ForEach(options.indices, id: \.self) { i in
                let option = options[i]
                let on = option.value == selection
                Button {
                    Feedback.tap()
                    withAnimation(Motion.calm) { selection = option.value }
                } label: {
                    if style.lookKind != .plain {
                        LookTabFace(label: option.label, on: on)
                    } else {
                    Text(option.label.uppercased()).font(.system(size: 12, weight: .semibold)).tracking(1)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(on ? style.ground : style.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(GuideShape().fill(on ? style.accent : style.ground.opacity(0.55)))
                        .overlay { if !on { GuideShape().strokeBorder(style.ink.opacity(0.18), lineWidth: 1) } }
                        .overlay(alignment: .bottom) {
                            if on { Triangle().fill(style.accent).frame(width: 12, height: 6).offset(y: 6) }
                        }
                        .contentShape(Rectangle())
                    }
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(option.label)
                .accessibilityIdentifier("\(id)-\(option.label)")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.bottom, 6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(id)
    }
}

/// The notch under a picked tab.
struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
            p.closeSubpath()
        }
    }
}

/// His ring button: a thin ring with a thin line icon, 44 points to tap.
struct RingButton: View {
    let icon: String
    let label: String
    var color: Color = .ink
    var size: CGFloat = 40
    let action: () -> Void

    var body: some View {
        Button { Feedback.tap(); action() } label: {
            Image(systemName: icon).font(.system(size: size * 0.4, weight: .light))
                .foregroundStyle(color)
                .frame(width: size, height: size)
                .overlay(Circle().strokeBorder(color, lineWidth: 1.5))
                .frame(width: max(size, 44), height: max(size, 44))
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
    }
}

extension View {
    /// A hairline under a row, like the rules between lines of a printed list.
    func ruled(_ color: Color) -> some View {
        overlay(alignment: .bottom) { Rectangle().fill(color.opacity(0.14)).frame(height: 1) }
    }
}
