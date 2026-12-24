supabase/migrations/001_initial_schema.sql
-- 1. Respaldo de partidas en nube (sincronizado desde SaveManager.gd)
CREATE TABLE IF NOT EXISTS public.player_saves (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    profile_id TEXT NOT NULL UNIQUE,
    schema_version INT NOT NULL DEFAULT 1,
    app_version TEXT NOT NULL,
    save_payload JSONB NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 2. Consola QA In-Game [F9] (Reportes de San con contexto automático)
CREATE TABLE IF NOT EXISTS public.qa_reports (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    reporter TEXT NOT NULL DEFAULT 'San',
    app_version TEXT NOT NULL,
    report_type TEXT NOT NULL CHECK (report_type IN ('bug', 'idea', 'balance', 'text')),
    severity TEXT NOT NULL CHECK (severity IN ('low', 'medium', 'blocker')),
    comment TEXT NOT NULL,
    scene_name TEXT,
    player_mode TEXT,
    player_pos TEXT,
    rift_seed TEXT,
    status TEXT NOT NULL DEFAULT 'open'
);

-- 3. Feature Flags por fecha (LiveOps para 14 Feb, 19 Jul, 25 Jul, 2-3 Nov)
CREATE TABLE IF NOT EXISTS public.feature_flags (
    flag_key TEXT PRIMARY KEY,
    is_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    unlock_at TIMESTAMPTZ,
    payload JSONB DEFAULT '{}'::jsonb,
    description TEXT
);

-- 4. Telemetría ligera de incursiones (para estadísticas del 25 de julio y Portal Web)
CREATE TABLE IF NOT EXISTS public.telemetry_runs (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    profile_id TEXT NOT NULL,
    app_version TEXT NOT NULL,
    biome_id TEXT NOT NULL,
    rift_seed TEXT,
    duration_seconds INT,
    victory BOOLEAN DEFAULT FALSE,
    boss_name TEXT
);

-- Flags iniciales de 2027
INSERT INTO public.feature_flags (flag_key, is_enabled, unlock_at, description) VALUES
('event_valentine_2027', TRUE, '2027-02-14T00:00:00-05:00', 'Regalo y carta de San Valentín v0.1'),
('event_san_birthday_2027', FALSE, '2027-07-19T00:00:00-05:00', 'Bioma Carmesí y Duelo Black Base'),
('event_anniversary_2027', FALSE, '2027-07-25T00:00:00-05:00', 'Protocolo Puente 07-25 con Marce real')
ON CONFLICT (flag_key) DO NOTHING;

-- Seguridad básica (RLS): habilitar RLS y permitir operaciones controladas vía API Key del proyecto
ALTER TABLE public.player_saves ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.qa_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.feature_flags ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.telemetry_runs ENABLE ROW LEVEL SECURITY;

-- Nota: En producción pública (v1.0) sustituir anon policies por Auth JWT o proxy FastAPI.
CREATE POLICY "game_read_flags" ON public.feature_flags FOR SELECT USING (true);
CREATE POLICY "game_insert_qa" ON public.qa_reports FOR INSERT WITH CHECK (true);
CREATE POLICY "game_upsert_save" ON public.player_saves FOR ALL USING (true) WITH CHECK (true);
CREATE POLICY "game_insert_telemetry" ON public.telemetry_runs FOR INSERT WITH CHECK (true);
