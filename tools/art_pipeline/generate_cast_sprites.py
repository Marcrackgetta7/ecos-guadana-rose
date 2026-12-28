#!/usr/bin/env python3
"""Genera spritesheets pixel-art definitivos del elenco (Ecos de la Guadana Rose).

- Estilo indie 16-bit con contorno #0D0D18 y sombreado 2-3 tonos.
- Alineacion exacta al borde inferior (y = frame_h - 1, 0 px margen vacio abajo)
  para personajes terrestres (San, Marce, Boss 01).
"""

from __future__ import annotations

from pathlib import Path
from typing import Dict, List, Tuple

from PIL import Image, ImageDraw

REPO_ROOT = Path(__file__).resolve().parents[2]
FINAL_ROOT = REPO_ROOT / "game" / "assets" / "sprites" / "final"

OUTLINE = (13, 13, 24, 255)  # #0D0D18
TRANSPARENT = (0, 0, 0, 0)

# Paleta San
SAN_SKIN = (242, 204, 184, 255)
SAN_SKIN_SHADE = (212, 165, 146, 255)
SAN_HAIR = (28, 22, 42, 255)
SAN_HAIR_HI = (56, 42, 82, 255)
SAN_EYE = (0, 229, 255, 255)
SAN_JACKET = (27, 30, 43, 255)  # #1B1E2B
SAN_JACKET_HI = (46, 52, 74, 255)
SAN_ROSE = (255, 42, 133, 255)  # #FF2A85
SAN_ROSE_HI = (255, 168, 208, 255)
SAN_CYAN = (0, 229, 255, 255)  # #00E5FF
SAN_CYAN_HI = (180, 250, 255, 255)
SAN_PANTS = (20, 20, 32, 255)
SAN_PANTS_HI = (36, 38, 56, 255)
SAN_BOOT = (18, 16, 28, 255)

# Paleta Marce
MARCE_SKIN = (232, 192, 168, 255)
MARCE_SKIN_SHADE = (198, 152, 128, 255)
MARCE_HAIR = (26, 24, 38, 255)
MARCE_HAIR_HI = (52, 50, 74, 255)
MARCE_HOODIE = (30, 41, 59, 255)  # #1E293B
MARCE_HOODIE_HI = (51, 65, 85, 255)
MARCE_CYAN = (56, 189, 248, 255)  # #38BDF8
MARCE_PANTS = (18, 22, 36, 255)
MARCE_TOOL = (245, 184, 46, 255)  # #F5B82E

# Paleta Drone (Mini-Marce)
DRONE_BODY = (22, 22, 34, 255)  # #161622
DRONE_BODY_HI = (40, 42, 62, 255)
DRONE_GOLD = (245, 184, 46, 255)  # #F5B82E
DRONE_GOLD_HI = (255, 224, 102, 255)  # #FFE066
DRONE_VISOR_BG = (10, 22, 36, 255)
DRONE_CYAN = (0, 229, 255, 255)
DRONE_ROSE = (255, 42, 133, 255)
DRONE_RED = (255, 42, 75, 255)
DRONE_GREEN = (74, 222, 128, 255)  # #4ADE80
DRONE_WHITE = (255, 255, 255, 255)

# Paleta Boss 01 (El Centinela del Tajo)
BOSS_ARMOR = (26, 21, 38, 255)  # #1A1526
BOSS_ARMOR_HI = (52, 42, 74, 255)
BOSS_STEEL = (74, 68, 96, 255)
BOSS_ROSE = (255, 42, 133, 255)  # #FF2A85
BOSS_ROSE_DARK = (155, 29, 74, 255)  # #9B1D4A
BOSS_EDGE = (255, 228, 238, 255)  # #FFE4EE
BOSS_CORE = (255, 120, 180, 255)


def add_outline(img: Image.Image, color: Tuple[int, int, int, int] = OUTLINE) -> Image.Image:
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] > 0:
                continue
            has_neighbor = False
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 0:
                    has_neighbor = True
                    break
            if has_neighbor:
                dst[x, y] = color
    return out


