-- Cyber-Rain Cinematic Intro Sequence (5 Stages, continuous shared clock)
--   Scene 1 (0.0s .. 2.0s): Closed rainy apartment window looking at live city + skip hint
--   Scene 2 (2.0s .. 3.6s): Window sash slides open cleanly into the rainy night air
--   Scene 3 (3.6s .. 7.4s): Silhouette cat walks in, leaps onto sill, curls up & rests
--   Scene 4 (7.4s .. 10.6s): Eased camera zoom passing cleanly out through open window
--   Scene 5 (10.6s .. 13.0s): Sequential fade-in of dashboard containers over the living metropolis

local scene = require("effects.cyber_rain_scene")

local M = {}

local abs = math.abs
local sin = math.sin
local pi = math.pi
local floor = math.floor
local max = math.max
local min = math.min

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function lerp(a, b, t)
    return a + (b - a) * clamp(t, 0.0, 1.0)
end

local function smoothstep(edge0, edge1, x)
    local d = edge1 - edge0
    if abs(d) < 1e-6 then return (x >= edge1) and 1.0 or 0.0 end
    local u = clamp((x - edge0) / d, 0.0, 1.0)
    return u * u * (3.0 - 2.0 * u)
end

local function smootherstep(edge0, edge1, x)
    local d = edge1 - edge0
    if abs(d) < 1e-6 then return (x >= edge1) and 1.0 or 0.0 end
    local u = clamp((x - edge0) / d, 0.0, 1.0)
    return u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
end

local function blend_col(canvas, c_from, c_to, t)
    if canvas.blend then
        return canvas:blend(c_from, c_to, clamp(t, 0.0, 1.0))
    end
    return c_to
end

