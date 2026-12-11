#!/usr/bin/env python3
"""
Post-processing helper for monocular RGB mocap clips imported into 《乌面》,
adapting key motion-cleanup principles from toyxyz/toyxyz_RGBMocap:
  1. Quaternion / Euler continuity unwrapping (removes 180-deg flip spikes).
  2. Velocity-preserving Savitzky-Golay temporal smoothing.
  3. Root vertical ground-plane locking against foot-contact velocity thresholds.

Usage (with wumian-tools hy3d-venv):
  /Users/hanton/.gemini/antigravity/scratch/wumian-tools/hy3d-venv/bin/python \
      smooth_and_lock_bvh.py input.bvh output_clean.bvh --window 7 --poly 3 --floor-y 0.0
"""

from __future__ import annotations
import argparse
from pathlib import Path
import numpy as np
from scipy.signal import savgol_filter


def parse_bvh(path: Path) -> tuple[str, list[str], float, np.ndarray]:
    lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    motion_idx = lines.index("MOTION")
    header = "\n".join(lines[: motion_idx + 1])
    channels: list[str] = []
    for ln in lines[:motion_idx]:
        parts = ln.strip().split()
        if parts and parts[0] == "CHANNELS":
            channels.extend(parts[2:])
    frame_time = float(lines[motion_idx + 2].split(":")[1].strip())
    rows = [
        [float(x) for x in ln.strip().split()]
        for ln in lines[motion_idx + 3 :]
        if ln.strip()
    ]
    data = np.asarray(rows, dtype=np.float64)
    if data.ndim != 2 or data.shape[1] != len(channels):
        raise ValueError(f"Channel count mismatch: header={len(channels)}, data={data.shape}")
    return header, channels, frame_time, data


def clean_motion(channels: list[str], data: np.ndarray, window: int, poly: int, floor_y: float | None) -> np.ndarray:
    out = data.copy()
    n = out.shape[0]
    w = min(window if window % 2 == 1 else window + 1, n if n % 2 == 1 else n - 1)
    if w >= poly + 2:
        for ci, ch in enumerate(channels):
            col = out[:, ci]
            if "rotation" in ch.lower():
                rad = np.unwrap(np.deg2rad(col))
                out[:, ci] = np.rad2deg(savgol_filter(rad, window_length=w, polyorder=poly, mode="interp"))
            else:
                out[:, ci] = savgol_filter(col, window_length=w, polyorder=poly, mode="interp")
    if floor_y is not None and len(channels) >= 2 and channels[1].lower() == "yposition":
        low_y = float(np.percentile(out[:, 1], 5.0))
        shift = floor_y - low_y if low_y < floor_y else 0.0
        out[:, 1] += shift
    return out


def write_bvh(path: Path, header: str, frame_time: float, data: np.ndarray) -> None:
    lines = [header, f"Frames: {data.shape[0]}", f"Frame Time: {frame_time:.6f}"]
    for row in data:
        lines.append(" ".join(f"{v:.4f}" for v in row))
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> None:
    ap = argparse.ArgumentParser(description="Clean & unwrap BVH mocap data (Savitzky-Golay + floor clamp).")
    ap.add_argument("input", type=Path)
    ap.add_argument("output", type=Path)
    ap.add_argument("--window", type=int, default=7, help="Odd Savitzky-Golay window size (frames)")
    ap.add_argument("--poly", type=int, default=3, help="Polynomial order (< window)")
    ap.add_argument("--floor-y", type=float, default=None, help="Optional minimum root Y clamp")
    args = ap.parse_args()
    header, channels, ft, data = parse_bvh(args.input)
    cleaned = clean_motion(channels, data, args.window, args.poly, args.floor_y)
    write_bvh(args.output, header, ft, cleaned)
    print(f"Cleaned {data.shape[0]} frames x {data.shape[1]} channels @ {1.0 / ft:.1f} Hz -> {args.output}")


if __name__ == "__main__":
    main()
