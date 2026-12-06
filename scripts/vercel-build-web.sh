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
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_VSBem9Z4tlz7A9V1fQXxsg_m27236PE
echo "[NEXORA] Flutter web build completed"
