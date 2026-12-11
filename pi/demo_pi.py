#!/usr/bin/env python3
"""Viva demo on the Raspberry Pi.
  python3 demo_pi.py              -> full chain on 3 raw radar recordings + ISAR image
  python3 demo_pi.py --random 20  -> classify 20 random test spectrograms with true labels
Run from inside pi_package (needs libcnn.so, iq_*.bin, echo_demo.bin, test_images.bin)."""
import csv, ctypes, os, sys, time
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
os.chdir(HERE)
FS, WIN, HOP, NFFT, NFR = 500.0, 2000, 574, 2048, 128
FMAX, NROWS, SYMB = 200.0, 128, 5.0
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
    M = np.abs(np.fft.fftshift(np.fft.fft(s[_idx] * _w[:, None], NFFT, axis=0), axes=0))
    I = np.empty((NROWS, NFR))
    for k in range(NFR):
        I[:, k] = np.interp(_fq, _fax, M[:, k])
    return (I / I.max()).astype(np.float32)

def classify(img_colmajor):
    sc = np.zeros(3, dtype=np.float32)
    lib.cnn_predict(img_colmajor.ctypes.data, sc.ctypes.data)
    return sc

def read_iq(path):
    a = np.fromfile(path, dtype=np.float32)
    return (a[0::2] + 1j * a[1::2]).astype(np.complex128)

def bars(sc):
    for name, p in zip(CLASSES, sc):
        print("      %-7s %5.1f %%  %s" % (name, 100 * p, "#" * int(round(40 * p))))

def demo_chain():
    print("=" * 66)
    print(" ONBOARD SPACE DOMAIN AWARENESS - Raspberry Pi 5 demo")
    print(" Raw radar I/Q -> micro-Doppler spectrogram -> CNN -> tumble class")
    print("=" * 66)
    for k, (name, truth) in enumerate([("slow", "Slow"), ("medium", "Medium"), ("fast", "Fast")], 1):
        print("\n[%d/3] Radar recording: %s tumble" % (k, name))
        s = read_iq("iq_%s.bin" % name)
        print("  Loaded %d pulses = %.0f s of radar data" % (len(s), len(s) / FS))
        t0 = time.perf_counter(); I = spectrogram(s); t1 = time.perf_counter()
        img = np.asfortranarray(I)
        sc = classify(img); t2 = time.perf_counter()
        print("  Spectrogram : %6.1f ms" % ((t1 - t0) * 1e3))
        print("  CNN         : %6.2f ms" % ((t2 - t1) * 1e3))
        print("  Class probabilities:")
        bars(sc)
        pred = CLASSES[int(np.argmax(sc))]
        print("  DECISION: %s   (true: %s)  -> %s" % (pred, truth, "CORRECT" if pred == truth else "WRONG"))
        print("  Total %.1f ms for %.0f s of data (%.0fx faster than real time)"
              % ((t2 - t0) * 1e3, len(s) / FS, len(s) / FS / (t2 - t0)))
        time.sleep(1)
    print("\n[ISAR] Wideband echo -> range-Doppler ISAR image")
    info = dict(l.split() for l in open("echo_demo_info.txt") if l.strip())
    nR, nP, prf = int(info["nRange"]), int(info["nPulses"]), float(info["PRF"])
    a = np.fromfile("echo_demo.bin", dtype=np.float32)
    Z = (a[0::2] + 1j * a[1::2]).reshape(nP, nR).T
    w = 0.5 - 0.5 * np.cos(2 * np.pi * np.arange(nP) / nP)
    t0 = time.perf_counter()
    img = np.fft.fftshift(np.abs(np.fft.fft(Z * w[None, :], axis=1)), axes=1)
    t1 = time.perf_counter()
    print("  %d range bins x %d pulses (%.1f s of data) -> ISAR image in %.1f ms" % (nR, nP, nP / prf, (t1 - t0) * 1e3))
    print("  (image file: isar_pi.png, made by pipeline_pi.py)")
    print("\nDone.")

def demo_random(n):
    labels = []
    with open("test_labels.csv") as f:
        for r in csv.DictReader(f):
            labels.append((int(r["true_class"]), int(float(r["snr_db"]))))
    X = np.memmap("test_images.bin", dtype=np.float32, mode="r").reshape(-1, 128 * 128)
    rng = np.random.default_rng()
    ids = rng.choice(len(labels), size=n, replace=False)
    print("Classifying %d random test spectrograms (mixed noise levels)..." % n)
    imgs = [np.array(X[i], dtype=np.float32) for i in ids]     # real copies in RAM
    for _ in range(5):                                         # warm-up, not timed
        classify(imgs[0])
    scores, tt = [], []
    for img in imgs:                                           # timed loop, nothing printed inside
        t0 = time.perf_counter()
        scores.append(classify(img))
        tt.append((time.perf_counter() - t0) * 1e3)
    print("\n%-6s %-8s %-8s %-6s %-8s %s" % ("#", "TRUE", "PRED", "SNR", "CONF", "RESULT"))
    ok = 0
    for k, (i, sc) in enumerate(zip(ids, scores), 1):
        pred, (tru, snr) = int(np.argmax(sc)), labels[i]
        ok += (pred == tru)
        print("%-6d %-8s %-8s %-6s %5.1f %%  %s" % (k, CLASSES[tru], CLASSES[pred], "%d dB" % snr,
              100 * sc[pred], "ok" if pred == tru else "wrong"))
    print("\nCorrect: %d / %d (%.0f %%)   median CNN time %.2f ms" % (ok, n, 100 * ok / n, float(np.median(tt))))
    print("(Overall test accuracy is 61 percent: about 87 percent at -24 dB or better, near chance below -36 dB.)")
    print("(Small samples vary a lot: 20 images gives about +-11 percent, 200 images about +-3.5 percent.)")

if len(sys.argv) >= 3 and sys.argv[1] == "--random":
    demo_random(int(sys.argv[2]))
else:
    demo_chain()
