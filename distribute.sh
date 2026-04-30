#!/bin/bash
# Builds the app and distributes to testers via Firebase App Distribution
# Usage:
#   ./distribute.sh ios   "First beta - training plan + Garmin sync"
#   ./distribute.sh android "First beta - training plan + Garmin sync"
#
# Prerequisites:
#   npm install -g firebase-tools
#   firebase login
#   Set FIREBASE_IOS_APP_ID and FIREBASE_ANDROID_APP_ID in .env.firebase

set -e

PLATFORM=${1:-ios}
NOTES=${2:-"New build"}
APP_DIR="rowncrown_app"

# Load Firebase app IDs
if [ -f ".env.firebase" ]; then
  source .env.firebase
fi

echo ""
echo "═══════════════════════════════════════════"
echo "  Nemesis — Firebase App Distribution"
echo "  Platform : $PLATFORM"
echo "  Notes    : $NOTES"
echo "═══════════════════════════════════════════"
echo ""

cd "$APP_DIR"

if [ "$PLATFORM" = "ios" ]; then
  # ── iOS ──────────────────────────────────────────────────────────────────
  if [ -z "$FIREBASE_IOS_APP_ID" ]; then
    echo "❌  FIREBASE_IOS_APP_ID not set in .env.firebase"
    exit 1
  fi

  echo "▶  Building iOS release..."
  flutter build ipa \
    --release \
    --dart-define=USE_PRODUCTION=true \
    --export-options-plist=ios/ExportOptions.plist

  IPA_PATH=$(find build/ios/ipa -name "*.ipa" | head -1)
  echo "▶  Built: $IPA_PATH"

  echo "▶  Uploading to Firebase App Distribution..."
  firebase appdistribution:distribute "$IPA_PATH" \
    --app "$FIREBASE_IOS_APP_ID" \
    --release-notes "$NOTES" \
    --testers-file "../testers.txt"

elif [ "$PLATFORM" = "android" ]; then
  # ── Android ───────────────────────────────────────────────────────────────
  if [ -z "$FIREBASE_ANDROID_APP_ID" ]; then
    echo "❌  FIREBASE_ANDROID_APP_ID not set in .env.firebase"
    exit 1
  fi

  echo "▶  Building Android release (APK for direct install)..."
  flutter build apk \
    --release \
    --dart-define=USE_PRODUCTION=true

  APK_PATH="build/app/outputs/flutter-apk/app-release.apk"
  echo "▶  Built: $APK_PATH"

  echo "▶  Uploading to Firebase App Distribution..."
  firebase appdistribution:distribute "$APK_PATH" \
    --app "$FIREBASE_ANDROID_APP_ID" \
    --release-notes "$NOTES" \
    --testers-file "../testers.txt"

else
  echo "❌  Unknown platform: $PLATFORM (use 'ios' or 'android')"
  exit 1
fi

echo ""
echo "✅  Done! Testers will receive an email with the download link."
echo ""
