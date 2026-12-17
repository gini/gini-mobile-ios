# BrowserStack Scripts

Builds the `GiniBankSDKExample` app and test runner, uploads the relevant media files to BrowserStack, and triggers a focused test run.

The original monolithic script has been split into scenario-focused scripts that share a common helper library.

---

## Scripts overview

| Script | Tests | Media uploaded |
|---|---|---|
| `bs_run_cx_normal.sh` | `GiniCaptureFlowUITestsUsingBS`, `GiniCXFeatureFlagsUITests` | `Swift_AccNo_routing_DOLL.png`, `Photopayment_Invoice1.png`, `cx_invoice.png`, `cx_invoice.pdf` |
| `bs_run_cx_multipage.sh` | `GiniCXMultiPageUITests/testCXMultiPageInvoiceFlowTwoSeparatePNGPages` | `multi_page_invoice_CX_page1.png`, `multi_page_invoice_CX_page2.png` |
| `bs_run_cx_no_results.sh` | `GiniCXNoResultsUITests`, `GiniReturnAssistantScreenUITests/testReturnAssistantBS`, `GiniSkontoScreenUITests` | `no_results_invoice.pdf`, `skonto_past.pdf`, `return_asistant.pdf` |
| `bs_run_ra.sh` | `GiniReturnAssistantScreenUITests/testReturnAssistantBS` | `return_asistant.pdf` |
| `bs_run_skonto.sh` | `GiniSkontoScreenUITests` | `skonto_past.pdf`, `skonot_valid.pdf` |
| `bs_run_credit_note.sh` | `GiniCreditNoteScreenUITests`, `GiniCreditNoteDynamicTypeUITests`, `GiniCreditNoteMaxDynamicTypeUITests`, `GiniCreditNoteMockBackendFlagOnUITests`, `GiniCreditNoteMockBackendFlagOffUITests`, `GiniCreditNoteScanFlagOffUITests`, `GiniCreditNoteScanFlagOnUITests`, `GiniCreditNoteLandscapeDarkUITests` | `credit_note.pdf`, `credit_note.png`, `skonto_past.pdf`, `test_image.pdf`, `skonto_past.png`, `credit_note.png` (both camera injection) |
| `bs_run_payment_hint.sh` | `PaymentHintFlowUITests` — Due Date Hint + Schedule Payment bottom sheet | `invoice_no_due_date.pdf`, `invoice_future_due.pdf` |
| `bs_run_skonto_ra.sh` | Xray Skonto + RA cases: `GiniSkontoReturnAssistantUITests` (real backend), `GiniSkontoReturnAssistantMockBackendUITests` (mock backend, date edge cases) | `ra_skonto_valid_2028.pdf`, `test_image.pdf` |
| `bs_run_ingredient_brand.sh` | `IngredientBrandFlowUITests` — Analysis-screen Powered-by-Gini badge + branded loading indicator flag matrix (mock backend) | `test_image.pdf` |
| `bs_run_fraud.sh` | `GiniFraudWarningFlowUITests` — IBAN mismatch, country mismatch, combined warning; Cancel / Proceed anyway; IBAN selection sheet; flag-off regression | `fraud_qr_iban_mismatch.pdf`, `fraud_country_mismatch.pdf`, `fraud_combined_mismatch.pdf` |
| `bs_run_smoke_journeys.sh` | curated journey smoke methods: onboarding walk, `GiniSmokeUITests` (SEPA PDF/picture extractions, No-Results), RA full flow + edit name, Skonto flow + toggle | `sepa_invoice.pdf`, `sepa_invoice.png`, `no_results_invoice.pdf`, `return_asistant.pdf`, `skonto_past.pdf` |
| `bs_run_smoke_screens.sh` | per-screen smoke checks: `GiniMainScreenUITests`, `GiniErrorScreenUITests`, `GiniCaptureScreenUITests`, `GiniCameraAccessScreenUITests`, `GiniReviewScreenUITests` | `test_image.png`, `test_image.pdf` |
| `bs_run_onboarding.sh` | `GiniOnboardingScreenUITest` — the Xray "Onboarding Screens" folder (PP-3410…PP-3414): page walk, swipe back and forth, Skip on pages 1–3 | — (none) |
| `bs_run_all.sh` | every scenario above — builds/uploads once, triggers one build per scenario, named `<scenario>_<release>` (e.g. `smoke_journeys_4.5.0`, version taken from `BS_PROJECT`) | all media files |
| `bs_shared.sh` | — shared library, sourced by all `bs_run_*.sh` scripts | — |

