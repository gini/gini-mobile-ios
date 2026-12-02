#!/bin/bash
set -e

# ── Usage ─────────────────────────────────────────────────────────────────────
# ./bs_run_skonto_ra.sh
#
# Builds, uploads, and runs the Xray "Skonto + RA" cases (PP-2807 – PP-2815,
# ticket PP-3917) on BrowserStack:
#
#   GiniBankSDKExampleUITests/GiniSkontoReturnAssistantUITests
#     — real backend: PP-2807, 2808, 2809, 2814, 2815
#   GiniBankSDKExampleUITests/GiniSkontoReturnAssistantMockBackendUITests
#     — mock backend (`-UITestMockScenario skontoReturnAssistant*`): PP-2810 – 2813
#
# Fixtures uploaded to the device's Files.app "Custom_Files" folder; tests pick
# them by file name via `tapFileFromBestAvailableSource(fileName:)`:
#   1. ra_skonto_valid_2028.pdf  (real-backend tests — line items + valid Skonto)
#   2. test_image.pdf            (mock-backend tests — any PDF works)
#
# BrowserStack credentials can be overridden via environment variables:
#   export BS_USER="your_username"
#   export BS_KEY="your_access_key"
# Optional: BS_DEVICE runs on a single device instead of the default pair.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=bs_shared.sh
source "$SCRIPT_DIR/bs_shared.sh"

# Dedicated BS bucket, separate from the plain Skonto / RA runs. Version comes
# from SDK_VERSION set in bs_shared.sh.
BS_PROJECT="GiniBankSDK-iOS-SkontoRA-$SDK_VERSION"

# ── Media files ────────────────────────────────────────────────────────────────
RA_SKONTO_2028_FILE="$SAMPLES_DIR/ra_skonto_valid_2028.pdf"
TEST_IMAGE_PDF_FILE="$SAMPLES_DIR/test_image.pdf"

# ── Test suites ────────────────────────────────────────────────────────────────
ONLY_TESTING='[
  "GiniBankSDKExampleUITests/GiniSkontoReturnAssistantUITests",
  "GiniBankSDKExampleUITests/GiniSkontoReturnAssistantMockBackendUITests"
]'

# ── Build & package ────────────────────────────────────────────────────────────
bs_build

# ── Upload media ───────────────────────────────────────────────────────────────
echo "Uploading media files..."
upload_media RA_SKONTO_2028_URL "$RA_SKONTO_2028_FILE" "ra_skonto_valid_2028" "ra_skonto_valid_2028.pdf"
upload_media TEST_IMAGE_PDF_URL "$TEST_IMAGE_PDF_FILE" "test_image_pdf"       "test_image.pdf"

# ── Upload app & test suite ────────────────────────────────────────────────────
echo "Uploading app and test suite..."
bs_upload_app_and_suite

echo ""
echo "Uploaded URLs:"
echo "  app_url:                  $APP_URL"
echo "  test_suite_url:           $TEST_URL"
echo "  ra_skonto_valid_2028.pdf: $RA_SKONTO_2028_URL"
echo "  test_image.pdf:           $TEST_IMAGE_PDF_URL"

# ── Trigger test run ───────────────────────────────────────────────────────────
# Latest iPhone on each iOS major BS can run today (18 / 26); see
# bs_run_payment_hint.sh for why iOS 17 is excluded.
DEVICE_IPHONE_17_IOS_26="iPhone 17-26"
DEVICE_IPHONE_16_IOS_18="iPhone 16-18"
if [ -n "${BS_DEVICE:-}" ]; then
    DEVICES_JSON="[\"$BS_DEVICE\"]"
else
    DEVICES_JSON="[\"$DEVICE_IPHONE_17_IOS_26\", \"$DEVICE_IPHONE_16_IOS_18\"]"
fi

echo ""
echo "Triggering BrowserStack test run..."
# --fail-with-body: exit non-zero on HTTP 4xx/5xx (print body first).
BUILD_RESPONSE=$(curl --fail-with-body -sS -u "$BS_USER:$BS_KEY" \
  -X POST "https://api-cloud.browserstack.com/app-automate/xcuitest/v2/build" \
  -H "Content-Type: application/json" \
  -d "{
    \"devices\": $DEVICES_JSON,
    \"app\": \"$APP_URL\",
    \"testSuite\": \"$TEST_URL\",
    \"only-testing\": $ONLY_TESTING,
    \"project\": \"$BS_PROJECT\",
    \"buildName\": \"Skonto + RA PP-3917\",
    \"uploadMedia\": [\"$RA_SKONTO_2028_URL\", \"$TEST_IMAGE_PDF_URL\"],
    \"resignApp\": \"true\",
    \"singleRunnerInvocation\": \"true\"
  }")
echo "Build response: $BUILD_RESPONSE"

# ── Cleanup ────────────────────────────────────────────────────────────────────
bs_cleanup

echo ""
echo "Done! Check BrowserStack App Automate dashboard for results."