def align_bottom(img: Image.Image, target_w: int, target_h: int) -> Image.Image:
    alpha = img.getchannel("A")
    bbox = alpha.getbbox()
    canvas = Image.new("RGBA", (target_w, target_h), TRANSPARENT)
    if bbox is None:
        return canvas
    cropped = img.crop(bbox)
    cw, ch = cropped.size
    if cw > target_w or ch > target_h:
        scale = min(target_w / cw, target_h / ch)
        cw = max(1, int(round(cw * scale)))
        ch = max(1, int(round(ch * scale)))
        cropped = cropped.resize((cw, ch), Image.Resampling.NEAREST)
    x0 = (target_w - cw) // 2
    y0 = target_h - ch
    canvas.alpha_composite(cropped, (x0, y0))
    return canvas


def px(d: ImageDraw.ImageDraw, x: int, y: int, c: Tuple[int, int, int, int]) -> None:
    d.point((x, y), fill=c)


def rect(d: ImageDraw.ImageDraw, x0: int, y0: int, x1: int, y1: int, c: Tuple[int, int, int, int]) -> None:
    d.rectangle((min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1)), fill=c)


def save_sheet(folder: Path, filename: str, frames: List[Image.Image]) -> None:
    folder.mkdir(parents=True, exist_ok=True)
    fw, fh = frames[0].size
    sheet = Image.new("RGBA", (fw * len(frames), fh), TRANSPARENT)
    for idx, frame in enumerate(frames):
        sheet.alpha_composite(frame, (idx * fw, 0))
    sheet.save(folder / filename, format="PNG")


