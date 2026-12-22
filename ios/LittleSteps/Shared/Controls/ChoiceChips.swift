import SwiftUI

/// One option of a chip group: an id, the catalog key of its label, and an optional gloss key shown
/// under the label in `meta`.
struct ChoiceOption<ID: Hashable>: Identifiable {
    let id: ID
    let labelKey: String
    var glossKey: String?

    init(id: ID, labelKey: String, glossKey: String? = nil) {
        self.id = id
        self.labelKey = labelKey
        self.glossKey = glossKey
    }
}

/// The selection rules, with no UI.
enum ChoiceRules {
    /// Multi-select: tapping adds the id, or removes it when already selected.
    static func toggle<ID: Hashable>(_ id: ID, in selected: Set<ID>) -> Set<ID> {
        var next = selected
        if next.contains(id) { next.remove(id) } else { next.insert(id) }
        return next
    }
}

/// Wraps its children onto lines so nothing truncates.
struct FlowLayout: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    private struct Arrangement {
        var origins: [CGPoint] = []
        var size: CGSize = .zero
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> Arrangement {
        var result = Arrangement()
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, usedWidth: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            result.origins.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            usedWidth = max(usedWidth, x - spacing)
        }
        result.size = CGSize(width: min(usedWidth, width), height: y + rowHeight)
        return result
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let arrangement = arrange(width: bounds.width, subviews: subviews)
        for (subview, origin) in zip(subviews, arrangement.origins) {
            let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            subview.place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), proposal: ProposedViewSize(size))
        }
    }
}

/// The look of a choice chip (DESIGN.md `choice-chip`): card fill and a 1pt `outline-strong` edge at rest;
/// the `selected` wash, a 1pt `action` edge and a leading check glyph when selected. At least 48pt high,
/// growing with the text.
struct ChipFace<Content: View>: View {
    let isSelected: Bool
    var isPressed = false
    @ViewBuilder let content: Content

    private var fill: Color {
        if isPressed { return Theme.color(.pressed) }
        return isSelected ? Theme.color(.selected) : Theme.color(.card)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.spacing.s2) {
            if isSelected {
                Image(systemName: "checkmark")
                    .themeFont(.label)
                    .accessibilityHidden(true)
            }
            content
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Theme.color(.ink))
        .padding(.horizontal, Theme.spacing.s4)
        .padding(.vertical, Theme.spacing.s2)
        .frame(minHeight: Theme.target.min)
        .background(fill, in: Capsule())
        .overlay { Capsule().stroke(isSelected ? Theme.color(.action) : Theme.color(.outlineStrong), lineWidth: Theme.line.outline) }
        .contentShape(Capsule())
        .lsAnimation(value: isSelected)
    }
}

/// A chip as a button (single-select, and the Helpful toggle's tap target).
struct ChipButtonStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        ChipFace(isSelected: isSelected, isPressed: configuration.isPressed) { configuration.label }
    }
}

/// A chip as a toggle: the system keeps the "On"/"Off" state and the toggle trait.
struct ChipToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: { configuration.label }
            .buttonStyle(ChipButtonStyle(isSelected: configuration.isOn))
    }
}

/// A chip's text: the label (weight 600 at rest, 800 when selected) and an optional gloss in `meta`.
struct ChipLabel: View {
    let labelKey: String
    var glossKey: String?
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.none) {
            Text(Copy.string(labelKey))
                .themeFont(.label)
                .fontWeight(Theme.weightScale(isSelected ? 800 : 600).swiftUI)
            if let glossKey {
                Text(Copy.string(glossKey))
                    .themeFont(.meta)
                    .foregroundStyle(Theme.color(.inkSoft))
            }
        }
    }
}

/// A group of choice chips under a legend: single-select with an optional selection, or multi-select
/// with a set. The group is one VoiceOver container named by the legend.
struct ChoiceChips<ID: Hashable>: View {
    private enum Mode {
        case single(Binding<ID?>)
        case multiple(Binding<Set<ID>>)
    }

    let legendKey: String
    let options: [ChoiceOption<ID>]
    private let mode: Mode

    init(legendKey: String, options: [ChoiceOption<ID>], selection: Binding<ID?>) {
        self.legendKey = legendKey
        self.options = options
        mode = .single(selection)
    }

    init(legendKey: String, options: [ChoiceOption<ID>], selections: Binding<Set<ID>>) {
        self.legendKey = legendKey
        self.options = options
        mode = .multiple(selections)
    }

    private func isSelected(_ id: ID) -> Bool {
        switch mode {
        case .single(let binding): binding.wrappedValue == id
        case .multiple(let binding): binding.wrappedValue.contains(id)
        }
    }

    @ViewBuilder
    private func chip(_ option: ChoiceOption<ID>) -> some View {
        let selected = isSelected(option.id)
        let label = Copy.string(option.labelKey)
        let gloss = option.glossKey.map { Copy.string($0) } ?? ""
        switch mode {
        case .single(let binding):
            // Tapping the selected chip keeps it selected.
            Button { binding.wrappedValue = option.id } label: {
                ChipLabel(labelKey: option.labelKey, glossKey: option.glossKey, isSelected: selected)
            }
            .buttonStyle(ChipButtonStyle(isSelected: selected))
            .accessibilityLabel(label)
            .accessibilityHint(gloss)
            .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        case .multiple(let binding):
            let isOn = Binding(
                get: { binding.wrappedValue.contains(option.id) },
                set: { _ in binding.wrappedValue = ChoiceRules.toggle(option.id, in: binding.wrappedValue) }
            )
            Toggle(isOn: isOn) {
                ChipLabel(labelKey: option.labelKey, glossKey: option.glossKey, isSelected: selected)
            }
            .toggleStyle(ChipToggleStyle())
            .accessibilityRepresentation {
                Toggle(isOn: isOn) { Text(label) }
                    .accessibilityHint(gloss)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.s2) {
            Text(Copy.string(legendKey))
                .themeFont(.label)
                .foregroundStyle(Theme.color(.ink))
                .accessibilityHidden(true)
            FlowLayout(spacing: Theme.spacing.s2, lineSpacing: Theme.spacing.s2) {
                ForEach(options) { option in chip(option) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.string(legendKey))
    }
}
