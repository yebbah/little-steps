#if DEBUG
import SwiftUI

/// The Debug-only component gallery (Story 26.6, opened with `-screen gallery`): every Epic 26 component in
/// every state, with a switch for appearance and text size. Sample text may be literal; the identifiers
/// `gallery.<item>` are what the tour drives.
struct GalleryScreen: View {
    let onClose: () -> Void

    @State private var appearance: GalleryAppearance = .system
    @State private var textSize: GalleryTextSize = .standard

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spacing.s6) {
                GalleryControls(appearance: $appearance, textSize: $textSize, onClose: onClose)
                GalleryContent()
                    .transformEnvironment(\.dynamicTypeSize) { size in
                        if let override = textSize.size { size = override }
                    }
            }
            .padding(.horizontal, Theme.spacing.marginMobile)
            .padding(.vertical, Theme.spacing.s4)
        }
        .background(Theme.color(.floor))
        .preferredColorScheme(appearance.colorScheme)
    }
}

enum GalleryAppearance: String, CaseIterable, Identifiable {
    case system = "App setting", light = "Light", dark = "Dark"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

enum GalleryTextSize: String, CaseIterable, Identifiable {
    case standard = "Default", extraExtraExtraLarge = "xxxLarge", accessibility3 = "AX3", accessibility5 = "AX5"

    var id: String { rawValue }

    /// `nil` leaves the size the system gives.
    var size: DynamicTypeSize? {
        switch self {
        case .standard: nil
        case .extraExtraExtraLarge: .xxxLarge
        case .accessibility3: .accessibility3
        case .accessibility5: .accessibility5
        }
    }
}

/// The controls at the top: appearance, text size and Close.
private struct GalleryControls: View {
    @Binding var appearance: GalleryAppearance
    @Binding var textSize: GalleryTextSize
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.s3) {
            Text("Component gallery")
                .themeFont(.title)
                .foregroundStyle(Theme.color(.ink))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("gallery.title")
            Picker("Appearance", selection: $appearance) {
                ForEach(GalleryAppearance.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("gallery.appearance")
            Picker("Text size", selection: $textSize) {
                ForEach(GalleryTextSize.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("gallery.textSize")
            Button(action: onClose) { Text("Close gallery") }
                .buttonStyle(.lsSecondary)
                .accessibilityIdentifier("gallery.close")
        }
    }
}

/// A titled block of the gallery. The title is a heading with the identifier `gallery.section.<id>`.
struct GallerySection<Content: View>: View {
    let id: String
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.s3) {
            Text(title)
                .themeFont(.heading)
                .foregroundStyle(Theme.color(.ink))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("gallery.section.\(id)")
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension View {
    /// Makes this view one container the tour can find by `gallery.<item>`, keeping its children reachable.
    func galleryItem(_ item: String) -> some View {
        accessibilityElement(children: .contain).accessibilityIdentifier("gallery.\(item)")
    }
}
#endif
