#!/usr/bin/env bash
set -euo pipefail

/tmp/flutter/bin/flutter build web --release \
  --dart-define=SUPABASE_URL=https://wjnhtxzdcsflbnvaihmt.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_VSBem9Z4tlz7A9V1fQXxsg_m27236PE
