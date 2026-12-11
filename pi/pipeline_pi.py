#!/usr/bin/env python3
"""End-to-end test on the Raspberry Pi (all timings are measured on the Pi).
Part 1: raw I/Q -> micro-Doppler spectrogram (numpy) -> CNN (generated C) -> class
Part 2: wideband echo -> range-Doppler ISAR image (numpy)
Run from inside pi_package:   python3 pipeline_pi.py | tee pipeline_results.txt
"""
import csv, ctypes, os, platform, time
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
os.chdir(HERE)
FS, WIN, HOP, NFFT, NFR = 500.0, 2000, 574, 2048, 128
FMAX, NROWS, SYMB, T_OBS = 200.0, 128, 5.0, 150.0
CLASSES = ["Slow", "Medium", "Fast"]

lib = ctypes.CDLL(os.path.join(HERE, "libcnn.so"))
lib.cnn_predict.argtypes = [ctypes.c_void_p, ctypes.c_void_p]
lib.cnn_predict.restype = None

_w   = 0.5 - 0.5 * np.cos(2 * np.pi * np.arange(WIN) / WIN)
_idx = np.arange(WIN)[:, None] + np.arange(NFR)[None, :] * HOP
_fax = (np.arange(NFFT) - NFFT // 2) * FS / NFFT
_x   = np.linspace(-1, 1, NROWS)
_fq  = np.sign(_x) * FMAX * (np.exp(SYMB * np.abs(_x)) - 1) / (np.exp(SYMB) - 1)

def spectrogram(s):
    X = np.fft.fftshift(np.fft.fft(s[_idx] * _w[:, None], NFFT, axis=0), axes=0)
    M = np.abs(X)
    I = np.empty((NROWS, NFR))
    for k in range(NFR):
        I[:, k] = np.interp(_fq, _fax, M[:, k])
    return (I / I.max()).astype(np.float32)

def classify(I):
    img = np.asfortranarray(I)                 # column-major, same as MATLAB
    sc = np.zeros(3, dtype=np.float32)
    lib.cnn_predict(img.ctypes.data, sc.ctypes.data)
    return sc

def read_iq(path):
    a = np.fromfile(path, dtype=np.float32)
    return (a[0::2] + 1j * a[1::2]).astype(np.complex128)

def timeit(fn, n=20):
    ts = []
    out = None
    for _ in range(n):
        t0 = time.perf_counter()
        out = fn()
        ts.append((time.perf_counter() - t0) * 1e3)
    return out, float(np.median(ts))

print("Python %s | numpy %s | %s" % (platform.python_version(), np.__version__, platform.machine()))
print("\n===== PART 1: raw I/Q -> spectrogram -> CNN =====")
ref = {}
with open("iq_reference.csv") as f:
    for r in csv.DictReader(f):
        ref[r["name"]] = r
tot = []
for name in ["slow", "medium", "fast"]:
    s = read_iq("iq_%s.bin" % name)
    Im = np.fromfile("spec_%s.bin" % name, dtype=np.float32).reshape((128, 128), order="F")
    for _ in range(3):                         # warm-up
        classify(spectrogram(s))
    I, t_stft = timeit(lambda: spectrogram(s))
    sc, t_cnn = timeit(lambda: classify(I))
    r = ref[name]
    msc = np.array([float(r["score_slow"]), float(r["score_medium"]), float(r["score_fast"])])
    print("\n%s sample (%d pulses = %.0f s of radar data, true tumble %.1f deg/s)"
          % (name.upper(), len(s), len(s) / FS, float(r["omega0_dps"])))
    print("  Predicted class        : %s   (MATLAB: %s)" % (CLASSES[int(np.argmax(sc))], CLASSES[int(np.argmax(msc))]))
    print("  Scores (Pi)            : %s" % np.array2string(sc, precision=4))
    print("  Scores (MATLAB)        : %s" % np.array2string(msc, precision=4))
    print("  Spectrogram max |diff| : %.2e  (Pi numpy vs MATLAB)" % np.max(np.abs(I - Im)))
    print("  Time: spectrogram %.1f ms + CNN %.2f ms = %.1f ms" % (t_stft, t_cnn, t_stft + t_cnn))
    tot.append(t_stft + t_cnn)
mt = float(np.median(tot))
print("\nMedian end-to-end time: %.1f ms for %.0f s of radar data -> %.0fx faster than real time"
      % (mt, T_OBS, T_OBS * 1e3 / mt))

print("\n===== PART 2: wideband echo -> ISAR image =====")
info = dict(line.split() for line in open("echo_demo_info.txt") if line.strip())
nR, nP, prf = int(info["nRange"]), int(info["nPulses"]), float(info["PRF"])
a = np.fromfile("echo_demo.bin", dtype=np.float32)
Z = (a[0::2] + 1j * a[1::2]).reshape(nP, nR).T            # range x pulses
wnd = 0.5 - 0.5 * np.cos(2 * np.pi * np.arange(nP) / nP)
def isar():
    img = np.fft.fftshift(np.abs(np.fft.fft(Z * wnd[None, :], axis=1)), axes=1)
    return img / img.max()
img, t_isar = timeit(isar)
cpi = nP / prf
print("Echo: %d range bins x %d pulses (CPI %.1f s)" % (nR, nP, cpi))
print("ISAR image formed in %.1f ms  -> %.0fx faster than the data arrives" % (t_isar, cpi * 1e3 / t_isar))
try:
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    fd = (np.arange(nP) - nP // 2) * prf / nP
    rax = (np.arange(nR) - nR / 2) * 0.1
    plt.figure(figsize=(5, 6))
    plt.imshow(20 * np.log10(np.maximum(img, 1e-2)), origin="lower", aspect="auto", cmap="jet",
               vmin=-40, vmax=0, extent=[fd[0], fd[-1], rax[0], rax[-1]])
    plt.xlim(-15, 15); plt.xlabel("Doppler / cross-range (Hz)"); plt.ylabel("Range (m)")
    plt.title("ISAR image formed on the Raspberry Pi"); plt.colorbar()
    plt.savefig("isar_pi.png", dpi=120, bbox_inches="tight")
    print("Saved isar_pi.png")
except Exception as e:
    print("(matplotlib not available, image not saved: %s)" % e)