-- Sequential container fade-in mirroring egotop.lua's mosaic layout
local function draw_dashboard_emergence(canvas, w, h, elapsed, t_start, dur)
    if w < 24 or h < 10 then return end

    local span = max(0.5, dur - t_start)
    local p = clamp((elapsed - t_start) / span, 0.0, 1.0)
    if p <= 0.01 then return end

    -- Header bar fades in first (p: 0.00 .. 0.30)
    local hdr_a = smoothstep(0.00, 0.30, p)
    if hdr_a > 0.05 then
        local tag = "◈ cyber-rain  │  TELEMETRY LINK ONLINE"
        if #tag > w - 2 then
            tag = "◈ cyber-rain"
        end
        local tx = max(0, floor((w - #tag) * 0.5))
        local hdr_col = blend_col(canvas, "#0B1626", "#56D8F2", hdr_a)
        canvas:text(tx, 0, tag, hdr_col, "#04070E", 0.5 + 0.5 * hdr_a)
    end

    -- Compute mosaic body geometry matching egotop.lua (top header=1, padding=1, gap=1)
    local body_x = 1
    local body_y = 2
    local body_w = w - 2
    local body_h = h - 3
    if body_w < 16 or body_h < 8 then return end

    local left_w = floor((body_w - 1) * 0.42)
    local right_w = body_w - 1 - left_w
    local right_x = body_x + left_w + 1

    local l_top_h = floor((body_h - 1) * 0.52)
    local l_bot_h = body_h - 1 - l_top_h
    local l_bot_y = body_y + l_top_h + 1

    local r_top_h = floor((body_h - 1) * 0.54)
    local r_bot_h = body_h - 1 - r_top_h
    local r_bot_y = body_y + r_top_h + 1

    local panels = {
        {
            x = body_x, y = body_y, w = left_w, h = l_top_h,
            title = " ◈ System Information ",
            border = "#2A4A6B", title_col = "#56D8F2",
            t0 = 0.08, t1 = 0.46,
            hint = "host · kernel · uptime",
        },
        {
            x = right_x, y = body_y, w = right_w, h = r_top_h,
            title = " ◈ Live Telemetry ",
            border = "#3B6E8C", title_col = "#62E4FF",
            t0 = 0.24, t1 = 0.62,
            hint = "cpu · memory · gpu",
        },
        {
            x = body_x, y = l_bot_y, w = left_w, h = l_bot_h,
            title = " ◈ Storage & Network ",
            border = "#2A4A6B", title_col = "#56D8F2",
            t0 = 0.40, t1 = 0.78,
            hint = "mounts · disk i/o · rx/tx",
        },
        {
            x = right_x, y = r_bot_y, w = right_w, h = r_bot_h,
            title = " ◈ Processes ",
            border = "#4A3A6B", title_col = "#C86DD7",
            t0 = 0.56, t1 = 0.94,
            hint = "live process table · [/] filter",
        },
    }

    for i = 1, #panels do
        local pn = panels[i]
        local a = smoothstep(pn.t0, pn.t1, p)
        if a > 0.04 and pn.w >= 6 and pn.h >= 3 then
            local b_col = blend_col(canvas, "#08101C", pn.border, a)
            local t_col = blend_col(canvas, "#0C1828", pn.title_col, a)
            canvas:box({
                x = pn.x,
                y = pn.y,
                w = pn.w,
                h = pn.h,
                style = "rounded",
                color = b_col,
                title = pn.title,
                title_color = t_col,
                z = 0.97,
            })
            -- Subtle initialization bar inside each container as it fades in
            if pn.h >= 5 and pn.w >= 14 and a > 0.25 then
                local bar_w = min(pn.w - 4, 24)
                local bx = pn.x + 2
                local by = pn.y + 2
                canvas:bar({
                    x = bx,
                    y = by,
                    w = bar_w,
                    ratio = a,
                    filled_char = "━",
                    empty_char = "─",
                    gradient = { "#1B3B54", pn.title_col },
                    empty_color = "#101B2B",
                    z = 0.98,
                })
                if pn.h >= 6 then
                    local h_col = blend_col(canvas, "#0A1320", "#6E7F9C", a)
                    local max_len = max(1, pn.w - 4)
                    canvas:text(bx, by + 1, string.sub(pn.hint, 1, max_len), h_col, nil, 0.5 + 0.5 * a)
                end
            end
        end
    end
end

function M.init(ctx)
    local _ = ctx
end

function M.update(dt, elapsed, ctx)
    local _ = dt
    local dur = (ctx and ctx.duration) or 13.0
    if ctx and ctx.reveal then
        local rev = smoothstep(dur * 0.84, dur, elapsed)
        ctx.reveal(rev)
    end
    if ctx and ctx.finish and elapsed >= dur then
        ctx.finish()
    end
end

function M.render(canvas, ctx)
    local w = canvas.width
    local h = canvas.height
    if w < 16 or h < 8 then return end

    local t = (ctx and ctx.time) or 0.0
    local dur = (ctx and ctx.duration) or 13.0
    local p_total = (ctx and ctx.progress) or clamp(t / dur, 0.0, 1.0)
    local elapsed = p_total * dur

    -- Scene timing keyframes (seconds)
    local T_OPEN_START = 2.0
    local T_OPEN_END   = 3.6
    local T_CAT_START  = 3.6
    local T_ZOOM_START = 7.4
    local T_ZOOM_END   = 10.6

    -- Camera & window state across scenes
    local zoom_p = smootherstep(T_ZOOM_START, T_ZOOM_END, elapsed)
    local interior_alpha = 1.0 - smoothstep(0.12, 0.90, zoom_p)
    local zoom = lerp(0.68, 1.00, zoom_p)
    local cam_x = 0.50 + 0.002 * sin(t * 0.65) * (1.0 - zoom_p)
    local cam_y = lerp(0.54, 0.52, zoom_p)

    local window_open = smoothstep(T_OPEN_START, T_OPEN_END, elapsed)

    -- Skip hint fade during Scene 1
    local hint_in  = smoothstep(0.05, 0.45, elapsed)
    local hint_out = 1.0 - smoothstep(1.75, 2.25, elapsed)
    local hint_alpha = hint_in * hint_out

    -- Synchronized window sill geometry for cat placement
    local wrect = scene.window_rect(w, h, interior_alpha)
    local sill_v = (wrect.sill_y - 1) / max(1, h)
    local floor_v = min(0.95, sill_v + 0.14)

    -- Cat state (Scenes 3 & 4)
    local cat = nil
    if elapsed >= T_CAT_START and interior_alpha > 0.06 then
        local ct = elapsed - T_CAT_START
        local cat_x, cat_y, pose

        if ct < 1.15 then
            -- Walk along dark room floor toward left window sill edge
            local k = smoothstep(0.0, 1.15, ct)
            cat_x = lerp(0.09, 0.24, k)
            cat_y = floor_v
            pose = "walk"
        elseif ct < 1.50 then
            -- Gather weight before leap
            cat_x = 0.24
            cat_y = floor_v
            pose = "crouch"
        elseif ct < 2.05 then
            -- Parabolic jump up onto the windowsill
            local k = clamp((ct - 1.50) / 0.55, 0.0, 1.0)
            cat_x = lerp(0.24, 0.36, k)
            cat_y = lerp(floor_v, sill_v, k) - 0.14 * sin(pi * k)
            pose = "leap"
        elseif ct < 2.65 then
            -- Step & tuck neatly onto sill
            local k = smoothstep(2.05, 2.65, ct)
            cat_x = lerp(0.36, 0.38, k)
            cat_y = sill_v
            pose = "settle"
        else
            -- Settled curled idle on windowsill, riding parallax out past left-bottom during Scene 4
            cat_x = lerp(0.38, 0.20, zoom_p)
            cat_y = sill_v
            pose = "curl"
        end

        local blink = (ct > 3.0 and ct < 3.18) or (ct > 5.1 and ct < 5.26)
        cat = {
            visible = true,
            x_u = cat_x,
            y_v = cat_y,
            pose = pose,
            blink = blink,
        }
    end

    -- Render unified living city + rain + apartment window + cat
    scene.render(canvas, ctx, {
        t = t,
        density = lerp(0.84, 0.94, window_open),
        zoom = zoom,
        cam_x = cam_x,
        cam_y = cam_y,
        interior_alpha = interior_alpha,
        window_open = window_open,
        hint_alpha = hint_alpha,
        cat = cat,
    })

    -- Scene 5 (10.6s .. 13.0s): sequential fade-in of dashboard container frames over the living city
    if elapsed >= T_ZOOM_END and elapsed < dur then
        draw_dashboard_emergence(canvas, w, h, elapsed, T_ZOOM_END, dur)
    end
end

return M
