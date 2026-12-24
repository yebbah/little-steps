import SwiftUI

/// The Family step: one name field and "Continue". It follows the consent cards on a fresh install.
struct FamilyStepView: View {
    @State private var model: FamilyStepModel
    @State private var status = StatusCenter()

    init(familyStore: FamilyStore, held: HeldConsent, onCreated: @escaping () -> Void) {
        _model = State(initialValue: FamilyStepModel(familyStore: familyStore, held: held, onCreated: onCreated))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spacing.s4) {
                ScreenTitle(textKey: "familyStep.title", area: "familyStep")
                    .lsStatusLine(status)
                LabeledTextField(labelKey: "name.label", text: $model.name, errorKey: model.errorKey,
                                 autocapitalization: .words)
                    .accessibilityIdentifier("familyStep.name")
                    .onSubmit { model.submit() }
                Text(Copy.string("name.hint"))
                    .themeFont(.meta)
                    .foregroundStyle(Theme.color(.inkSoft))
                    .fixedSize(horizontal: false, vertical: true)
                Button { model.submit() } label: { Text(Copy.string("familyStep.continue")) }
                    .buttonStyle(.lsPrimary(fullWidth: true))
                    .accessibilityIdentifier("familyStep.continue")
            }
            .padding(.horizontal, Theme.spacing.marginMobile)
            .padding(.vertical, Theme.spacing.s4)
        }
        .background(Theme.color(.floor))
        .onChange(of: model.failureCount) {
            status.post(text: Copy.string("familyStep.createFailed"))
        }
    }
}
