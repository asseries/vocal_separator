#!/usr/bin/env bash
# ACE-Step 1.5 REST API server'ni ishga tushiradi (http://localhost:8001).
# Oldin bir marta: bash tool/setup_acestep.sh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="$ROOT_DIR/tool/acestep"

if [ ! -d "$DEST" ]; then
  echo "ACE-Step topilmadi. Avval ishga tushiring: bash tool/setup_acestep.sh" >&2
  exit 1
fi

export PATH="$HOME/.local/bin:$PATH"
cd "$DEST"
echo "ACE-Step API server: http://localhost:8001 (health: /health)"
uv run acestep-api
