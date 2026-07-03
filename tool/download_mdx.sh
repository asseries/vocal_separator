#!/usr/bin/env bash
# MDX-Net (UVR) modelini yuklab, assets/models/mdx.onnx ga joylaydi.
#
# Model katta (~64MB) bo'lgani uchun git'ga kiritilmaydi. Loyihani klonlagandan
# keyin shu skriptni bir marta ishga tushiring.
#
# Foydalanish:  bash tool/download_mdx.sh
set -euo pipefail

DEST="assets/models/mdx.onnx"
URL="https://github.com/TRvlvr/model_repo/releases/download/all_public_uvr_models/UVR-MDX-NET-Inst_HQ_3.onnx"

mkdir -p assets/models
echo "Yuklanmoqda: UVR-MDX-NET-Inst_HQ_3.onnx (~64MB)..."
curl -L --fail --progress-bar "$URL" -o "$DEST"

SIZE=$(wc -c < "$DEST")
echo "Tayyor: $DEST ($SIZE bayt)"
echo "Parametrlar assets/models/mdx.json da (n_fft=6144, dim_f=3072, dim_t=256)."
