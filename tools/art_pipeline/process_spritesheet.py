#!/usr/bin/env python3
"""Procesa carpetas de frames PNG o tiras horizontales en un spritesheet limpio para Godot 4.5.

- Recorta bordes transparentes por frame.
- Reescala manteniendo proporcion dentro de --frame-size WxH (NEAREST por defecto).
- Alinea el pixel opaco mas bajo exactamente al borde inferior (--bottom-align, activo por defecto).
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path
from typing import List, Tuple

from PIL import Image


def parse_frame_size(value: str) -> Tuple[int, int]:
    cleaned = value.lower().strip()
    if "x" not in cleaned:
        raise argparse.ArgumentTypeError("El formato debe ser WxH (ej. 32x32 o 48x48).")
    parts = cleaned.split("x", 1)
    try:
        width = int(parts[0])
        height = int(parts[1])
    except ValueError as exc:
        raise argparse.ArgumentTypeError("Ancho y alto deben ser enteros positivos.") from exc
    if width <= 0 or height <= 0:
        raise argparse.ArgumentTypeError("Ancho y alto deben ser mayores que 0.")
    return width, height


def trim_transparent(img: Image.Image, alpha_threshold: int) -> Image.Image:
    rgba = img.convert("RGBA")
    alpha = rgba.getchannel("A")
    mask = alpha.point(lambda a: 255 if a > alpha_threshold else 0)
    bbox = mask.getbbox()
    if bbox is None:
        return rgba
    return rgba.crop(bbox)


def fit_frame(
    frame: Image.Image,
    target_w: int,
    target_h: int,
    resample: Image.Resampling,
    bottom_align: bool,
    alpha_threshold: int,
) -> Image.Image:
    trimmed = trim_transparent(frame, alpha_threshold)
    src_w, src_h = trimmed.size

    if src_w == 0 or src_h == 0:
        return Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))

    scale = min(target_w / src_w, target_h / src_h)
    new_w = max(1, int(round(src_w * scale)))
    new_h = max(1, int(round(src_h * scale)))

    resized = trimmed.resize((new_w, new_h), resample=resample)
    canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))

    offset_x = (target_w - new_w) // 2
    if bottom_align:
        offset_y = target_h - new_h
    else:
        offset_y = (target_h - new_h) // 2

    canvas.alpha_composite(resized, dest=(offset_x, offset_y))
    return canvas


def load_frames_from_dir(input_dir: Path) -> List[Image.Image]:
    png_files = sorted(
        p for p in input_dir.iterdir() if p.is_file() and p.suffix.lower() == ".png"
    )
    if not png_files:
        raise ValueError(f"No se encontraron archivos .png en: {input_dir}")
    frames: List[Image.Image] = []
    for path in png_files:
        with Image.open(path) as im:
            frames.append(im.convert("RGBA"))
    return frames


def load_frames_from_strip(
    strip_path: Path, frame_count: int | None, input_frame_size: Tuple[int, int] | None
) -> List[Image.Image]:
    with Image.open(strip_path) as im:
        strip = im.convert("RGBA")

    strip_w, strip_h = strip.size
    if input_frame_size is not None:
        in_w, in_h = input_frame_size
        count = max(1, strip_w // in_w)
        frames: List[Image.Image] = []
        for idx in range(count):
            left = idx * in_w
            box = (left, 0, min(strip_w, left + in_w), min(strip_h, in_h))
            frames.append(strip.crop(box))
        return frames

    if frame_count is None:
        frame_count = max(1, round(strip_w / max(1, strip_h)))

    if frame_count <= 0:
        raise ValueError("--frames debe ser mayor que 0.")

    cell_w = strip_w / frame_count
    frames = []
    for idx in range(frame_count):
        left = int(round(idx * cell_w))
        right = int(round((idx + 1) * cell_w))
        frames.append(strip.crop((left, 0, right, strip_h)))
    return frames


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Genera un spritesheet horizontal alineado al borde inferior para Godot 4.5."
    )
    parser.add_argument(
        "--input",
        required=True,
        type=Path,
        help="Carpeta con frames .png o archivo .png de tira horizontal.",
    )
    parser.add_argument(
        "--output",
        required=True,
        type=Path,
        help="Ruta del archivo .png de salida.",
    )
    parser.add_argument(
        "--frame-size",
        type=parse_frame_size,
        default=(32, 32),
        help="Tamano de cada frame final WxH (por defecto: 32x32).",
    )
    parser.add_argument(
        "--filter",
        choices=("NEAREST", "LANCZOS"),
        default="NEAREST",
        help="Filtro de reescalado (por defecto: NEAREST).",
    )
    parser.add_argument(
        "--frames",
        type=int,
        default=None,
        help="Numero de frames si --input es una tira horizontal.",
    )
    parser.add_argument(
        "--input-frame-size",
        type=parse_frame_size,
        default=None,
        help="Tamano WxH del frame de entrada si --input es una tira horizontal.",
    )
    parser.add_argument(
        "--alpha-threshold",
        type=int,
        default=16,
        help="Umbral minimo de alfa (0-255) para considerar un pixel opaco (por defecto: 16).",
    )
    parser.add_argument(
        "--bottom-align",
        dest="bottom_align",
        action="store_true",
        default=True,
        help="Alinea el pixel opaco mas bajo al borde inferior del frame (activo por defecto).",
    )
    parser.add_argument(
        "--no-bottom-align",
        dest="bottom_align",
        action="store_false",
        help="Centra verticalmente en lugar de alinear al borde inferior.",
    )
    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()

    input_path: Path = args.input
    output_path: Path = args.output
    target_w, target_h = args.frame_size
    resample = (
        Image.Resampling.NEAREST if args.filter == "NEAREST" else Image.Resampling.LANCZOS
    )

    if not input_path.exists():
        print(f"[ERROR] No existe la ruta de entrada: {input_path}", file=sys.stderr)
        return 1

    try:
        if input_path.is_dir():
            raw_frames = load_frames_from_dir(input_path)
        else:
            raw_frames = load_frames_from_strip(
                input_path, args.frames, args.input_frame_size
            )
    except ValueError as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        return 1

    processed = [
        fit_frame(
            frame=f,
            target_w=target_w,
            target_h=target_h,
            resample=resample,
            bottom_align=args.bottom_align,
            alpha_threshold=args.alpha_threshold,
        )
        for f in raw_frames
    ]

    frame_count = len(processed)
    sheet_w = frame_count * target_w
    sheet_h = target_h
    sheet = Image.new("RGBA", (sheet_w, sheet_h), (0, 0, 0, 0))

    for idx, frame in enumerate(processed):
        sheet.alpha_composite(frame, dest=(idx * target_w, 0))

    output_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(output_path, format="PNG")

    align_label = "bottom-align (0 px flotacion)" if args.bottom_align else "center-align"
    print(f"[OK] Spritesheet exportado: {output_path}")
    print(f"     Frames: {frame_count} | Frame: {target_w}x{target_h} | Filtro: {args.filter} | {align_label}")
    print(f"     Tamano final: {sheet_w}x{sheet_h} px")
    print(
        f"     Godot Sprite2D/AnimatedSprite2D: hframes={frame_count}, vframes=1, "
        f"offset=Vector2(0, -{target_h // 2}), texture_filter=NEAREST"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
