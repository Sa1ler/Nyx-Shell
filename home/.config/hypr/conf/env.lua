-- =============================================================================
-- ПЕРЕМЕННЫЕ ОКРУЖЕНИЯ
-- =============================================================================
-- Настройка переменных для приложений
-- Документация: https://wiki.hypr.land/Configuring/Environment-variables/

hl.env("WRL_NO_HARDWARE_CURSORS", "1")
hl.env("XCURSOR_SIZE", "17")
hl.env("HYPRCURSOR_SIZE", "24")
hl.config({ misc = { allow_session_lock_restore = true } })