#!/usr/bin/env python3
"""
Install and SHA-256 verify the optional KZ Drive 3D HD Asset Pack (>= 500 MB)
into godot_project/assets/hd/.

Supports:
  1. Installing from a local directory or tarball (--source <dir|tar.gz>)
  2. Downloading from GitHub Releases (--url <url> or default release URL)
  3. Graceful offline fallback (never breaks core gameplay — core assets remain in godot_project/assets/)
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import sys
import tarfile
import urllib.error
import urllib.request
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
MANIFEST_PATH = REPO_ROOT / "godot_project" / "data" / "asset_manifest.json"
DEFAULT_DEST = REPO_ROOT / "godot_project" / "assets" / "hd"
DEFAULT_RELEASE_URL = (
    "https://github.com/standvisuals5-jpg/kz-drive-3d-android/releases/latest/download/"
    "kz-hd-assets-v1.0.0.tar.gz"
)


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        while True:
            chunk = f.read(1024 * 1024)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def verify_against_manifest(dest: Path, manifest: dict) -> tuple[int, int, list[str]]:
    hd_entries = [e for e in manifest.get("assets", []) if e.get("pack") == "hd"]
    ok = 0
    bad = 0
    errors: list[str] = []
    for entry in hd_entries:
        rel = entry["path"]
        # Strip leading build_hd_assets/ prefix if present
        sub = rel[len("build_hd_assets/") :] if rel.startswith("build_hd_assets/") else rel
        target = dest / sub
        if not target.is_file():
            bad += 1
            errors.append(f"MISSING: {sub}")
            continue
        actual_size = target.stat().st_size
        if actual_size != entry["bytes"]:
            bad += 1
            errors.append(f"SIZE MISMATCH: {sub} (got {actual_size}, expected {entry['bytes']})")
            continue
        actual_hash = sha256_file(target)
        if actual_hash != entry["sha256"]:
            bad += 1
            errors.append(f"SHA256 MISMATCH: {sub}")
            continue
        ok += 1
    return ok, bad, errors


def install_from_local_dir(src: Path, dest: Path) -> None:
    print(f"[install_hd_assets] Copying HD assets from {src} -> {dest}")
    dest.mkdir(parents=True, exist_ok=True)
    count = 0
    total_bytes = 0
    for item in sorted(src.rglob("*")):
        if item.is_file():
            rel = item.relative_to(src)
            out = dest / rel
            out.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(item, out)
            count += 1
            total_bytes += out.stat().st_size
    print(f"[install_hd_assets] Installed {count} files ({total_bytes / (1024 * 1024):.1f} MiB)")


def install_from_tarball(archive: Path, dest: Path) -> None:
    print(f"[install_hd_assets] Extracting {archive} -> {dest}")
    dest.mkdir(parents=True, exist_ok=True)
    with tarfile.open(archive, "r:*") as tf:
        for member in tf.getmembers():
            # Security: block path traversal
            member_path = Path(member.name)
            if member_path.is_absolute() or ".." in member_path.parts:
                raise RuntimeError(f"Unsafe tar entry rejected: {member.name}")
        tf.extractall(dest)
    print(f"[install_hd_assets] Extraction complete.")


def download_tarball(url: str, out_file: Path) -> bool:
    print(f"[install_hd_assets] Downloading HD asset pack from {url} ...")
    req = urllib.request.Request(url, headers={"User-Agent": "KZ-Drive-3D-AssetInstaller/1.0"})
    try:
        with urllib.request.urlopen(req, timeout=180) as resp:
            total = int(resp.headers.get("Content-Length", "0") or 0)
            done = 0
            out_file.parent.mkdir(parents=True, exist_ok=True)
            with out_file.open("wb") as f:
                while True:
                    chunk = resp.read(1024 * 1024)
                    if not chunk:
                        break
                    f.write(chunk)
                    done += len(chunk)
                    if total > 0:
                        pct = done * 100.0 / total
                        print(f"\r  {done / (1024*1024):.1f} / {total / (1024*1024):.1f} MiB ({pct:.1f}%)", end="", flush=True)
            print()
        return True
    except (urllib.error.URLError, TimeoutError, OSError) as exc:
        print(f"\n[install_hd_assets] Offline/network fallback: could not download HD pack ({exc}).")
        print("[install_hd_assets] Core playable assets in godot_project/assets/ remain available.")
        return False


def main() -> int:
    parser = argparse.ArgumentParser(description="Install & verify KZ Drive 3D HD Asset Pack")
    parser.add_argument("--source", type=str, default="", help="Local directory or .tar.gz archive")
    parser.add_argument("--url", type=str, default=DEFAULT_RELEASE_URL, help="Remote release tarball URL")
    parser.add_argument("--dest", type=str, default=str(DEFAULT_DEST), help="Destination directory")
    parser.add_argument("--verify-only", action="store_true", help="Only verify existing installation")
    args = parser.parse_args()

    if not MANIFEST_PATH.is_file():
        print(f"[install_hd_assets] ERROR: Manifest not found at {MANIFEST_PATH}", file=sys.stderr)
        return 1

    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    dest = Path(args.dest).resolve()

    if not args.verify_only:
        if args.source:
            src = Path(args.source).resolve()
            if src.is_dir():
                install_from_local_dir(src, dest)
            elif src.is_file() and (src.name.endswith(".tar.gz") or src.name.endswith(".tgz")):
                install_from_tarball(src, dest)
            else:
                print(f"[install_hd_assets] ERROR: Invalid --source: {src}", file=sys.stderr)
                return 1
        else:
            local_stage = REPO_ROOT / "build_hd_assets"
            if local_stage.is_dir() and any(local_stage.rglob("*")):
                install_from_local_dir(local_stage, dest)
            else:
                tmp_tar = Path("/tmp/kz-hd-assets-v1.0.0.tar.gz")
                if not download_tarball(args.url, tmp_tar):
                    return 0  # Graceful offline fallback
                try:
                    install_from_tarball(tmp_tar, dest)
                finally:
                    if tmp_tar.exists():
                        tmp_tar.unlink()

    ok, bad, errors = verify_against_manifest(dest, manifest)
    print(f"[install_hd_assets] Verification: {ok} OK, {bad} failed")
    for err in errors[:20]:
        print(f"  - {err}")
    if bad > 0:
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
