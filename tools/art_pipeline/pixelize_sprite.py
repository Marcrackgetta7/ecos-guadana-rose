#!/usr/bin/env python3
"""Convierte imágenes en sprites pixel-art limpios alineados a la paleta Tecno-Ki 26."""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image

PALETTE_PATH: Path = Path(__file__).resolve().parent / "palette_tecno_ki.json"


def parse_hex_color(hex_str: str) -> tuple[int, int, int]:
    """Convierte un color hexadecimal (#RRGGBB o RRGGBB) a una tupla RGB."""
    cleaned: str = hex_str.strip().lstrip("#")
    if len(cleaned) != 6:
        raise ValueError(f"Color hexadecimal inválido: {hex_str!r}. Usa formato #RRGGBB.")
    try:
        r = int(cleaned[0:2], 16)
        g = int(cleaned[2:4], 16)
        b = int(cleaned[4:6], 16)
    except ValueError as exc:
        raise ValueError(f"Color hexadecimal inválido: {hex_str!r}.") from exc
    return (r, g, b)


def load_palette(palette_path: Path = PALETTE_PATH) -> np.ndarray:
    """Carga los colores RGB de flat_hex desde palette_tecno_ki.json."""
    with palette_path.open("r", encoding="utf-8") as handle:
        data: dict[str, object] = json.load(handle)
    flat_hex = data.get("flat_hex")
    if not isinstance(flat_hex, list) or not flat_hex:
        raise ValueError(f"La paleta en {palette_path} no contiene una lista 'flat_hex' válida.")
    colors: list[tuple[int, int, int]] = [parse_hex_color(str(code)) for code in flat_hex]
    return np.array(colors, dtype=np.uint8)


def enforce_binary_alpha(pixels: np.ndarray, threshold: int = 128) -> np.ndarray:
    """Convierte el canal alfa a binario (0 o 255) y limpia el RGB de píxeles transparentes."""
    result: np.ndarray = pixels.copy()
    opaque_mask: np.ndarray = result[:, :, 3] >= threshold
    result[:, :, 3] = np.where(opaque_mask, 255, 0).astype(np.uint8)
    result[~opaque_mask, :3] = 0
    return result


def remove_background(
    pixels: np.ndarray,
    bg_rgb: tuple[int, int, int],
    tolerance: int,
) -> np.ndarray:
    """Elimina píxeles cuya distancia euclidiana RGB al color de fondo sea <= tolerance."""
    result: np.ndarray = pixels.copy()
    rgb: np.ndarray = result[:, :, :3].astype(np.int32)
    target: np.ndarray = np.array(bg_rgb, dtype=np.int32)
    distances: np.ndarray = np.linalg.norm(rgb - target, axis=2)
    bg_mask: np.ndarray = distances <= tolerance
    result[bg_mask, 3] = 0
    return result


def quantize_to_palette(pixels: np.ndarray, palette: np.ndarray) -> np.ndarray:
    """Mapea cada píxel opaco al color más cercano de la paleta usando distancia euclidiana RGB."""
    result: np.ndarray = pixels.copy()
    opaque_mask: np.ndarray = result[:, :, 3] == 255
    if not np.any(opaque_mask):
        return result

    opaque_rgb: np.ndarray = result[opaque_mask, :3].astype(np.int32)
    palette_i32: np.ndarray = palette.astype(np.int32)
    # Distancia euclidiana al cuadrado entre cada píxel opaco y cada color de la paleta.
    diff: np.ndarray = opaque_rgb[:, np.newaxis, :] - palette_i32[np.newaxis, :, :]
    sq_distances: np.ndarray = np.sum(diff * diff, axis=2)
    nearest_indices: np.ndarray = np.argmin(sq_distances, axis=1)
    result[opaque_mask, :3] = palette[nearest_indices]
    return result


