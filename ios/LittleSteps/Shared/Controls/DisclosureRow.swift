import SwiftUI

/// A row that opens and closes its content (DESIGN.md `disclosure-row`): card fill, 1pt `outline-strong`
/// edge (dashed by default, solid when `solid`), `lg` radius and a trailing chevron that turns. It is a
/// button whose value is "Expanded" or "Collapsed"; the content shows below when expanded.
struct DisclosureRow<Content: View>: View {
    let titleKey: String
    @Binding var isExpanded: Bool
    var solid = false
    @ViewBuilder let content: Content

    private var edge: StrokeStyle {
        StrokeStyle(lineWidth: Theme.line.outline, dash: solid ? [] : [Theme.spacing.s1, Theme.spacing.s1])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.none) {
            Button { isExpanded.toggle() } label: {
                HStack(spacing: Theme.spacing.s3) {
                    Text(Copy.string(titleKey))
                        .themeFont(.label)
                        .foregroundStyle(Theme.color(.ink))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: Theme.spacing.s2)
                    Image(systemName: "chevron.right")
                        .themeFont(.label)
                        .foregroundStyle(Theme.color(.inkSoft))
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, Theme.spacing.s4)
                .frame(maxWidth: .infinity, minHeight: Theme.target.min, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(ControlText.disclosureValue(isExpanded: isExpanded))
            if isExpanded {
                content
                    .padding(.horizontal, Theme.spacing.s4)
                    .padding(.bottom, Theme.spacing.s4)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Theme.color(.card), in: RoundedRectangle(cornerRadius: Theme.radius.lg))
        .overlay { RoundedRectangle(cornerRadius: Theme.radius.lg).stroke(Theme.color(.outlineStrong), style: edge) }
        .lsAnimation(value: isExpanded)
    }
}
