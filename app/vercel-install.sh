#!/usr/bin/env bash
set -euo pipefail

FLUTTER_VERSION="3.50.2"
FLUTTER_DIR="/tmp/flutter"

if [ ! -x "$FLUTTER_DIR/bin/flutter" ]; then
  curl -fsSL "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" -o /tmp/flutter-sdk.tar.xz
  tar -xJf /tmp/flutter-sdk.tar.xz -C /tmp
fi

# Vercel runs install commands as root; explicitly trust the downloaded SDK repo.
git config --global --add safe.directory "$FLUTTER_DIR"

"$FLUTTER_DIR/bin/flutter" config --enable-web
"$FLUTTER_DIR/bin/flutter" precache --web
"$FLUTTER_DIR/bin/flutter" pub get
