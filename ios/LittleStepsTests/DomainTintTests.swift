import Testing
@testable import LittleSteps

/// DESIGN.md › Colors: the Domain → tint family rule (Story 26.2).
struct DomainTintTests {
    @Test(arguments: [
        ("social interaction and play", Theme.DomainFamily.jointAttention),
        ("early motor and sensory skills", .motorImitation),
        ("oral-motor", .sensory),
        ("Cooking skills", .other),
        // longest wins
        ("play and language", .communication),
        ("gross motor play", .motorImitation),
        // ties go to the family higher in the table
        ("fine motor and oral-motor", .motorImitation),
        ("speech and social", .jointAttention),
        // whole words only
        ("playground", .other),
        ("socially awkward", .other),
        ("motorbike", .other),
        // case, punctuation, spacing
        ("SPEECH", .communication),
        ("Emotional Regulation!", .regulation),
        ("Joint   attention", .jointAttention),
        ("(play)", .play),
        ("oral motor", .sensory),
        ("oral\u{2011}motor", .sensory),
        ("oral\u{2013}motor", .sensory),
        // single keywords and hyphenated forms
        ("imitation", .motorImitation),
        ("communication", .communication),
        ("regulation", .regulation),
        ("emotional", .regulation),
        ("joint-attention", .jointAttention),
        ("early-motor skills", .motorImitation),
        ("Oral-  Motor", .sensory),
        // blank
        ("", .other),
        ("   \n\t", .other),
    ])
    func family(domain: String, expected: Theme.DomainFamily) {
        #expect(Theme.domainFamily(for: domain) == expected, "\(domain.debugDescription)")
    }

    @Test func tintCarriesColourIconAndTheUnchangedLabel() {
        let tint = Theme.domainTint(for: "  Social Interaction ")
        #expect(tint.family == .jointAttention)
        #expect(tint.color == .domainJointAttention)
        #expect(tint.icon == "binoculars")
        #expect(tint.label == "  Social Interaction ")
        #expect(Theme.domainTint(for: "Cooking skills").color == .domainOther)
        #expect(Theme.domainTint(for: "").label == "")
    }

    @Test func iconsAndTintsAreOnePerFamily() {
        let expectedIcons = ["binoculars", "bubble.left.and.bubble.right", "square.stack.3d.up", "soccerball", "leaf", "water.waves", "book"]
        #expect(Theme.DomainFamily.allCases.map(\.icon) == expectedIcons)
        #expect(Set(Theme.DomainFamily.allCases.map(\.tint)).count == 7)
        #expect(Theme.DomainFamily.allCases.map(\.tint.rawValue) == [
            "domain-joint-attention", "domain-communication", "domain-motor-imitation", "domain-play",
            "domain-regulation", "domain-sensory", "domain-other",
        ])
    }
}
