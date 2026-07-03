# Modellar (assets/models)

Bu papkaga ajratish modellari joylanadi. Ilovada uchta engine bor:

| Engine | Model fayli | Holat |
|--------|-------------|-------|
| **Tez (DSP)** | — | Modelsiz, har doim ishlaydi |
| **MDX-Net** | `mdx.onnx` (~64MB) | `bash tool/download_mdx.sh` bilan yuklanadi |
| **Demucs** | `htdemucs.onnx` (~80–300MB) | `tool/export_demucs_onnx.py` bilan yaratiladi |

`.onnx` fayllar katta bo'lgani uchun **git'ga qo'shilmaydi**. JSON
konfiguratsiyalari (`mdx.json`, `htdemucs.json`) repo'da bor.

## MDX-Net (tavsiya etilgan AI model)

```bash
bash tool/download_mdx.sh
```

Model: UVR-MDX-NET-Inst_HQ_3 (TRvlvr/model_repo). Parametrlar `mdx.json` da,
UVR ning rasmiy `model_data.json` (hash `55657dd…`) dan olingan.

## Demucs

## Modelni tayyorlash

```bash
pip install demucs torch onnx
python tool/export_demucs_onnx.py --out assets/models/htdemucs.onnx
```

Skript chiqargan **segment uzunligini** (`segmentSamples`) `htdemucs.json`
dagi qiymat bilan solishtiring va kerak bo'lsa yangilang.

`htdemucs.onnx` joylanmaguncha ilova "Model fayli topilmadi" xatosini ko'rsatadi
— qolgan hamma narsa (pleyer, faderlar, saqlash) tayyor stemlar bilan ishlaydi.