# ---------------------------------------------------------------------------
# SAN (32x32, ~21 px tall, bottom aligned)
# ---------------------------------------------------------------------------
def draw_san_frame(
    pose: str,
    phase: int,
) -> Image.Image:
    img = Image.new("RGBA", (32, 32), TRANSPARENT)
    d = ImageDraw.Draw(img)

    bob = 0
    lean = 0
    hair_sway = 0
    leg_l = (13, 25, 14, 29)
    leg_r = (17, 25, 18, 29)
    arm_y = 18
    gaunt_x = 20
    gaunt_y = 20
    glow_bright = phase % 2 == 0
    jacket_flare = 0

    if pose == "idle":
        bob = 1 if phase in (1, 2) else 0
        hair_sway = -1 if phase == 2 else 0
    elif pose == "walk":
        bob = 1 if phase in (1, 4) else 0
        hair_sway = -1 if phase % 2 == 0 else 1
        stride = [(-3, 2), (-1, 1), (1, -1), (3, -2), (1, -1), (-1, 1)][phase]
        leg_l = (13 + stride[0], 25 + bob, 14 + stride[0], 29)
        leg_r = (17 + stride[1], 25 + bob, 18 + stride[1], 29)
        gaunt_x = 20 + (1 if phase in (0, 1, 5) else -1)
        jacket_flare = 1 if phase in (0, 3) else 0
    elif pose == "jump":
        if phase == 0:
            bob = -1
            hair_sway = -2
            leg_l = (12, 24, 14, 28)
            leg_r = (17, 25, 19, 29)
            gaunt_y = 17
        else:
            bob = 0
            hair_sway = -3
            jacket_flare = 2
            leg_l = (12, 25, 13, 29)
            leg_r = (18, 24, 19, 28)
            gaunt_y = 16
    elif pose == "dash":
        lean = 3
        bob = 2
        hair_sway = -4
        jacket_flare = 3
        leg_l = (9, 26, 13, 28)
        leg_r = (15, 27, 19, 29)
        gaunt_x = 23
        gaunt_y = 19
    elif pose == "melee":
        lean = 1 if phase >= 1 else -1
        bob = 1 if phase == 1 else 0
        hair_sway = -2 if phase >= 1 else 1
        gaunt_x = [17, 22, 23, 20][phase]
        gaunt_y = [16, 18, 20, 20][phase]
        if phase in (1, 2):
            leg_l = (11, 25, 13, 29)
            leg_r = (19, 25, 21, 29)
    elif pose == "ki":
        lean = 1 if phase == 2 else 0
        hair_sway = -1 if phase >= 1 else 0
        gaunt_x = [19, 21, 22][phase]
        gaunt_y = [18, 18, 18][phase]

    # Hair back (wavy dark hair)
    rect(d, 10 + lean + hair_sway, 12 + bob, 14 + lean, 22 + bob, SAN_HAIR)
    rect(d, 9 + lean + hair_sway, 14 + bob, 11 + lean, 20 + bob, SAN_HAIR)
    px(d, 10 + lean + hair_sway, 13 + bob, SAN_HAIR_HI)
    px(d, 11 + lean, 16 + bob, SAN_HAIR_HI)

    # Legs / pants & boots
    rect(d, leg_l[0], leg_l[1], leg_l[2], leg_l[3] - 1, SAN_PANTS)
    rect(d, leg_l[0], leg_l[3] - 1, leg_l[2] + 1, leg_l[3], SAN_BOOT)
    px(d, leg_l[0], leg_l[1] + 1, SAN_PANTS_HI)
    rect(d, leg_r[0], leg_r[1], leg_r[2], leg_r[3] - 1, SAN_PANTS)
    rect(d, leg_r[0], leg_r[3] - 1, leg_r[2] + 1, leg_r[3], SAN_BOOT)
    px(d, leg_r[0], leg_r[1] + 1, SAN_PANTS_HI)

    # Techwear Jacket
    rect(d, 12 + lean, 17 + bob, 19 + lean, 24 + bob, SAN_JACKET)
    rect(d, 13 + lean, 17 + bob, 17 + lean, 20 + bob, SAN_JACKET_HI)
    # Jacket tail flare
    if jacket_flare > 0:
        rect(d, 12 + lean - jacket_flare, 22 + bob, 13 + lean, 24 + bob, SAN_JACKET)
    # Crimson rose accents
    rect(d, 13 + lean, 17 + bob, 18 + lean, 17 + bob, SAN_ROSE)
    rect(d, 15 + lean, 18 + bob, 15 + lean, 23 + bob, SAN_ROSE)
    px(d, 12 + lean, 23 + bob, SAN_ROSE)
    px(d, 19 + lean, 23 + bob, SAN_ROSE)

    # Head
    rect(d, 13 + lean, 11 + bob, 18 + lean, 16 + bob, SAN_SKIN)
    rect(d, 13 + lean, 15 + bob, 14 + lean, 16 + bob, SAN_SKIN_SHADE)
    # Hair top & bangs
    rect(d, 12 + lean, 10 + bob, 18 + lean, 12 + bob, SAN_HAIR)
    rect(d, 13 + lean, 9 + bob, 17 + lean, 10 + bob, SAN_HAIR)
    px(d, 14 + lean, 10 + bob, SAN_HAIR_HI)
    px(d, 16 + lean, 10 + bob, SAN_HAIR_HI)
    px(d, 18 + lean, 12 + bob, SAN_HAIR)
    # Glowing cyan eye
    px(d, 17 + lean, 13 + bob, SAN_EYE)
    px(d, 17 + lean, 14 + bob, SAN_CYAN_HI)

    # Right arm + Energy Gauntlet (Cyan + Crimson)
    rect(d, 18 + lean, arm_y + bob, gaunt_x, gaunt_y + bob, SAN_JACKET_HI)
    g_core = SAN_CYAN_HI if glow_bright else SAN_CYAN
    rect(d, gaunt_x, gaunt_y - 1 + bob, gaunt_x + 2, gaunt_y + 1 + bob, SAN_CYAN)
    px(d, gaunt_x + 1, gaunt_y + bob, g_core)
    px(d, gaunt_x, gaunt_y - 1 + bob, SAN_ROSE)

    # Special pose VFX
    if pose == "dash":
        for i in range(4):
            c = SAN_CYAN if i % 2 == 0 else SAN_ROSE
            px(d, 6 + i, 19 + bob + (i % 2), c)
            px(d, 4 + i, 22 + bob, c)
    elif pose == "melee":
        if phase == 1:
            # Wide sweeping rose/cyan arc
            for ang_y in range(-6, 7):
                arc_x = 24 + int((6 - abs(ang_y)) * 0.8)
                px(d, arc_x, 19 + ang_y, SAN_ROSE)
                px(d, arc_x - 1, 19 + ang_y, SAN_CYAN)
                if abs(ang_y) <= 3:
                    px(d, arc_x + 1, 19 + ang_y, SAN_ROSE_HI)
        elif phase == 2:
            for ang_y in range(-4, 6):
                arc_x = 23 + int((5 - abs(ang_y)) * 0.6)
                px(d, arc_x, 21 + ang_y, SAN_CYAN)
                px(d, arc_x - 1, 21 + ang_y, SAN_ROSE_HI)
    elif pose == "ki":
        cx = gaunt_x + 3
        cy = gaunt_y + bob
        if phase == 0:
            px(d, cx, cy, SAN_CYAN)
            px(d, cx + 1, cy, SAN_CYAN_HI)
        elif phase == 1:
            rect(d, cx - 1, cy - 1, cx + 1, cy + 1, SAN_CYAN)
            px(d, cx, cy, SAN_CYAN_HI)
        elif phase == 2:
            rect(d, cx, cy - 2, cx + 3, cy + 2, SAN_CYAN)
            rect(d, cx + 1, cy - 1, cx + 2, cy + 1, SAN_CYAN_HI)
            px(d, cx - 1, cy, SAN_ROSE)

    outlined = add_outline(img, OUTLINE)
    # Keep VFX outside bottom-alignment interference while aligning feet strictly to y=31
    if pose in ("melee", "ki"):
        # Align feet specifically using base idle bottom (row 29 -> +1 outline = row 30)
        canvas = Image.new("RGBA", (32, 32), TRANSPARENT)
        alpha = outlined.getchannel("A")
        bbox = alpha.getbbox()
        if bbox:
            shift_y = 31 - (bbox[3] - 1)
            canvas.alpha_composite(outlined, (0, shift_y))
        return canvas
    return align_bottom(outlined, 32, 32)


