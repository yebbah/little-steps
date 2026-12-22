import SwiftUI

/// Applies a type token: the system font (SF Pro) at the token's weight, the token's size scaled with its
/// Dynamic Type text style for the current size (accessibility sizes included), with the token's line
/// height and letter spacing. `sectionLabel` is never upper-cased.
struct ThemeFontModifier: ViewModifier {
    let token: Theme.TypeToken
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content
            .font(.system(size: token.scaledSize(for: dynamicTypeSize), weight: token.fontWeight))
            .lineSpacing(token.lineSpacing(for: dynamicTypeSize))
            .tracking(token.tracking(for: dynamicTypeSize))
            .textCase(nil) // a List section header would upper-case it
    }
}

extension View {
    func themeFont(_ token: Theme.TypeToken) -> some View {
        modifier(ThemeFontModifier(token: token))
    }
}
