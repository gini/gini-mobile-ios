# PP-4158: [iOS] Analysis screen is behind "IBAN selection sheet" instead of Fraud warning on iOS 27 (iPhone 11 Pro, 27.2.1)

Status: fixed (collapse guard gated to iOS 16)
Ticket: https://ginis.atlassian.net/browse/PP-4158

## Symptom

Fraud warning sheet (`FraudWarningBottomSheetController`, UIKit `.large()`
sheet) presents the IBAN selection sheet (SwiftUI `giniBottomSheet`,
half-height) on "Proceed anyway". On iOS 27 the Analysis screen is visible
behind the IBAN sheet; the fraud warning is gone. Reproduced by QA on
iPhone 11 Pro / iOS 27.2.1 with builds 1737 and 1741; not on iOS 26.5.2,
18.7.7, 16.7.16.

## Not caused by PP-4134

Build 1737 is commit `8353f0a9f` (Dec 4, 18:32). The PP-4134 fix
(`068e6db8e`, 19:58) is not an ancestor. The variable between QA's passing
and failing runs on the same build was the device OS (27.0.x → 27.2.1 — and
the iOS 27.0 simulator reproduces too, so "27.x" is the real scope).

## Root cause

`UISheetPresentationController.setSingleDetent(_:)` (PP-4141, `916e709f4`,
Dec 4) installs `[collapseGuard, real]` where the guard is a custom detent
resolving to exactly the real detent's height. On iOS 27, when a sheet whose
`detents` contain two equal heights presents a child sheet, UIKit resizes the
parent to the child's height. The fraud sheet shrinks from 812pt to 401pt
(the IBAN sheet's height), stays presented, and is fully covered — the
Analysis screen shows through.

Measured on the iPhone 11 Pro (iOS 27.2.1) by hosting the real
`FraudWarningContainer` plus harness variants and reading
`hosting.view.frame` after the child sheet appeared (same results on the
iOS 27.0 simulator):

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

So: two detents of equal height on the parent is the trigger; order and the
custom resolver are irrelevant.

## Fix

Gate the guard to iOS 16, the only release where the PP-4141 crash was
reproduced:

- `UISheetPresentationController.needsCollapseGuard` — `true` below iOS 17.
- `setSingleDetent(_:installsCollapseGuard:)` — installs `[detent]` alone
  unless the guard is requested (default follows `needsCollapseGuard`).
- `GiniBottomSheetDetents.detents(isAccessibilitySize:installsCollapseGuard:)`
  — same gate for the SwiftUI modifier so a SwiftUI sheet that later presents
  a child does not regress the same way.
- Tests updated in `GiniBottomSheetPresentableTests` and
  `ViewGiniBottomSheetTests`: both branches pinned explicitly via the
  parameter, plus the OS-following default.

Rejected alternatives: a guard 1pt below the real detent (unverified on
device before the session was stopped), `[.medium(), .large()]` (changes
VoiceOver collapse behaviour and needs a smaller partner for half sheets).

## Open

- The PP-4141 crash was never checked on iOS 17/18 (ticket asked for it).
  If Crashlytics shows it on 17+, the gate must widen and the 1pt-lower guard
  becomes the right fix.
