# Pipeline de Arte — Ecos de la Guadaña Rosé

Scripts Python para preparar sprites pixel-art (`NEAREST`, alfa binario, paleta **Tecno-Ki 26**) y viñetas de cómic `.webp` (`1280x720`, 16:9).

## Instalación (PowerShell)

```powershell
python -m pip install -r tools/art_pipeline/requirements.txt
```

## 1. Procesar un sprite (`pixelize_sprite.py`)

Elimina el color de fondo (por defecto `#FF00FF`), limpia el canal alfa a binario (0/255), redimensiona con `NEAREST` y opcionalmente cuantiza los píxeles opacos a `palette_tecno_ki.json`.

```powershell
# Sprite de 32px manteniendo proporción, eliminando #FF00FF y cuantizando a Tecno-Ki 26
python tools/art_pipeline/pixelize_sprite.py `
  --input .\raw\hero.png `
  --output .\out\hero_32.png `
  --size 32 `
  --quantize

# Sprite cuadrado 16x16 centrado sobre lienzo transparente con tolerancia personalizada
python tools/art_pipeline/pixelize_sprite.py `
  --input .\raw\item_orb.png `
  --output .\out\item_orb_16.png `
  --size 16 `
  --square `
  --remove-bg "#FF00FF" `
  --tolerance 35 `
  --quantize

# Omitir eliminación de fondo y solo cuantizar manteniendo el tamaño original
python tools/art_pipeline/pixelize_sprite.py `
  --input .\raw\tile_wall.png `
  --output .\out\tile_wall_tk26.png `
  --remove-bg none `
  --quantize
```

## 2. Convertir viñetas de cómic a WebP (`convert_comics_webp.py`)

Recorre `.png`, `.jpg` y `.jpeg` en una carpeta, los recorta/ajusta centrados a `1280x720` (16:9) con `LANCZOS` y los exporta a `.webp` mostrando el ahorro en KB por archivo y total.

```powershell
python tools/art_pipeline/convert_comics_webp.py `
  --input-dir .\raw\comics `
  --output-dir .\out\comics `
  --quality 85
```
