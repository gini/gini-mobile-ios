#!/bin/bash
set -e

# ── Usage ─────────────────────────────────────────────────────────────────────
# ./bs_run_fraud_prevention.sh
#
# Runs the mock-backend fraud prevention test classes on BrowserStack (PP-3969).
# These tests activate `UITestMockBackend` via launch arguments, so the Gini
# API is not involved at all and the results are fully deterministic.
#
# Classes covered:
#   GiniFraudSignalsFlagMockBackendUITests — 6 tests
#     Negative paths: flag off, unknown signalCode, missing fraudSignals,
#     ordinary invoice, QR without printed IBAN, analysis error.
#
# The uploaded `test_image.pdf` is a stand-in that only satisfies the Files
# picker — the mock backend returns canned extractions regardless of what was
# "uploaded".
#
# BrowserStack credentials from the environment:
#   export BS_USER="your_username"
#   export BS_KEY="your_access_key"
#
# Optional:
#   BS_LANGUAGE="de" ./bs_run_fraud_prevention.sh   — run in German
#   BS_DEVICE="iPhone 16-18" ./bs_run_fraud_prevention.sh
#   BS_TEST="GiniBankSDKExampleUITests/GiniFraudSignalsFlagMockBackendUITests/testNoWarningWhenFraudSignalsFlagOff" \
#     ./bs_run_fraud_prevention.sh

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=bs_shared.sh
source "$SCRIPT_DIR/bs_shared.sh"

# ── Media files ────────────────────────────────────────────────────────────────
TEST_IMAGE_FILE="$SAMPLES_DIR/test_image.pdf"  # → Custom_Files (stand-in for Files picker)

# ── Test suites ────────────────────────────────────────────────────────────────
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
  "GiniBankSDKExampleUITests/GiniFraudSignalsFlagMockBackendUITests",
  "GiniBankSDKExampleUITests/GiniFraudWarningContentMockBackendUITests",
  "GiniBankSDKExampleUITests/GiniFraudWarningActionsMockBackendUITests",
  "GiniBankSDKExampleUITests/GiniIbanSelectionSheetMockBackendUITests",
  "GiniBankSDKExampleUITests/GiniFraudFeedbackMockBackendUITests",
  "GiniBankSDKExampleUITests/GiniFraudSkontoMockBackendUITests",
  "GiniBankSDKExampleUITests/GiniFraudWarningLandscapeMockBackendUITests"
]'
    SINGLE_RUNNER="true"
fi

# ── Optional device language ───────────────────────────────────────────────────
LANGUAGE_FIELD=""
if [ -n "${BS_LANGUAGE:-}" ]; then
    LANGUAGE_FIELD="\"language\": \"$BS_LANGUAGE\","
fi

# ── Build & package ────────────────────────────────────────────────────────────
bs_build

# ── Upload media ───────────────────────────────────────────────────────────────
echo "Uploading media files..."
upload_media TEST_IMAGE_URL "$TEST_IMAGE_FILE" "TestImagePDF" "test_image.pdf (mock-backend stand-in)"

# ── Upload app & test suite ────────────────────────────────────────────────────
echo "Uploading app and test suite..."
bs_upload_app_and_suite

echo ""
echo "Uploaded URLs:"
echo "  app_url:          $APP_URL"
echo "  test_suite_url:   $TEST_URL"
echo "  test_image:       $TEST_IMAGE_URL"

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
    \"buildName\": \"bs_run_fraud_prevention\",
    \"timeout\": 7200,
    \"singleRunnerInvocation\": \"$SINGLE_RUNNER\",
    $LANGUAGE_FIELD
    \"uploadMedia\": [\"$TEST_IMAGE_URL\"],
    \"resignApp\": \"true\"
  }")
echo "Build response: $BUILD_RESPONSE"

# ── Cleanup ────────────────────────────────────────────────────────────────────
bs_cleanup

echo ""
echo "Done! Check BrowserStack App Automate dashboard for results."
