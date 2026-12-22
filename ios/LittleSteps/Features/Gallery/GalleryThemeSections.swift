#if DEBUG
import SwiftUI

/// The Theme section of the gallery: colour swatches, the nine type tokens, and the seven Domain tints.
struct GalleryThemeSections: View {
    var body: some View {
        GallerySection(id: "theme", title: "Theme") {
            VStack(alignment: .leading, spacing: Theme.spacing.s2) {
                ForEach(Theme.ColorToken.allCases, id: \.rawValue) { token in
                    HStack(spacing: Theme.spacing.s3) {
                        RoundedRectangle(cornerRadius: Theme.radius.sm)
                            .fill(Theme.color(token))
                            .overlay { RoundedRectangle(cornerRadius: Theme.radius.sm).stroke(Theme.color(.outlineStrong), lineWidth: Theme.line.outline) }
                            .frame(width: Theme.target.min, height: Theme.target.min)
                            .accessibilityHidden(true)
                        Text(token.rawValue)
                            .themeFont(.bodySm)
                            .foregroundStyle(Theme.color(.ink))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .galleryItem("theme.swatches")
            VStack(alignment: .leading, spacing: Theme.spacing.s2) {
                ForEach(Theme.TypeToken.allCases, id: \.rawValue) { token in
                    Text(token.rawValue)
                        .themeFont(token)
                        .foregroundStyle(Theme.color(.ink))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .galleryItem("theme.type")
            VStack(alignment: .leading, spacing: Theme.spacing.s2) {
                ForEach(Theme.DomainFamily.allCases, id: \.self) { family in
                    HStack(spacing: Theme.spacing.s2) {
                        Image(systemName: family.icon).foregroundStyle(Theme.color(family.tint)).accessibilityHidden(true)
                        Text((family.keywords.first ?? "other").capitalized).themeFont(.label).foregroundStyle(Theme.color(.ink))
                    }
                }
            }
            .galleryItem("theme.domains")
        }
    }
}
#endif
