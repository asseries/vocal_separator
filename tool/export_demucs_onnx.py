#!/usr/bin/env python3
"""Demucs v4 (htdemucs) -> ONNX eksport.

Foydalanish:
    pip install demucs torch onnx
    python tool/export_demucs_onnx.py --out assets/models/htdemucs.onnx

Bu skript modelni QAT'IY segment uzunligi bilan trace qiladi:
    kirish:  [1, 2, SEGMENT]   (stereo, 44100 Hz)
    chiqish: [1, 4, 2, SEGMENT] (drums, bass, other, vocals)

MUHIM (halol ogohlantirish):
    htdemucs ichida torch.stft / torch.istft bor. ONNX eksporti uchun
    opset >= 17 kerak (STFT op). ISTFT eksporti barcha torch versiyalarida
    barqaror emas. Agar eksport STFT/ISTFT da xato bersa:
      - torch >= 2.1 va onnx >= 1.15 ishlating, yoki
      - onnxruntime-extensions (STFT/ISTFT custom op) dan foydalaning, yoki
      - https://github.com/sevagh/demucs.onnx loyihasidagi tayyor
        ONNX modelini oling.
"""
import argparse
import math

import torch
import torch.nn.functional as F
from demucs.pretrained import get_model


def _pad1d(x, paddings, mode="constant", value=0.0):
    """demucs.pad1d ning assert'siz nusxasi (mantiq bir xil).

    Asl pad1d ichidagi data-dependent assert'lar torch.export (dynamo) ni
    buzadi; ular shunchaki sanity-check, shuning uchun olib tashlaymiz."""
    length = x.shape[-1]
    padding_left, padding_right = paddings
    if mode == "reflect":
        max_pad = max(padding_left, padding_right)
        if length <= max_pad:
            extra_pad = max_pad - length + 1
            extra_pad_right = min(padding_right, extra_pad)
            extra_pad_left = extra_pad - extra_pad_right
            paddings = (padding_left - extra_pad_left,
                        padding_right - extra_pad_right)
            x = F.pad(x, (extra_pad_left, extra_pad_right))
    return F.pad(x, paddings, mode, value)


def _cpad(z, pad):
    """Kompleks tenzorni real ko'rinishda pad qilish (ONNX kompleks pad'ni
    qo'llamaydi). [pad] xuddi F.pad(z, pad) kabi z o'lchamlariga qo'llanadi."""
    r = torch.view_as_real(z)  # [..., 2]
    r = F.pad(r, (0, 0) + tuple(pad))  # oxirgi (re/im) o'lchamini tegmaymiz
    return torch.view_as_complex(r.contiguous())


def _matmul_istft(z, hop, length=None):
    """torch.istft(normalized=True, center=True, hann(n_fft)) ekvivalenti —
    matmul (irfft) + pad/sum (overlap-add) bilan. ONNX'ga toza chiqadi (DFT
    operatori yo'q). torch.istft bilan ~5e-4 aniqlikda mos (tool/_istft_check.py)."""
    b, fbins, t = z.shape
    n_fft = 2 * fbins - 2
    zr, zi = z.real, z.imag
    dt, dev = zr.dtype, zr.device

    n = torch.arange(n_fft, dtype=dt, device=dev).unsqueeze(1)  # [N,1]
    k = torch.arange(fbins, dtype=dt, device=dev).unsqueeze(0)  # [1,F]
    ang = (2 * math.pi / n_fft) * (n * k)
    ck = torch.full((1, fbins), 2.0, dtype=dt, device=dev)
    ck[0, 0] = 1.0
    if n_fft % 2 == 0:
        ck[0, fbins - 1] = 1.0
    mc = (ck / n_fft) * torch.cos(ang)   # irfft real qism
    ms = -(ck / n_fft) * torch.sin(ang)  # irfft imag qism

    frames = torch.matmul(mc, zr) + torch.matmul(ms, zi)  # [B,N,T]
    w = torch.hann_window(n_fft, dtype=dt, device=dev)
    frames = frames * w.view(1, n_fft, 1)

    # overlap-add (pad+sum). Demucs'da n_fft % hop == 0.
    r = n_fft // hop
    p = t + r - 1
    fb = frames.reshape(b, r, hop, t)
    w2b = (w * w).reshape(1, r, hop, 1).expand(1, r, hop, t)
    ysum = torch.zeros(b, hop, p, dtype=dt, device=dev)
    esum = torch.zeros(1, hop, p, dtype=dt, device=dev)
    for rr in range(r):
        ysum = ysum + F.pad(fb[:, rr], (rr, r - 1 - rr))
        esum = esum + F.pad(w2b[:, rr], (rr, r - 1 - rr))
    y = (ysum / esum.clamp_min(1e-8)).permute(0, 2, 1).reshape(b, p * hop)
    y = y * math.sqrt(n_fft)  # normalized=True

    trim = n_fft // 2
    y = y[:, trim:]
    if length is not None:
        y = y[:, :length]
    return y


