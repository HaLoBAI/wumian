#!/usr/bin/env python3
"""Build adaptive fused Boss BGM stems for 《乌面》 from the two uploaded tracks.

Design goals:
- Preserve organic wooden/drum transient snap using polyphase resampling (no metallic
  phase-vocoder smearing).
- Slow both sources into weighty soulslike temple-duel cadences:
    * Intro    : Track 2 haunted monk chant (0.84x) -> Track 1 double wooden-fish
                 accelerando & giant echoing temple drums (0.74x / 0.76x).
    * Phase 1  : ~68.1 BPM seamless loop, drum tonic tuned to G1 (~49.3-49.5 Hz, <7c).
                 Track 2 deliberate stalking groove + main exorcism hook (0.84x),
                 contrasted by Track 1 low-passed booming 堂鼓 ritual bridge (0.74x)
                 so the horn riser rests ~28s before returning.
    * Phase 2  : ~73.0 BPM seamless loop, drum tonic tuned to Ab1 (~52.83-52.85 Hz, <2c).
                 Track 2 fiercest climax phrase (0.90x) -> Track 1 darkened heavy
                 堂鼓 drive (0.79x) -> Track 2 sparse solo 木鱼 breath drop & roar
                 (0.90x) -> Track 2 raw climax drum finale (0.90x).
- Glue both sources into one ancient Quanzhou granite courtyard space via shared EQ
  (carving a gentle 2.7 kHz combat SFX pocket for metallic parries/clashes), an
  ultra-subtle integer-cycle key-matched sub-drone filling silent rests, circular
  stereo courtyard convolution reverb on loops (invisible wrap tails), ITU-R BS.1770-4
  K-weighted loudness matching, and 4x-oversampled true-peak soft ceiling <= -1.5 dBTP.
"""
from __future__ import annotations

import os
import warnings
import numpy as np
from scipy.io import wavfile
from scipy.signal import (
    butter,
    fftconvolve,
    lfilter,
    resample_poly,
    sosfilt,
    sosfiltfilt,
)

warnings.filterwarnings("ignore", category=wavfile.WavFileWarning)

SR = 44100
SCR = "/Users/hanton/.gemini/antigravity/brain/90ccb35a-5f14-48f7-8968-c8666f605a92/scratch"
ART = "/Users/hanton/.gemini/antigravity/brain/90ccb35a-5f14-48f7-8968-c8666f605a92"
OUT_DIR = "/Users/hanton/.gemini/antigravity/scratch/wumian-godot/assets/audio"
os.makedirs(OUT_DIR, exist_ok=True)


def load_stereo(path: str) -> np.ndarray:
    sr, data = wavfile.read(path)
    assert sr == SR, f"Expected {SR} Hz, got {sr}"
    x = data.astype(np.float64) / 32768.0
    if x.ndim == 1:
        x = np.stack([x, x], axis=1)
    return x


def slice_s(x: np.ndarray, t0: float, t1: float) -> np.ndarray:
    i0 = max(0, int(round(t0 * SR)))
    i1 = min(len(x), int(round(t1 * SR)))
    return x[i0:i1].copy()


def speed_ratio(x: np.ndarray, up: int, down: int) -> np.ndarray:
    """Playback rate = down / up (up > down slows down & deepens pitch cleanly)."""
    y_l = resample_poly(x[:, 0], up, down)
    y_r = resample_poly(x[:, 1], up, down)
    return np.stack([y_l, y_r], axis=1)


def fade_edges(x: np.ndarray, fade_in_s: float, fade_out_s: float, cosine: bool = True) -> np.ndarray:
    y = x.copy()
    ni = min(len(y), int(round(fade_in_s * SR)))
    no = min(len(y), int(round(fade_out_s * SR)))
    if ni > 1:
        t = np.linspace(0.0, 1.0, ni)
        w = 0.5 - 0.5 * np.cos(np.pi * t) if cosine else np.sin(0.5 * np.pi * t)
        y[:ni] *= w[:, None]
    if no > 1:
        t = np.linspace(0.0, 1.0, no)
        w = 0.5 + 0.5 * np.cos(np.pi * t) if cosine else np.cos(0.5 * np.pi * t)
        y[-no:] *= w[:, None]
    return y