def generate_san() -> int:
    san_dir = FINAL_ROOT / "san"
    sheets = {
        "san_idle.png": [draw_san_frame("idle", i) for i in range(4)],
        "san_walk.png": [draw_san_frame("walk", i) for i in range(6)],
        "san_jump.png": [draw_san_frame("jump", i) for i in range(2)],
        "san_dash.png": [draw_san_frame("dash", i) for i in range(2)],
        "san_melee.png": [draw_san_frame("melee", i) for i in range(4)],
        "san_ki.png": [draw_san_frame("ki", i) for i in range(3)],
    }
    for name, frames in sheets.items():
        save_sheet(san_dir, name, frames)
    return len(sheets)


# ---------------------------------------------------------------------------
# MARCE (32x32, ~22 px tall, bottom aligned)
# ---------------------------------------------------------------------------
def draw_marce_frame(phase: int) -> Image.Image:
    img = Image.new("RGBA", (32, 32), TRANSPARENT)
    d = ImageDraw.Draw(img)
    bob = 1 if phase in (1, 2) else 0
    blink = phase == 3

    # Legs
    rect(d, 13, 24 + bob, 14, 29, MARCE_PANTS)
    rect(d, 17, 24 + bob, 18, 29, MARCE_PANTS)
    rect(d, 13, 29, 15, 29, OUTLINE)
    rect(d, 17, 29, 19, 29, OUTLINE)

    # Navy/obsidian tech hoodie
    rect(d, 11, 16 + bob, 20, 24 + bob, MARCE_HOODIE)
    rect(d, 12, 16 + bob, 19, 19 + bob, MARCE_HOODIE_HI)
    # Cyan seams
    rect(d, 12, 16 + bob, 19, 16 + bob, MARCE_CYAN)
    rect(d, 15, 17 + bob, 15, 23 + bob, MARCE_CYAN)
    px(d, 11, 23 + bob, MARCE_CYAN)
    px(d, 20, 23 + bob, MARCE_CYAN)

    # Wrist tech tool / bracelet
    rect(d, 20, 20 + bob, 21, 22 + bob, MARCE_SKIN)
    px(d, 20, 20 + bob, MARCE_TOOL)
    px(d, 21, 20 + bob, MARCE_CYAN)

    # Head
    rect(d, 13, 9 + bob, 18, 15 + bob, MARCE_SKIN)
    rect(d, 13, 14 + bob, 14, 15 + bob, MARCE_SKIN_SHADE)
    # Short dark hair
    rect(d, 12, 8 + bob, 19, 10 + bob, MARCE_HAIR)
    rect(d, 13, 7 + bob, 18, 8 + bob, MARCE_HAIR)
    px(d, 14, 8 + bob, MARCE_HAIR_HI)
    px(d, 17, 8 + bob, MARCE_HAIR_HI)
    # Eyes
    if blink:
        px(d, 14, 12 + bob, MARCE_HAIR)
        px(d, 17, 12 + bob, MARCE_HAIR)
    else:
        px(d, 14, 12 + bob, MARCE_CYAN)
        px(d, 17, 12 + bob, MARCE_CYAN)

    outlined = add_outline(img, OUTLINE)
    return align_bottom(outlined, 32, 32)


def generate_marce() -> int:
    save_sheet(FINAL_ROOT / "marce", "marce_idle.png", [draw_marce_frame(i) for i in range(4)])
    return 1


