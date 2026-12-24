import SwiftUI

/// The consent cards, or the "Consent not given" state, one at a time and scrollable at any text size.
struct ConsentFlow: View {
    @State private var model: ConsentFlowModel
    @State private var status = StatusCenter()

    init(familyStore: FamilyStore, onHeld: @escaping (HeldConsent) -> Void, onRecorded: @escaping () -> Void) {
        _model = State(initialValue: ConsentFlowModel(familyStore: familyStore, onHeld: onHeld, onRecorded: onRecorded))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spacing.s4) {
                switch model.step {
                case .pending:
                    EmptyView()
                case .notGiven:
                    ConsentNotGivenView(onRead: { model.readAgain() })
                case .card(let n):
                    ConsentCard(number: n, total: ConsentFlowModel.cardCount,
                                headingKey: model.headingKey(card: n), bodyKey: model.bodyKey(card: n))
                        .id(n)
                        .lsStatusLine(status)
                    buttons
                }
            }
            .padding(.horizontal, Theme.spacing.marginMobile)
            .padding(.vertical, Theme.spacing.s4)
        }
        .background(Theme.color(.floor))
        .onAppear { model.start() }
        .onChange(of: model.failureCount) {
            status.post(text: Copy.string("consent.saveFailed"))
        }
    }

    private var buttons: some View {
        VStack(spacing: Theme.spacing.s2) {
            if model.canAgree {
                Button { model.agree() } label: { Text(Copy.string("consent.agree")) }
                    .buttonStyle(.lsPrimary(fullWidth: true))
                    .accessibilityIdentifier("consent.agree")
            }
            if model.canGoNext {
                Button { model.next() } label: { Text(Copy.string("consent.next")) }
                    .buttonStyle(.lsPrimary(fullWidth: true))
                    .accessibilityIdentifier("consent.next")
            }
            if model.canGoBack {
                Button { model.back() } label: { Text(Copy.string("consent.back")) }
                    .buttonStyle(.lsSecondary(fullWidth: true))
                    .accessibilityIdentifier("consent.back")
            }
        }
    }
}
