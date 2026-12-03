#!/usr/bin/env bash
set -euo pipefail

# Vercel build helper for the Flutter web client.
FLUTTER_DIR="${HOME}/flutter"
if [ ! -x "${FLUTTER_DIR}/bin/flutter" ]; then
  git clone --depth 1 --branch stable https://github.com/flutter/flutter.git "${FLUTTER_DIR}"
fi
export PATH="${FLUTTER_DIR}/bin:${PATH}"
flutter config --enable-web
cd app
flutter create --platforms=web --project-name nexora .
flutter pub get
flutter build web --release \
  --dart-define=SUPABASE_URL=https://wjnhtxzdcsflbnvaihmt.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_VSBem9Z4tlz7A9V1fQXxsg_m27236PE
