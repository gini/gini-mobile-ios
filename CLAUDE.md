# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository Overview

Monorepo containing Gini's iOS SDKs for document capture, bank integration, and health insurance. All SDKs are Swift Packages managed through a single Xcode workspace (`GiniMobile.xcworkspace`).

## Build & Test Commands

Run this after every change is done.

**Open workspace:**
```bash
open GiniMobile.xcworkspace
```

**Run unit tests for a specific SDK (example: BankSDK):**
```bash
xcodebuild clean test \
  -project BankSDK/GiniBankSDKExample/GiniBankSDKExample.xcodeproj \
  -scheme "GiniBankSDKExampleTests" \
  -destination "platform=iOS Simulator,name=iPhone 16,OS=26.2" \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO
```

Replace the project/scheme for other SDKs (GiniCaptureSDK, GiniHealthSDK, etc.). Some integration tests require `TEST_CLIENT_ID` and `TEST_CLIENT_SECRET` environment variables.

**Run tests via Fastlane:**
```bash
bundle exec fastlane run_unit_tests
```

**Build documentation (Jazzy):**
```bash
bundle exec fastlane build_docs
```

**Install Ruby dependencies (Fastlane, Jazzy):**
```bash
bundle install
```

## SDK Dependency Graph

```
GiniBankAPILibrary ──┐
GiniUtilites ────────┼──→ GiniCaptureSDK ──→ GiniBankSDK
                     │
GiniHealthAPILibrary─┤
GiniUtilites ────────┼──→ GiniInternalPaymentSDK ──→ GiniHealthSDK
```

When modifying a lower-level package, changes propagate to all dependents. Release order must follow this dependency chain (see `RELEASE-ORDER.md`).

## Module Layout

Each SDK follows this structure:
```
{SDK}/
├── Package.swift              # SPM package definition (local development)
├── Package-release.swift      # SPM manifest used in release repos
├── Sources/{SDK}/
│   ├── Core/
│   ├── Extensions/
│   ├── Resources/             # Localization (.strings), assets
│   ├── {SDK}Version.swift     # Version constant (update for releases)
│   └── PrivacyInfo.xcprivacy
└── Tests/
```

**Key modules:**
- `BankAPILibrary/` and `HealthAPILibrary/` — Low-level REST API clients
- `CaptureSDK/` — Document capture, review, and image analysis
- `BankSDK/` and `HealthSDK/` — Full-featured SDKs with UI components
- `GiniComponents/GiniUtilites/` — Shared utilities (logging, networking)
- `GiniComponents/GiniInternalPaymentSDK/` — Shared payment logic

## Commit Message Format

Follow Conventional Commits with this structure:
```
<type>(<project>): <subject>

<body>

<ticket-id>
```

- **Types:** see `.git-stuff/commit-msg-template.txt` — it is the source of truth for the allowed `type` values and what each covers; don't rely on a list duplicated here.
- **Project:** Module name (e.g., `GiniBankSDK`). Omit parentheses for multi-module changes.
- **Subject:** Imperative mood, no period
- **Ticket ID:** Required on last line (e.g., `PP-4102`)

Example:
```
feat(GiniBankSDK): Add photo selection button

- Add configuration option for photo selection
- Ensure backward compatibility

PP-4102
```

## Release Process

1. Update version in `{SDK}Version.swift`
2. Update `Package-release.swift` in dependent packages
3. Create tags with format `{PackageName};{version}` (e.g., `GiniBankSDK;4.1.1`)
4. Tags trigger GitHub Actions that publish to dedicated release repos (e.g., `gini/bank-sdk-ios`)

## CI Environment

- **Xcode:** 26.2
- **Simulator:** iPhone 16, iOS 26.2
- **Runner:** macOS latest
- **Minimum deployment target:** iOS 16+ (HealthSDK & HealthAPILibrary: iOS 17+)

## Working on All Tasks

**Before making any code changes, always explain your approach first:**

For **all requests** — whether new features, bug fixes, refactors, or code review comments:

1. **Explain the problem/request** — Clarify what needs to be done and why
   - What is the issue, missing feature, or requested change?
   - Where in the code does it occur (file paths, line numbers)?
   - Why is it happening or why is it needed?

2. **Present 2–3 options** with trade-offs for each approach
   - Brief description of each option
   - Pros and cons / when to use each one
   - Recommendation if one is clearly better

3. **Wait for feedback** — Let the user confirm the approach before implementing
   - This prevents silent fixes and ensures alignment
   - User can ask for a different option or clarification
   - Creates a decision record in the conversation

**Then implement** once the user approves or after reasonable silence (implies approval).

4. **Run tests only after confirmation** — Do not run tests by default after changes
   - After implementation, ask if the user wants tests run
   - Or wait for the user to request test runs
   - This gives the user control over CI and avoids unnecessary test runs

Keep explanations concise — 2–3 sentences per option. For very simple tasks (typo fixes, obvious one-liners), brief mention of what you're doing is fine, but default to explaining first for any non-trivial change.

# MyApp Standards

## Architecture

 - MUST follow MVVM + Coordinator. Every feature gets its own *Coordinator. The SDK entry point is always a single static factory returning a UIViewController.

## Dependency Injection

 - MUST use constructor injection. Delegate back-references are the only acceptable post-init injection. The GiniBankAPI.Builder (value-type fluent builder) is the required pattern for SDK entry points.

