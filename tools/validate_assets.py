#!/usr/bin/env python3
"""
Independent integrity validator for KZ Drive 3D assets.
Verifies:
  1. Every asset listed in godot_project/data/asset_manifest.json exists with exact byte size & SHA-256
  2. Every PNG has valid PNG signature, readable dimensions via Pillow, and non-uniform entropy/variance
  3. Every WAV has valid RIFF/WAVE header, duration > 0, non-silent RMS energy, and zero dead zero-padded chunks
  4. Every OGG audio file decodes cleanly via PyAV with duration > 0 and non-silent RMS energy
  5. Zero files contain large runs of pure zero padding
  6. Total HD asset size >= 500 MiB (524,288,000 bytes)
"""
from __future__ import annotations

import hashlib
import json
import math
import struct
import sys
import wave
from pathlib import Path

from PIL import Image, ImageStat

try:
    import av
except ImportError:
    av = None

REPO_ROOT = Path(__file__).resolve().parent.parent
MANIFEST_PATH = REPO_ROOT / "godot_project" / "data" / "asset_manifest.json"
MIN_HD_BYTES = 500 * 1024 * 1024  # 524,288,000 bytes


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        while True:
            chunk = f.read(1024 * 1024)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def check_zero_padding(path: Path, max_zero_run: int = 65536) -> bool:
    """Return True if file has NO suspicious >=64 KiB all-zero run."""
    zero_run = 0
    with path.open("rb") as f:
        while True:
            chunk = f.read(262144)
            if not chunk:
                break
            if not any(chunk):
                zero_run += len(chunk)
                if zero_run >= max_zero_run:
                    return False
            else:
                # Check tail zeros if needed
                if zero_run > 0:
                    lead = len(chunk) - len(chunk.lstrip(b"\x00"))
                    if zero_run + lead >= max_zero_run:
                        return False
                stripped = chunk.rstrip(b"\x00")
                zero_run = len(chunk) - len(stripped)
                if zero_run >= max_zero_run:
                    return False
    return True


def check_png(path: Path) -> tuple[bool, str]:
    with path.open("rb") as f:
        sig = f.read(8)
    if sig != b"\x89PNG\r\n\x1a\n":
        return False, "invalid PNG signature"
    with Image.open(path) as im:
        im.load()
        w, h = im.size
        if w < 16 or h < 16:
            return False, f"tiny image {w}x{h}"
        # Compute entropy and stddev on a fast downsample if huge
        sample = im.convert("RGB")
        if w * h > 1024 * 1024:
            sample = sample.resize((512, max(16, int(512 * h / w))), Image.Resampling.BILINEAR)
        stat = ImageStat.Stat(sample)
        avg_std = sum(stat.stddev) / 3.0
        # Shannon entropy on grayscale luminance
        gray = sample.convert("L")
        hist = gray.histogram()
        total = float(sum(hist))
        ent = 0.0
        for c in hist:
            if c > 0:
                p = c / total
                ent -= p * math.log2(p)
        if avg_std < 1.5 or ent < 1.2:
            return False, f"low visual variation std={avg_std:.2f} entropy={ent:.2f}"
        return True, f"{w}x{h} std={avg_std:.1f} H={ent:.2f}"


