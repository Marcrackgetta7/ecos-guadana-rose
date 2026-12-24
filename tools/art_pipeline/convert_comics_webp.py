#!/usr/bin/env python3
"""Convierte paneles de cómic (.png/.jpg/.jpeg) a WebP 1280x720 (16:9) reportando ahorro de peso."""

from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageOps

TARGET_SIZE: tuple[int, int] = (1280, 720)
SUPPORTED_EXTENSIONS: frozenset[str] = frozenset({".png", ".jpg", ".jpeg"})
BACKGROUND_RGB: tuple[int, int, int] = (11, 11, 18)  # #0B0B12 (Obsidiana)


def to_rgb_clean(image: Image.Image) -> Image.Image:
    """Convierte a RGB componiendo transparencias sobre el fondo #0B0B12."""
    if image.mode in ("RGBA", "LA") or (image.mode == "P" and "transparency" in image.info):
        rgba: Image.Image = image.convert("RGBA")
        background: Image.Image = Image.new("RGBA", rgba.size, (*BACKGROUND_RGB, 255))
        return Image.alpha_composite(background, rgba).convert("RGB")
    return image.convert("RGB")


def convert_image_to_webp(src_path: Path, dst_path: Path, quality: int) -> tuple[float, float]:
    """Recorta/ajusta centrado a 1280x720 con LANCZOS y exporta a WebP."""
    with Image.open(src_path) as raw_img:
        rgb_img: Image.Image = to_rgb_clean(raw_img)
        fitted_img: Image.Image = ImageOps.fit(
            rgb_img,
            TARGET_SIZE,
            method=Image.Resampling.LANCZOS,
            centering=(0.5, 0.5),
        )
        dst_path.parent.mkdir(parents=True, exist_ok=True)
        fitted_img.save(dst_path, format="WEBP", quality=quality, method=6)

    orig_kb: float = src_path.stat().st_size / 1024.0
    out_kb: float = dst_path.stat().st_size / 1024.0
    return orig_kb, out_kb


def build_parser() -> argparse.ArgumentParser:
    """Construye el parser de argumentos CLI."""
    parser = argparse.ArgumentParser(
        description="Ajusta imágenes a 1280x720 (16:9) con LANCZOS y las exporta a WebP."
    )
    parser.add_argument("--input-dir", required=True, type=Path, help="Carpeta con imágenes fuente.")
    parser.add_argument("--output-dir", required=True, type=Path, help="Carpeta de salida para .webp.")
    parser.add_argument(
        "--quality",
        type=int,
        default=85,
        help="Calidad WebP de 0 a 100 (default: 85).",
    )
    return parser


def main() -> None:
    """Punto de entrada principal del script."""
    args = build_parser().parse_args()
    input_dir: Path = args.input_dir
    output_dir: Path = args.output_dir
    quality: int = args.quality

    if not input_dir.is_dir():
        raise FileNotFoundError(f"La carpeta de entrada no existe: {input_dir}")
    if not (0 <= quality <= 100):
        raise ValueError(f"--quality debe estar entre 0 y 100, se recibió {quality}.")

    sources: list[Path] = sorted(
        path
        for path in input_dir.iterdir()
        if path.is_file() and path.suffix.lower() in SUPPORTED_EXTENSIONS
    )

    if not sources:
        print(f"No se encontraron imágenes (.png/.jpg/.jpeg) en {input_dir}.")
        return

    output_dir.mkdir(parents=True, exist_ok=True)
    total_orig_kb: float = 0.0
    total_out_kb: float = 0.0

    for src_path in sources:
        dst_path: Path = output_dir / f"{src_path.stem}.webp"
        orig_kb, out_kb = convert_image_to_webp(src_path, dst_path, quality=quality)
        saved_kb: float = orig_kb - out_kb
        saved_pct: float = (saved_kb / orig_kb * 100.0) if orig_kb > 0.0 else 0.0
        total_orig_kb += orig_kb
        total_out_kb += out_kb
        print(
            f"{src_path.name} -> {dst_path.name}: "
            f"{orig_kb:.1f} KB -> {out_kb:.1f} KB "
            f"(ahorro: {saved_kb:+.1f} KB, {saved_pct:+.1f}%)"
        )

    total_saved_kb: float = total_orig_kb - total_out_kb
    total_saved_pct: float = (total_saved_kb / total_orig_kb * 100.0) if total_orig_kb > 0.0 else 0.0
    print(
        f"TOTAL ({len(sources)} archivo(s)): "
        f"{total_orig_kb:.1f} KB -> {total_out_kb:.1f} KB "
        f"(ahorro: {total_saved_kb:+.1f} KB, {total_saved_pct:+.1f}%)"
    )


if __name__ == "__main__":
    main()
