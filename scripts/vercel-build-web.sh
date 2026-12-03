#!/usr/bin/env bash
set -euo pipefail

# Vercel build helper for the Flutter web client.
export CI=true
FLUTTER_DIR="${HOME}/flutter"
if [ ! -x "${FLUTTER_DIR}/bin/flutter" ]; then
  echo "[NEXORA] Installing Flutter stable SDK"
  git clone --depth 1 --branch stable https://github.com/flutter/flutter.git "${FLUTTER_DIR}"
fi
export PATH="${FLUTTER_DIR}/bin:${PATH}"
echo "[NEXORA] Enabling Flutter web"
flutter config --enable-web
cd app
echo "[NEXORA] Generating web platform files"
flutter create --platforms=web --project-name nexora . --no-pub
echo "[NEXORA] Resolving Flutter dependencies"
flutter pub get
echo "[NEXORA] Building optimized web release"
flutter build web --release \
  --dart-define=SUPABASE_URL=https://wjnhtxzdcsflbnvaihmt.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Indqbmh0eHpkY3NmbGJudmFpaG10Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYzMTQ0NDEsImV4cCI6MjExMTg5MDQ0MX0.Km8E0VBEru3p35_AV_LRRAJr1hw8W7sPnCcRnVrY6YU
echo "[NEXORA] Flutter web build completed"
