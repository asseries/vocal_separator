"""matmul asosidagi istft ni torch.istft bilan solishtirish (DFT operatorsiz).

Mos kelsa — shu implementatsiyani _patch_demucs ga qo'shamiz.
    /tmp/demucs_venv/bin/python tool/_istft_check.py
"""
import math

import torch
import torch.nn.functional as F


def matmul_istft(z, hop, length=None):
    """torch.istft(z, n_fft, hop, window=hann(n_fft), win_length=n_fft,
    normalized=True, center=True, length=length) ga teng — lekin matmul +
    conv_transpose1d bilan (ONNX'ga toza chiqadi, DFT op yo'q)."""
    b, fbins, t = z.shape
    n_fft = 2 * fbins - 2
    zr = z.real
    zi = z.imag
    dt = zr.dtype
    dev = zr.device

    n = torch.arange(n_fft, dtype=dt, device=dev).unsqueeze(1)  # [N,1]
    k = torch.arange(fbins, dtype=dt, device=dev).unsqueeze(0)  # [1,F]
    ang = (2 * math.pi / n_fft) * (n * k)  # [N,F]
    ck = torch.full((1, fbins), 2.0, dtype=dt, device=dev)
    ck[0, 0] = 1.0
    if n_fft % 2 == 0:
        ck[0, fbins - 1] = 1.0
    mc = (ck / n_fft) * torch.cos(ang)   # [N,F]
    ms = -(ck / n_fft) * torch.sin(ang)  # [N,F]

    frames = torch.matmul(mc, zr) + torch.matmul(ms, zi)  # [B,N,T]
    w = torch.hann_window(n_fft, dtype=dt, device=dev)
    frames = frames * w.view(1, n_fft, 1)

    # overlap-add (pad+sum). Demucs'da n_fft % hop == 0 (R=4 overlap).
    r = n_fft // hop
    p = t + r - 1
    fb = frames.reshape(b, r, hop, t)          # [B,R,hop,T]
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


def main():
    torch.manual_seed(0)
    for n_fft, hop in [(4096, 1024), (2048, 512)]:
        fbins = n_fft // 2 + 1
        t = 12
        z = torch.randn(2, fbins, t, dtype=torch.complex64)
        length = (t - 1) * hop
        xt = torch.istft(z, n_fft, hop,
                         window=torch.hann_window(n_fft),
                         win_length=n_fft, normalized=True,
                         length=length, center=True)
        xm = matmul_istft(z, hop, length=length)
        d = (xt - xm).abs()
        print(f"n_fft={n_fft} hop={hop} | torch{tuple(xt.shape)} "
              f"matmul{tuple(xm.shape)} | max={d.max():.3e} mean={d.mean():.3e}")


if __name__ == "__main__":
    main()