def biquad_peaking(fc: float, gain_db: float, q: float, fs: float = SR) -> tuple[np.ndarray, np.ndarray]:
    a = 10.0 ** (gain_db / 40.0)
    w0 = 2.0 * np.pi * fc / fs
    alpha = np.sin(w0) / (2.0 * q)
    cw = np.cos(w0)
    b = np.array([1.0 + alpha * a, -2.0 * cw, 1.0 - alpha * a])
    aa = np.array([1.0 + alpha / a, -2.0 * cw, 1.0 - alpha / a])
    return b / aa[0], aa / aa[0]


def biquad_lowshelf(fc: float, gain_db: float, slope: float = 0.75, fs: float = SR) -> tuple[np.ndarray, np.ndarray]:
    a = 10.0 ** (gain_db / 40.0)
    w0 = 2.0 * np.pi * fc / fs
    cw = np.cos(w0)
    sw = np.sin(w0)
    alpha = sw / 2.0 * np.sqrt((a + 1.0 / a) * (1.0 / slope - 1.0) + 2.0)
    sqa = 2.0 * np.sqrt(a) * alpha
    b = np.array([
        a * ((a + 1.0) - (a - 1.0) * cw + sqa),
        2.0 * a * ((a - 1.0) - (a + 1.0) * cw),
        a * ((a + 1.0) - (a - 1.0) * cw - sqa),
    ])
    aa = np.array([
        (a + 1.0) + (a - 1.0) * cw + sqa,
        -2.0 * ((a - 1.0) + (a + 1.0) * cw),
        (a + 1.0) + (a - 1.0) * cw - sqa,
    ])
    return b / aa[0], aa / aa[0]


def biquad_highshelf(fc: float, gain_db: float, slope: float = 0.75, fs: float = SR) -> tuple[np.ndarray, np.ndarray]:
    a = 10.0 ** (gain_db / 40.0)
    w0 = 2.0 * np.pi * fc / fs
    cw = np.cos(w0)
    sw = np.sin(w0)
    alpha = sw / 2.0 * np.sqrt((a + 1.0 / a) * (1.0 / slope - 1.0) + 2.0)
    sqa = 2.0 * np.sqrt(a) * alpha
    b = np.array([
        a * ((a + 1.0) + (a - 1.0) * cw + sqa),
        -2.0 * a * ((a - 1.0) + (a + 1.0) * cw),
        a * ((a + 1.0) + (a - 1.0) * cw - sqa),
    ])
    aa = np.array([
        (a + 1.0) - (a - 1.0) * cw + sqa,
        2.0 * ((a - 1.0) - (a + 1.0) * cw),
        (a + 1.0) - (a - 1.0) * cw - sqa,
    ])
    return b / aa[0], aa / aa[0]


def apply_iir(x: np.ndarray, b: np.ndarray, a: np.ndarray) -> np.ndarray:
    return np.stack([lfilter(b, a, x[:, 0]), lfilter(b, a, x[:, 1])], axis=1)


def apply_lowpass_warm(x: np.ndarray, cutoff_hz: float, order: int = 2) -> np.ndarray:
    sos = butter(order, cutoff_hz / (SR / 2.0), btype="low", output="sos")
    return np.stack([sosfiltfilt(sos, x[:, 0]), sosfiltfilt(sos, x[:, 1])], axis=1)


