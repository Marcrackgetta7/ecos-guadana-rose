# Pipeline de Arte — Ecos de la Guadaña Rosé

Scripts Python (3.12+) para procesar sprites pixel-art, retratos HD, viñetas cómic `.webp` y clips Flow `.mp4` → `.ogv` nativos de Godot 4.5.

## Instalación (PowerShell)

```powershell
python -m pip install -r tools/art_pipeline/requirements.txt
```

Coloca archivos crudos sin procesar en `tools/art_pipeline/raw_input/` (ignorado por Git).

## 1. Spritesheets (`process_spritesheet.py`)

Recorta bordes transparentes, reescala manteniendo proporción dentro de `--frame-size` (`NEAREST` por defecto) y alinea el píxel opaco más bajo al borde inferior (`0 px` de flotación).

```powershell
# Desde carpeta de frames PNG (32x32, NEAREST, bottom-align activo)
python tools/art_pipeline/process_spritesheet.py `
  --input tools/art_pipeline/raw_input/san_idle `
  --output game/assets/sprites/final/san/san_idle.png `
  --frame-size 32x32

# Desde tira horizontal de 4 frames (48x48 para boss)
python tools/art_pipeline/process_spritesheet.py `
  --input tools/art_pipeline/raw_input/boss_slash_strip.png `
  --output game/assets/sprites/final/boss_01/boss_slash.png `
  --frames 4 `
  --frame-size 48x48 `
  --filter NEAREST
```

## 2. Retratos HD y Viñetas Cómic (`process_comic_asset.py`)

```powershell
# Retrato HD 512x512 -> game/assets/portraits/san_happy.webp
python tools/art_pipeline/process_comic_asset.py `
  --mode portrait `
  --input tools/art_pipeline/raw_input/san_happy.png `
  --name san_happy

# Viñeta cómic 16:9 1600x900 (q=88) -> game/assets/comics/ch1_p01.webp
python tools/art_pipeline/process_comic_asset.py `
  --mode panel `
  --input tools/art_pipeline/raw_input/ch1_p01.png `
  --name ch1_p01 `
  --quality 88
```

## 3. Clips Flow `.mp4` → `.ogv` + Fallback `.webp` (`convert_flow_video.py`)

Requiere `ffmpeg` en el `PATH` (`winget install Gyan.FFmpeg`). Exporta Ogg Theora mudo en `game/assets/comics/<nombre>.ogv` y el primer frame en `<nombre>.webp`.

```powershell
python tools/art_pipeline/convert_flow_video.py `
  --input tools/art_pipeline/raw_input/ch1_p02.mp4 `
  --name ch1_p02
```

## 4. Auditoría de Assets (`audit_assets.py`)

Muestra el checklist `[OK]` vs `[PENDIENTE]` de retratos, viñetas/clips y sprites finales.

```powershell
python tools/art_pipeline/audit_assets.py
```
