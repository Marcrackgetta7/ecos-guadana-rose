#!/usr/bin/env python3
"""Audita el estado de los assets finales de Fase 3:
- Retratos HD (<speaker>_<expression>.webp) en game/assets/portraits/
- Vinetas y clips comic (ch1_p01..07) referenciados en cutscene_01_tajo.json
- Sprites finales en game/assets/sprites/final/ (san, marce, drone, boss_01)

Siempre devuelve exit code 0.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Dict, List, Set, Tuple

REPO_ROOT = Path(__file__).resolve().parents[2]
GAME_ROOT = REPO_ROOT / "game"

DIALOGUES_JSON = GAME_ROOT / "data" / "dialogues" / "act1_dialogues.json"
CUTSCENE_JSON = GAME_ROOT / "data" / "cutscenes" / "cutscene_01_tajo.json"

PORTRAITS_DIR = GAME_ROOT / "assets" / "portraits"
COMICS_DIR = GAME_ROOT / "assets" / "comics"
UI_DIR = GAME_ROOT / "assets" / "ui"
SPRITES_FINAL_DIR = GAME_ROOT / "assets" / "sprites" / "final"

EXPECTED_SPRITE_DIRS = ("san", "marce", "drone", "boss_01")


def normalize_speaker_key(raw_speaker: str) -> str:
    cleaned = raw_speaker.strip()
    if cleaned == "{drone_name}":
        return "drone"
    mapping: Dict[str, str] = {
        "San": "san",
        "Marce": "marce",
        "Black": "black",
        "Sistema": "sistema",
        "Drone": "drone",
    }
    if cleaned in mapping:
        return mapping[cleaned]
    return cleaned.lower().replace(" ", "_")


def res_to_fs(res_path: str) -> Path:
    if res_path.startswith("res://"):
        return GAME_ROOT / res_path[len("res://") :]
    return GAME_ROOT / res_path


def audit_portraits() -> Tuple[List[Tuple[str, bool, str]], int, int]:
    rows: List[Tuple[str, bool, str]] = []
    if not DIALOGUES_JSON.exists():
        return rows, 0, 0

    data = json.loads(DIALOGUES_JSON.read_text(encoding="utf-8"))
    sequences = data.get("sequences", {})
    found_keys: Set[Tuple[str, str]] = set()
    for entries in sequences.values():
        if not isinstance(entries, list):
            continue
        for line in entries:
            if not isinstance(line, dict):
                continue
            speaker_raw = str(line.get("speaker", "Sistema"))
            expr = str(line.get("expression", "normal")).strip().lower()
            speaker_key = normalize_speaker_key(speaker_raw)
            found_keys.add((speaker_key, expr))

    ok_count = 0
    for speaker_key, expr in sorted(found_keys):
        filename = f"{speaker_key}_{expr}.webp"
        target = PORTRAITS_DIR / filename
        exists = target.is_file()
        if exists:
            ok_count += 1
        rows.append((filename, exists, f"game/assets/portraits/{filename}"))
    return rows, ok_count, len(rows)


def audit_comics() -> Tuple[List[Tuple[str, bool, str]], int, int]:
    rows: List[Tuple[str, bool, str]] = []
    if not CUTSCENE_JSON.exists():
        return rows, 0, 0

    data = json.loads(CUTSCENE_JSON.read_text(encoding="utf-8"))
    panels = data.get("panels", [])
    ok_count = 0
    for panel in panels:
        if not isinstance(panel, dict):
            continue
        for field in ("image_path", "video_path"):
            res_path = panel.get(field)
            if not res_path or not isinstance(res_path, str):
                continue
            filename = Path(res_path).name
            fs_comics = COMICS_DIR / filename
            fs_declared = res_to_fs(res_path)
            exists = fs_comics.is_file() or fs_declared.is_file()
            if exists:
                ok_count += 1
            note = f"game/assets/comics/{filename}"
            if fs_declared != fs_comics and not fs_comics.is_file():
                note = f"{note} (JSON: {res_path})"
            rows.append((filename, exists, note))
    return rows, ok_count, len(rows)


def audit_sprites() -> Tuple[List[Tuple[str, bool, str]], int, int]:
    rows: List[Tuple[str, bool, str]] = []
    ok_count = 0
    for name in EXPECTED_SPRITE_DIRS:
        folder = SPRITES_FINAL_DIR / name
        pngs = []
        if folder.is_dir():
            pngs = sorted(p.name for p in folder.iterdir() if p.is_file() and p.suffix.lower() == ".png")
        exists = len(pngs) > 0
        if exists:
            ok_count += 1
            detail = f"{len(pngs)} .png ({', '.join(pngs[:3])})"
        else:
            detail = f"game/assets/sprites/final/{name}/ (sin .png)"
        rows.append((name, exists, detail))
    return rows, ok_count, len(rows)


def audit_ui_cover() -> Tuple[List[Tuple[str, bool, str]], int, int]:
    filename = "title_keyart.webp"
    target = UI_DIR / filename
    exists = target.is_file()
    return [(filename, exists, f"game/assets/ui/{filename}")], (1 if exists else 0), 1


def print_section(title: str, rows: List[Tuple[str, bool, str]], ok_count: int, total: int) -> None:
    print(f"\n=== {title} ({ok_count}/{total} OK) ===")
    print(f"{'ESTADO':<12} {'ASSET':<28} DETALLE")
    print("-" * 78)
    for asset_name, exists, detail in rows:
        tag = "[OK]" if exists else "[PENDIENTE]"
        print(f"{tag:<12} {asset_name:<28} {detail}")


def main() -> int:
    print("AUDITORIA DE ASSETS - ECOS DE LA GUADANA ROSE (SPRINT-3.1)")

    portraits, p_ok, p_total = audit_portraits()
    comics, c_ok, c_total = audit_comics()
    sprites, s_ok, s_total = audit_sprites()
    ui_rows, u_ok, u_total = audit_ui_cover()

    print_section("Retratos HD (act1_dialogues.json)", portraits, p_ok, p_total)
    print_section("Vinetas y Clips Comic (cutscene_01_tajo.json)", comics, c_ok, c_total)
    print_section("Sprites Finales", sprites, s_ok, s_total)
    print_section("UI / Portada", ui_rows, u_ok, u_total)

    total_ok = p_ok + c_ok + s_ok + u_ok
    total_all = p_total + c_total + s_total + u_total
    print(f"\nRESUMEN GLOBAL: {total_ok}/{total_all} [OK] | {total_all - total_ok} [PENDIENTE]")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
