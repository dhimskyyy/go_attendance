#!/bin/bash
# Run the app on a device. Pass a device id/name to target a specific device
# (e.g. a Wi-Fi paired iPhone): ./run-dev.sh "mhmmddhimas's iPhone"
# With no argument, flutter picks the default connected device.
set -e

DEVICE="$1"
ARGS=(
  --dart-define=SUPABASE_URL=https://edgwhcxvmgmuiinswfgt.supabase.co
  --dart-define=SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImVkZ3doY3h2bWdtdWlpbnN3Zmd0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODYxMDY5NDcsImV4cCI6MjEwMTY4Mjk0N30.BsqypqBGVpggXqNyZQ_it0g4o4eZmoLC6xbknulwmVU
  --dart-define=GOOGLE_MAPS_API_KEY=AIzaSyAeroz1ZyItCVEpgXcXNquxbJPschunmV0
)

if [ -n "$DEVICE" ]; then
  flutter run -d "$DEVICE" "${ARGS[@]}"
else
  flutter run "${ARGS[@]}"
fi