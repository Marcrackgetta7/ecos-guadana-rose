#!/usr/bin/env python3
"""Convierte clips .mp4 de Flow a Ogg Theora (.ogv) yuv420p mudo nativo para Godot 4.5.
Opcionalmente extrae el primer frame como .webp de fallback (--extract-fallback).
"""

from __future__ import annotations

import argparse
import io
import os
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_COMICS_DIR = REPO_ROOT / "game" / "assets" / "comics"


def check_ffmpeg() -> str | None:
    found = shutil.which("ffmpeg")
    if found:
        return found
    local_app = os.environ.get("LOCALAPPDATA", "")
    if local_app:
        winget_dir = Path(local_app) / "Microsoft" / "WinGet" / "Packages"
        if winget_dir.is_dir():
            for exe in winget_dir.rglob("ffmpeg.exe"):
                if exe.is_file():
                    return str(exe)
    return None


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Convierte clips .mp4 (Flow) a .ogv (Theora yuv420p) nativo Godot 4.5."
    )
    parser.add_argument(
        "--input",
        required=True,
        type=Path,
        help="Ruta al archivo .mp4 de entrada.",
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=DEFAULT_COMICS_DIR,
        help="Carpeta destino (por defecto: game/assets/comics/).",
    )
    parser.add_argument(
        "--name",
        type=str,
        default=None,
        help="Nombre base de salida sin extension (por defecto: mismo nombre del .mp4).",
    )
    parser.add_argument(
        "--extract-fallback",
        action="store_true",
        default=False,
        help="Extrae el primer frame como .webp de fallback (no sobrescribe si ya existe).",
    )
    parser.add_argument(
        "--force-fallback",
        action="store_true",
        default=False,
        help="Sobrescribe el .webp de fallback aunque ya exista.",
    )
    parser.add_argument(
        "--quality-webp",
        type=int,
        default=88,
        help="Calidad WebP para el frame de fallback (por defecto: 88).",
    )
    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()

    ffmpeg_bin = check_ffmpeg()
    if ffmpeg_bin is None:
        print("[ERROR] ffmpeg no esta instalado o no se encuentra en el PATH.")
        print("Instalalo en Windows ejecutando:")
        print("  winget install Gyan.FFmpeg")
        print("Luego reinicia la terminal y vuelve a ejecutar este script.")
        return 1

    input_path: Path = args.input
    if not input_path.exists() or not input_path.is_file():
        print(f"[ERROR] No existe el archivo de video: {input_path}")
        return 1

    output_dir: Path = args.output_dir
    output_dir.mkdir(parents=True, exist_ok=True)
    stem = args.name if args.name else input_path.stem
    ogv_path = output_dir / f"{stem}.ogv"
    webp_path = output_dir / f"{stem}.webp"

    vf_chain = (
        "scale=1280:720:force_original_aspect_ratio=decrease,"
        "pad=ceil(iw/16)*16:ceil(ih/16)*16:(ow-iw)/2:(oh-ih)/2,"
        "fps=24,setsar=1"
    )
    ogv_cmd = [
        ffmpeg_bin,
        "-y",
        "-i",
        str(input_path),
        "-an",
        "-c:v",
        "libtheora",
        "-q:v",
        "7",
        "-pix_fmt",
        "yuv420p",
        "-vf",
        vf_chain,
        str(ogv_path),
    ]
    res_ogv = subprocess.run(ogv_cmd, capture_output=True, text=True)
    if res_ogv.returncode != 0:
        print(f"[ERROR] Fallo la conversion a .ogv para {input_path.name}:")
        print(res_ogv.stderr.strip())
        return res_ogv.returncode

    ogv_kb = max(1, round(ogv_path.stat().st_size / 1024))
    print(f"[OK] Video OGV (Theora yuv420p): {ogv_path} ({ogv_kb} KB)")

    should_extract = args.force_fallback or (args.extract_fallback and not webp_path.exists())
    if should_extract:
        frame_cmd = [
            ffmpeg_bin,
            "-y",
            "-i",
            str(input_path),
            "-frames:v",
            "1",
            "-vf",
            "scale=1280:720:force_original_aspect_ratio=decrease",
            "-f",
            "image2pipe",
            "-vcodec",
            "png",
            "-",
        ]
        res_frame = subprocess.run(frame_cmd, capture_output=True)
        if res_frame.returncode != 0 or not res_frame.stdout:
            print(f"[ERROR] No se pudo extraer el primer frame de {input_path.name}.")
            return 1
        with Image.open(io.BytesIO(res_frame.stdout)) as im:
            im.convert("RGB").save(
                webp_path, format="WEBP", quality=args.quality_webp, method=6
            )
        webp_kb = max(1, round(webp_path.stat().st_size / 1024))
        print(f"[OK] Fallback WebP: {webp_path} ({webp_kb} KB)")
    elif webp_path.exists():
        print(f"[INFO] Fallback WebP existente conservado: {webp_path}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