> ⚠️ `bs_run_cx_no_results.sh` and `bs_run_skonto.sh` require `GiniCXNoResultsUITests` and `GiniSkontoScreenUITests` to be updated to use `tapFileWithNameFromBSCustomFiles()` instead of `tapFileWithName()` before they will pass on BrowserStack.

---

## Credentials

All scripts read credentials from environment variables with a fallback placeholder:

```bash
BS_USER="${BS_USER:-<your_browserstack_user_name>}"
BS_KEY="${BS_KEY:-<your_browserstack_access_key>}"
```

Set them in your shell session to avoid editing each script:

```bash
export BS_USER="your_username"
export BS_KEY="your_access_key"
```

Or pass them inline per run:

```bash
BS_USER="your_username" BS_KEY="your_access_key" ./bs_run_cx_normal.sh
```

---

## Usage

Run from the `Scripts/` directory:

```bash
# CX results — camera inject, gallery, PDF, feature flags
./bs_run_cx_normal.sh

# CX multi-page — two PNGs from Photos gallery
./bs_run_cx_multipage.sh

# CX no-results + Skonto (past) + Return Assistant
./bs_run_cx_no_results.sh

# Return Assistant only
./bs_run_ra.sh

# Skonto only (past + valid invoices)
./bs_run_skonto.sh

# Credit Note Warning — English run; add BS_LANGUAGE="de" for the German case
./bs_run_credit_note.sh

# Payment-Hint bottom sheet — Due Date Hint + Schedule Payment
./bs_run_payment_hint.sh

# Ingredient Brand — Powered-by-Gini badge + branded loading indicator (mock backend)
./bs_run_ingredient_brand.sh

# Onboarding — Xray "Onboarding Screens" folder; add BS_LANGUAGE="de" for the German titles
./bs_run_onboarding.sh

# Fraud prevention warnings — IBAN mismatch, country mismatch, combined; Cancel / Proceed
./bs_run_fraud.sh
```

> ⚠️ `bs_run_credit_note.sh` needs `credit_note.pdf` and `credit_note.png` in
> `TestSamples/TestSamplesForBS/` — documents the Gini backend classifies as
> `businessDocType == "creditnote"`. The backend client-configuration flag
> `creditNoteHintEnabled` must also be enabled for the test client.
> `GiniCreditNoteScanFlagOffUITests` additionally injects `skonto_past.png` and
> `credit_note.png` into the camera (`cameraInjectionMedia`, not `uploadMedia`):
> the backend must recognise the Skonto discount on the first and classify the
> scanned second one as a credit note. `GiniCreditNoteScanFlagOnUITests` scans
> the same credit note with the flag ON as the control for that precondition.
> `skonto_past.png` is `skonto_past.pdf` on a white canvas with margins; the
> margins are required, because an image that fills the frame is cropped by the
> camera capture, which cuts off the IBAN at the bottom of the page.

> ⚠️ `bs_run_fraud.sh` needs `fraud_qr_iban_mismatch.pdf`, `fraud_country_mismatch.pdf`,
> and `fraud_combined_mismatch.pdf` in `TestSamples/TestSamplesForBS/` —
> documents the Gini backend tags with `QR_PRINTED_IBAN_MISMATCH` and
> `IBAN_COUNTRY_MISMATCH` fraud signals. The backend client-configuration
> flag `fraudSignalsEnabled` must also be enabled for the test client.
> The flag-off negative test toggles the integrator-facing
> `GiniBankConfiguration.fraudWarningEnabled` via the example app's Settings
> and needs no backend change.

---

## What each run does

Every `bs_run_*.sh` script follows the same steps:

