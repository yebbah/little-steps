import SwiftUI
import Testing
import UIKit
@testable import LittleSteps

/// Rendered size of the surfaces (Story 26.5), measured by hosting them at 390pt wide. Each is at least as
/// tall as its text at `.large`, taller at `.accessibility5` with a long text, and within the screen width.
@MainActor
struct SurfaceSizeTests {
    private static let width: CGFloat = 390
    private static let longText = Copy.string("consent.notGiven")

    private func fitted<V: View>(_ view: V, _ size: DynamicTypeSize) -> CGSize {
        let host = UIHostingController(rootView: view.environment(\.dynamicTypeSize, size))
        return host.sizeThatFits(in: CGSize(width: Self.width, height: .greatestFiniteMagnitude))
    }

    private func check<V: View, T: View>(_ name: String, text: () -> T, _ make: () -> V) {
        let textHeight = fitted(text(), .large).height
        let normal = fitted(make(), .large)
        let big = fitted(make(), .accessibility5)
        #expect(normal.height >= textHeight, "\(name): \(normal.height) < text \(textHeight) at .large")
        #expect(big.height > normal.height, "\(name): no taller at AX5 (\(big.height) vs \(normal.height))")
        #expect(big.width <= Self.width, "\(name): \(big.width) wide at AX5")
    }

    @Test func statusLine() {
        check("status line", text: { Text(verbatim: Self.longText).themeFont(.bodySm) }) {
            StatusLineView(text: Self.longText, onUndo: {})
        }
    }

    @Test func bannerWithAnAction() {
        check("banner", text: { Text(verbatim: Self.longText).themeFont(.bodySm) }) {
            BannerView(text: Self.longText, action: BannerAction(labelKey: "banner.reviewIt", perform: {}), onDismiss: {})
        }
    }

    @Test func badgesAndLabel() {
        check("care team", text: { Text(Copy.string("surface.sourceCareTeam")).themeFont(.meta) }) { SourceBadge(.careTeam) }
        check("proposed", text: { Text(Copy.string("surface.sourceProposed")).themeFont(.meta) }) { SourceBadge(.parentProposed) }
        check("AI label", text: { Text(Copy.string("surface.aiSuggested")).themeFont(.meta) }) { AILabel() }
    }
}
