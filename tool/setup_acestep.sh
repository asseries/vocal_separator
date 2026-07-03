#!/usr/bin/env bash
# ACE-Step 1.5 (vocal-to-BGM / instrumental generatsiya) muhitini o'rnatadi.
#
# Katta bo'lgani uchun (repo + model checkpoint'lar, GB'larcha) tool/acestep/
# git'ga kiritilmaydi. Loyihani klonlagandan keyin shu skriptni bir marta
# ishga tushiring.
#
# Foydalanish:  bash tool/setup_acestep.sh [base|xl]
#   base (standart) - 2B model, ~8-16GB unified memory/VRAM
#   xl              - 4B model, kamida 12GB VRAM/unified memory tavsiya etiladi
set -euo pipefail

MODEL_SIZE="${1:-base}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="$ROOT_DIR/tool/acestep"

if ! command -v uv >/dev/null 2>&1; then
  echo "uv topilmadi, o'rnatilmoqda..."
  curl -LsSf https://astral.sh/uv/install.sh | sh
  export PATH="$HOME/.local/bin:$PATH"
fi

if [ -d "$DEST/.git" ]; then
  echo "ACE-Step allaqachon mavjud, yangilanmoqda: $DEST"
  git -C "$DEST" pull --ff-only
else
  echo "ACE-Step 1.5 klonlanmoqda: $DEST"
  git clone https://github.com/ace-step/ACE-Step-1.5.git "$DEST"
fi

cd "$DEST"
echo "Bog'liqliklar o'rnatilmoqda (uv sync)..."
uv sync

CONFIG_PATH="acestep-v15-turbo"
LM_MODEL_PATH="acestep-5Hz-lm-0.6B"
if [ "$MODEL_SIZE" = "xl" ]; then
  CONFIG_PATH="acestep-v15-xl-turbo"
  LM_MODEL_PATH="acestep-5Hz-lm-1.7B"
fi

cat > .env <<EOF
ACESTEP_INIT_LLM=auto
ACESTEP_CONFIG_PATH=${CONFIG_PATH}
ACESTEP_LM_MODEL_PATH=${LM_MODEL_PATH}
ACESTEP_LM_BACKEND=mlx
ACESTEP_DOWNLOAD_SOURCE=auto
PORT=8001
LANGUAGE=en
EOF

echo "Model checkpoint yuklanmoqda (${MODEL_SIZE}: ${CONFIG_PATH} + ${LM_MODEL_PATH})..."
uv run acestep-download --model "$CONFIG_PATH"
uv run acestep-download --model "$LM_MODEL_PATH"

echo ""
echo "Tayyor. Server'ni ishga tushirish uchun: bash tool/run_acestep_server.sh"