def make_temple_ir(rt60: float = 1.38, length_s: float = 2.4, seed: int = 42) -> np.ndarray:
    """Warm dark granite temple courtyard impulse response (stereo decorrelated)."""
    rng = np.random.default_rng(seed)
    n = int(round(length_s * SR))
    ir = np.zeros((n, 2), dtype=np.float64)
    # Stone courtyard early reflections (ms, gain_l, gain_r)
    taps = [
        (17.5, 0.42, 0.24),
        (24.0, 0.22, 0.40),
        (36.8, -0.30, 0.27),
        (51.2, 0.26, -0.29),
        (68.5, -0.19, -0.22),
        (89.0, 0.16, 0.14),
        (114.3, -0.13, 0.15),
    ]
    for ms, gl, gr in taps:
        idx = int(round(ms * 0.001 * SR))
        if idx < n:
            ir[idx, 0] += gl
            ir[idx, 1] += gr
    # Diffuse tail entering after 28 ms pre-delay
    pre = int(round(0.028 * SR))
    t = np.arange(n - pre) / SR
    env = np.exp(-6.907755 * t / rt60) * (1.0 - np.exp(-t / 0.022))
    noise = rng.standard_normal((n - pre, 2)) * env[:, None]
    # Darken high frequencies so woodblock tails feel like aged stone & cedar, not metallic splash
    sos_lp = butter(2, 2400.0 / (SR / 2.0), btype="low", output="sos")
    sos_hp = butter(2, 95.0 / (SR / 2.0), btype="high", output="sos")
    for ch in range(2):
        tail = sosfilt(sos_lp, noise[:, ch])
        tail = sosfilt(sos_hp, tail)
        ir[pre:, ch] += tail * 0.14
    # Normalize RMS energy of IR for predictable wet mix
    rms = np.sqrt(np.mean(ir ** 2))
    ir /= max(rms, 1e-9) * 32.0
    return ir


def convolve_reverb(x: np.ndarray, ir: np.ndarray, wet: float, circular: bool) -> np.ndarray:
    n = len(x)
    m = len(ir)
    out = np.zeros((n, 2), dtype=np.float64)
    for ch in range(2):
        conv = fftconvolve(x[:, ch], ir[:, ch], mode="full")
        if circular:
            wet_sig = conv[:n].copy()
            tail = conv[n:]
            # Wrap decaying tail cleanly across sample 0 for seamless looping
            k = len(tail)
            wet_sig[:k] += tail
        else:
            wet_sig = conv[:n]
        out[:, ch] = x[:, ch] + wet * wet_sig
    return out


def make_sub_drone(n_samples: int, f0_hz: float, rms_dbfs: float, periodic: bool = True) -> np.ndarray:
    """Ultra-subtle warm temple fifth breath drone glued underneath sparse 留白 rests."""
    dur = n_samples / SR
    if periodic:
        # Snap oscillator & LFO frequencies to exact integer cycles for zero wrap discontinuity
        f1 = max(1, round(f0_hz * dur)) / dur
        f2 = max(1, round(f0_hz * 1.498307 * dur)) / dur
        f3 = max(1, round(f0_hz * 2.0 * dur)) / dur
        flfo_l = max(1, round(0.085 * dur)) / dur
        flfo_r = max(1, round(0.115 * dur)) / dur
    else:
        f1, f2, f3 = f0_hz, f0_hz * 1.498307, f0_hz * 2.0
        flfo_l, flfo_r = 0.085, 0.115
    t = np.arange(n_samples, dtype=np.float64) / SR
    base_l = (
        0.72 * np.sin(2.0 * np.pi * f1 * t)
        + 0.22 * np.sin(2.0 * np.pi * f2 * t + 0.4)
        + 0.06 * np.sin(2.0 * np.pi * f3 * t + 1.1)
    )
    base_r = (
        0.72 * np.sin(2.0 * np.pi * f1 * t + 0.18)
        + 0.22 * np.sin(2.0 * np.pi * f2 * t + 1.25)
        + 0.06 * np.sin(2.0 * np.pi * f3 * t + 2.1)
    )
    env_l = 0.72 + 0.28 * np.sin(2.0 * np.pi * flfo_l * t)
    env_r = 0.72 + 0.28 * np.sin(2.0 * np.pi * flfo_r * t + 1.0)
    sig = np.stack([base_l * env_l, base_r * env_r], axis=1)
    cur_rms = np.sqrt(np.mean(sig ** 2))
    target = 10.0 ** (rms_dbfs / 20.0)
    return sig * (target / max(cur_rms, 1e-12))


def place_add(buf: np.ndarray, seg: np.ndarray, start_s: float, gain: float = 1.0) -> None:
    i0 = int(round(start_s * SR))
    i1 = min(len(buf), i0 + len(seg))
    if i1 > i0:
        buf[i0:i1] += seg[: i1 - i0] * gain