## View & ViewController Patterns

 - ViewModels MUST NOT import UIKit. Binding is closure-based (addStateChangeHandler). ViewModel→Coordinator is via a weak delegate protocol. VCs only lay out UI and forward events — no business logic.

## Design System

 - Colors MUST be accessed via UIColor.GiniBank.* / UIColor.GiniCapture.* namespace. Dark mode required via GiniColor(light:dark:). Fonts via textStyleFonts[textStyle] with Dynamic Type. Spacing in local enum Constants (no magic numbers).

## Testing

 - New tests MUST use Swift Testing (@Suite, @Test, #expect). Mocks are manual protocol conformances (no third-party framework). Test data comes from JSON fixtures in Tests/Resources/. All ViewModels and Services must have unit tests. Current coverage is weakest on ViewControllers and Coordinators.
 - Every new or changed type reaches at least 80% line coverage with meaningful tests (behavior, happy + error + boundary paths), never line-chasing tests. Details in `.claude/rules/mandatory-rules.md` › Testing.

## Documentation

 - Short, concise, clear: one summary sentence, a second only for a non-obvious constraint. No ticket IDs or Jira links in code comments or docs; those live in commits and PRs. Style in `AGENTS.md` › Swift Documentation and Comment Style.

## Localization

 - Keys follow <sdk>.<feature>.<screen>.<element> convention. All strings go through the 3-level lookup chain (host app → custom bundle → SDK bundle). Use typed LocalizableStringResource enums, never raw NSLocalizedString.


## Code Style

# Multi-Parameter Initializers & Functions

When a method or initializer has multiple parameters, it MUST use one-parameter-per-line formatting.

The first parameter MUST remain on the same line as the opening parenthesis.

All following parameters MUST be placed on new lines and vertically aligned.

The closing parenthesis and opening brace remain on the same line.

Example:

Writing
```
init(compositeDocuments: [CompositeDocument]?,
     creationDate: Date,
     id: String,
     name: String,
     origin: Origin,
     pageCount: Int,
     pages: [Page]?,
     links: Links,
     partialDocuments: [PartialDocumentInfo]?,
     progress: Progress,
     sourceClassification: SourceClassification) {
    self.compositeDocuments = compositeDocuments
    self.creationDate = creationDate
    self.id = id
    self.name = name
    self.origin = origin
    self.pageCount = pageCount
    self.pages = pages
    self.links = links
    self.partialDocuments = partialDocuments
    self.progress = progress
    self.sourceClassification = sourceClassification
}
```
# Rules

❌ Do NOT move the first parameter to a new line

❌ Do NOT group multiple parameters on the same line

❌ Do NOT use mixed formatting styles

✅ ALWAYS align subsequent parameters vertically

✅ Apply this consistently across:

  - Initializers
  - Public methods
  - Private helpers
  - Builders and factory methods


# Repository & Agent Conventions

Follow **AGENTS.md** for all repository and agent conventions in this repo — including the **graphify** knowledge-graph workflow (`## graphify`), the optional `code-review-graph` MCP tools, pull request description generation, and the Swift documentation style. Always follow AGENTS.md instructions when working here.

Use the repository PR template at `.github/pull_request_template.md` (the file GitHub pre-fills for new PRs) as the canonical structure for PR descriptions.



# Skills

Skills are reusable prompt files that extend Claude's capabilities for specific team workflows.
They live in `.claude/skills/` and are invoked by name in any Claude conversation.

---

## Available Skills

### `/generate-xray-tests`

Generates manual test cases from a Jira ticket, local spec file, or pasted text, and writes them as a CSV ready to import into Xray Cloud.

- **Skill prompt:** `.claude/skills/generate-xray-tests/SKILL.md`
- **Usage & arguments:** `.claude/skills/generate-xray-tests.md`
- **GitHub Copilot Chat equivalent:** `.github/instructions/generate-xray-tests.instructions.md` · `.github/instructions/generate-xray-tests.md`

### `/update-figma-links`

Migrates the Figma design links on the Gini Bank SDK "Figma Links in public documentation" Confluence page (iOS and Android) to a new SDK version's UI-customisation guide, then updates the `.fig` download on the "UI Customisation Guides" page. It is not part of this repository any more: it lives in the shared `explat-skills` plugin ([gini/explat-claude-skills](https://github.com/gini/explat-claude-skills)).

- **Install:** `/plugin marketplace add gini/explat-claude-skills`, then `/plugin install explat-skills@explat-claude-skills`
- **Usage (iOS):** `/update-figma-links https://www.figma.com/design/<NEW_KEY>/iOS-Gini-Bank-SDK-<version>-UI-Customisation`

### `/gini-doc`

Generates a plain Markdown feature documentation page for Confluence from GiniBankSDK code changes on the current branch. Output is written to `docs/[platform]/features/[feature-slug]/` in this repository. The skill is mirrored with gini-mobile-android: `SKILL.md` and `templates/` are byte-identical in both repos (enforced by `shared-skills.check.yml` via `.github/mirrored-skills.txt`); iOS-specific conventions live in `platform.md`.

- **Skill prompt:** `.claude/skills/gini-doc/SKILL.md`
- **Platform conventions:** `.claude/skills/gini-doc/platform.md` (iOS-specific, not mirrored)
- **Templates:** `.claude/skills/gini-doc/templates/` (mirrored)
- **Usage:** `/gini-doc --platform ios --feature-slug <slug> [--note "..."]`

Example:
```
/gini-doc --platform ios --feature-slug cross-border-payments
```
