#!/usr/bin/env python3
"""Eksport qilingan htdemucs.onnx ni asl PyTorch modeli bilan solishtirish.

Bir xil tasodifiy kirishda ikkala model chiqishi yaqin bo'lsa — eksport to'g'ri.

    /tmp/demucs_venv/bin/python tool/verify_demucs_onnx.py
"""
import os
import sys

import numpy as np
import onnxruntime as ort
import torch
from demucs.pretrained import get_model

sys.path.insert(0, os.path.dirname(__file__))
from export_demucs_onnx import _patch_demucs  # noqa: E402

ONNX = "assets/models/htdemucs.onnx"
SEG = 343980


def main():
    _patch_demucs()
    bag = get_model("htdemucs")
    bag.eval()
    model = bag.models[0] if hasattr(bag, "models") else bag
    model.eval()

    x = torch.randn(1, 2, SEG)
    with torch.no_grad():
        y_torch = model(x).numpy()

    sess = ort.InferenceSession(ONNX, providers=["CPUExecutionProvider"])
    y_onnx = sess.run(["stems"], {"mix": x.numpy()})[0]

    print("torch chiqish shakli:", y_torch.shape)
    print("onnx  chiqish shakli:", y_onnx.shape)
    diff = np.abs(y_torch - y_onnx)
    print(f"max abs farq : {diff.max():.6e}")
    print(f"mean abs farq: {diff.mean():.6e}")
    rel = diff.max() / (np.abs(y_torch).max() + 1e-9)
    print(f"nisbiy farq  : {rel:.6e}")
    if diff.max() < 1e-2:
        print("✅ Eksport to'g'ri (chiqishlar mos).")
    else:
        print("⚠️ Farq katta — eksportni tekshirish kerak.")


if __name__ == "__main__":
    main()
