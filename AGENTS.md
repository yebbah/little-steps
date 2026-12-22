# LittleSteps: agent instructions

All project policies are in [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md), the single source. Read it before changing code, and do not restate its rules here or in other docs: link to it.

## Where things live

- Specs, PRD, UX, architecture and epics: `.specs/` (planning artifacts under `.specs/planning-artifacts/`, SPEC at `.specs/specs/spec-little-steps/SPEC.md`). Input brief and project context: `.ideas/`.
- Stack: native iPhone app in `ios/`: Swift 6, SwiftUI, SwiftData, iOS 27, XcodeGen (`ios/project.yml`), Swift Testing, on-device AI only (FoundationModels). Everything stays on the phone; no server, no third-party packages. Architecture rules: the iPhone spine (`.specs/planning-artifacts/architecture/architecture-little-steps-2026-12-22/ARCHITECTURE-SPINE.md`). Repository scripts in `deploy/` are bash. The retired web stack is under the git tag `archive/web-stack`.
- Specs and docs describe a global product. No references to specific families, children or other personal details.
