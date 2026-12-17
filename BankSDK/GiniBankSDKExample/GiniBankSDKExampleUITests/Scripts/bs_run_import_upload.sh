#!/bin/bash
set -e

# ── Usage ─────────────────────────────────────────────────────────────────────
# ./bs_run_import_upload.sh
#
# Runs the Xray "Import, Upload and Open With" photo-format case on BrowserStack as
# ONE build — the whole GiniImportPhotoFormatsUITests class:
#
#   testGalleryUploadJPEGFormat — PP-2967 with a JPEG photo
#   testGalleryUploadPNGFormat  — PP-2967 with a PNG photo
#   testGalleryUploadGIFFormat  — PP-2967 with a GIF photo
#
# PP-2955 (single-page valid invoice upload) is covered by
# GiniSmokeUITests/testUploadPDFSEPAInvoiceShowsExtractions and runs in
# bs_run_smoke_journeys.sh.
#
# ⚠️ Upload order matters: the tests pick photos by gallery recency, so the media
# must be uploaded JPEG → PNG → GIF (GIF ends up most recent, offset 0). Keep this
# order in sync with GiniImportPhotoFormatsUITests.GalleryOffset.
#
# BrowserStack credentials can be overridden via environment variables:
#   export BS_USER="your_username"
#   export BS_KEY="your_access_key"
#
# Optional: BS_DEVICE (single device or comma-separated list), BS_LANGUAGE.
#
# Single-test mode: set BS_TEST to run exactly one test (or class) instead of the class:
#   BS_TEST="GiniBankSDKExampleUITests/GiniImportPhotoFormatsUITests/testGalleryUploadGIFFormat" ./bs_run_import_upload.sh
# ⚠️ BrowserStack matches only-testing METHOD entries by NAME PREFIX — the method
# name must be no other test's prefix. Single runner is disabled in this mode.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=bs_shared.sh
source "$SCRIPT_DIR/bs_shared.sh"

# ── Optional device language ───────────────────────────────────────────────────
LANGUAGE_FIELD=""
if [ -n "${BS_LANGUAGE:-}" ]; then
    LANGUAGE_FIELD="\"language\": \"$BS_LANGUAGE\","
fi

# ── Media files ────────────────────────────────────────────────────────────────
SEPA_JPEG_FILE="$SAMPLES_DIR/sepa_invoice.jpeg" # → Photos gallery, offset 2
SEPA_PNG_FILE="$SAMPLES_DIR/sepa_invoice.png"   # → Photos gallery, offset 1
SEPA_GIF_FILE="$SAMPLES_DIR/sepa_invoice.gif"   # → Photos gallery, offset 0 (most recent)

# ── Test selection ─────────────────────────────────────────────────────────────
ONLY_TESTING='["GiniBankSDKExampleUITests/GiniImportPhotoFormatsUITests"]'
SINGLE_RUNNER="true"
if [ -n "${BS_TEST:-}" ]; then
    ONLY_TESTING="[\"$BS_TEST\"]"
    ## Method-level entry possible in BS_TEST — keep the filter honored.
    SINGLE_RUNNER="false"
fi

# ── Build & package ────────────────────────────────────────────────────────────
bs_build

# ── Upload media (order = gallery order, see above) ────────────────────────────
echo "Uploading media files..."
upload_media SEPA_JPEG_URL "$SEPA_JPEG_FILE" "SepaInvoiceJPEG" "sepa_invoice.jpeg (Photos gallery)"
upload_media SEPA_PNG_URL  "$SEPA_PNG_FILE"  "SepaInvoicePNG"  "sepa_invoice.png (Photos gallery)"
upload_media SEPA_GIF_URL  "$SEPA_GIF_FILE"  "SepaInvoiceGIF"  "sepa_invoice.gif (Photos gallery)"

# ── Upload app & test suite ────────────────────────────────────────────────────
echo "Uploading app and test suite..."
bs_upload_app_and_suite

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
    \"buildName\": \"import_upload\",
    \"timeout\": 7200,
    \"singleRunnerInvocation\": \"$SINGLE_RUNNER\",
    $LANGUAGE_FIELD
    \"uploadMedia\": [\"$SEPA_JPEG_URL\", \"$SEPA_PNG_URL\", \"$SEPA_GIF_URL\"],
    \"resignApp\": \"true\"
  }")

## Log only the build id, or the API's short error message — never the raw response body.
BUILD_ID=$(echo "$BUILD_RESPONSE" | python3 -c "import sys,json; print(json.load(sys.stdin).get('build_id',''))" 2>/dev/null || true)
if [ -z "$BUILD_ID" ]; then
    BUILD_ERROR=$(echo "$BUILD_RESPONSE" | python3 -c "import sys,json; print(json.load(sys.stdin).get('message','unknown error'))" 2>/dev/null || echo "response is not JSON")
    echo "ERROR: build trigger failed: $BUILD_ERROR"
    exit 1
fi
echo "Build id: $BUILD_ID"
echo "  https://app-automate.browserstack.com/dashboard/v2/builds/$BUILD_ID"

# ── Cleanup ────────────────────────────────────────────────────────────────────
bs_cleanup

echo ""
echo "Done! Check the \"$BS_PROJECT\" project in the BrowserStack App Automate dashboard."
