# PP-3917: [iOS] UI Automation for Xray Skonto + RA Test Suite

Status: implemented (simulator green 2026-11-30; BrowserStack green 2026-12-02)
Ticket: https://ginis.atlassian.net/browse/PP-3917
Android twin: https://ginis.atlassian.net/browse/PP-3916 (gini-mobile-android PR #1042, spec `specs/PP-3916-feature.md`)
Base branch: `main` (same as PP-3884)
Manual test basis: Xray folder `QAlity imported test cases / Skonto + RA` — 9 cases, PP-2807 – PP-2815

## Problem

The PM wants the 9 manual Skonto + RA cases covered by XCUITest cases that run on BrowserStack,
aligned with Android. The cases check the Return Assistant (RA, "Digital invoice") screen when
the invoice also has a Skonto discount: the Skonto row, its edge-case texts, the Skonto screen
opened from RA, and the two configuration switches.

No existing iOS test covers them. `GiniSkontoScreenUITests` covers the plain Skonto screen
(no line items), `GiniReturnAssistantScreenUITests` the RA screen without Skonto.

Facts carried over from Android (measured there on 2026-11-25):

- The Gini API **drops a Skonto whose deadline has passed**. The fixture
  `ra_skonto_valid_2028.pdf` is an OTTO invoice with the invoice date moved to 15.08.2028. It
  returns 2 line items and a 3 % Skonto: 105.20 EUR, 102.04 EUR after Skonto, 3.16 EUR saved.
  The same PDF is reused here (copied from the Android branch, byte-identical).
- "Expires today" and "cash today" need a due date that is today on every run, which no
  committed document can hold → those cases use the mock backend.

## Decisions

- **Hybrid, like Android.** Real backend with `ra_skonto_valid_2028.pdf` for PP-2807, 2808,
  2809, 2814, 2815. Mock backend (`UITestMockBackend`, launch argument `-UITestMockScenario`) for
  the date edge cases PP-2810 – 2813.
- **iOS vs. Xray mismatches: tests assert what iOS does today** and the table below reports
  them. No SDK change.
- **No accessibility identifiers added to the SDK.** The RA Skonto row and the RA Skonto screen
  have none; the page object matches the SDK's English/German strings (the suite's prevailing
  pattern). Adding identifiers is SDK work for a separate ticket.
- **Accessibility tree quirk.** After the Skonto switch is tapped, the row's info text is
  visible but iOS exposes it only inside the switch's combined label ("Pay in 638 days: …,
  Skonto discount"), not as its own static text. `rowText(matching:)` accepts both.
- **Number format.** Amounts follow the device region (`3,16 EUR` on a German-region simulator,
  `3.16` elsewhere). Assertions match amounts with `[.,]` between the digits.

## iOS vs. Xray mismatches

Read from code (`SkontoViewModel.determineSkontoEdgeCase` / `determineSkontoInitialState`,
`DigitalInvoiceSkontoTableViewCell.configure`) and confirmed on the simulator.

| Xray | Xray expects | iOS today | Android today | Test asserts |
|---|---|---|---|---|
| PP-2810 cash only | switch enabled, Edit enabled | switch starts **off** (`payByCash` → not applied), Edit **disabled**, text "Pay in cash within the next 14 days and receive a 3% Skonto discount" | same | iOS behaviour |
| PP-2811 expires today | switch on, Edit enabled, "Pay today…" | switch on, Edit enabled, "Pay today: receive 3% Skonto discount" | same | matches Xray |
| PP-2812 expired | switch disabled | switch **off but still tappable** (tapping it applies the Skonto), Edit disabled, "The 3% Skonto discount has expired" | same | iOS behaviour |
| PP-2813 cash, expires today | "Pay in cash today…", switch/Edit enabled | text **matches Xray**: "Pay in cash today and receive a 3% Skonto discount"; switch **off**, Edit **disabled** | normal text (no `PayByCashToday` branch — Android bug) | iOS behaviour |

## Case → test mapping

| Xray | Case | Backend | Test |
|---|---|---|---|
| PP-2807 | RA screen, active Skonto | real | `GiniSkontoReturnAssistantUITests/testPP2807ActiveSkontoRowOnReturnAssistantScreen` |
| PP-2808 | RA screen, Skonto switched off | real | `GiniSkontoReturnAssistantUITests/testPP2808SkontoRowAfterSwitchingOff` |
| PP-2809 | Skonto screen opened from RA | real | `GiniSkontoReturnAssistantUITests/testPP2809SkontoScreenOpenedFromReturnAssistant` |
| PP-2814 | Config: Skonto off | real | `GiniSkontoReturnAssistantUITests/testPP2814SkontoOffHidesSkontoOnReturnAssistantScreen` |
| PP-2815 | Config: Skonto and RA off | real | `GiniSkontoReturnAssistantUITests/testPP2815SkontoAndReturnAssistantOffOpensExtractionScreen` |
| PP-2810 | Edge case: cash only | mock | `GiniSkontoReturnAssistantMockBackendUITests/testPP2810CashOnlySkonto` |
| PP-2811 | Edge case: expires today | mock | `GiniSkontoReturnAssistantMockBackendUITests/testPP2811SkontoExpiresToday` |
| PP-2812 | Edge case: expired | mock | `GiniSkontoReturnAssistantMockBackendUITests/testPP2812ExpiredSkonto` |
| PP-2813 | Edge case: cash, expires today | mock | `GiniSkontoReturnAssistantMockBackendUITests/testPP2813CashOnlySkontoExpiringToday` |

Test names start with the Xray key, so BrowserStack's prefix-matching `only-testing` can run one
case alone.

## Requirements

**Entry**