def _ispectro(z, hop_length=None, length=None, pad=0):
    """demucs.spec.ispectro o'rnini bosadi (DFT operatorsiz)."""
    other = z.shape[:-2]
    freqs, frames = z.shape[-2], z.shape[-1]
    x = _matmul_istft(z.reshape(-1, freqs, frames), hop_length, length=length)
    return x.reshape(*other, x.shape[-1])


def _patch_demucs():
    """ONNX eksport uchun demucs ni moslash:
       - pad1d dagi data-dependent assert'larni olib tashlash,
       - _ispec dagi kompleks pad'ni real ko'rinishga o'tkazish."""
    import math

    import demucs.hdemucs as hd
    hd.pad1d = _pad1d

    import demucs.htdemucs as ht
    if hasattr(ht, "pad1d"):
        ht.pad1d = _pad1d

    # istft (DFT op) ni matmul versiyasi bilan almashtiramiz.
    import demucs.spec as spec
    spec.ispectro = _ispectro
    if hasattr(ht, "ispectro"):
        ht.ispectro = _ispectro

    def _ispec(self, z, length=None, scale=0):
        hl = self.hop_length // (4 ** scale)
        z = _cpad(z, (0, 0, 0, 1))
        z = _cpad(z, (2, 2))
        pad = hl // 2 * 3
        le = hl * int(math.ceil(length / hl)) + 2 * pad
        x = _ispectro(z, hl, length=le)
        x = x[..., pad: pad + length]
        return x

    ht.HTDemucs._ispec = _ispec


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="assets/models/htdemucs.onnx")
    ap.add_argument("--name", default="htdemucs")
    ap.add_argument("--opset", type=int, default=18)
    args = ap.parse_args()

    _patch_demucs()

    bag = get_model(args.name)
    bag.eval()
    # BagOfModels ichidan bitta modelni olamiz.
    model = bag.models[0] if hasattr(bag, "models") else bag
    model.eval()

    sr = int(getattr(model, "samplerate", 44100))
    segment = float(getattr(bag, "segment", None) or getattr(model, "segment", 7.8))
    seg_samples = int(round(segment * sr))
    print(f"samplerate={sr}  segment={segment}s  segmentSamples={seg_samples}")
    print(f"sources={getattr(model, 'sources', None)}")

    dummy = torch.randn(1, 2, seg_samples)

    with torch.no_grad():
        torch.onnx.export(
            model,
            (dummy,),
            args.out,
            input_names=["mix"],
            output_names=["stems"],
            opset_version=args.opset,
            dynamo=True,  # torch.export asosidagi yangi eksportyor
            dynamic_shapes=None,  # qat'iy uzunlik
        )

    print(f"\nYozildi: {args.out}")
    print("Endi assets/models/htdemucs.json dagi 'segmentSamples' ni "
          f"{seg_samples} ga moslang va 'stems' tartibini tekshiring.")


if __name__ == "__main__":
    main()