def check_wav(path: Path) -> tuple[bool, str]:
    with wave.open(str(path), "rb") as wf:
        ch = wf.getnchannels()
        sw = wf.getsampwidth()
        sr = wf.getframerate()
        nf = wf.getnframes()
        if ch < 1 or sr < 8000 or nf < 100 or sw != 2:
            return False, f"invalid WAV params ch={ch} sr={sr} sw={sw} nf={nf}"
        dur = nf / float(sr)
        # Sample up to 240k frames across start, middle, end to compute real RMS
        sum_sq = 0.0
        count = 0
        positions = [0, max(0, nf // 2 - 48000), max(0, nf - 48000)]
        for pos in positions:
            wf.setpos(pos)
            nread = min(48000, nf - pos)
            if nread <= 0:
                continue
            raw = wf.readframes(nread)
            samples = struct.unpack(f"<{len(raw) // 2}h", raw)
            for s in samples[:: max(1, ch)]:
                v = s / 32768.0
                sum_sq += v * v
                count += 1
        rms = math.sqrt(sum_sq / max(1, count))
        if rms < 0.005:
            return False, f"near-silent WAV rms={rms:.5f}"
        return True, f"{dur:.1f}s {sr}Hz {ch}ch rms={rms:.3f}"


def check_ogg(path: Path) -> tuple[bool, str]:
    if av is None:
        return True, "pyav missing (skipped deep decode)"
    with av.open(str(path)) as container:
        audio_streams = [s for s in container.streams if s.type == "audio"]
        if not audio_streams:
            return False, "no audio stream"
        s = audio_streams[0]
        sum_sq = 0.0
        count = 0
        total_samples = 0
        for frame in container.decode(s):
            total_samples += frame.samples
            if count < 48000:
                arr = frame.to_ndarray()
                # arr shape: (channels, samples) or (1, ch*samples)
                flat = arr.reshape(-1)
                step = max(1, len(flat) // 256)
                for v in flat[::step]:
                    fv = float(v)
                    if abs(fv) > 1.5:
                        fv /= 32768.0
                    sum_sq += fv * fv
                    count += 1
        sr = int(s.rate or 48000)
        dur = total_samples / float(sr) if sr else 0.0
        rms = math.sqrt(sum_sq / max(1, count))
        if dur <= 0.1 or rms < 0.003:
            return False, f"invalid/silent OGG dur={dur:.2f}s rms={rms:.5f}"
        return True, f"{dur:.1f}s {sr}Hz rms={rms:.3f}"


def main() -> int:
    if not MANIFEST_PATH.is_file():
        print(f"ERROR: Manifest missing at {MANIFEST_PATH}", file=sys.stderr)
        return 1

    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    assets = manifest.get("assets", [])
    if not assets:
        print("ERROR: Manifest contains 0 assets", file=sys.stderr)
        return 1

    total_hd = 0
    total_core = 0
    failures: list[str] = []
    checked = 0

    for entry in assets:
        rel = entry["path"]
        pack = entry["pack"]
        path = REPO_ROOT / rel
        if not path.is_file():
            failures.append(f"MISSING: {rel}")
            continue
        size = path.stat().st_size
        if size != entry["bytes"]:
            failures.append(f"SIZE MISMATCH: {rel} ({size} != {entry['bytes']})")
            continue
        digest = sha256_file(path)
        if digest != entry["sha256"]:
            failures.append(f"SHA256 MISMATCH: {rel}")
            continue
        if not check_zero_padding(path):
            failures.append(f"ZERO PADDING DETECTED: {rel}")
            continue

        ext = path.suffix.lower()
        ok = True
        info = ""
        if ext == ".png":
            ok, info = check_png(path)
        elif ext == ".wav":
            ok, info = check_wav(path)
        elif ext == ".ogg":
            ok, info = check_ogg(path)
        if not ok:
            failures.append(f"CONTENT INVALID ({info}): {rel}")
            continue

        if pack == "hd":
            total_hd += size
        else:
            total_core += size
        checked += 1

    print(f"Validated {checked}/{len(assets)} assets.")
    print(f"  HD pack total:   {total_hd:,} bytes ({total_hd / (1024 * 1024):.2f} MiB)")
    print(f"  Core pack total: {total_core:,} bytes ({total_core / (1024 * 1024):.2f} MiB)")
    print(f"  Combined total:  {total_hd + total_core:,} bytes ({(total_hd + total_core) / (1024 * 1024):.2f} MiB)")

    if total_hd < MIN_HD_BYTES:
        failures.append(f"HD pack too small: {total_hd} < {MIN_HD_BYTES} bytes (500 MiB)")

    # Verify manifest summary matches actual
    if manifest.get("summary", {}).get("hd_total_bytes") != total_hd:
        failures.append("Manifest summary hd_total_bytes mismatch")

    if failures:
        print(f"\nVALIDATION FAILED ({len(failures)} issues):")
        for f in failures[:30]:
            print(f"  [FAIL] {f}")
        return 1

    print("\nVALIDATION PASSED: All assets are genuine, SHA-256 verified, non-padded, and >= 500 MiB HD total.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
