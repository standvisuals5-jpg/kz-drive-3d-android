#!/usr/bin/env python3
"""
Compiles tools/gen_assets_native.c, runs it to produce core in-repo assets
(godot_project/assets/core/) and the full >= 500 MiB HD asset pack
(build_hd_assets/), and writes godot_project/data/asset_manifest.json with
exact byte sizes and SHA-256 checksums.
"""
from __future__ import annotations

import hashlib
import json
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
SRC_C = REPO_ROOT / "tools" / "gen_assets_native.c"
BIN_C = Path("/tmp/gen_assets_native")
CORE_DIR = REPO_ROOT / "godot_project" / "assets" / "core"
HD_DIR = REPO_ROOT / "build_hd_assets"
MANIFEST_PATH = REPO_ROOT / "godot_project" / "data" / "asset_manifest.json"


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        while True:
            chunk = f.read(1024 * 1024)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def main() -> int:
    for d in [CORE_DIR, HD_DIR / "maps", HD_DIR / "textures", HD_DIR / "artwork", HD_DIR / "audio"]:
        d.mkdir(parents=True, exist_ok=True)

    print("Compiling gen_assets_native.c ...")
    subprocess.run(
        ["gcc", "-O3", "-Wall", str(SRC_C), "-o", str(BIN_C), "-lm", "-lz"],
        check=True,
    )

    print("Running asset generation ...")
    subprocess.run([str(BIN_C), str(CORE_DIR), str(HD_DIR)], check=True)

    assets = []
    hd_total = 0
    core_total = 0

    for pack, base in [("core", CORE_DIR), ("hd", HD_DIR)]:
        for p in sorted(base.rglob("*")):
            if not p.is_file():
                continue
            rel = p.relative_to(REPO_ROOT).as_posix()
            sz = p.stat().st_size
            cat = p.parent.name if pack == "hd" else ("audio" if p.suffix == ".wav" else "core")
            assets.append({
                "path": rel,
                "pack": pack,
                "category": cat,
                "bytes": sz,
                "sha256": sha256_file(p),
            })
            if pack == "hd":
                hd_total += sz
            else:
                core_total += sz

    manifest = {
        "schema_version": "1.0.0",
        "pack_name": "KZ Drive 3D HD Asset Pack",
        "total_files": len(assets),
        "total_hd_bytes": hd_total,
        "total_core_bytes": core_total,
        "summary": {
            "hd_total_bytes": hd_total,
            "hd_total_mib": round(hd_total / (1024 * 1024), 2),
            "core_total_bytes": core_total,
            "core_total_mib": round(core_total / (1024 * 1024), 2),
            "combined_total_bytes": hd_total + core_total,
            "combined_total_mib": round((hd_total + core_total) / (1024 * 1024), 2),
        },
        "assets": assets,
    }
    MANIFEST_PATH.parent.mkdir(parents=True, exist_ok=True)
    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2), encoding="utf-8")

    print(f"\nManifest written -> {MANIFEST_PATH}")
    print(f"  Core pack: {core_total / (1024 * 1024):.2f} MiB")
    print(f"  HD pack:   {hd_total / (1024 * 1024):.2f} MiB")
    print(f"  Total:     {(hd_total + core_total) / (1024 * 1024):.2f} MiB ({len(assets)} files)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
