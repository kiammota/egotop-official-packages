-- Five-stage cinematic apartment-window, articulated cat & city-zoom intro (Render Core v2).
local scene_mod = require("effects.cyber_rain_scene")

local M = {}
local state = nil
local intro_elapsed = 0.0

local function clamp(x, a, b)
    if x < a then return a end
    if x > b then return b end
    return x
end

local function smoothstep(e0, e1, x)
    local t = clamp((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)
end

local function draw_window_and_cat(surf, t, win_alpha, zoom)
    if win_alpha <= 0.02 then
        return
    end
    local sil_col = string.format("#%02X%02X%02X", 8, 12, 22)
    local sill_col = "#0E1626"
    local trim_col = "#1A2942"

    -- Subtle zoom pushes window frame outward from center
    local spread = (zoom - 1.0) * 0.45
    local x_left = 0.14 - spread
    local x_right = 0.86 + spread
    local y_top = 0.08 - spread * 0.5
    local y_sill = 0.82 + spread * 0.4

    -- Apartment interior dark framing around the window
    if x_left > 0.0 then
        surf:rect(0.0, 0.0, x_left, 1.0, { color = sil_col, opacity = win_alpha })
    end
    if x_right < 1.0 then
        surf:rect(x_right, 0.0, 1.0 - x_right, 1.0, { color = sil_col, opacity = win_alpha })
    end
    if y_top > 0.0 then
        surf:rect(0.0, 0.0, 1.0, y_top, { color = sil_col, opacity = win_alpha })
    end
    if y_sill < 1.0 then
        surf:rect(0.0, y_sill, 1.0, 1.0 - y_sill, { color = sil_col, opacity = win_alpha })
    end

    -- Windowsill & mullions
    surf:rect(x_left - 0.02, y_sill - 0.02, (x_right - x_left) + 0.04, 0.04, { color = sill_col, opacity = win_alpha })
    surf:line(0.50, y_top, 0.50, y_sill, { color = trim_col, width = 0.008, opacity = win_alpha * 0.85 })
    surf:line(x_left, 0.45, x_right, 0.45, { color = trim_col, width = 0.006, opacity = win_alpha * 0.75 })

    -- Articulated silhouette cat sitting on the right side of the windowsill
    local cx = 0.72 + spread * 0.35
    local cy = y_sill - 0.02
    local cat_col = "#05070D"

    -- Body & haunches
    surf:circle(cx + 0.01, cy - 0.045, 0.048, { color = cat_col, opacity = win_alpha })
    surf:circle(cx - 0.015, cy - 0.085, 0.036, { color = cat_col, opacity = win_alpha })

    -- Head + subtle look toward lightning
    local head_tilt = math.sin(t * 0.9) * 0.004
    local hx = cx - 0.024 + head_tilt
    local hy = cy - 0.135
    surf:circle(hx, hy, 0.026, { color = cat_col, opacity = win_alpha })

    -- Pointed ears (left ear twitches slightly around t = 6s)
    local twitch = math.sin(t * 9.0) * 0.006 * smoothstep(5.4, 5.8, t) * (1.0 - smoothstep(6.2, 6.8, t))
    surf:polygon({
        { hx - 0.022, hy - 0.010 },
        { hx - 0.028, hy - 0.046 + twitch },
        { hx - 0.005, hy - 0.022 },
    }, { color = cat_col, opacity = win_alpha })
    surf:polygon({
        { hx + 0.004, hy - 0.022 },
        { hx + 0.024, hy - 0.046 },
        { hx + 0.022, hy - 0.010 },
    }, { color = cat_col, opacity = win_alpha })

    -- Glowing amber-cyan slit eyes with periodic blink
    local blink = 1.0 - smoothstep(0.92, 0.98, math.abs(math.sin(t * 0.75)))
    if blink > 0.2 then
        surf:circle(hx - 0.010, hy - 0.002, 0.0045, { color = "#FFD166", opacity = win_alpha * blink })
        surf:circle(hx + 0.008, hy - 0.002, 0.0045, { color = "#FFD166", opacity = win_alpha * blink })
    end

    -- Whiskers
    surf:line(hx - 0.018, hy + 0.004, hx - 0.046, hy - 0.002, { color = "#3A5070", width = 0.002, opacity = win_alpha * 0.65 })
    surf:line(hx - 0.018, hy + 0.008, hx - 0.045, hy + 0.012, { color = "#3A5070", width = 0.002, opacity = win_alpha * 0.65 })

    -- Animated swaying tapered Bezier tail
    local sway = math.sin(t * 1.8) * 0.035
    surf:bezier(
        { cx + 0.045, cy - 0.015 },
        { cx + 0.085, cy - 0.010 + sway * 0.4 },
        { cx + 0.095 + sway, cy - 0.075 },
        { cx + 0.075 + sway * 1.3, cy - 0.115 },
        cat_col,
        { r0 = 0.012, r1 = 0.005, steps = 16, opacity = win_alpha }
    )
end

function M.init(ctx)
    local w = math.max(120, (ctx and ctx.width or 100) * 2)
    local h = math.max(60, (ctx and ctx.height or 36) * 3)
    state = scene_mod.new(w, h)
    intro_elapsed = 0.0
end

function M.update(dt, elapsed, ctx)
    if not state then
        M.init(ctx)
    end
    intro_elapsed = elapsed or (intro_elapsed + (dt or 0.016))
    scene_mod.update(state, dt, intro_elapsed)
end

function M.render(canvas, ctx)
    if not state then
        M.init(ctx)
    end
    local cw, ch = canvas:size()
    local sw, sh = cw * 2, ch * 3
    if sw > 0 and sh > 0 then
        local cur_w, cur_h = state.surf:size()
        if cur_w ~= sw or cur_h ~= sh then
            state.surf:resize(sw, sh)
        end
    end

    local t = intro_elapsed
    local fade_in = smoothstep(0.0, 2.2, t)
    local win_alpha = smoothstep(1.2, 3.0, t) * (1.0 - smoothstep(8.8, 11.4, t))
    local zoom = 1.0 + smoothstep(8.2, 12.2, t) * 1.25

    scene_mod.render_to_surface(state, t, zoom, fade_in)
    draw_window_and_cat(state.surf, t, win_alpha, zoom)

    state.surf:bloom({ threshold = 0.72, knee = 0.25, intensity = 0.85, radius = 5.0 })
    state.surf:tone_map({ mode = "aces", exposure = 1.05 })
    state.surf:vignette({ strength = 0.38, radius = 0.78, softness = 0.42 })

    local cells = egotop.cells(cw, ch)
    if t > 2.0 and t < 11.5 and cw >= 36 and ch >= 10 then
        local title_a = smoothstep(2.0, 3.2, t) * (1.0 - smoothstep(10.0, 11.5, t))
        if title_a > 0.1 then
            cells:put({ x = 3, y = 2, text = "CYBER-RAIN", fg = "#56D8F2", bg = "#04070E" })
            cells:put({ x = 3, y = ch - 2, text = "Esc / Enter / Space to skip", fg = "#7B8CA8", bg = "#04070E" })
        end
    end
    state.surf:present(canvas, { encoder = state.enc, cells = cells })
end

return M
