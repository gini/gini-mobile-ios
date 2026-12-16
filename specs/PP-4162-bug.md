# PP-4162: [iOS] Accessibility: VoiceOver: fraud warning bottom sheet grabber capsule is not announced

Status: fixed
Ticket: https://ginis.atlassian.net/browse/PP-4162

## Symptom

On `release/fraud-prevention-phase`, the fraud-warning IBAN selection bottom sheet renders a drag-indicator capsule at the top. With VoiceOver on, swiping left/right across the top edge of the sheet never lands on that capsule — there is no spoken label and no double-tap action. The system drag indicator is also suppressed, so VoiceOver users have no grabber affordance at all for the sheet.

Reported verbally by Valentina Iancu on 2026-12-08 during review of the fraud-prevention track (follow-up to PP-4141 / PP-4153).

## Reproduction

The bug reproduces at the unit-test layer — no simulator needed. SwiftUI's accessibility tree is exercised directly by rendering the modifier's content closure.

Failing test (will live in the regression suite):

```swift
// GiniComponents/Utilities/GiniUtilites/Tests/GiniUtilitesTests/Views/ViewGiniBottomSheetTests.swift
@Test("Grabber stays accessibility-hidden when no grabberAccessibility is supplied")
func grabberHiddenByDefault() { … }

@Test("Grabber becomes a VoiceOver button when grabberAccessibility is supplied")
func grabberExposedWhenOptedIn() { … }
```

The second test fails before the fix because the current `grabber` ignores the supplied label/hint and stays `.accessibility(hidden: true)`.

End-to-end manual repro (for the before/after screen reader check):

1. Build `GiniBankSDKExample` on iPhone 17 / iOS 26.2 from `fix/PP-4162-fraud-sheet-grabber-a11y`.
2. Settings → Accessibility → VoiceOver → on.
3. Open a document that triggers the fraud warning (QR-vs-printed IBAN mismatch).
4. Tap *Proceed* to reveal the IBAN selection sheet.
5. Swipe left/right across the top edge of the sheet.

Before the fix: VO skips the capsule. After the fix on the fraud-warning path: VO announces *"Sheet handle. Double tap to close."* and dismisses the sheet on double tap.

## Root cause

`GiniComponents/Utilities/GiniUtilites/Sources/GiniUtilites/Views/View+GiniBottomSheet.swift` deliberately replaces the system drag indicator with a branded one, and that replacement drops the system's built-in accessibility affordance:

- Line 72: `.presentationDragIndicator(.hidden)` suppresses the system grabber on the sheet.
- Lines 89–98: the custom replacement `grabber` renders a `Capsule()` and ends with `.accessibility(hidden: true)`.

The declaration's doc-comment justifies the opt-out with *"drag-to-dismiss is handled by the sheet itself, and VoiceOver users invoke dismiss via the sheet gesture, not the grabber glyph."* That reasoning does not hold — a VoiceOver user cannot perform a pan gesture to drag the sheet down, so hiding the grabber removes the only non-gesture affordance the system would otherwise provide.

Blast radius — every caller of `giniBottomSheet(...)` on this branch:

- `BankSDK/GiniBankSDK/Sources/GiniBankSDK/Core/FraudDetection/FraudMismatch/FraudWarningContainer.swift:28` — fraud warning → IBAN picker sheet.
- `BankSDK/GiniBankSDK/Sources/GiniBankSDK/Core/FraudDetection/FraudMismatch/IBANSelectionSheet.swift:24` — IBAN picker standalone.

The same team already has the correct pattern for a custom grabber elsewhere: `GiniComponents/InternalPaymentSDK/.../PaymentReviewContentView.swift:159` wraps its capsule in a `Button(action: viewModel.didTapClose)` with `accessibilityLabel` + `accessibilityHint` — VO focuses it and double-tap dismisses.

## Proposed fix

**Opt-in grabber accessibility on the shared modifier, wired for the fraud warning sheet only (pilot).** No existing caller changes behaviour; only `FraudWarningContainer` opts in.

