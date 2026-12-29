#!/usr/bin/env python3
"""Convierte retratos HD (512x512) y vinetas de comic 16:9 (1600x900) a WebP optimizado."""

from __future__ import annotations

import argparse
import sys
from pathlib import Path
from typing import List, Tuple

from PIL import Image, ImageOps

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_PORTRAITS_DIR = REPO_ROOT / "game" / "assets" / "portraits"
DEFAULT_COMICS_DIR = REPO_ROOT / "game" / "assets" / "comics"
DEFAULT_UI_DIR = REPO_ROOT / "game" / "assets" / "ui"
SUPPORTED_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".bmp"}


def mode_config(mode: str) -> Tuple[Tuple[int, int], Path]:
    if mode == "portrait":
        return (512, 512), DEFAULT_PORTRAITS_DIR
    if mode == "cover":
        return (1920, 1080), DEFAULT_UI_DIR
    return (1600, 900), DEFAULT_COMICS_DIR


def collect_inputs(input_path: Path) -> List[Path]:
    if input_path.is_file():
        return [input_path]
    return sorted(
        p
        for p in input_path.iterdir()
        if p.is_file() and p.suffix.lower() in SUPPORTED_EXTS
    )


def convert_image(
    src_path: Path,
    dst_path: Path,
    target_size: Tuple[int, int],
    quality: int,
) -> Tuple[int, int]:
    with Image.open(src_path) as im:
        has_alpha = im.mode in ("RGBA", "LA") or (
            im.mode == "P" and "transparency" in im.info
        )
        converted = im.convert("RGBA" if has_alpha else "RGB")
        fitted = ImageOps.fit(
            converted,
            target_size,
            method=Image.Resampling.LANCZOS,
            centering=(0.5, 0.5),
        )
        dst_path.parent.mkdir(parents=True, exist_ok=True)
        fitted.save(dst_path, format="WEBP", quality=quality, method=6)

    src_kb = max(1, round(src_path.stat().st_size / 1024))
    dst_kb = max(1, round(dst_path.stat().st_size / 1024))
    return src_kb, dst_kb


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Exporta retratos HD (512x512) y vinetas 16:9 (1600x900) en WebP para Godot 4.5."
    )
    parser.add_argument(
        "--mode",
        required=True,
        choices=("portrait", "panel", "cover"),
        help="portrait -> 512x512 portraits/ | panel -> 1600x900 comics/ | cover -> 1920x1080 ui/",
    )
    parser.add_argument(
        "--input",
        required=True,
        type=Path,
        help="Archivo de imagen o carpeta de imagenes a procesar.",
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=None,
        help="Carpeta de salida opcional (sobrescribe el destino por defecto del modo).",
    )
    parser.add_argument(
        "--name",
        type=str,
        default=None,
        help="Nombre de archivo sin extension cuando --input es un unico archivo.",
    )
    parser.add_argument(
        "--quality",
        type=int,
        default=88,
        help="Calidad WebP (1-100, por defecto: 88).",
    )
    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()

    input_path: Path = args.input
    if not input_path.exists():
        print(f"[ERROR] No existe la ruta de entrada: {input_path}", file=sys.stderr)
        return 1

    target_size, default_dir = mode_config(args.mode)
    out_dir: Path = args.output_dir if args.output_dir is not None else default_dir
    files = collect_inputs(input_path)

    if not files:
        print(f"[ERROR] No se encontraron imagenes validas en: {input_path}", file=sys.stderr)
        return 1

    if args.name and len(files) > 1:
        print("[ERROR] --name solo se puede usar cuando --input es un unico archivo.", file=sys.stderr)
        return 1

    total_src = 0
    total_dst = 0
    for src in files:
        stem = args.name if args.name else src.stem
        dst = out_dir / f"{stem}.webp"
        src_kb, dst_kb = convert_image(src, dst, target_size, args.quality)
        total_src += src_kb
        total_dst += dst_kb
        print(
            f"[OK] {src.name} -> {dst} ({target_size[0]}x{target_size[1]}, q={args.quality}) "
            f"| {src_kb} KB -> {dst_kb} KB"
        )

    print(f"Total procesado: {len(files)} archivo(s) | {total_src} KB -> {total_dst} KB")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
