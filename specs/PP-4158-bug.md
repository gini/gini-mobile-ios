# PP-4158: [iOS] Analysis screen is behind "IBAN selection sheet" instead of Fraud warning (iOS 27.2.1 iPhone 11 Pro, iPadOS 18.7.8 iPad Air)

Status: fixed (collapse guard gated to iOS 16 + VoiceOver running)
Ticket: https://ginis.atlassian.net/browse/PP-4158

## Symptom

Fraud warning sheet (`UIHostingController` configured via
`configureBottomSheet(shouldIncludeLargeDetent: true)`, UIKit `.large()` sheet)
presents the IBAN selection sheet (SwiftUI `giniBottomSheet`, half height) on
"Proceed anyway". On iOS 27.2.1 and iPadOS 18.7.8 the Analysis screen is
visible behind the IBAN sheet; the fraud warning is gone. Reproduced by QA
with builds 1737 and 1741; not on iOS 26.5.2, 18.7.7, 16.7.16.

## Root cause

PR #1343 (PP-4141) made `UISheetPresentationController.setSingleDetent(_:)`
install `[collapseGuard, real]`, where the guard is a custom detent resolving
to exactly the real detent's height, on every sheet and every iOS version.
The SwiftUI `giniBottomSheet` modifier got the same pair via
`GiniBottomSheetDetents`.

On the affected OS versions, when a sheet whose `detents` contain two equal
heights presents a child sheet, UIKit resizes the parent to the child's
height. The fraud sheet shrinks from 812pt to 401pt (the IBAN sheet's
height), stays presented, and is fully covered, so the Analysis screen shows
through. Measured on iPhone 11 Pro / iOS 27.2.1 and the iOS 27.0 simulator by
reading `hosting.view.frame` after the child sheet appeared:

| Parent `detents`                      | Parent height after child opens |
|---------------------------------------|---------------------------------|
| `[.large()]` (pre-PP-4141)            | 812 (ok)                        |
| `[custom(max)]` single                | 812 (ok)                        |
| `[.medium(), .large()]`               | 812 (ok)                        |
| `[guard, .large()]` (shipped)         | 401 (bug)                       |
| `[.large(), guard]`                   | 401 (bug)                       |
| `[guard(10000), .large()]`            | 401 (bug)                       |
| `[.large(), .large()]`                | 401 (bug)                       |
| `[guard, .large()]`, child `.medium`  | 449 = child height (bug)        |

Two detents of equal height on the parent is the trigger; order and the
custom resolver are irrelevant.

## Fix

The PP-4141 crash lives in VoiceOver's sheet accessibility layer and was only
reproduced on iOS 16, so the guard is now installed only when both hold:

- `UISheetPresentationController.needsCollapseGuard(isVoiceOverRunning:)`:
  `true` below iOS 17 and only while VoiceOver is running (default argument
  `UIAccessibility.isVoiceOverRunning`).
- `setSingleDetent(_:installsCollapseGuard:)`: without the guard installs
  `[detent]` alone and leaves `selectedDetentIdentifier` untouched, exactly
  as before PP-4141. `updateBottomSheetHeight` keeps selecting its custom
  detent itself, as it did before.
- `GiniBottomSheetDetents.detents(isAccessibilitySize:installsCollapseGuard:)`:
  without the guard returns `[.medium]` / `[.large]` (pre-PP-4141); the
  `.fraction(0.5)` stand-in is used only alongside the guard. The modifier
  reads `accessibilityVoiceOverEnabled` from the SwiftUI environment, so the
  set follows VoiceOver toggles while the host view is alive.
- The `.accessibilityElement(children: .contain)` +
  `.accessibilityScrollAction` pair that consumes VoiceOver page scroll is
  applied on iOS 16 regardless of VoiceOver state
  (`VoiceOverPageScrollGuardModifier`). Gating it on the live VoiceOver
  state would flip a conditional branch while the sheet is open and give
  the content a new structural identity, resetting `IBANSelectionSheet`'s
  validation and scroll `@State`. The no-op handler is harmless without
  VoiceOver; only the detent set stays VoiceOver-gated, since
  `presentationDetents` takes a value and does not change identity.
- Tests pin both branches explicitly via the parameter plus the
  runtime-following default (`GiniBottomSheetPresentableTests`,
  `ViewGiniBottomSheetTests`).

Rejected alternatives: a guard 1pt below the real detent (changes the sheet's
rest height and is unverified on device); `[.medium(), .large()]` (changes
VoiceOver collapse behaviour and needs a smaller partner for half sheets).

## Open

- The PP-4141 crash was never checked on iOS 17/18. If Crashlytics shows it
  there, the iOS gate must widen and the 1pt-lower guard becomes the fix.
- UIKit sheets read VoiceOver state once at configuration time. Turning
  VoiceOver on after a sheet is presented on iOS 16 leaves it unguarded.