def measure_lufs_k(x: np.ndarray) -> float:
    """ITU-R BS.1770-4 gated integrated K-weighted loudness approximation (44.1 kHz)."""
    # Stage 1: pre-filter high shelf (~+4 dB above 1681 Hz)
    b1, a1 = biquad_highshelf(1500.0, 4.0, slope=0.71, fs=SR)
    # Stage 2: RLB high-pass at 38 Hz
    sos2 = butter(2, 38.135 / (SR / 2.0), btype="high", output="sos")
    y = apply_iir(x, b1, a1)
    y = np.stack([sosfilt(sos2, y[:, 0]), sosfilt(sos2, y[:, 1])], axis=1)
    win = int(round(0.400 * SR))
    hop = int(round(0.100 * SR))
    powers = []
    for i in range(0, len(y) - win + 1, hop):
        blk = y[i : i + win]
        p = float(np.mean(blk[:, 0] ** 2) + np.mean(blk[:, 1] ** 2))
        if p > 10.0 ** ((-70.0 + 0.691) / 10.0):
            powers.append(p)
    if not powers:
        return -70.0
    arr = np.array(powers)
    ungated = -0.691 + 10.0 * np.log10(np.mean(arr))
    rel_thr = 10.0 ** ((ungated - 10.0 + 0.691) / 10.0)
    gated = arr[arr >= rel_thr]
    if len(gated) == 0:
        gated = arr
    return float(-0.691 + 10.0 * np.log10(np.mean(gated)))


def measure_true_peak_dbtp(x: np.ndarray) -> float:
    up_l = resample_poly(x[:, 0], 4, 1)
    up_r = resample_poly(x[:, 1], 4, 1)
    pk = float(max(np.max(np.abs(up_l)), np.max(np.abs(up_r))))
    return 20.0 * np.log10(max(pk, 1e-12))


def soft_limit_tp(x: np.ndarray, ceil_dbtp: float = -1.6) -> np.ndarray:
    """Smooth transparent soft-knee limiter keeping 4x true peak <= ceil_dbtp."""
    ceil = 10.0 ** (ceil_dbtp / 20.0)
    knee = ceil * 0.72
    mag = np.max(np.abs(x), axis=1)
    gain = np.ones_like(mag)
    over = mag > knee
    if np.any(over):
        excess = (mag[over] - knee) / (ceil - knee)
        shaped = knee + (ceil - knee) * np.tanh(excess)
        gain[over] = shaped / mag[over]
    y = x * gain[:, None]
    tp = measure_true_peak_dbtp(y)
    if tp > ceil_dbtp:
        y *= 10.0 ** ((ceil_dbtp - tp - 0.08) / 20.0)
    return y