def resize_sprite(image: Image.Image, size: int, square: bool) -> Image.Image:
    """Redimensiona usando NEAREST manteniendo proporción o centrando en lienzo cuadrado."""
    if size <= 0:
        raise ValueError(f"--size debe ser un entero positivo, se recibió {size}.")

    orig_w, orig_h = image.size
    if orig_w == 0 or orig_h == 0:
        raise ValueError("La imagen de entrada tiene dimensiones inválidas.")

    scale: float = size / max(orig_w, orig_h)
    new_w: int = max(1, round(orig_w * scale))
    new_h: int = max(1, round(orig_h * scale))
    resized: Image.Image = image.resize((new_w, new_h), resample=Image.Resampling.NEAREST)

    if not square:
        return resized

    canvas: Image.Image = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    offset_x: int = (size - new_w) // 2
    offset_y: int = (size - new_h) // 2
    canvas.paste(resized, (offset_x, offset_y), resized)
    return canvas


def build_parser() -> argparse.ArgumentParser:
    """Construye el parser de argumentos CLI."""
    parser = argparse.ArgumentParser(
        description="Procesa un sprite pixel-art: elimina fondo, redimensiona (NEAREST) y cuantiza a Tecno-Ki 26."
    )
    parser.add_argument("--input", required=True, type=Path, help="Ruta de la imagen de entrada.")
    parser.add_argument("--output", required=True, type=Path, help="Ruta del PNG de salida.")
    parser.add_argument(
        "--size",
        type=int,
        default=None,
        help="Tamaño objetivo en píxeles (ej. 16 o 32). Opcional.",
    )
    parser.add_argument(
        "--square",
        action="store_true",
        help="Con --size, ajusta el sprite centrado en un lienzo cuadrado transparente de SIZExSIZE.",
    )
    parser.add_argument(
        "--remove-bg",
        type=str,
        default="#FF00FF",
        help="Color hex de fondo a eliminar (default: #FF00FF). Usa 'none' o '' para omitir.",
    )
    parser.add_argument(
        "--tolerance",
        type=int,
        default=30,
        help="Tolerancia de distancia euclidiana RGB para --remove-bg (default: 30).",
    )
    parser.add_argument(
        "--quantize",
        action="store_true",
        help="Mapea cada píxel opaco al color más cercano de palette_tecno_ki.json.",
    )
    return parser


def main() -> None:
    """Punto de entrada principal del script."""
    args = build_parser().parse_args()
    input_path: Path = args.input
    output_path: Path = args.output

    if not input_path.is_file():
        raise FileNotFoundError(f"No se encontró la imagen de entrada: {input_path}")

    with Image.open(input_path) as raw_img:
        rgba_img: Image.Image = raw_img.convert("RGBA")

    pixels: np.ndarray = np.array(rgba_img, dtype=np.uint8)

    bg_arg: str = args.remove_bg.strip()
    if bg_arg and bg_arg.lower() != "none":
        bg_rgb: tuple[int, int, int] = parse_hex_color(bg_arg)
        pixels = remove_background(pixels, bg_rgb=bg_rgb, tolerance=args.tolerance)

    pixels = enforce_binary_alpha(pixels)
    processed_img: Image.Image = Image.fromarray(pixels, mode="RGBA")

    if args.size is not None:
        processed_img = resize_sprite(processed_img, size=args.size, square=args.square)
        pixels = enforce_binary_alpha(np.array(processed_img, dtype=np.uint8))
    else:
        pixels = np.array(processed_img, dtype=np.uint8)

    if args.quantize:
        palette: np.ndarray = load_palette()
        pixels = quantize_to_palette(pixels, palette=palette)

    final_img: Image.Image = Image.fromarray(pixels, mode="RGBA")
    output_path.parent.mkdir(parents=True, exist_ok=True)
    final_img.save(output_path, format="PNG")
    print(f"Sprite guardado en {output_path} ({final_img.size[0]}x{final_img.size[1]} px)")


if __name__ == "__main__":
    main()