| Step | Description |
|---|---|
| 1 | Builds `GiniBankSDKExample` for testing using `xcodebuild build-for-testing` |
| 2 | Packages the app as an `.ipa` |
| 3 | Zips the UI test runner |
| 4 | Uploads scenario-specific media files to BrowserStack |
| 5 | Uploads the `.ipa` and test runner zip |
| 6 | Triggers the test run on `iPhone 17-26` and `iPhone 16-18` |
| 7 | Removes local `.ipa` and `.zip` artifacts |

Results appear in the **BrowserStack App Automate dashboard**.

---

## Execution strategy & scaling

Our account has **2 parallel-test licenses** (override per run with `BS_PARALLELS` when the plan changes), and every run covers the **standard 2-device pair** (`DEVICE_1`/`DEVICE_2` in `bs_shared.sh`). Every *session* consumes one license: an unsharded build uses one session **per device**, so each build takes exactly the full 2-license budget → **builds run strictly one at a time**.

Three BrowserStack facts drive the strategy:

1. **Queued jobs are canceled after 15 minutes of waiting.** Our scenario builds run 10–40 minutes, so any build waiting in the queue behind them dies. Never fire more sessions than licenses — `bs_run_all.sh` enforces this by polling its own builds and waiting for free licenses before each trigger (license-aware pacing).
2. **`singleRunnerInvocation: "true"`** (set in every script) runs all tests of a session in one runner process instead of one per test — saves ~30–60 s per test. Trade-off: the retry-failed-tests API doesn't work in this mode.
3. **Sharding gives no speedup on the current plan.** With 2 licenses and mandatory 2-device coverage there is no headroom: `deviceSelection: "any"` runs each shard on one random device (coverage lost), `"all"` needs shards × 2 licenses (overflow queues and dies). Sharding becomes useful once **licenses ≥ shards × devices** — i.e. a plan upgrade to 4+ parallels unlocks 2-way sharding. `trigger_scenario` in `bs_run_all.sh` already supports it (pass `"-"` as the test filter, a `shards` block as the 4th argument, shard count as the 5th). Pass `"-"` as the 3rd argument (media) to leave out `uploadMedia` for a scenario that needs no files, as `onboarding_<v>` does.

### Scaling as the suite grows

| Lever | When | How |
|---|---|---|
| Raise `BS_PARALLELS` | Plan upgraded | `BS_PARALLELS=4 ./bs_run_all.sh` — pacing adapts; two builds then run side by side |
| Shard heavy scenarios | Plan ≥ shards × 2 devices (e.g. 4 parallels) | Convert the `trigger_scenario` call to a `shards` block with `deviceSelection: "all"` for full device coverage |
| Split a scenario | `uploadMedia` would exceed 5 files | Two builds, each with its own media |

Rule of thumb: keep each build under ~30 minutes; with sequential builds the full sweep is the sum of all builds, so the cheapest speedup is trimming slow tests, the structural one is more licenses.

---

## Media file routing on BrowserStack

| File type | Destination on device |
|---|---|
| `.png` / `.jpg` | Photos library (gallery) |
| `.pdf` | Files app → BrowserStack Custom_Files folder |

This determines which helper the test uses to access the file:
- **Gallery**: `uploadLatestPhotoFromGallery(offset:)` — picks by recency (`offset: 0` = most recent, `offset: 1` = second-to-last)
- **Custom_Files**: `tapFileWithNameFromBSCustomFiles(fileName:)` — picks by filename

---

## bs_run_cx_multipage.sh — upload order

Upload order matters because `uploadLatestPhotoFromGallery()` picks by recency:

| Upload order | File | Gallery position | Picked by |
|---|---|---|---|
| 1st | `multi_page_invoice_CX_page1.png` | Second-to-last | `uploadLatestPhotoFromGallery(offset: 1)` |
| 2nd | `multi_page_invoice_CX_page2.png` | Last (most recent) | `uploadLatestPhotoFromGallery(offset: 0)` |

---

## bs_run_payment_hint.sh — fixtures and device matrix

Fixtures are uploaded as PDFs so BrowserStack surfaces them in Files.app "Custom_Files";
`PaymentHintFlowUITests` selects each by exact filename via
`MainScreen.tapFileFromBestAvailableSource(fileName:)` — no gallery-offset semantics.