def master_chain(
    x: np.ndarray,
    ir: np.ndarray,
    drone_hz: float,
    drone_dbfs: float,
    wet: float,
    target_lufs: float,
    low_boost_db: float,
    circular: bool,
    extra_intro_fade: bool = False,
) -> np.ndarray:
    y = x.copy()
    # Clean sub-rumble below 28 Hz
    sos_hp = butter(2, 28.0 / (SR / 2.0), btype="high", output="sos")
    if circular:
        # Tile 3x so IIR filter state wraps cleanly with zero boundary impulse
        pad = min(SR * 2, len(y))
        yt = np.concatenate([y[-pad:], y, y[:pad]], axis=0)
        yt = np.stack([sosfilt(sos_hp, yt[:, 0]), sosfilt(sos_hp, yt[:, 1])], axis=1)
        b_lo, a_lo = biquad_lowshelf(108.0, low_boost_db, slope=0.72)
        b_mid, a_mid = biquad_peaking(2700.0, -2.8, q=1.05)  # SFX parry/clash clarity pocket
        b_hi, a_hi = biquad_highshelf(6400.0, -1.6, slope=0.72)
        yt = apply_iir(yt, b_lo, a_lo)
        yt = apply_iir(yt, b_mid, a_mid)
        yt = apply_iir(yt, b_hi, a_hi)
        y = yt[pad : pad + len(y)]
    else:
        y = np.stack([sosfilt(sos_hp, y[:, 0]), sosfilt(sos_hp, y[:, 1])], axis=1)
        b_lo, a_lo = biquad_lowshelf(108.0, low_boost_db, slope=0.72)
        b_mid, a_mid = biquad_peaking(2700.0, -2.6, q=1.05)
        b_hi, a_hi = biquad_highshelf(6400.0, -1.6, slope=0.72)
        y = apply_iir(y, b_lo, a_lo)
        y = apply_iir(y, b_mid, a_mid)
        y = apply_iir(y, b_hi, a_hi)

    # Pre-level roughly before adding fixed-relative drone
    pre_lufs = measure_lufs_k(y)
    y *= 10.0 ** ((target_lufs - pre_lufs) / 20.0)

    # Shared stereo courtyard reverb
    y = convolve_reverb(y, ir, wet=wet, circular=circular)

    # Key-matched subtle temple breath drone
    drone = make_sub_drone(len(y), drone_hz, drone_dbfs, periodic=circular)
    if extra_intro_fade:
        drone = fade_edges(drone, 0.35, 1.35)
    y += drone

    if extra_intro_fade:
        y = fade_edges(y, 0.015, 0.90)

    # Final iterative loudness calibration + soft ceiling
    for _ in range(2):
        cur = measure_lufs_k(y)
        y *= 10.0 ** ((target_lufs - cur) / 20.0)
        y = soft_limit_tp(y, ceil_dbtp=-1.6)

    if circular:
        # Micro 4 ms wrap smoothing on the very quiet (-40 dB) seam just in case
        m = int(round(0.004 * SR))
        t = np.linspace(0.0, 1.0, m)[:, None]
        head = y[:m].copy()
        tail = y[-m:].copy()
        mid_pt = 0.5 * (head[0:1] + tail[-1:])
        y[:m] = mid_pt * (1.0 - t) + head * t
        y[-m:] = tail * (1.0 - t) + mid_pt * t

    return np.clip(y, -0.98, 0.98)


def save_wav16(path: str, x: np.ndarray) -> None:
    pcm = np.round(np.clip(x, -1.0, 1.0) * 32767.0).astype(np.int16)
    wavfile.write(path, SR, pcm)


def report(name: str, x: np.ndarray, circular: bool) -> None:
    dur = len(x) / SR
    rms = 20.0 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12)
    lufs = measure_lufs_k(x)
    tp = measure_true_peak_dbtp(x)
    # Estimate onset density (> +4.5 dB hop jump above -34 dBFS floor, min gap 70 ms)
    mono = x.mean(axis=1)
    hop = 441
    nf = len(mono) // hop
    env = np.sqrt(np.mean(mono[: nf * hop].reshape(nf, hop) ** 2, axis=1))
    env_db = 20.0 * np.log10(env + 1e-9)
    hits = 0
    last = -10
    for i in range(1, len(env_db)):
        if env_db[i] > -30.0 and (env_db[i] - env_db[i - 1]) > 4.2 and (i - last) >= 7:
            hits += 1
            last = i
    seam = float(np.max(np.abs(x[0] - x[-1]))) if circular else 0.0
    seam_db = 20.0 * np.log10(max(seam, 1e-9)) if circular else -180.0
    print(
        f"{name:16s} | dur={dur:5.2f}s ({len(x)} f) | LUFS={lufs:6.2f} | "
        f"RMS={rms:6.2f} dBFS | TP={tp:5.2f} dBTP | onsets={hits/dur:4.2f}/s"
        + (f" | seam_delta={seam_db:6.1f} dBFS" if circular else "")
    )