- R1 (MUST): Given RA and Skonto on in Settings, when a test imports `ra_skonto_valid_2028.pdf`
  against the real API and taps "Get started", then the RA screen shows a Skonto row.
- R2 (MUST): Given `-UITestMockScenario skontoReturnAssistant{ExpiresToday,Expired,CashOnly,CashToday}`
  and `-UITestMockClientConfig skontoEnabled=true,returnAssistantEnabled=true`, when `analyse`
  runs, then the result has 2 line items (30.00 + 12.00 EUR) and one 3 % Skonto with the due
  date computed from today (Berlin time) and `skontoRemainingDays` 0 / −1 / 14 / 0.

**Happy path (real backend)**

- R3 — PP-2807: Skonto switch on; row amount "-3.16 EUR"; row Edit enabled; footer shows
  "3% Skonto", "Save 3.16 EUR" and total "102.04 EUR".
- R4 — PP-2808: after tapping the switch: off; row amount hidden; info text
  "Pay in N days: receive 3% Skonto discount" (N from the API); Edit disabled; footer
  "3% Skonto" and "Save …" gone; total 105.20 EUR.
- R5 — PP-2809: row Edit opens the Skonto screen: back button to "Digital invoice", Help, title
  "Skonto discount", invoice preview row ("Invoice" / "Tap to view"), "With Skonto discount" +
  "• Active", the normal info text with "3%", final amount 102.04.
- R6 — PP-2814: Skonto off in Settings → RA screen without a Skonto row or footer Skonto texts,
  in portrait and in landscape.
- R7 — PP-2815: RA and Skonto off (payment due / schedule hints off too, their bottom sheets
  block the flow) → extraction (transaction summary) screen; neither RA nor Skonto screen; in
  portrait and after rotating to landscape.

**Edge cases (mock, iOS behaviour)**

- R8 — PP-2810: switch off, "Pay in cash within the next 14 days and receive a 3% Skonto discount",
  Edit disabled.
- R9 — PP-2811: switch on, "Pay today: receive 3% Skonto discount", Edit enabled.
- R10 — PP-2812: switch off, "The 3% Skonto discount has expired", Edit disabled; the switch can
  still be tapped on.
- R11 — PP-2813: switch off, "Pay in cash today and receive a 3% Skonto discount", Edit disabled.

**Error path**

- R12: when the RA screen does not appear within the timeout, the failure says which screen did
  (Skonto screen → no line items; RA without Skonto row → no Skonto) and lists the visible texts.
- R13: no midnight guard is needed (Android has one): the iOS SDK takes the edge case from the
  extracted `skontoRemainingDays`, not from the due date, so the mock result does not depend on
  the clock.

**Async**

- R14: waits use `waitForExistence` / `waitForNonExistence`, no new `sleep`.

**BrowserStack**

- R15: `Scripts/bs_run_skonto_ra.sh` runs both classes on the default device pair and uploads
  `ra_skonto_valid_2028.pdf` and `test_image.pdf`; `bs_run_all.sh` lists it.

## Affected modules

`BankSDK/GiniBankSDKExample` only — `GiniBankSDKExample/UITestSupport/UITestMockBackend.swift`
(4 scenarios) and `GiniBankSDKExampleUITests` (page object, 2 test classes, fixture, script,
`TestFixtures`, project file). The SDKs are read only.

## Public API impact

None. The example app is not published.

## Test plan

| Class | Backend | Tests |
|---|---|---|
| `GiniSkontoReturnAssistantUITests` (new) | real | 5 |
| `GiniSkontoReturnAssistantMockBackendUITests` (new) | mock | 4 |

Local run (simulator — needs the base-class simulator skip turned off locally, never committed;
the fixture PDFs copied into the app's Documents folder):

```bash
xcodebuild test -workspace GiniMobile.xcworkspace -scheme GiniBankSDKExampleTests \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -parallel-testing-enabled NO \
  -only-testing:GiniBankSDKExampleUITests/GiniSkontoReturnAssistantUITests \
  -only-testing:GiniBankSDKExampleUITests/GiniSkontoReturnAssistantMockBackendUITests
```

BrowserStack: `Scripts/bs_run_skonto_ra.sh` (run by the user).

### Not tested

- Colours ("green text", "gray text").
- The invoice preview contents on the Skonto screen (row shown, not opened).
- Xray's expected behaviour for PP-2810, 2812, 2813 (see the mismatch table).
- Landscape for PP-2807 – 2813 (Xray does not ask for it).

## Out of scope

SDK changes (accessibility identifiers, edge-case behaviour), editing the Xray cases.

## Open questions

None blocking. Product question shared with Android: should a cash-only Skonto start switched
off, and should an expired Skonto switch stay tappable?

## Implementation plan

- [x] 1. Mock: four `skontoReturnAssistant*` scenarios + `UITestMockSkontoData` (R2)
- [x] 2. Page object `ReturnAssistantSkontoScreen` (RA Skonto row, footer, Skonto screen) (R3–R11)
- [x] 3. Fixture `ra_skonto_valid_2028.pdf` + `TestFixtures` entry (R1)
- [x] 4. `GiniSkontoReturnAssistantUITests` (5) and `GiniSkontoReturnAssistantMockBackendUITests` (4) (R1–R14)
- [x] 5. `bs_run_skonto_ra.sh`, `bs_run_all.sh` (R15)
- [x] 6. Green on the iPhone 17 Pro simulator (iOS 26.3): 9/9 passed. BrowserStack (`bs_run_skonto_ra.sh`, build `1df29d724a73f571471556abfd47a16311f43347`): passed on iPhone 17 / iOS 26.5 and iPhone 16 / iOS 18.6 (2026-12-02)