# ---------------------------------------------------------------------------
# DRONE / MINI-MARCE (24x24, 5 expressions x 4 frames)
# ---------------------------------------------------------------------------
def draw_drone_frame(expr: str, phase: int) -> Image.Image:
    img = Image.new("RGBA", (24, 24), TRANSPARENT)
    d = ImageDraw.Draw(img)

    bob = [0, -1, 0, 1][phase]
    if expr == "happy":
        bob = [-1, -2, -1, 0][phase]
    elif expr == "glitch":
        bob = [0, 1, -1, 0][phase]
    gx = [0, -1, 1, 0][phase] if expr == "glitch" else 0

    halo_c = DRONE_GOLD
    thrust_c = DRONE_CYAN
    if expr == "happy":
        thrust_c = DRONE_GOLD
    elif expr == "alert":
        halo_c = DRONE_RED if phase % 2 == 0 else DRONE_GOLD
        thrust_c = DRONE_RED
    elif expr == "glitch":
        halo_c = DRONE_ROSE if phase % 2 == 0 else DRONE_CYAN
        thrust_c = DRONE_ROSE
    elif expr == "debug":
        halo_c = DRONE_GREEN
        thrust_c = DRONE_GREEN

    cy = 11 + bob
    cx = 11 + gx

    # Thruster flame
    flame_h = 2 + (phase % 2) * 2
    if not (expr == "glitch" and phase == 2):
        rect(d, cx - 2, cy + 5, cx + 2, cy + 5 + flame_h - 1, thrust_c)
        px(d, cx, cy + 5, DRONE_WHITE)

    # Side winglets
    wing_y = cy - 1 if expr == "alert" else cy
    rect(d, cx - 9, wing_y, cx - 7, wing_y + 2, halo_c)
    rect(d, cx + 7, wing_y, cx + 9, wing_y + 2, halo_c)

    # Gold outer halo chassis
    rect(d, cx - 6, cy - 5, cx + 6, cy + 4, halo_c)
    px(d, cx - 6, cy - 5, TRANSPARENT)
    px(d, cx + 6, cy - 5, TRANSPARENT)
    px(d, cx - 6, cy + 4, TRANSPARENT)
    px(d, cx + 6, cy + 4, TRANSPARENT)

    # Obsidian inner body
    rect(d, cx - 5, cy - 4, cx + 5, cy + 3, DRONE_BODY)
    rect(d, cx - 4, cy - 4, cx + 4, cy - 4, DRONE_BODY_HI)

    # Visor screen (9x5 interior centered)
    rect(d, cx - 4, cy - 2, cx + 4, cy + 2, DRONE_VISOR_BG)

    if expr == "normal":
        if phase == 3:
            rect(d, cx - 3, cy, cx - 1, cy, DRONE_CYAN)
            rect(d, cx + 1, cy, cx + 3, cy, DRONE_CYAN)
        else:
            rect(d, cx - 3, cy - 1, cx - 1, cy + 1, DRONE_CYAN)
            rect(d, cx + 1, cy - 1, cx + 3, cy + 1, DRONE_CYAN)
            px(d, cx - 2, cy - 1, DRONE_WHITE)
            px(d, cx + 2, cy - 1, DRONE_WHITE)
    elif expr == "happy":
        # ^ ^ arches in gold + rose cheeks
        px(d, cx - 3, cy, DRONE_GOLD_HI)
        px(d, cx - 2, cy - 1, DRONE_GOLD_HI)
        px(d, cx - 1, cy, DRONE_GOLD_HI)
        px(d, cx + 1, cy, DRONE_GOLD_HI)
        px(d, cx + 2, cy - 1, DRONE_GOLD_HI)
        px(d, cx + 3, cy, DRONE_GOLD_HI)
        px(d, cx - 4, cy + 1, DRONE_ROSE)
        px(d, cx + 4, cy + 1, DRONE_ROSE)
        # Floating micro-heart
        hy = cy - 7 - (phase % 2)
        px(d, cx - 1, hy, DRONE_ROSE)
        px(d, cx + 1, hy, DRONE_ROSE)
        rect(d, cx - 1, hy + 1, cx + 1, hy + 1, DRONE_ROSE)
        px(d, cx, hy + 2, DRONE_ROSE)
    elif expr == "alert":
        # Crisp ! mark
        rect(d, cx - 1, cy - 2, cx + 1, cy, DRONE_RED)
        rect(d, cx, cy - 2, cx, cy, DRONE_WHITE)
        px(d, cx, cy + 2, DRONE_WHITE)
    elif expr == "glitch":
        colors = [DRONE_ROSE, DRONE_CYAN, DRONE_WHITE]
        for y_off in range(-2, 3):
            for x_off in range(-4, 5):
                if (x_off + y_off * 3 + phase * 2) % 3 == 0:
                    px(d, cx + x_off, cy + y_off, colors[(x_off + phase + y_off) % 3])
    elif expr == "debug":
        # Green >_ terminal prompt
        px(d, cx - 3, cy - 1, DRONE_GREEN)
        px(d, cx - 2, cy, DRONE_GREEN)
        px(d, cx - 3, cy + 1, DRONE_GREEN)
        if phase % 2 == 0:
            rect(d, cx, cy + 1, cx + 3, cy + 1, DRONE_GREEN)

    return add_outline(img, OUTLINE)


