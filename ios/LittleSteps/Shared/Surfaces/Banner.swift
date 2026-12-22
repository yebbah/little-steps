import SwiftUI

/// A Banner's one action: a catalog key for its label, and what it does.
struct BannerAction {
    let labelKey: String
    let perform: () -> Void
}

/// One persistent notice. `text` is already catalog text (`Copy.string`); `action` is at most one by type.
struct BannerItem: Identifiable {
    let id: UUID
    let text: String
    let posted: Date
    var action: BannerAction?
    /// Set when the Banner can be dismissed.
    var onDismiss: (() -> Void)?

    init(id: UUID = UUID(), text: String, posted: Date, action: BannerAction? = nil, onDismiss: (() -> Void)? = nil) {
        self.id = id
        self.text = text
        self.posted = posted
        self.action = action
        self.onDismiss = onDismiss
    }
}

enum BannerRules {
    /// Newest first, by posted date.
    static func ordered(_ banners: [BannerItem]) -> [BannerItem] {
        banners.sorted { $0.posted != $1.posted ? $0.posted > $1.posted : $0.id.uuidString < $1.id.uuidString }
    }

    /// The first words of a notice, for the dismiss label.
    static func firstWords(_ text: String, count: Int = 4) -> String {
        text.split(whereSeparator: \.isWhitespace).prefix(count).joined(separator: " ")
    }

    /// "Dismiss notice: Your last backup was…": what VoiceOver reads for the × button.
    static func dismissLabel(for text: String) -> String {
        let words = firstWords(text)
        return words.isEmpty ? Copy.string("banner.region") : Copy.string("banner.dismiss", words)
    }
}

/// DESIGN.md `banner`: card fill, 1pt `outline-strong` edge, `md` radius, `body-sm` text, at most one quiet
/// action and a quiet × where it can be dismissed. Controls move below the text at accessibility sizes.
struct BannerView: View {
    let text: String
    var action: BannerAction?
    var onDismiss: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.spacing.s1))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Theme.spacing.s2))
        layout {
            Text(text)
                .themeFont(.bodySm)
                .foregroundStyle(Theme.color(.ink))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let action {
                Button(action: action.perform) { Text(Copy.string(action.labelKey)) }
                    .buttonStyle(.lsQuiet)
            }
            if let onDismiss {
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .accessibilityHidden(true)
                        .foregroundStyle(Theme.color(.inkSoft))
                        .frame(minWidth: Theme.target.min, minHeight: Theme.target.min)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(BannerRules.dismissLabel(for: text))
            }
        }
        .padding(.horizontal, Theme.spacing.s4)
        .padding(.vertical, Theme.spacing.s2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.color(.card), in: RoundedRectangle(cornerRadius: Theme.radius.md))
        .overlay { RoundedRectangle(cornerRadius: Theme.radius.md).stroke(Theme.color(.outlineStrong), lineWidth: Theme.line.outline) }
        .accessibilityElement(children: .contain)
    }
}

/// The banners in content, newest first, never an overlay, so they never block the screen.
struct BannerStack: View {
    let banners: [BannerItem]

    var body: some View {
        if !banners.isEmpty {
            VStack(spacing: Theme.spacing.s2) {
                ForEach(BannerRules.ordered(banners)) { banner in
                    BannerView(text: banner.text, action: banner.action, onDismiss: banner.onDismiss)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Copy.string("banner.region"))
        }
    }
}
