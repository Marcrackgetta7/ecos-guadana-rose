# Ecos de la Guadaña Rosé

Juego 2D híbrido **Sandbox + Roguelike procedural + Metroidvania** desarrollado en **Godot 4.5**, diseñado bajo una arquitectura **Dual-Viewport** y respaldado por un **Free Stack** modular preparado para crecer desde prototipo hasta plataforma completa.

## Estado actual

**Fase 0 - Pre-producción**

- Estructura base del monorepo inicializada localmente en la rama `main`.
- Carpeta `game/` reservada y completamente vacía para crear el proyecto de Godot 4.5 en la siguiente fase.
- Sin servicios desplegados, sin código de juego y sin `remote` configurado todavía.

## Stack tecnológico

| Capa | Tecnología | Rol / Uso |
| :--- | :--- | :--- |
| Cliente de juego | Godot 4.5 | Motor 2D principal con arquitectura Dual-Viewport |
| Herramientas de arte | Python | Pipelines y automatización en `tools/art_pipeline/` |
| Datos / Backend BaaS | Supabase (PostgreSQL, Auth, Storage) | Persistencia, autenticación y migraciones SQL |
| Backend API (futuro) | FastAPI | Servicios y lógica complementaria en `backend/` |
| Web (futuro) | Next.js | Portal, documentación o dashboard en `web/` |

## Estructura del monorepo

```text
ecos-guadana-rose/
├── docs/
│   ├── art_bibles/         # Biblias de arte, dirección visual y paletas
│   └── devlogs/            # Registros de desarrollo y decisiones técnicas
├── tools/
│   └── art_pipeline/       # Scripts y utilidades en Python para assets
├── game/                   # Carpeta vacía reservada para el proyecto Godot 4.5
├── supabase/
│   └── migrations/         # Migraciones SQL de Supabase
├── backend/                # Servicio FastAPI (planificado a futuro)
├── web/                    # Aplicación Next.js (planificada a futuro)
├── .env.example            # Plantilla de variables de entorno públicas
├── .gitignore              # Reglas para Godot 4.5, Python, Node/Next.js y Windows
├── CHANGELOG.md            # Historial de cambios (Keep a Changelog)
├── CREDITS.md              # Registro de licencias, assets, audio e IA
└── README.md               # Descripción general del repositorio
```

## Configuración inicial

1. Copia `.env.example` a `.env` y completa `SUPABASE_URL` y `SUPABASE_ANON_KEY` cuando la capa de Supabase sea habilitada.
2. No subas `.env`, `.env.local` ni `game/config/supabase_secrets.cfg` al repositorio.
3. Consulta [CREDITS.md](./CREDITS.md) para registrar cualquier recurso externo, audio o herramienta de IA incorporada durante la producción.
