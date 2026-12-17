# PP-3878: [iOS] UI Automation for Xray Credit Note Feature Test Suite

Status: implemented and verified on BrowserStack (2026-12-04)
Ticket: https://ginis.atlassian.net/browse/PP-3878
Parent epic: PP-2671 "Mobile Automation Expansion - UI"
Android sibling: PP-3877 (Done) — its result comment is the hand-off table this spec aligns to
Branch: `PP-3878-UI-Automation-for-Credit-Note-Feature`

## Problem

The Xray folder "Credit Note Feature" holds 18 test cases. iOS already has
XCUITest coverage for 14 of them and treats 4 as manual. Android (PP-3877)
finished with 15 automated and 3 manual, so the two platforms disagree in
three places:

1. **PP-2712 "Flag off: valid invoice scanning"** — iOS covers the flag-off
   path only through the Files picker. No iOS credit note test uses the
   camera. Android scans a plain invoice against the mock backend; the
   Xray steps ask for an invoice with a specific screen (RA or Skonto).
2. **PP-2696 "Proceed anyway, English"** — the Xray case asks for light/dark
   and portrait/landscape. iOS runs light + portrait only. Android added one
   dark + landscape test.
3. **PP-2734 "External keyboard"** — Android automated it with TAB/ENTER key
   events; iOS lists it as manual.

The ticket also asks to confirm that the cases marked "stays manual" really
cannot be automated on BrowserStack-iOS.

This ticket closes gaps 1 and 2 with three new XCUITest classes (two for
the cases, one control — see R2b and R2c), wires them into the BrowserStack
credit note build, and records the reasoned decision
for the 4 manual cases. It is test-target and script work only — no SDK
source changes.

### Coverage map (target state)

| Xray | Case | iOS test | Backend | Status |
| --- | --- | --- | --- | --- |
| PP-2690 | SDK flag ON by default | `GiniCreditNoteScreenUITests/testCreditNoteFlagIsEnabledByDefault` | — | existing |
| PP-2693 | Warning dialog | `…/testCreditNoteWarningDialogIsDisplayedViaFiles`, `…ViaGallery` | real | existing |
| PP-2694 | Tap outside does not dismiss | `…/testCreditNoteWarningCannotBeDismissedByTappingOutside` | real | existing |
| PP-2695 | Cancel transfer | `…/testCreditNoteWarningCancelTransferClosesSDK` | real | existing |
| PP-2696 | Proceed anyway, English | `…/testCreditNoteWarningProceedAnywayShowsExtractions` (light, portrait) + **`GiniCreditNoteLandscapeDarkUITests/testCreditNoteWarningProceedAnywayInDarkLandscape`** | real | existing + **new** |
| PP-2711 | Proceed anyway, German | same method, run with `BS_LANGUAGE=de` | real | existing |
| PP-2712 | Flag off: valid invoice scanning | **`GiniCreditNoteScanFlagOffUITests/testScannedSkontoInvoiceProcessedNormallyWhenSdkFlagOff`**, **`…/testScannedCreditNoteProcessedNormallyWhenSdkFlagOff`**; control: **`GiniCreditNoteScanFlagOnUITests/testScannedCreditNoteShowsWarningWhenSdkFlagOn`** | real | **new** |
| PP-2713 | Flag off: valid invoice uploading | `…/testInvoiceFlowUnaffectedWhenHintFlagDisabled`, `…/testCreditNoteWarningNotShownWhenHintFlagDisabled` | real | existing |
| PP-2729 | 200 % font, English | `GiniCreditNoteDynamicTypeUITests/testCreditNoteWarningProceedAnywayAt200PercentFont` | real | existing |
| PP-2730 | 200 % font, German | same method, run with `BS_LANGUAGE=de` | real | existing |
| PP-2731 | VoiceOver, English | — | — | stays manual |
| PP-2733 | VoiceOver, German | — | — | stays manual |
| PP-2734 | External keyboard | — | — | stays manual (differs from Android) |
| PP-3446 | Frontend ON + SDK ON | `GiniCreditNoteMockBackendFlagOnUITests/testWarningShownWhenSdkFlagOn` | mock | existing |
| PP-3447 | Frontend ON + SDK OFF | `GiniCreditNoteMockBackendFlagOnUITests/testWarningNotShownWhenSdkFlagOff` | mock | existing |
| PP-3451 | Frontend OFF + SDK ON | `GiniCreditNoteMockBackendFlagOffUITests/testWarningNotShownWhenSdkFlagOn` | mock | existing |
| PP-3452 | Frontend OFF + SDK OFF | `GiniCreditNoteMockBackendFlagOffUITests/testWarningNotShownWhenSdkFlagOff` | mock | existing |
| PP-3482 | VoiceOver focus trapped in dialog | — | — | stays manual |

