# RULES.md — Constitución Técnica (Ecos de la Guadaña Rosé)

Este archivo define las reglas obligatorias de arquitectura, código, escenas y datos para todo el repositorio. Cualquier código generado manualmente o por IA DEBE cumplir estas normas sin excepciones.

## 1. Stack y Versiones Congeladas
- **Motor:** Godot Engine 4.5 Standard (NO .NET / NO C#). Renderizador: `Compatibility`.
- **Lenguaje:** GDScript con tipado estático estricto.
- **Backend Fase 1:** Supabase vía `HTTPRequest` nativo de Godot (sin plugins de terceros pesados).
- **UI y Cómics:** SVG vectorial plano + viñetas `.webp` en `CanvasLayer` HD (`1920x1080`).
- **Mundo Jugable:** Pixel Art estricto dentro de `SubViewport` (`480x270`, `texture_filter = NEAREST`).

## 2. Reglas Estrictas de GDScript (Godot 4.5)
- **Tipado estático obligatorio:** Todas las variables, parámetros y valores de retorno deben llevar tipo explícito (`var hp: int = 100`, `func take_damage(amount: int) -> void:`). Prohibido usar inferencia ambigua o variables sin tipo.
- **Nomenclatura oficial:**
  - Archivos de escenas y clases (`class_name`): `PascalCase` (`PlayerTopDown.tscn`, `StateMachine.gd`).
  - Variables, funciones y señales: `snake_case` (`current_ki`, `on_boss_defeated`).
  - Constantes y enums: `UPPER_SNAKE_CASE` (`MAX_ROOM_COUNT`).
  - Señales en tiempo pasado: `health_changed`, `item_placed`, `rift_generated`.
- **Prohibido usar nodos deprecados:**
  - Usar siempre **`TileMapLayer`** (NUNCA el nodo `TileMap` heredado de Godot 4.0–4.2).
  - Usar `@export` y `@onready` (sintaxis Godot 4).
- **Cero rutas frágiles de nodos:** Prohibido usar `get_node("../../../../Player")`. Comunicarse mediante:
  - `EventBus` (Autoload) para eventos entre sistemas desacoplados.
  - `@export` de nodos/recursos o grupos (`is_in_group("player")`) dentro de la misma escena.
- **Tamaño modular:** Ningún script debe superar las 250–300 líneas. Si crece más, dividir en componentes o estados de FSM.

## 3. Reglas de Arquitectura del Juego
- **Separación absoluta Datos vs. Cuerpo:**
  - Toda estadística persistente (HP, Ki, inventario, habilidades, Esferas, flags) vive exclusivamente en `PlayerState` (`Resource`) gestionado por `GameManager`.
  - `PlayerTopDown.gd` (`MOTION_MODE_FLOATING`) y `PlayerSide.gd` (`MOTION_MODE_GROUNDED`) NUNCA deben fusionarse en un solo script con `if is_side_scroller:`.
- **Máquina de Estados obligatoria (FSM):** Todos los enemigos y Jefes deben usar la composición `StateMachine` -> `State`. Prohibido usar cadenas largas de `match` o `if/elif` dentro de `_physics_process`.
- **Data-Driven siempre:**
  - Diálogos y textos NUNCA van quemados en GDScript; siempre se cargan por clave desde `LocalizationManager` (`es_san.json` / `es_public.json`).
  - Ítems del Sandbox, estadísticas de enemigos y secuencias de cómic viven en `.tres` o `.json` dentro de `res://data/`.
- **Anti-Mixel (Regla Visual):**
  - Todo sprite/tile dentro de `res://assets/pixel/` debe usar filtro `Nearest` y vivir únicamente dentro de `PixelWorldViewport` (`480x270`).
  - Todo elemento de UI, diálogo, Consola QA y panel de cómic vive en `HDInterfaceLayer` (`CanvasLayer`) usando `.svg` o `.webp`.

## 4. Capas de Colisión Congeladas (Physics 2D)
1. `world_walls` | 2. `world_oneway` | 3. `world_gaps` | 4. `player_body` | 5. `enemy_body`
6. `player_hitbox` | 7. `enemy_hurtbox` | 8. `enemy_hitbox` | 9. `player_hurtbox` | 10. `interactables`
- Nunca cambiar el número ni el propósito de estas capas.

## 5. Integridad de Archivos Godot 4.5 y Seguridad
- **Archivos `.uid`:** NUNCA borrar archivos `.uid` ni inventar strings `uid://...` a mano. Dejar que Godot genere y administre sus UIDs.
- **Escenas `.tscn`:** No editar manualmente bloques complejos de recursos embebidos en `.tscn` si se puede crear/modificar de forma segura vía herramienta MCP o creando scripts limpios adjuntos.
- **Secretos prohibidos en Git:** NUNCA escribir `SUPABASE_URL`, `SUPABASE_ANON_KEY`, tokens o contraseñas dentro de archivos versionados (`.gd`, `.json`, `.tscn`). Leer siempre desde `game/config/supabase_secrets.cfg` (listado en `.gitignore`).
- **Guardado versionado:** Todo archivo de guardado debe incluir `"schema_version"` y pasar por `SaveManager.gd`. Nunca romper compatibilidad con `save_v1.json` sin escribir migración explícita.