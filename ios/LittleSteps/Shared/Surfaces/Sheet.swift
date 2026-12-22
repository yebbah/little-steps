import SwiftUI

/// The shared sheet (DESIGN.md `sheet`): system detents, a visible Close, the heading first and focused,
/// and focus back on the opener when it closes. Swiping stays available but is never the only way out.
private struct SheetModifier<SheetBody: View>: ViewModifier {
    @Binding var isPresented: Bool
    let headingKey: String
    @ViewBuilder let sheetBody: () -> SheetBody
    @AccessibilityFocusState private var openerFocused: Bool

    func body(content: Content) -> some View {
        content
            .accessibilityFocused($openerFocused)
            .sheet(isPresented: $isPresented, onDismiss: returnFocus) {
                SheetContent(headingKey: headingKey, isPresented: $isPresented, sheetBody: sheetBody)
                    .presentationDetents([.medium, .large])
                    .presentationBackground(Theme.color(.card))
            }
    }

    /// Focus returns to the control the modifier is attached to, even if it still holds the flag.
    private func returnFocus() {
        openerFocused = false
        Task { @MainActor in openerFocused = true }
    }
}

private struct SheetContent<SheetBody: View>: View {
    let headingKey: String
    @Binding var isPresented: Bool
    @ViewBuilder let sheetBody: () -> SheetBody
    @AccessibilityFocusState private var headingFocused: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spacing.s4) {
                HStack(alignment: .top, spacing: Theme.spacing.s2) {
                    Text(Copy.string(headingKey))
                        .themeFont(.heading)
                        .foregroundStyle(Theme.color(.ink))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityFocused($headingFocused)
                    Button { isPresented = false } label: { Text(Copy.string("surface.close")) }
                        .buttonStyle(.lsQuiet)
                }
                sheetBody()
            }
            .padding(Theme.spacing.s5)
        }
        .background(Theme.color(.card))
        .overlay { if colorScheme == .dark { DarkSheetEdge() } }
        .task { headingFocused = true }
    }
}

/// DESIGN.md `sheet`: in dark mode only, a 1pt `outline-strong` edge on the top and both sides.
private struct DarkSheetEdge: View {
    var body: some View {
        let edge = Theme.color(.outlineStrong)
        ZStack {
            Rectangle().fill(edge).frame(height: Theme.line.outline).frame(maxHeight: .infinity, alignment: .top)
            Rectangle().fill(edge).frame(width: Theme.line.outline).frame(maxWidth: .infinity, alignment: .leading)
            Rectangle().fill(edge).frame(width: Theme.line.outline).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Presents `content` in a sheet under the heading `headingKey` (a catalog key). Attach it to the opening
    /// control itself, not a container: focus returns to the view this modifier wraps.
    func lsSheet<Content: View>(
        isPresented: Binding<Bool>,
        headingKey: String,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        modifier(SheetModifier(isPresented: isPresented, headingKey: headingKey, sheetBody: content))
    }
}
