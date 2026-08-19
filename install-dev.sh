#!/bin/bash
# Build & install a RELEASE build so the app can be launched from the home
# screen without a cable or Flutter tooling running (iOS 14+ blocks launching
# debug builds from the home screen). Pass a device id/name to target a
# specific Wi-Fi paired device: ./install-dev.sh "mhmmddhimas's iPhone"
set -e

DEVICE="$1"
ARGS=(
  --release
  --dart-define=SUPABASE_URL=https://edgwhcxvmgmuiinswfgt.supabase.co
  --dart-define=SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImVkZ3doY3h2bWdtdWlpbnN3Zmd0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODYxMDY5NDcsImV4cCI6MjEwMTY4Mjk0N30.BsqypqBGVpggXqNyZQ_it0g4o4eZmoLC6xbknulwmVU
  --dart-define=GOOGLE_MAPS_API_KEY=AIzaSyAeroz1ZyItCVEpgXcXNquxbJPschunmV0
)

flutter build ios "${ARGS[@]}"

if [ -n "$DEVICE" ]; then
  flutter install -d "$DEVICE"
else
  flutter install
fi