def main() -> None:
    print("Loading decoded source tracks...")
    t1 = load_stereo(os.path.join(SCR, "bgm_src.wav"))
    t2 = load_stereo(os.path.join(SCR, "bgm_src2.wav"))
    ir = make_temple_ir(rt60=1.38, length_s=2.4, seed=2026)

    # ------------------------------------------------------------------
    # 1. bgm_intro.wav (~21.4 s, one-shot ritual entrance)
    #    T2 monk chant (0.00-2.95s @ 0.84x)
    #    + T1 wooden-fish accel #1 + booming temple drum #1 (0.00-7.90s @ 0.74x)
    #    + T1 chime-clapper accel #2 + booming temple drum #2 (10.58-18.15s @ 0.76x)
    # ------------------------------------------------------------------
    chant = speed_ratio(slice_s(t2, 0.00, 2.95), 25, 21)  # 3.51s
    chant = fade_edges(chant, 0.015, 0.55)

    acc1 = speed_ratio(slice_s(t1, 0.00, 7.90), 50, 37)   # 10.68s (drum hit ~8.78s)
    acc1 = fade_edges(acc1, 0.04, 0.65)
    b_w1, a_w1 = biquad_highshelf(3600.0, -2.0, slope=0.7)
    acc1 = apply_iir(acc1, b_w1, a_w1)

    acc2 = speed_ratio(slice_s(t1, 10.58, 18.15), 25, 19)  # 9.96s (drum hit ~8.32s)
    acc2 = fade_edges(acc2, 0.04, 0.75)
    b_w2, a_w2 = biquad_highshelf(3200.0, -3.2, slope=0.7)
    acc2 = apply_iir(acc2, b_w2, a_w2)

    intro_len_s = 21.85
    intro_raw = np.zeros((int(round(intro_len_s * SR)), 2), dtype=np.float64)
    place_add(intro_raw, chant, 0.00, gain=1.18)
    place_add(intro_raw, acc1, 2.35, gain=1.08)   # drum #1 blooms at ~11.13s
    place_add(intro_raw, acc2, 11.45, gain=1.02)  # drum #2 blooms at ~19.77s, 2 slow beats (~1.76s) -> ~21.53s
    intro = master_chain(
        intro_raw,
        ir=ir,
        drone_hz=49.32,  # G1 matching Phase 1 drum
        drone_dbfs=-34.5,
        wet=0.17,
        target_lufs=-19.8,
        low_boost_db=2.2,
        circular=False,
        extra_intro_fade=True,
    )

    # ------------------------------------------------------------------
    # 2. bgm_phase1.wav (~57.5 s, seamless LOOP_FORWARD, ~68.1 BPM, G1 49.3 Hz)
    #    A+B: T2 12.66-38.12s @ 0.84x (30.31s unedited stalking groove + main hook #1)
    #    C  : T1 49.00-56.20s @ 0.74x (~9.73s natural dark oxhide 堂鼓 crescendo bridge, 49.5 Hz G1!)
    #    D  : T2 50.12-61.90s @ 0.84x (14.02s horn returns + main hook #2 -> -44 dB decay)
    # ------------------------------------------------------------------
    p1_ab = speed_ratio(slice_s(t2, 12.66, 38.12), 25, 21)
    p1_ab = fade_edges(p1_ab, 0.018, 0.45)

    p1_c = speed_ratio(slice_s(t1, 49.00, 56.20), 50, 37)
    # Keep natural oxhide drum-skin air instead of steep muffled low-pass
    p1_c = apply_lowpass_warm(p1_c, cutoff_hz=2600.0, order=2)
    b_ctilt, a_ctilt = biquad_highshelf(820.0, -7.2, slope=0.62)
    b_cmud, a_cmud = biquad_peaking(215.0, -2.8, q=0.95)
    b_cskin, a_cskin = biquad_peaking(520.0, 1.4, q=1.1)
    p1_c = apply_iir(p1_c, b_ctilt, a_ctilt)
    p1_c = apply_iir(p1_c, b_cmud, a_cmud)
    p1_c = apply_iir(p1_c, b_cskin, a_cskin)
    cresc1 = np.linspace(0.62, 1.06, len(p1_c))[:, None]
    p1_c *= cresc1
    p1_c = fade_edges(p1_c, 0.50, 0.85)

    p1_d = speed_ratio(slice_s(t2, 50.12, 61.90), 25, 21)
    # Gently tame secondary horn riser prominence (first ~2.0s after 50.12s @ 0.84x)
    hr_n = int(round(2.4 * SR))
    b_hr, a_hr = biquad_peaking(540.0, -3.0, q=0.85)
    p1_d_tamed = apply_iir(p1_d[:hr_n], b_hr, a_hr)
    w_hr = fade_edges(np.ones((hr_n, 2)), 0.15, 0.45)
    p1_d[:hr_n] = p1_d[:hr_n] * (1.0 - w_hr) + p1_d_tamed * w_hr
    p1_d = fade_edges(p1_d, 0.30, 0.40)

    t_c = len(p1_ab) / SR - 0.38
    t_d = t_c + len(p1_c) / SR - 0.68
    p1_total_s = t_d + len(p1_d) / SR - 0.12
    p1_raw = np.zeros((int(round(p1_total_s * SR)), 2), dtype=np.float64)
    place_add(p1_raw, p1_ab, 0.0, gain=1.00)
    place_add(p1_raw, p1_c, t_c, gain=0.76)
    place_add(p1_raw, p1_d, t_d, gain=0.98)
    phase1 = master_chain(
        p1_raw,
        ir=ir,
        drone_hz=49.32,  # G1
        drone_dbfs=-34.0,
        wet=0.14,
        target_lufs=-18.8,
        low_boost_db=2.0,
        circular=True,
    )

    # ------------------------------------------------------------------
    # 3. bgm_phase2.wav (~54.4 s, seamless LOOP_FORWARD, ~73.0 BPM, Ab1 52.8 Hz)
    #    A: T2 61.90-73.70s @ 0.90x (13.11s fiercest climax hook)
    #    B: T1 49.00-56.05s @ 0.79x (~8.92s heavy dark oxhide 堂鼓 surge, 52.85 Hz Ab1!)
    #    C: T2 75.88-91.15s @ 0.90x (16.97s haunted sparse solo 木鱼 breath -> roar)
    #    D: T2 161.28-173.50s @ 0.90x (13.58s raw climax drum finale, no repeated horn)
    # ------------------------------------------------------------------
    p2_a = speed_ratio(slice_s(t2, 61.90, 73.70), 10, 9)
    p2_a = fade_edges(p2_a, 0.04, 0.45)

    p2_b = speed_ratio(slice_s(t1, 49.00, 56.05), 100, 79)
    p2_b = apply_lowpass_warm(p2_b, cutoff_hz=3200.0, order=2)
    b_p2tilt, a_p2tilt = biquad_highshelf(1050.0, -5.2, slope=0.62)
    b_p2mud, a_p2mud = biquad_peaking(215.0, -2.5, q=0.95)
    b_p2skin, a_p2skin = biquad_peaking(580.0, 1.6, q=1.05)
    p2_b = apply_iir(p2_b, b_p2tilt, a_p2tilt)
    p2_b = apply_iir(p2_b, b_p2mud, a_p2mud)
    p2_b = apply_iir(p2_b, b_p2skin, a_p2skin)
    cresc2 = np.linspace(0.68, 1.08, len(p2_b))[:, None]
    p2_b *= cresc2
    p2_b = fade_edges(p2_b, 0.40, 0.58)

    p2_c = speed_ratio(slice_s(t2, 75.88, 91.15), 10, 9)
    p2_c = fade_edges(p2_c, 0.08, 0.42)

    p2_d = speed_ratio(slice_s(t2, 161.28, 173.50), 10, 9)
    p2_d = fade_edges(p2_d, 0.04, 0.55)

    u_b = len(p2_a) / SR - 0.36
    u_c = u_b + len(p2_b) / SR - 0.25
    u_d = u_c + len(p2_c) / SR - 0.34
    p2_total_s = u_d + len(p2_d) / SR + 0.18
    p2_raw = np.zeros((int(round(p2_total_s * SR)), 2), dtype=np.float64)
    place_add(p2_raw, p2_a, 0.0, gain=1.00)
    place_add(p2_raw, p2_b, u_b, gain=0.80)
    place_add(p2_raw, p2_c, u_c, gain=0.98)
    place_add(p2_raw, p2_d, u_d, gain=0.96)
    phase2 = master_chain(
        p2_raw,
        ir=ir,
        drone_hz=52.83,  # Ab1
        drone_dbfs=-32.5,
        wet=0.125,
        target_lufs=-17.3,
        low_boost_db=2.5,
        circular=True,
    )

    p_intro = os.path.join(OUT_DIR, "bgm_intro.wav")
    p_p1 = os.path.join(OUT_DIR, "bgm_phase1.wav")
    p_p2 = os.path.join(OUT_DIR, "bgm_phase2.wav")
    save_wav16(p_intro, intro)
    save_wav16(p_p1, phase1)
    save_wav16(p_p2, phase2)

    # Full audition preview stitching Intro -> Phase 1 (full) -> 1.6s crossfade -> Phase 2 (28s highlight)
    xf_i = int(round(0.75 * SR))
    xf_2 = int(round(1.60 * SR))
    p2_hi = fade_edges(phase2[: int(round(34.0 * SR))], 0.01, 2.2)
    prev_len = len(intro) - xf_i + len(phase1) - xf_2 + len(p2_hi)
    prev = np.zeros((prev_len, 2), dtype=np.float64)
    pos = 0
    prev[pos : pos + len(intro)] += intro
    pos += len(intro) - xf_i
    w_in1 = np.sin(0.5 * np.pi * np.linspace(0.0, 1.0, xf_i))[:, None]
    w_out1 = np.cos(0.5 * np.pi * np.linspace(0.0, 1.0, xf_i))[:, None]
    prev[pos : pos + xf_i] *= w_out1
    p1_copy = phase1.copy()
    p1_copy[:xf_i] *= w_in1
    prev[pos : pos + len(p1_copy)] += p1_copy
    pos += len(p1_copy) - xf_2
    w_in2 = np.sin(0.5 * np.pi * np.linspace(0.0, 1.0, xf_2))[:, None]
    w_out2 = np.cos(0.5 * np.pi * np.linspace(0.0, 1.0, xf_2))[:, None]
    prev[pos : pos + xf_2] *= w_out2
    p2_hi[:xf_2] *= w_in2
    prev[pos : pos + len(p2_hi)] += p2_hi
    save_wav16(os.path.join(SCR, "wumian_bgm_preview.wav"), np.clip(prev, -0.99, 0.99))

    # Also build a compact 16s loop-seam & splice check clip (4s around each key transition)
    def grab_loop_seam(x: np.ndarray, half_s: float = 2.5) -> np.ndarray:
        h = int(round(half_s * SR))
        return np.concatenate([x[-h:], x[:h]], axis=0)

    gap = np.zeros((int(round(0.35 * SR)), 2))
    seam_reel = np.concatenate([
        fade_edges(intro[int(round(1.6 * SR)) : int(round(4.6 * SR))], 0.05, 0.05),
        gap,
        fade_edges(prev[int(round(19.0 * SR)) : int(round(23.5 * SR))], 0.05, 0.05),
        gap,
        fade_edges(phase1[int(round((t_c - 2.0) * SR)) : int(round((t_c + 2.5) * SR))], 0.05, 0.05),
        gap,
        fade_edges(phase1[int(round((t_d - 2.0) * SR)) : int(round((t_d + 2.5) * SR))], 0.05, 0.05),
        gap,
        fade_edges(grab_loop_seam(phase1, 2.2), 0.05, 0.05),
        gap,
        fade_edges(grab_loop_seam(phase2, 2.2), 0.05, 0.05),
    ], axis=0)
    save_wav16(os.path.join(SCR, "bgm_seam_check.wav"), seam_reel)

    print("\n=== Source Reference ===")
    report("src1_raw", t1, False)
    report("src2_raw", t2, False)
    print("\n=== Generated Stems ===")
    report("bgm_intro.wav", intro, False)
    report("bgm_phase1.wav", phase1, True)
    report("bgm_phase2.wav", phase2, True)
    print(f"Intro handoff cue: t = {len(intro)/SR - 0.75:.2f}s (drum #2 peaks ~19.77s)")
    print(f"Phase 1 sections : A+B 0.00-{t_c:.2f}s | C(T1 堂鼓) {t_c:.2f}-{t_d:.2f}s | D {t_d:.2f}-{len(phase1)/SR:.2f}s")
    print(f"Phase 2 sections : A 0.00-{u_b:.2f}s | B(T1 堂鼓) {u_b:.2f}-{u_c:.2f}s | C(木鱼留白+吼) {u_c:.2f}-{u_d:.2f}s | D {u_d:.2f}-{len(phase2)/SR:.2f}s")
    for p in (p_intro, p_p1, p_p2):
        print(f"  {os.path.basename(p)}: {os.path.getsize(p)/1024/1024:.2f} MB")
    print(f"Preview WAV ready -> {SCR}/wumian_bgm_preview.wav ({len(prev)/SR:.1f}s)")


if __name__ == "__main__":
    main()
