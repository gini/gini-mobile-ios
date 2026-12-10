#!/bin/bash
set -e

# ── Usage ─────────────────────────────────────────────────────────────────────
# ./bs_run_fraud.sh
#
# Runs the fraud prevention warning scenarios on BrowserStack (PP-3969):
#
#   fraud_qr_iban_mismatch.pdf     — QR-code IBAN differs from the printed IBAN
#                                    (tests:
#                                     testFraudQRIBANMismatchWarningIsShownAndProceedOpensSelectionSheet,
#                                     testFraudQRIBANMismatchProceedWithQRSelection,
#                                     testFraudWarningCancelTransferDismissesFlow,
#                                     testFraudIBANSelectionContinueWithoutSelectionShowsValidation,
#                                     testFraudWarningNotShownWhenSdkFlagDisabled)
#   fraud_country_mismatch.pdf     — IBAN country differs from the sender's country
#                                    (test: testFraudCountryMismatchWarningIsShownAndProceedSkipsSelectionSheet)
#   fraud_combined_mismatch.pdf    — both signals present (combined variant)
#                                    (test: testFraudCombinedWarningIsShownAndProceedOpensSelectionSheet)
#
# Preconditions:
#   - The fraud PDFs in TestSamples/TestSamplesForBS/ must be documents the
#     backend classifies with QR_PRINTED_IBAN_MISMATCH / IBAN_COUNTRY_MISMATCH
#     fraud signals.
#   - The backend client-configuration flag fraudSignalsEnabled must be enabled
#     for the test client credentials. The flag-off negative test instead
#     toggles the integrator-facing GiniBankConfiguration.fraudWarningEnabled
#     via the example app's Settings, so no backend change is needed for it.
#
# BrowserStack credentials can be overridden via environment variables:
#   export BS_USER="your_username"
#   export BS_KEY="your_access_key"
#
# Optional: run the suite in German to cover the German Xray variant:
#   BS_LANGUAGE="de" ./bs_run_fraud.sh
#
# Optional smoke-run overrides:
#   BS_DEVICE — run on a single device instead of the default pair, e.g.
#     BS_DEVICE="iPhone 16-18" ./bs_run_fraud.sh
#   BS_TEST   — run a single test/class instead of the whole fraud suite, e.g.
#     BS_TEST="GiniBankSDKExampleUITests/GiniFraudWarningFlowUITests/testFraudWarningCancelTransferDismissesFlow" \
#       ./bs_run_fraud.sh

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=bs_shared.sh
source "$SCRIPT_DIR/bs_shared.sh"

# ── Media files ────────────────────────────────────────────────────────────────
FRAUD_QR_FILE="$SAMPLES_DIR/fraud_qr_iban_mismatch.pdf"       # → Custom_Files
FRAUD_COUNTRY_FILE="$SAMPLES_DIR/fraud_country_mismatch.pdf"  # → Custom_Files
FRAUD_COMBINED_FILE="$SAMPLES_DIR/fraud_combined_mismatch.pdf" # → Custom_Files

# ── Test suites ────────────────────────────────────────────────────────────────
# BS_TEST overrides the run with a single test/class ("Bundle/Class[/testMethod]").
# BrowserStack silently promotes method-level filters to class-level when
# `singleRunnerInvocation` is "true", so flip it off for method-level BS_TEST.
if [ -n "${BS_TEST:-}" ]; then
    ONLY_TESTING="[\"$BS_TEST\"]"
    if [[ "$BS_TEST" == */*/* ]]; then
        SINGLE_RUNNER="false"
    else
        SINGLE_RUNNER="true"
    fi
else
    ONLY_TESTING='[
  "GiniBankSDKExampleUITests/GiniFraudWarningFlowUITests"
]'
    SINGLE_RUNNER="true"
fi

# ── Optional device language ───────────────────────────────────────────────────
# When BS_LANGUAGE is set (e.g. "de"), the run covers that locale's Xray case.
LANGUAGE_FIELD=""
if [ -n "${BS_LANGUAGE:-}" ]; then
    LANGUAGE_FIELD="\"language\": \"$BS_LANGUAGE\","
fi

# ── Build & package ────────────────────────────────────────────────────────────
bs_build

# ── Upload media ───────────────────────────────────────────────────────────────
echo "Uploading media files..."
upload_media FRAUD_QR_URL       "$FRAUD_QR_FILE"       "FraudQRInvoice"       "fraud_qr_iban_mismatch.pdf (QR vs printed IBAN)"
upload_media FRAUD_COUNTRY_URL  "$FRAUD_COUNTRY_FILE"  "FraudCountryInvoice"  "fraud_country_mismatch.pdf (IBAN country mismatch)"
upload_media FRAUD_COMBINED_URL "$FRAUD_COMBINED_FILE" "FraudCombinedInvoice" "fraud_combined_mismatch.pdf (QR + country combined)"

# ── Upload app & test suite ────────────────────────────────────────────────────
echo "Uploading app and test suite..."
bs_upload_app_and_suite

echo ""
echo "Uploaded URLs:"
echo "  app_url:          $APP_URL"
echo "  test_suite_url:   $TEST_URL"
echo "  fraud QR:         $FRAUD_QR_URL"
echo "  fraud country:    $FRAUD_COUNTRY_URL"
echo "  fraud combined:   $FRAUD_COMBINED_URL"

# ── Trigger test run ───────────────────────────────────────────────────────────
echo ""
echo "Triggering BrowserStack test run..."
BUILD_RESPONSE=$(bs_curl -u "$BS_USER:$BS_KEY" \
  -X POST "https://api-cloud.browserstack.com/app-automate/xcuitest/v2/build" \
  -H "Content-Type: application/json" \
  -d "{
    \"devices\": $DEVICES_JSON,
    \"app\": \"$APP_URL\",
    \"testSuite\": \"$TEST_URL\",
    \"only-testing\": $ONLY_TESTING,
    \"project\": \"$BS_PROJECT\",
    \"buildName\": \"bs_run_fraud\",
    \"timeout\": 7200,
    \"singleRunnerInvocation\": \"$SINGLE_RUNNER\",
    $LANGUAGE_FIELD
    \"uploadMedia\": [\"$FRAUD_QR_URL\", \"$FRAUD_COUNTRY_URL\", \"$FRAUD_COMBINED_URL\"],
    \"resignApp\": \"true\"
  }")
echo "Build response: $BUILD_RESPONSE"

# ── Cleanup ────────────────────────────────────────────────────────────────────
bs_cleanup

echo ""
echo "Done! Check BrowserStack App Automate dashboard for results."