def generate_drone() -> int:
    drone_dir = FINAL_ROOT / "drone"
    expressions = ("normal", "happy", "alert", "glitch", "debug")
    for expr in expressions:
        save_sheet(drone_dir, f"drone_{expr}.png", [draw_drone_frame(expr, i) for i in range(4)])
    return len(expressions)


# ---------------------------------------------------------------------------
# BOSS 01 — EL CENTINELA DEL TAJO (48x48, ~38 px tall, bottom aligned)
# ---------------------------------------------------------------------------
def draw_boss_frame(pose: str, phase: int) -> Image.Image:
    img = Image.new("RGBA", (48, 48), TRANSPARENT)
    d = ImageDraw.Draw(img)

    bob = 0
    lean = 0
    scythe_mode = "idle"
    if pose == "idle":
        bob = 1 if phase in (1, 2) else 0
        scythe_mode = "idle"
    elif pose == "telegraph":
        bob = -1 if phase >= 1 else 0
        lean = -2 if phase >= 1 else -1
        scythe_mode = "raise"
    elif pose == "slash":
        lean = [ -1, 3, 2, 0 ][phase]
        bob = 1 if phase in (1, 2) else 0
        scythe_mode = ["raise", "sweep", "follow", "idle"][phase]
    elif pose == "leap":
        bob = -2 if phase == 0 else 0
        lean = 1
        scythe_mode = "up" if phase == 0 else "down"

    # Ground shadow/legs
    rect(d, 18 + lean, 35 + bob, 21 + lean, 45, BOSS_ARMOR)
    rect(d, 25 + lean, 35 + bob, 28 + lean, 45, BOSS_ARMOR)
    rect(d, 17 + lean, 44, 21 + lean, 46, BOSS_STEEL)
    rect(d, 25 + lean, 44, 29 + lean, 46, BOSS_STEEL)

    # Tattered lower cloak
    rect(d, 15 + lean, 28 + bob, 31 + lean, 38 + bob, BOSS_ARMOR)
    rect(d, 14 + lean, 34 + bob, 16 + lean, 40 + bob, BOSS_ROSE_DARK)
    rect(d, 30 + lean, 34 + bob, 32 + lean, 40 + bob, BOSS_ROSE_DARK)

    # Torso & angular Tecno-Ki pauldrons
    rect(d, 16 + lean, 18 + bob, 30 + lean, 30 + bob, BOSS_ARMOR)
    rect(d, 18 + lean, 19 + bob, 28 + lean, 26 + bob, BOSS_ARMOR_HI)
    # Left & right sharp shoulder pauldrons
    rect(d, 11 + lean, 16 + bob, 17 + lean, 22 + bob, BOSS_STEEL)
    rect(d, 29 + lean, 16 + bob, 35 + lean, 22 + bob, BOSS_STEEL)
    px(d, 11 + lean, 16 + bob, BOSS_ROSE)
    px(d, 35 + lean, 16 + bob, BOSS_ROSE)
    # Glowing chest core
    core_c = BOSS_EDGE if (pose == "telegraph" or phase % 2 == 0) else BOSS_ROSE
    rect(d, 22 + lean, 21 + bob, 24 + lean, 24 + bob, BOSS_ROSE)
    px(d, 23 + lean, 22 + bob, core_c)

    # Armored Helmet & Glowing Rose Visor
    rect(d, 18 + lean, 9 + bob, 28 + lean, 17 + bob, BOSS_ARMOR)
    rect(d, 19 + lean, 8 + bob, 27 + lean, 11 + bob, BOSS_STEEL)
    # Helmet horns
    rect(d, 16 + lean, 7 + bob, 18 + lean, 11 + bob, BOSS_STEEL)
    rect(d, 28 + lean, 7 + bob, 30 + lean, 11 + bob, BOSS_STEEL)
    px(d, 16 + lean, 7 + bob, BOSS_ROSE)
    px(d, 30 + lean, 7 + bob, BOSS_ROSE)
    # Glowing visor slit
    rect(d, 20 + lean, 13 + bob, 27 + lean, 14 + bob, BOSS_ROSE)
    rect(d, 22 + lean, 13 + bob, 26 + lean, 13 + bob, BOSS_EDGE)

    # Great Rose Energy Scythe
    if scythe_mode == "idle":
        d.line((30 + lean, 12 + bob, 28 + lean, 42 + bob), fill=BOSS_STEEL, width=2)
        rect(d, 30 + lean, 9 + bob, 41 + lean, 13 + bob, BOSS_ROSE)
        rect(d, 36 + lean, 12 + bob, 43 + lean, 18 + bob, BOSS_ROSE)
        d.line((31 + lean, 10 + bob, 42 + lean, 15 + bob), fill=BOSS_EDGE, width=1)
    elif scythe_mode == "raise":
        d.line((20 + lean, 8 + bob, 30 + lean, 32 + bob), fill=BOSS_STEEL, width=2)
        rect(d, 8 + lean, 4 + bob, 22 + lean, 9 + bob, BOSS_ROSE)
        rect(d, 5 + lean, 8 + bob, 12 + lean, 15 + bob, BOSS_ROSE)
        d.line((7 + lean, 7 + bob, 21 + lean, 5 + bob), fill=BOSS_EDGE, width=2)
    elif scythe_mode == "sweep":
        d.line((18 + lean, 22 + bob, 42 + lean, 26 + bob), fill=BOSS_STEEL, width=2)
        # Wide rose slash crescent
        for dy in range(-12, 13):
            ax = 34 + int((12 - abs(dy)) * 0.85)
            if 0 <= ax < 47 and 0 <= 23 + dy < 47:
                px(d, ax, 23 + dy, BOSS_EDGE)
                px(d, ax - 1, 23 + dy, BOSS_ROSE)
                px(d, ax - 2, 23 + dy, BOSS_ROSE_DARK)
    elif scythe_mode == "follow":
        d.line((22 + lean, 26 + bob, 38 + lean, 34 + bob), fill=BOSS_STEEL, width=2)
        rect(d, 34 + lean, 28 + bob, 44 + lean, 34 + bob, BOSS_ROSE)
        d.line((35 + lean, 29 + bob, 44 + lean, 33 + bob), fill=BOSS_EDGE, width=1)
    elif scythe_mode == "up":
        d.line((30 + lean, 6, 30 + lean, 36), fill=BOSS_STEEL, width=2)
        rect(d, 22 + lean, 4, 38 + lean, 9, BOSS_ROSE)
        d.line((23 + lean, 5, 38 + lean, 8), fill=BOSS_EDGE, width=1)
    elif scythe_mode == "down":
        d.line((32 + lean, 14, 32 + lean, 44), fill=BOSS_STEEL, width=2)
        rect(d, 26 + lean, 36, 40 + lean, 43, BOSS_ROSE)
        d.line((27 + lean, 42, 40 + lean, 38), fill=BOSS_EDGE, width=1)

    outlined = add_outline(img, OUTLINE)
    return align_bottom(outlined, 48, 48)


def generate_boss() -> int:
    boss_dir = FINAL_ROOT / "boss_01"
    sheets = {
        "boss_idle.png": [draw_boss_frame("idle", i) for i in range(4)],
        "boss_telegraph.png": [draw_boss_frame("telegraph", i) for i in range(3)],
        "boss_slash.png": [draw_boss_frame("slash", i) for i in range(4)],
        "boss_leap.png": [draw_boss_frame("leap", i) for i in range(2)],
    }
    for name, frames in sheets.items():
        save_sheet(boss_dir, name, frames)
    return len(sheets)


def main() -> int:
    total = 0
    total += generate_san()
    total += generate_marce()
    total += generate_drone()
    total += generate_boss()
    print(f"[OK] Generadas {total} hojas pixel-art definitivas en {FINAL_ROOT}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