Result: 14 automated, 4 manual — the counts do not change, but PP-2712 and
PP-2696 gain the coverage their Xray text actually asks for.

The Xray step lists are not readable through the Jira API (Xray Cloud keeps
them outside issue fields). The user supplied the step exports for the two
cases that get new tests, PP-2696 and PP-2712; R2 and R3 follow those
steps. The mapping of the other 16 cases is built from the Xray summaries
and descriptions, the existing iOS tests, and the PP-3877 hand-off table.

## Requirements

Decisions from the clarifying questions are marked **[decided]**.

- **R1 (MUST, entry).** Given the `GiniBankSDKExampleUITests` bundle built
  for a real device, when a BrowserStack build is triggered with
  `only-testing` set to
  `GiniBankSDKExampleUITests/GiniCreditNoteScanFlagOffUITests`,
  `GiniBankSDKExampleUITests/GiniCreditNoteScanFlagOnUITests` or
  `GiniBankSDKExampleUITests/GiniCreditNoteLandscapeDarkUITests`, then
  `GiniCreditNoteScanFlagOffUITests` runs two `test*` methods, the other
  two classes run one each, and the build status is not "unknown".

- **R2 (MUST, happy — PP-2712) [decided: real backend, Skonto scan].**
  Given the app launched with no mock-backend launch arguments, the real
  backend recognising `skonto_past.png` as a Skonto invoice, and the SDK
  "Credit note hint feature" switch turned OFF in Settings, when the user
  starts photo payment, `skonto_past.png` is injected into the camera,
  the capture button is tapped and "Process" is tapped on the review
  screen, then the Skonto screen appears (`skontoScreen.gotItButton`
  exists); and when "Got it" and then `skontoScreen.proceedButton` are
  tapped, then the Transfer Summary screen appears,
  `creditNoteWarningScreen.title` does not exist, and
  `extractionValue(named:)` is non-empty for `iban`, `paymentRecipient`
  and `amountToPay`.

- **R2a (SHOULD — PP-2712 reference field).** In R2's end state the
  reference row is also non-empty. The row name the real backend delivers
  for this fixture (`paymentReference` or `paymentPurpose`) is not
  verified — see Open questions.

- **R2b (MUST, happy — PP-2712, credit note scan) [added during build].**
  A regular invoice never triggers the warning, so R2 covers the camera
  path but not the flag. Given the SDK switch turned OFF and the real
  backend classifying the camera-injected `credit_note.png` as a credit
  note with `creditNoteHintEnabled` on, when the credit note is scanned
  and processed, then the Transfer Summary appears,
  `creditNoteWarningScreen.title` does not exist, and
  `extractionValue(named: "amountToPay")` is non-empty (the amount is not
  stripped).

- **R2c (MUST, control for R2b) [added during build].** R2b's "warning
  absent" also holds when the backend does not classify the camera frame
  as a credit note. Given the SDK switch left ON (default), when the same
  `credit_note.png` is scanned and processed, then the Credit Note Warning
  title and both buttons exist. A green R2b is only meaningful while R2c
  is green.

- **R3 (MUST, happy — PP-2696) [decided: one test, like Android].** Given
  the device appearance set to dark and the orientation set to landscape
  left, and the real backend classifying `credit_note.pdf` as a credit note
  with the backend flag `creditNoteHintEnabled` on, when the credit note is
  uploaded via Files and analysis finishes, then the Credit Note Warning
  title and both buttons exist; and when "Proceed anyway" is tapped, then
  the Transfer Summary appears and `extractionValue(named: "amountToPay")`
  is empty.

- **R4 (MUST, error — rotation refused).** Given R3's test, when
  `XCUIDevice.shared.orientation = .landscapeLeft` does not result in
  `XCUIDevice.shared.orientation.isLandscape == true`, then the test fails
  at that assertion with a message naming the orientation lock, before any
  upload step runs.