| File | Used by |
|---|---|
| `invoice_no_due_date.pdf` | R6 only (`testNoSheetWhenPaymentDueDateExtractionEmpty`) |
| `invoice_future_due.pdf`  | R1–R5, R7–R13 |

Both PDFs are wrapped from the Android JPEG sources
(`gini-mobile-android@release/bank-sdk-4.5:bank-sdk/example-app/src/androidTest/assets/`);
the Gini API extraction is unchanged:
- `invoice_future_due.pdf` extracts `paymentDueDate = 2028-09-01`, `paymentState = ToBePaid`.
- `invoice_no_due_date.pdf` extracts no `paymentDueDate`.

Regenerate before mid-2028 by pulling the current generator scripts from the Android repo and
re-wrapping with `sips -s format pdf <in.jpeg> --out <out.pdf>`, then update `FIXTURE_DUE_DATE`
in `PaymentHintFlowUITests.swift`.

The script targets **two devices** (latest iPhone on each iOS major we can run on BS today):
`iPhone 17-26` and `iPhone 16-18`. Both run in parallel under the BS 2-slot cap.
`singleRunnerInvocation: "true"` keeps the per-test setup overhead paid once.

iOS 17 was evaluated (`iPhone 15-17`) and excluded — an XCUITest runner built with Xcode 26
references `_OBJC_CLASS_$_XCTCommandLineToolHelper`, which iOS 17.x devices' XCTest doesn't
export, so the runner crashes at launch before any test executes. Re-add once we can build
with an SDK compatible with iOS 17's XCTest.

---

## `only-testing` format

`only-testing` tells BrowserStack which tests to run inside the uploaded suite. Without it BrowserStack runs the entire bundle.

Format: `TestBundleName/TestClassName` or `TestBundleName/TestClassName/testMethodName`

| Value | What runs |
|---|---|
| `GiniBankSDKExampleUITests/GiniCaptureFlowUITestsUsingBS` | All tests in the class |
| `GiniBankSDKExampleUITests/GiniCaptureFlowUITestsUsingBS/testCXCaptureFlow` | Only `testCXCaptureFlow` |
| `GiniBankSDKExampleUITests/GiniCXMultiPageUITests/testCXMultiPageInvoiceFlowTwoSeparatePNGPages` | Only the two-PNG multipage test |

---

## Manual debug steps

Useful for re-triggering a test run without rebuilding. Set credentials first:

```bash
export BS_USER="your_username"
export BS_KEY="your_access_key"
```

### Upload a media file

```bash
curl -u "$BS_USER:$BS_KEY" \
  -X POST "https://api-cloud.browserstack.com/app-automate/upload-media" \
  -F "file=@/path/to/file.png" \
  -F "custom_id=MyCustomId"
```

Copy the `media_url` from the response.

### Upload app IPA

```bash
curl -u "$BS_USER:$BS_KEY" \
  -X POST "https://api-cloud.browserstack.com/app-automate/xcuitest/v2/app" \
  -F "file=@/path/to/GiniBankSDKExample.ipa"
```

Copy the `app_url` from the response.

### Upload test suite

```bash
curl -u "$BS_USER:$BS_KEY" \
  -X POST "https://api-cloud.browserstack.com/app-automate/xcuitest/v2/test-suite" \
  -F "file=@/path/to/GiniBankSDKExampleUITests.zip"
```

Copy the `test_suite_url` from the response.

### Trigger test run

```bash
curl -u "$BS_USER:$BS_KEY" \
  -X POST "https://api-cloud.browserstack.com/app-automate/xcuitest/v2/build" \
  -H "Content-Type: application/json" \
  -d '{
    "devices": ["iPhone 17-26", "iPhone 16-18"],
    "app": "APP_URL",
    "testSuite": "TEST_SUITE_URL",
    "only-testing": ["GiniBankSDKExampleUITests/GiniCaptureFlowUITestsUsingBS"],
    "uploadMedia": ["MEDIA_URL"],
    "resignApp": "true"
  }'
```

For camera injection tests add:
```json
"enableCameraImageInjection": "true",
"cameraInjectionMedia": ["INJECTION_MEDIA_URL"]
```
