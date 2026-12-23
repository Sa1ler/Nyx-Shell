-- =============================================================================
-- ГОРЯЧИЕ КЛАВИШИ (Hyprland 0.56 Lua)
-- Документация: https://wiki.hypr.land/Configuring/Binds/
--
--   1. Переменные
--   2. Настройки
--   3. Приложения
--   4. Виджеты (nyx)
--   5. Система
--   6. Окна
--   7. Рабочие столы
--   8. Звук и плеер
--   9. Яркость
-- =============================================================================


-- =============================================================================
-- 1. ПЕРЕМЕННЫЕ
-- =============================================================================
-- terminal и fileManager задаются в другом файле конфига
local mainMod = "SUPER"
local exec    = hl.dsp.exec_cmd

local lockScript = "$HOME/.config/hyprlock/scripts/hyprlock.sh"
local exitCmd    = "command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch exit"

local volumeDown = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"
local volumeUp   = "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"
local volumeMute = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"
local micMute    = "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"

local brightnessDown = "brightnessctl set 5%-"
local brightnessUp   = "brightnessctl set +5%"


-- =============================================================================
-- 2. НАСТРОЙКИ
-- =============================================================================
-- Порог, после которого движение мыши считается перетаскиванием, а не кликом.
-- Если блок binds уже есть в другом файле, перенеси drag_threshold туда.
hl.config({
    binds = {
        drag_threshold = 10,
    },
})


-- =============================================================================
-- 3. ПРИЛОЖЕНИЯ
-- =============================================================================
hl.bind(mainMod .. " + Q", exec(terminal))
hl.bind(mainMod .. " + E", exec(fileManager))


-- =============================================================================
-- 4. ВИДЖЕТЫ (nyx)
-- =============================================================================
hl.bind(mainMod .. " + R", exec("nyx toggle launcher"))
hl.bind(mainMod .. " + T", exec("nyx toggle theme"))
hl.bind(mainMod .. " + W", exec("nyx toggle wallpaper"))
hl.bind(mainMod .. " + B", exec("nyx toggle bluetooth"))
hl.bind(mainMod .. " + P", exec("nyx toggle power"))
hl.bind("F10",             exec("nyx toggle screenshot"))


-- =============================================================================
-- 5. СИСТЕМА
-- =============================================================================
hl.bind(mainMod .. " + L", exec(lockScript))
hl.bind(mainMod .. " + M", exec(exitCmd))


-- =============================================================================
-- 6. ОКНА
-- =============================================================================

-- 6.1 Закрытие ----------------------------------------------------------------
hl.bind(mainMod .. " + C", hl.dsp.window.close())

-- 6.2 Фокус -------------------------------------------------------------------
for _, dir in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(mainMod .. " + " .. dir, hl.dsp.focus({ direction = dir }))
end

-- 6.3 Плавающий режим ---------------------------------------------------------
-- SUPER + F: тайл <-> плавающее по центру (45% экрана)
local function toggleFloating()
    local win = hl.get_active_window()
    if not win then return end

    if win.floating then
        hl.dispatch(hl.dsp.window.float({ action = "disable" }))
        return
    end

    local mon = hl.get_active_monitor()
    hl.dispatch(hl.dsp.window.float({ action = "enable" }))
    hl.dispatch(hl.dsp.window.resize({
        x = math.floor(mon.width * 0.45),
        y = math.floor(mon.height * 0.45),
        relative = false,
    }))
    hl.dispatch(hl.dsp.window.center())
end

hl.bind(mainMod .. " + F", toggleFloating)

-- 6.4 Мышь --------------------------------------------------------------------
-- ЛКМ: двигать окно (простой клик ничего не делает), ПКМ: менять размер
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- 6.5 Ресайз с клавиатуры (для плавающих окон) --------------------------------
local resizeKeys = {
    H = { x = -40, y = 0 },
    J = { x = 0,   y = 40 },
    K = { x = 0,   y = -40 },
    L = { x = 40,  y = 0 },
}

for key, step in pairs(resizeKeys) do
    hl.bind(
        mainMod .. " + CTRL + " .. key,
        hl.dsp.window.resize({ x = step.x, y = step.y, relative = true }),
        { repeating = true }
    )
end


-- =============================================================================
-- 7. РАБОЧИЕ СТОЛЫ
-- =============================================================================

-- 7.1 Переход и перенос окна (клавиша 0 = стол 10) ----------------------------
for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- 7.2 Прокрутка колёсиком -----------------------------------------------------
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- 7.3 Scratchpad --------------------------------------------------------------
hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))


-- =============================================================================
-- 8. ЗВУК И ПЛЕЕР
-- =============================================================================

-- 8.1 Громкость ---------------------------------------------------------------
hl.bind("F2",                   exec(volumeDown))
hl.bind("F3",                   exec(volumeUp))
hl.bind("XF86AudioLowerVolume", exec(volumeDown))
hl.bind("XF86AudioRaiseVolume", exec(volumeUp))
hl.bind("XF86AudioMute",        exec(volumeMute))
hl.bind("XF86AudioMicMute",     exec(micMute))

-- 8.2 Плеер (locked: работает и при блокировке) -------------------------------
hl.bind("XF86AudioPlay",  exec("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", exec("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext",  exec("playerctl next"),       { locked = true })
hl.bind("XF86AudioPrev",  exec("playerctl previous"),   { locked = true })


-- =============================================================================
-- 9. ЯРКОСТЬ
-- =============================================================================
hl.bind("F5",                    exec(brightnessDown))
hl.bind("F6",                    exec(brightnessUp))
hl.bind("XF86MonBrightnessDown", exec(brightnessDown))
hl.bind("XF86MonBrightnessUp",   exec(brightnessUp))
