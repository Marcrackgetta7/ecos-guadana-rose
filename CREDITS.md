# Créditos y Licencias — Ecos de la Guadaña Rosé

Este proyecto utiliza exclusivamente recursos propios, generados con herramientas asistidas por IA y assets públicos bajo licencias abiertas (**CC0 1.0 Universal** / uso libre) para mantener el repositorio limpio y apto para portafolio público.

---

## 1. Assets Visuales Públicos (Pixel Art 16x16)

| Asset Pack | Autor | Licencia | Uso en el Proyecto | Fuente |
| :--- | :--- | :--- | :--- | :--- |
| Mini Dungeon - 16x16 Asset Pack (`v1.0`) | melthie | [Verificar: CC0 / CC-BY] | Tileset base de Grieta 1 y piedra del Santuario (cuantizado a paleta Tecno-Ki 26) | https://melthie.itch.io/mini-dungeon |
| Top-Down Prototype Character (Pixel RPG Free NPC) | Snoblin | [Verificar: CC0 / CC-BY] | Sprites Greybox y plantilla de animación 4 direcciones | https://snoblin.itch.io/pixel-rpg-free-npc |
| 1-Bit Platformer Pack | Kenney | CC0 1.0 Universal | Arena Lateral 2D de Anclajes de Gravedad (Jefe #1) | https://kenney.nl/assets/1-bit-platformer-pack |
| 1-Bit Pack | Kenney | CC0 1.0 Universal | Íconos de terminales, minimapa y detalles neón en el Taller | https://kenney.nl/assets/1-bit-pack |

---

## 2. Música (BGM · Formato `.ogg`)

| Archivo(s) en el Juego | Paquete / Título Original | Autor | Licencia | Fuente |
| :--- | :--- | :--- | :--- | :--- |
| `bgm_sanctuary_lofi1.ogg` – `bgm_sanctuary_lofi10.ogg` | Relaxing Lo-Fi Songs | [Verificar en OpenGameArt] | CC0 / Libre (OpenGameArt) | https://opengameart.org/content/relaxing-lo-fi-songs |
| `bgm_title_theme.ogg` / `bgm_rift_01.ogg` / `bgm_boss_01.ogg` *(asignar según corresponda)* | Oldskool | [Verificar en OpenGameArt] | CC0 / Libre (OpenGameArt) | https://opengameart.org/content/oldskool |
| `bgm_title_theme.ogg` / `bgm_rift_01.ogg` / `bgm_boss_01.ogg` *(asignar según corresponda)* | Pretty Good Chiptune (Don't Know What to Call It) | [Verificar en OpenGameArt] | CC0 / Libre (OpenGameArt) | https://opengameart.org/content/pretty-good-chiptune-dont-know-what-to-call-it |
| Pista restante (`bgm_*.ogg`) | Pista CC0 adicional | Dominio Público | CC0 1.0 Universal | [Pendiente de enlazar del historial] |

---

## 3. Efectos de Sonido (SFX · Formato `.wav`)

Los 13 efectos de sonido de la Fase 1 (`sfx_ui_hover`, `sfx_ui_confirm`, `sfx_dialogue_blip`, `sfx_build_place`, `sfx_build_clear`, `sfx_melee_slash`, `sfx_ki_shot`, `sfx_hit_enemy`, `sfx_player_hurt`, `sfx_dash_exec`, `sfx_rose_slash`, `sfx_pickup_item`, `sfx_unlock_major`) provienen de dos fuentes libres de derechos:

### 3.1 SFX Propios Generados
* **Autor:** Marcelo Zambrano (generados con sintetizador retro `sfxr.me / jsfxr`).
* **Licencia:** CC0 1.0 Universal (Dominio Público).

### 3.2 Colección de SFX Públicos (CC0 1.0 Universal)
Aunque la licencia [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/) no exige atribución legal, se acredita a todos los autores originales de los paquetes utilizados:

| ID | Autor y Paquete | Licencia | Fuente |
| :--- | :--- | :--- | :--- |
| `s01` | Cosmo Myzrail Gorynych — CoMiGo's Bleeps and Bloops | CC0 1.0 Universal | https://comigo.itch.io/bleeps-n-bloops |
| `s02` | Kenney — Impact Sounds | CC0 1.0 Universal | https://kenney.nl/assets/impact-sounds |
| `s03` | Kenney — RPG Audio | CC0 1.0 Universal | https://kenney.nl/assets/rpg-audio |
| `s04` | Kenney — Sci-fi Sounds | CC0 1.0 Universal | https://kenney.nl/assets/sci-fi-sounds |
| `s05` | Kronbits — 200 Free SFX | CC0 1.0 Universal | https://kronbits.itch.io/freesfx |
| `s06` | lentikula — Basic Spell Impacts | CC0 1.0 Universal | https://lentikula.itch.io/freecc0-basic-spell-impacts-sfx |
| `s07` | lentikula — Druid Spell Impacts | CC0 1.0 Universal | https://lentikula.itch.io/druid-spell-impacts |
| `s08` | lentikula — Healing Spell Impacts | CC0 1.0 Universal | https://lentikula.itch.io/healing-spell-impacts |
| `s09` | lentikula — Sci-Fi Weapon Shots SFX | CC0 1.0 Universal | https://lentikula.itch.io/sci-fi-weapon-shots-sfx-freecc0 |

---

## 4. Arte Asistido por IA y Herramientas de Desarrollo

| Herramienta / Tecnología | Uso en el Proyecto |
| :--- | :--- |
| **Godot Engine 4.5** | Motor principal 2D (renderizador `Compatibility`, GDScript tipado) |
| **Nano Banana (Gemini Image Gen)** | Hojas de referencia maestras (`docs/art_bibles/`) y paneles de cinemáticas estilo cómic |
| **Google Antigravity** | Asistencia agéntica de desarrollo y generación de UI vectorial plana (`.svg`) |
| **Python (`Pillow` + `NumPy`)** | Pipeline propio (`tools/art_pipeline/`) de limpieza de sprites, cuantización `Tecno-Ki 26` y conversión `.webp` |
| **Supabase** | Respaldo de guardados JSON, Consola QA `[F9]` y Feature Flags |