- **R5 (MUST, error — injection fails).** Given R2's test, when the
  BrowserStack injector's completion handler is not called within 30 s,
  then the test fails on the `wait(for:timeout:)` of the
  "camera injection complete" expectation — it does not continue to the
  capture button.

- **R6 (MUST, error — device state leak).** Given R3's test has run, when
  it ends by pass or by failure at any step, then `tearDownWithError`
  has set `XCUIDevice.shared.appearance = .light` and
  `XCUIDevice.shared.orientation = .portrait` before the next test's
  `setUpWithError` runs.

- **R7 (MUST, async).** Given either new test, when analysis is pending,
  then the test waits with the inherited `waitForAnalysisIfNeeded()` and
  `waitForExistence(timeout:)` calls only; neither new file contains
  `sleep(` or a bare `.exists` inside a positive assertion. (Negative
  checks follow the existing rule: anchor on the positive end screen
  first, then assert the warning's absence.)

- **R8 (MUST, entry — BrowserStack wiring) [decided: enable injection in
  the credit note build].** Given `Scripts/bs_run_credit_note.sh` run
  without `BS_TEST`, when it triggers the build, then the request's
  `only-testing` lists all eight credit note classes (the five existing
  plus the three new ones), and the request contains
  `"enableCameraImageInjection": "true"` and a `cameraInjectionMedia`
  array holding the uploaded URLs of `skonto_past.png` and
  `credit_note.png`. The `credit_note_<version>` scenario in
  `Scripts/bs_run_all.sh` lists the same eight classes and passes the
  same two injection fields.

- **R9 (MUST, entry — German) [decided: keep the `BS_LANGUAGE=de` run].**
  Given `BS_LANGUAGE=de ./bs_run_credit_note.sh`, when the build runs,
  then all four new tests pass with German device language. No German-only
  test class is added.

- **R10 (MUST — stays manual) [decided].** PP-2731, PP-2733, PP-3482 and
  PP-2734 get no automated test and no structural proxy test. The class
  doc comment of `GiniCreditNoteScreenUITests` states for each of the four
  why it is manual, using the reasons in "Not tested" below, and states
  that PP-2734 differs from Android.

- **R11 (SHOULD — evidence).** The new tests attach a `.keepAlways`
  screenshot at their decision points (`credit-note-warning-dark-landscape`;
  `credit-note-scan-flag-off-skonto`, `credit-note-scan-flag-off-summary`;
  `credit-note-scan-flag-off-credit-note-summary`;
  `credit-note-scan-flag-on-warning`), following
  `GiniCreditNoteDynamicTypeUITests`.

- **R12 (SHOULD — docs).** `Scripts/Browserstack_README.md`'s
  `bs_run_credit_note.sh` row lists all eight classes (it previously
  omitted `GiniCreditNoteMaxDynamicTypeUITests`) and adds the two
  camera-injected files to the media column; the header comment of
  `bs_run_credit_note.sh` lists the new tests and their media.

- **R13 (SHOULD — hand-off).** A Jira comment for PP-3878 containing the
  coverage map above and the "Not tested" list is drafted in the PR
  description. Posting it, and setting `ios-automated` /
  `ios-stays-manual` labels on the 18 Xray tests, is done by the user —
  not by `/gini-build`.

## Affected modules

No SPM package product changes. All changes are in the example project
`BankSDK/GiniBankSDKExample/GiniBankSDKExample.xcodeproj`:

- Test target `GiniBankSDKExampleUITests` — three new test files, one
  edited shared extension, one edited class doc comment, two new
  `TestFixtures.Camera` constants.
- `GiniBankSDKExampleUITests/Scripts/` — `bs_run_credit_note.sh`,
  `bs_run_all.sh`, `Browserstack_README.md`.

`GiniCaptureSDK` (owner of `CreditNoteWarningViewController`) and
`GiniBankSDK` are exercised but not modified. The example app target
`GiniBankSDKExample` is not modified; the new tests do not use
`UITestMockBackend`.

Deployment target is irrelevant to the change; the APIs used
(`XCUIDevice.appearance`) need iOS 15+, which is the example app's
baseline. BrowserStack devices are `iPhone 17-26` and `iPhone 16-18`
(`Scripts/bs_shared.sh`).

## Public API impact

None. No `public` or `open` declaration in any package is added, changed
or removed. The feature has no integrator-visible entry point; the
"entry points" are the two XCTest classes and the BrowserStack scripts.

## Technical conventions

1. **Language and access control.** Swift; test classes and helpers are
   `internal` (default), per-class helpers `private`. Doc comments use
   `/** … */` on declarations and `///` inside bodies, as in
   `CreditNote/GiniCreditNoteScreenUITests.swift`. File header copyright
   year 2026.
2. **UI.** No production UI is added or changed. Not applicable: design
   tokens, fonts, spacing, Liquid Glass.
3. **Architecture.** No coordinator, view model, delegate or view
   controller is added. The test-side pattern is the suite's own: page
   objects under `Screens/`, test classes subclassing
   `GiniBankSDKExampleUITests`, one class per launch-argument combination.
   Only mock-backend classes carry `MockBackend` in the name
   (`.claude/skills/gini-ui-automation/SKILL.md` › "Backend-flag test
   cases") — the new classes use the real backend, so none does. Tests go through page objects — no raw `app.buttons["…"]`
   in the new test methods.
4. **Wiring.** Launch arguments via `override var
   additionalLaunchArguments` — never a second `app.launch()` outside
   `relaunch()`. Async: XCTest expectations and `waitForExistence`, the
   style of the neighboring tests; no Swift concurrency in this target.
5. **Localization.** No `.strings` file gains entries. The new tests add
   no new localized lookups: they reuse `CreditNoteWarningScreen`,
   `CaptureScreen.captureButton`, `ReviewScreen.processButton`,
   `SkontoScreen.gotItButton`/`proceedButton`, which already switch on
   `en`/`de`.
6. **Quality gates.** UI tests are XCTest (`XCTestCase`) — Swift Testing
   does not apply to XCUITest. `make lint scheme=GiniBankSDK` must stay
   clean (it builds on `iPhone 15 Pro / iOS 17.2`; CI uses
   `iPhone 17 / iOS 26.2`), but it does not compile the UI test target:
   additionally build the `GiniBankSDKExample` scheme for testing (it
   contains the `GiniBankSDKExampleUITests` target; there is no scheme of
   that name)
   (`xcodebuild build-for-testing`) to prove the new files compile. A
   simulator test run proves nothing — the base class throws `XCTSkip`
   there. Multi-parameter formatting per
   `.claude/rules/mandatory-rules.md`. Each new Swift file needs four
   manual entries in
   `GiniBankSDKExample.xcodeproj/project.pbxproj` — `PBXBuildFile`,
   `PBXFileReference`, the `CreditNote` group's children, and the
   `GiniBankSDKExampleUITests` Sources build phase. The project has no
   synchronized folders; copy the shape of the four
   `GiniCreditNoteMockBackendFlagOnUITests.swift` entries.
7. **BrowserStack.** Never launch a `bs_run_*.sh` without the user asking.
   Build settings stay as they are (`timeout` 7200,
   `singleRunnerInvocation` "true"). `uploadMedia` stays at four files
   (cap is five); the injected image goes in `cameraInjectionMedia`, not
   `uploadMedia`.

## Design

### New: `CreditNote/GiniCreditNoteScanFlagOffUITests.swift` (R2, R2a, R5)

```swift
class GiniCreditNoteScanFlagOffUITests: GiniBankSDKExampleUITests {
    func testScannedSkontoInvoiceProcessedNormallyWhenSdkFlagOff() throws
}
```

No extra launch arguments — real backend, default configuration. Flow,
following the PP-2712 steps:

1. `disableCreditNoteSdkFlag()` — existing helper in
   `CreditNote/GiniBankSDKExampleUITests+CreditNote.swift`. The flag is ON
   by default (asserted by `testCreditNoteFlagIsEnabledByDefault`), which
   covers the "flag was ON" precondition.
2. Photo payment → `handleCameraPermission(answer: true)` →
   `skipOnboardingScreens()`.
3. Inject `skonto_past.png` with
   `InjectorFactory.createInstance().injectImage(imageName:)` and wait for
   its completion (30 s) — copied from
   `GiniCaptureFlowUITestsUsingBS.testPPCaptureFlow`
   (`GiniBankSDKExampleUITests/GiniCaptureFlowUITestsUsingBS.swift`),
   which needs `import BrowserStackTestHelper`.
4. `captureScreen.captureButton` → `reviewScreen.processButton` (wait for
   enabled) → `waitForAnalysisIfNeeded()`.
5. Assert `skontoScreen.gotItButton.waitForExistence`, attach the Skonto
   screenshot, tap it, tap `skontoScreen.proceedButton` — the sequence of
   `GiniSkontoScreenUITests.testSkontoFullFlowWithDiscountViaFiles`.
6. Pass the optional transaction docs alert and anchor on the Transfer
   Summary (`passTransactionDocsAlertAndAssertSummary()`, see below).
7. Assert `creditNoteWarningScreen.title` does not exist; assert `iban`,
   `paymentRecipient`, `amountToPay` non-empty via
   `transactionSummaryScreen.extractionValue(named:)`; reference per R2a.
8. Attach the summary screenshot (R11).

Do not reuse `assertProcessedLikeRegularInvoice()` here: it checks only
`amountToPay`. Leave that helper unchanged for the mock matrix classes.

The same Skonto document already reaches the Skonto screen through the
Files picker (`skonto_past.pdf`,
`testInvoiceFlowUnaffectedWhenHintFlagDisabled`) and the gallery
(`skonto_past.png`). (confidence: LOW — whether the real backend still
recognises the Skonto discount from the *camera-injected* PNG is
unverified; `GiniCaptureFlowUITestsUsingBS.swift` carries a note that one
injected image did not inject completely "looks like some dimention
issue". See Open questions.)

### As built: additions to the scan design (R2b, R2c)

- `GiniCreditNoteScanFlagOffUITests` has a second test,
  `testScannedCreditNoteProcessedNormallyWhenSdkFlagOff` (R2b).
- New `CreditNote/GiniCreditNoteScanFlagOnUITests.swift` with
  `testScannedCreditNoteShowsWarningWhenSdkFlagOn` (R2c).
- Steps 2–4 of the flow above live in the shared extension as
  `injectIntoCamera(imageName:)` and
  `scanDocumentWithCameraAndAwaitAnalysis(imageName:)`; the injector's
  response is asserted (`isSuccess`), not only its completion (R5).
- `attachScreenshot(named:)` moved from the two Dynamic Type classes into
  the shared extension; `passTransactionDocsAlertAndAssertSummary` gained
  an `alertTimeout` parameter (default 10 s, 5 s in the mock classes).
- `TestFixtures.Camera.skontoPast` and `TestFixtures.Camera.creditNote`.
- New fixture `TestSamples/TestSamplesForBS/skonto_past_camera.png`:
  `skonto_past.pdf` rendered onto a 3000 × 4000 px white canvas with
  margins on every side. The first BrowserStack runs injected the gallery
  image `skonto_past.png`; the camera capture cropped it (bottom and right
  edge), which cut off the IBAN and BIC, so the backend returned no IBAN
  and "MUSTER GMBH" (the addressee) as recipient. Rendering the page
  larger without margins did not help; the margins did.
  After review (PR #1345) the version with margins replaced the original
  `skonto_past.png`, which nothing else used, and `skonto_past_camera.png`
  was removed: `TestFixtures.Camera.skontoPast` is now `skonto_past.png`.

### New: `CreditNote/GiniCreditNoteLandscapeDarkUITests.swift` (R3, R4, R6)

```swift
class GiniCreditNoteLandscapeDarkUITests: GiniBankSDKExampleUITests {
    override func tearDownWithError() throws   // reset, then super
    func testCreditNoteWarningProceedAnywayInDarkLandscape()
}
```

Flow:

1. `XCUIDevice.shared.appearance = .dark` (`XCUIDevice.appearance`,
   iOS 15+, verified in the Xcode `XCUIAutomation` headers).
2. `XCUIDevice.shared.orientation = .landscapeLeft`, then assert
   `isLandscape` (R4) — same guard as
   `IngredientBrandFlowUITests.testBrandedElementsPersistAcrossOrientations`.
   The example app's `Info.plist` allows both landscape orientations.
3. `uploadDocumentViaFilesAndAwaitAnalysis(fileName:
   TestFixtures.Files.creditNote)`.
4. `creditNoteWarningScreen.waitForDialog(timeout: 15)`; attach the
   screenshot.
5. Tap `proceedAnywayButton`; pass the optional transaction docs alert;
   `transactionSummaryScreen.assertExtractionsAreDisplayed()`; assert
   `amountToPay` is empty.
6. `tearDownWithError`: set appearance `.light` and orientation
   `.portrait` first, then call `super.tearDownWithError()` (R6). Both
   are device-wide settings and would otherwise leak into every later
   test in the single-runner session.

Real backend, like the Android counterpart and like the other tests of
PP-2696 — same preconditions as `GiniCreditNoteScreenUITests` (fixture
classified as credit note, backend flag on for the test client).

Existence, not `isHittable`, is asserted for the buttons before the tap:
`InfoBottomSheetViewController` scrolls its content when it does not
fit, which is likely in landscape. (confidence: LOW — whether "Proceed
anyway" is on screen in landscape without scrolling on the two matrix
devices is unverified. If the tap fails, scroll the sheet's scroll view
to the button first. See Open questions.)

### Edited: `CreditNote/GiniBankSDKExampleUITests+CreditNote.swift`

Step 5 of the dark/landscape flow duplicates the private
`passTransactionDocsAlertAndAssertSummary()` in
`GiniCreditNoteScreenUITests`. Move that helper into the shared extension
(unchanged body) and use it from both classes. No other refactoring of
existing tests.

### Edited: `CreditNote/GiniCreditNoteScreenUITests.swift`

Class doc comment only (R10): replace the last paragraph with the
four manual cases and their reasons, and name the three new classes.

### Edited: scripts (R8, R12)

- `Scripts/bs_run_credit_note.sh`: add the two classes to
  `ONLY_TESTING`; `upload_media` `skonto_past.png`; add
  `enableCameraImageInjection` and `cameraInjectionMedia` to the build
  request — shape as in `Scripts/bs_run_cx_normal.sh`; update the header
  comment and the "Uploaded URLs" echo. The file is new to this script.
- `Scripts/bs_run_all.sh`: add the two classes to the
  `credit_note_${RELEASE_VERSION}` scenario and pass the injection fields
  as `trigger_scenario`'s fourth argument — shape as in the `cx_normal`
  scenario. `skonto_past.png` needs its own `upload_media` line in the
  script's upload block.
- `Scripts/Browserstack_README.md`: table row and fixture note.
- `Scripts/bs_shared.sh` **[added during build, reverted after review]**:
  the Swift Testing back-deployment libraries were bundled into the
  runner only when a binary in the runner linked them, because the local
  Xcode 26.2 shipped no `lib_TestingInterop.dylib` and the unconditional
  copy stopped the packaging step. Reverted after review (PR #1345): the
  failure came from an outdated local Xcode, not from the script. Xcode
  26.6 ships all five libraries, so the original unconditional copy
  works, and a shared script every BrowserStack runner depends on should
  not change to work around one local setup. `bs_shared.sh` is unchanged
  by this ticket.

(confidence: LOW — enabling camera injection on a build may affect the
existing gallery/Files credit note tests; the cx_normal build already
mixes injection with gallery and PDF tests, so no effect is expected.
See Open questions.)

## Test plan

The deliverable is itself tests; "proof" is a BrowserStack run on the
default device pair, which only the user triggers.

| Requirement | Proven by |
| --- | --- |
| R1 | BrowserStack build lists the three new classes (2 + 1 + 1 tests), status not "unknown" |
| R2, R2a, R5, R7 | `GiniCreditNoteScanFlagOffUITests/testScannedSkontoInvoiceProcessedNormallyWhenSdkFlagOff` passes on both devices |
| R2b | `GiniCreditNoteScanFlagOffUITests/testScannedCreditNoteProcessedNormallyWhenSdkFlagOff` passes on both devices |
| R2c | `GiniCreditNoteScanFlagOnUITests/testScannedCreditNoteShowsWarningWhenSdkFlagOn` passes on both devices |
| R3, R4, R7 | `GiniCreditNoteLandscapeDarkUITests/testCreditNoteWarningProceedAnywayInDarkLandscape` passes on both devices |
| R6 | In the same single-runner session, the credit note classes that run after `GiniCreditNoteLandscapeDarkUITests` pass and their teardown screenshots show light mode, portrait |
| R8 | Build request printed by `bs_run_credit_note.sh` contains eight classes and both injection fields; `bash -n` passes on the three edited scripts |
| R9 | A second run with `BS_LANGUAGE=de` passes all four new tests |
| R10 | Review of the doc comment in `GiniCreditNoteScreenUITests.swift` |

Test classes:

- `GiniCreditNoteScanFlagOffUITests` — **new**, XCTest/XCUITest,
  2 tests (Skonto invoice, credit note). The upload variants of the same
  case already exist in `GiniCreditNoteScreenUITests`.
- `GiniCreditNoteScanFlagOnUITests` — **new**, XCTest/XCUITest, 1 test.
  Separate class because it keeps the default flag state as the control.
- `GiniCreditNoteLandscapeDarkUITests` — **new**, XCTest/XCUITest,
  1 test. Separate class because it overrides `tearDownWithError` to
  reset device-wide state.
- `GiniCreditNoteScreenUITests` — **existing**, body unchanged except the
  helper moved to the shared extension; its 9 tests must still pass.

No unit tests are added: no new ViewModel, Service or production class
exists. Pre-push checks without BrowserStack: `build-for-testing` of the
UI test scheme, `make lint scheme=GiniBankSDK`, `bash -n` on the scripts.

### Not tested

Stays manual, with the reason to record (R10):

- **PP-2731, PP-2733 (VoiceOver, EN/DE)** — what VoiceOver announces and
  in which order can only be judged with the screen reader running;
  XCUITest cannot switch VoiceOver on, and BrowserStack does not offer it
  for XCUITest runs. Same conclusion as TalkBack on Android.
- **PP-3482 (VoiceOver focus trapped)** — same dependency on a running
  screen reader. XCUITest queries read the whole accessibility tree
  regardless of modal trapping, so an element query cannot show the trap.
- **PP-2734 (external keyboard)** — moving focus onto buttons with Tab
  requires Full Keyboard Access, a device setting XCUITest cannot enable
  on BrowserStack, and no hardware keyboard is attached. Android sends
  TAB/ENTER key events through Espresso; iOS has no equivalent that
  reaches the sheet's buttons. Decided without a device spike.
  (confidence: LOW — not probed on a device; accepted by decision, listed
  under Open questions for the record.)

Deliberately not automated in the automated cases:

- Light + landscape and dark + portrait for PP-2696, and every
  dark/landscape variant of PP-2711, PP-2729, PP-2730 — one combined
  dark + landscape test, as on Android.
- Visual correctness in dark mode and landscape (contrast, clipping) —
  the screenshot attachment is for a human to look at.
- "IBAN, Recipient and Reference are filled in correctly" — the credit
  note fixture has no validated extraction set; only the empty amount is
  asserted.
- PP-2712 with a Return Assistant invoice or other notification screens —
  the scan covers Skonto only. This goes further than Android, which
  scans a plain invoice against the mock backend.
- PP-2712's precondition "the banking app was used" with the flag ON
  before turning it off — the test starts from a clean state with the
  flag ON by default and does not run a first flow.
- That PP-2712's field values are *correct* — only non-empty is asserted.
- Button colours in PP-2696 ("blue", "white") — visual, screenshot only.
- Real camera optics — the image is injected.

## Out of scope

- Accessibility identifiers on `InfoBottomSheetViewController` /
  `CreditNoteWarningViewController` and migrating
  `CreditNoteWarningScreen` off localized strings **[decided]** — would
  change shipped `GiniCaptureSDK` code; follow-up.
- Any change under `CaptureSDK/`, `BankSDK/GiniBankSDK/`, or the
  `GiniBankSDKExample` app target.
- Dedicated German test classes; structural accessibility proxy tests
  (`performAccessibilityAudit`, modal-trap unit tests); a keyboard spike.
- The 30 unlabelled "Credit Note Feature Flag ON > …" Xray tests
  (PP-2692–PP-2708, PP-2714–PP-2726) and the ingredient-brand credit note
  tests — they are not among the 18 in-scope cases.
- Launching BrowserStack runs, posting Jira comments, editing Xray
  labels, pushing — user actions.
- Rewriting or de-duplicating existing credit note tests beyond moving
  the one helper.

## Open questions

All are LOW-confidence items that only a BrowserStack run can settle;
none blocks the build.

1. Does the real backend return the Skonto discount for the
   camera-injected `skonto_past.png`? If the Skonto screen does not
   appear, try `skonto_valid.png`, then a Return Assistant image
   (`return_asistant.png`); if no injected image yields a specific
   screen, stop and ask the user before falling back to a plain invoice.
2. Is "Proceed anyway" tappable in landscape without scrolling on
   `iPhone 17-26` and `iPhone 16-18`? If not, scroll the sheet first.
3. Does `enableCameraImageInjection` disturb the existing credit note
   tests in the same build? If it does, move
   `GiniCreditNoteScanFlagOffUITests` to its own injection-enabled
   build.
4. PP-2734 was kept manual without a device probe. Recorded so the
   iOS/Android difference is a known decision, not an oversight.
5. Which row name carries the reference for the Skonto fixture —
   `paymentReference` or `paymentPurpose`? Read it from the Transfer
   Summary on the first run, then assert it non-empty (R2a).

Answers given at build start (2026-11-23):

- Q2 — the dark + landscape test scrolls the sheet (bounded swipes) when
  "Proceed anyway" is not hittable, then taps.
- Q5 — R2a passes when `paymentReference` **or** `paymentPurpose` is
  non-empty; the demo app always renders both rows.
- Q1, Q3, Q4 — spec defaults kept; fallbacks only after a BrowserStack run.

## Implementation plan
- [x] 1. Move `passTransactionDocsAlertAndAssertSummary()` from `GiniCreditNoteScreenUITests` into `CreditNote/GiniBankSDKExampleUITests+CreditNote.swift` (prerequisite for R2, R3)
- [x] 2. Add `CreditNote/GiniCreditNoteScanFlagOffUITests.swift` + `TestFixtures.Camera.skontoPast` + four `project.pbxproj` entries (R1, R2, R2a, R5, R7, R11)
- [x] 3. Add `CreditNote/GiniCreditNoteLandscapeDarkUITests.swift` + four `project.pbxproj` entries (R1, R3, R4, R6, R7, R11)
- [x] 4. Rewrite the manual-cases paragraph of the `GiniCreditNoteScreenUITests` class doc comment (R10)
- [x] 5. Wire both classes and camera injection into `Scripts/bs_run_credit_note.sh` and the `credit_note_<version>` scenario of `Scripts/bs_run_all.sh` (R8, R9)
- [x] 6. Update `Scripts/Browserstack_README.md` row and fixture note (R12)
- [x] 7. Add the credit note scan test and the `GiniCreditNoteScanFlagOnUITests` control, with `credit_note.png` as second injected media (R2b, R2c, R8)
- [x] 8. Move the camera-scan journey and `attachScreenshot(named:)` into the shared extension
- [x] 9. Make the Swift Testing library bundling in `Scripts/bs_shared.sh` depend on what the runner links (Xcode 26.2) — reverted in step 12

- [x] 10. Replace the injected Skonto image with `skonto_past_camera.png` (page with margins) after the first runs lost the IBAN to cropping
- [x] 11. Fold `skonto_past_camera.png` into `skonto_past.png` (review feedback: no duplicate asset)
- [x] 12. Revert step 9 (review feedback: the packaging failure came from an outdated local Xcode; Xcode 26.6 works with the original script)

BrowserStack results (2026-12-04), 18 of 18 tests passed on `iPhone 17`
(iOS 26.6) and `iPhone 16` (iOS 18.6):

- English: build `50131f9a3521c57c64bb1d9c36d50ba308769283`
- German (`BS_LANGUAGE=de`): build `11fe444d6ca74397478537337f93fa56c39c3b33`

Open questions settled by the runs: 1 — the Skonto screen appears for the
camera-injected image, but the image needs margins or the capture crops
off the IBAN; 2 — "Proceed anyway" is reachable in landscape; 3 — camera
injection does not disturb the other credit note tests; 5 — the reference
arrives as `paymentPurpose`, `paymentReference` is empty.

Not yet done: commit; R13 hand-off (Jira comment, Xray labels).