1. **`View+GiniBottomSheet.swift`** — add a `public struct GrabberAccessibility { label, hint, onTap }` and an optional `grabberAccessibility: GrabberAccessibility? = nil` parameter on `giniBottomSheet(...)`. In `GiniBottomSheetModifier.grabber`, branch on that parameter:
   - `nil` → render `grabberCapsule.accessibility(hidden: true)` (current behaviour, unchanged).
   - set → wrap `grabberCapsule` in a `Button(action: grabberAccessibility.onTap)` with `.buttonStyle(.plain)`, `accessibilityLabel(label)`, `accessibilityHint(hint)`.
2. **`BankSDK/GiniBankSDK/Sources/GiniBankSDK/Resources/{en,de}.lproj/Localizable.strings`** — add two new keys:
   - `ginibank.fraud.sheet.grabber.label` = `"Drag handle"` / `"Ziehgriff"`
   - `ginibank.fraud.sheet.grabber.hint` = `"Double tap to close"` / `"Zweimal tippen zum Schließen"`
3. **`FraudWarningContainer.swift`** — add a private computed `pickerGrabberAccessibility: GrabberAccessibility` that supplies those two strings and `onTap: { isShowingPicker = false }`, then pass it into the existing `.giniBottomSheet(...)` call.

### Not changing (deliberate)

- `IBANSelectionSheet.swift` — the second caller of `giniBottomSheet(...)`. Deferred per the incremental-visual-pilot rule; add in a follow-up once the fraud-warning path is signed off on the simulator.
- Health SDK sheets via `giniBottomSheet` — same deferral. The modifier signature stays source-compatible for every existing caller (new param is optional with a default).

### Public API impact

Additive and source-compatible: one new optional parameter on the existing `giniBottomSheet(...)` extension, and one new public type `GrabberAccessibility` in GiniUtilites. Every current caller continues to compile unchanged.

## Regression test plan

**Location:** `GiniComponents/Utilities/GiniUtilites/Tests/GiniUtilitesTests/Views/ViewGiniBottomSheetTests.swift` — extend the existing Swift Testing suite (`@Suite`, `@Test`, `#expect`) to match the neighbouring tests.

Shape tests on the modifier's public API:

- Modifier accepts a `grabberAccessibility: GrabberAccessibility?` parameter and defaults it to `nil`.
- `GrabberAccessibility(label:hint:onTap:)` stores its values and the closure (basic init shape).

Behavioural test on the rendered grabber — add alongside `ViewGiniBottomSheetRenderingTests`:

- Render the modifier with `grabberAccessibility: nil` in a host window; assert `grabber`'s accessibility node is `.hidden` (control case — proves the default path is untouched).
- Render the modifier with a `GrabberAccessibility(label:"Drag handle", hint:"Double tap to close", onTap: tapCount += 1)`; assert the host's accessibility tree contains a button with that label and hint, and that invoking its default action increments `tapCount`. **This test fails before the fix** because the current `grabber` ignores the parameter and renders a hidden `Capsule` regardless.

SwiftUI accessibility assertions via `UIAccessibility` + the hosted view's descendant walk, same approach as `ViewGiniBottomSheetPresentedDetentsTests` (presentation + run-loop pump).

## Out of scope

- Extending the same affordance to `IBANSelectionSheet` and the Health SDK's `giniBottomSheet` callers — follow-up tickets after sign-off.
- Localization fallback for locales beyond en/de — new keys follow the existing bilingual pattern of neighbouring `ginibank.fraud.*` entries.
- Retiring `.presentationDragIndicator(.hidden)` in favour of the system indicator — would restore the system a11y but break the branded `grabberColor` surface the modifier exists for. Not part of this fix.

## Open questions

- Label wording. Landed on *"Sheet handle"* / *"Griff"* after review feedback: `accessibilityLabel` should identify the element (HIG convention), not the gesture — so verb-free "Sheet handle" over the earlier "Drag handle" / "Ziehgriff". Hint stays *"Double tap to close"* / *"Zweimal tippen zum Schließen"* since that is the only gesture a VoiceOver-focused control supports. If Valentina / CAAT prefer different wording after the simulator review, the strings are the only diff to reword.
