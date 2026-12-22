#if DEBUG
import SwiftUI

/// Every section of the gallery, with the state each demo needs.
struct GalleryContent: View {
    @State private var singleChip: String? = "nav.goals"
    @State private var multiChips: Set<String> = ["backup.now", "backup.restore"]
    @State private var stepperZero = 0
    @State private var stepperMax = 5
    @State private var succeeded = 2
    @State private var tried = 2
    @State private var helpfulOff = false
    @State private var helpfulOn = true
    @State private var favouriteOff = false
    @State private var favouriteOn = true
    @State private var hideOff = false
    @State private var hideOn = true
    @State private var textEmpty = ""
    @State private var textFilled = "Storybook together"
    @State private var textError = ""
    @State private var dashedCollapsed = false
    @State private var dashedExpanded = true
    @State private var solidCollapsed = false
    @State private var solidExpanded = true
    @State private var banners = GalleryContent.sampleBanners
    @State private var showsSheet = false
    @State private var showsPlainConfirm = false
    @State private var showsTypedConfirm = false
    @State private var confirmCount = 0

    private static let sampleBanners = ["action", "dismiss"]

    private let singleOptions = [
        ChoiceOption(id: "nav.today", labelKey: "nav.today"),
        ChoiceOption(id: "nav.goals", labelKey: "nav.goals"),
        ChoiceOption(id: "nav.activities", labelKey: "nav.activities"),
    ]
    private let multiOptions = [
        ChoiceOption(id: "backup.now", labelKey: "backup.now"),
        ChoiceOption(id: "backup.restore", labelKey: "backup.restore"),
        ChoiceOption(id: "unit.minutes", labelKey: "unit.minutes", glossKey: "state.ready"),
    ]
    private let subject = "Storybook together"

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.s6) {
            GalleryThemeSections()
            buttons
            chips
            steppers
            toggles
            textFields
            disclosures
            statusLines
            bannerSection
            sheetSection
            confirmSection
            badges
        }
    }

    private var buttons: some View {
        GallerySection(id: "buttons", title: "Buttons") {
            Button {} label: { Text("Primary") }.buttonStyle(.lsPrimary).accessibilityIdentifier("gallery.button.primary")
            Button {} label: { Text("Secondary") }.buttonStyle(.lsSecondary).accessibilityIdentifier("gallery.button.secondary")
            Button {} label: { Text("Quiet") }.buttonStyle(.lsQuiet).accessibilityIdentifier("gallery.button.quiet")
            Button {} label: { Text("Danger") }.buttonStyle(.lsDanger).accessibilityIdentifier("gallery.button.danger")
            Button {} label: { Text("Danger, disabled look") }
                .buttonStyle(.lsDanger(fullWidth: false, looksDisabled: true))
                .accessibilityIdentifier("gallery.button.dangerDisabled")
        }
    }

    private var chips: some View {
        GallerySection(id: "chips", title: "Chips") {
            ChoiceChips(legendKey: "settings.theme", options: singleOptions, selection: $singleChip)
                .galleryItem("chips.single")
            ChoiceChips(legendKey: "settings.theme", options: multiOptions, selections: $multiChips)
                .galleryItem("chips.multi")
        }
    }

    private var steppers: some View {
        GallerySection(id: "steppers", title: "Steppers") {
            StepperField(labelKey: "stepper.tried", value: $stepperZero).galleryItem("stepper.zero")
            StepperField(labelKey: "stepper.succeeded", value: $stepperMax, maximum: 5).galleryItem("stepper.max")
            PairedStepper(succeeded: $succeeded, tried: $tried).galleryItem("stepper.paired")
        }
    }

    private var toggles: some View {
        GallerySection(id: "toggles", title: "Toggles") {
            HelpfulToggle(subject: subject, isOn: $helpfulOff).galleryItem("toggle.helpful.off")
            HelpfulToggle(subject: subject, isOn: $helpfulOn).galleryItem("toggle.helpful.on")
            FavouriteToggle(subject: subject, isOn: $favouriteOff).galleryItem("toggle.favourite.off")
            FavouriteToggle(subject: subject, isOn: $favouriteOn).galleryItem("toggle.favourite.on")
            HideToggle(subject: subject, isOn: $hideOff).galleryItem("toggle.hide.off")
            HideToggle(subject: subject, isOn: $hideOn).galleryItem("toggle.hide.on")
        }
    }

    private var textFields: some View {
        GallerySection(id: "textfield", title: "Text field") {
            LabeledTextField(labelKey: "backup.folder", text: $textEmpty).galleryItem("textfield.empty")
            LabeledTextField(labelKey: "backup.folder", text: $textFilled).galleryItem("textfield.filled")
            LabeledTextField(labelKey: "backup.folder", text: $textError, errorKey: "error.checkThis").galleryItem("textfield.error")
        }
    }

    private var disclosures: some View {
        GallerySection(id: "disclosure", title: "Disclosure row") {
            DisclosureRow(titleKey: "cover.found", isExpanded: $dashedCollapsed) { Text("Sample content") }
                .galleryItem("disclosure.dashedCollapsed")
            DisclosureRow(titleKey: "cover.found", isExpanded: $dashedExpanded) { Text("Sample content") }
                .galleryItem("disclosure.dashedExpanded")
            DisclosureRow(titleKey: "cover.found", isExpanded: $solidCollapsed, solid: true) { Text("Sample content") }
                .galleryItem("disclosure.solidCollapsed")
            DisclosureRow(titleKey: "cover.found", isExpanded: $solidExpanded, solid: true) { Text("Sample content") }
                .galleryItem("disclosure.solidExpanded")
        }
    }

    private var statusLines: some View {
        GallerySection(id: "status", title: "Status line") {
            StatusLineView(text: "Review saved.").galleryItem("status.plain")
            StatusLineView(text: "Swapped for a new idea", onUndo: {}).galleryItem("status.undo")
        }
    }

    private var bannerSection: some View {
        GallerySection(id: "banners", title: "Banners") {
            BannerStack(banners: banners.map { id in
                BannerItem(
                    text: id == "action" ? "Earlier practice is still open." : "Your last backup was a while ago.",
                    posted: id == "action" ? .now : .now.addingTimeInterval(-60),
                    action: id == "action" ? BannerAction(labelKey: "banner.reviewIt", perform: {}) : nil,
                    onDismiss: id == "dismiss" ? { banners.removeAll { $0 == "dismiss" } } : nil)
            })
            .galleryItem("banners")
        }
    }

    private var sheetSection: some View {
        GallerySection(id: "sheet", title: "Sheet") {
            Button { showsSheet = true } label: { Text("Open sheet") }
                .buttonStyle(.lsSecondary)
                .accessibilityIdentifier("gallery.sheet.open")
                .lsSheet(isPresented: $showsSheet, headingKey: "cover.title") {
                    Text("Sample sheet content").themeFont(.body).foregroundStyle(Theme.color(.ink))
                }
        }
    }

    private var confirmSection: some View {
        GallerySection(id: "confirm", title: "Destructive confirm") {
            Button { showsPlainConfirm = true } label: { Text("Open plain confirm") }
                .buttonStyle(.lsSecondary)
                .accessibilityIdentifier("gallery.confirm.plain")
                .lsDestructiveConfirm(
                    isPresented: $showsPlainConfirm, headingKey: "confirm.share",
                    consequence: Copy.string("confirm.shareLeaving"), confirmKey: "confirm.share") { confirmCount += 1 }
            Button { showsTypedConfirm = true } label: { Text("Open typed confirm") }
                .buttonStyle(.lsSecondary)
                .accessibilityIdentifier("gallery.confirm.typed")
                .lsDestructiveConfirm(
                    isPresented: $showsTypedConfirm, headingKey: "settings.deleteEverything",
                    consequence: Copy.string("confirm.deleteEverything"), confirmKey: "settings.deleteEverything", typed: true) { confirmCount += 1 }
            Text("Confirmations: \(confirmCount)")
                .themeFont(.body)
                .foregroundStyle(Theme.color(.ink))
                .accessibilityIdentifier("gallery.confirmCount")
        }
    }

    private var badges: some View {
        GallerySection(id: "badges", title: "Badges") {
            SourceBadge(.careTeam).accessibilityIdentifier("gallery.badge.careTeam")
            SourceBadge(.parentProposed).accessibilityIdentifier("gallery.badge.proposed")
            AILabel().accessibilityIdentifier("gallery.badge.ai")
        }
    }
}
#endif
