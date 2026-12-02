-- Cyber-Rain Scene Engine
-- Shared procedural cyberpunk night metropolis renderer used seamlessly by both the
-- five-stage apartment-window intro and the continuous dashboard background.
--
-- Layers (back-to-front via z-depth):
--   0.10  Deep nocturnal gradient sky + cyan/violet horizon glow domes
--   0.18  Subtle distant skyline mist & blinking aviation beacons
--   0.25  Three-depth smoothly wrapping storm clouds (dark slate -> neon underlit)
--   0.32  Far megastructure silhouettes & transmission spires
--   0.48  Midground cyber towers with varied lit rooms & glowing neon signage
--   0.60  Foreground flanking buildings & fire-escape silhouettes
--   0.66  Elevated viaduct monorail + lit carriages
--   0.74  Multi-lane wet asphalt avenue, traffic signals, moving headlights/taillights & reflections
--   0.82  Three-depth angled rain streaks + rooftop/sill/street splash ripples
--   0.92  Optional apartment room frame, rain-streaked glass & sliding sash (intro Scenes 1-4)
--   0.96  Optional articulated silhouette cat with breathing & tail sway (intro Scenes 3-4)

local M = {}

local floor = math.floor
local abs = math.abs
local sin = math.sin
local min = math.min
local max = math.max
local sqrt = math.sqrt

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

-- Precomputed color palettes (avoids per-cell hex formatting overhead in render loops)
local SKY_BANDS = {
    "#03050B", "#04070F", "#050914", "#060C19", "#081020",
    "#0B1528", "#0E1A30", "#112039", "#152642", "#192C4A",
}

local CLOUD_COLORS = {
    far  = { "#090F1C", "#0D1526", "#121D32" },
    mid  = { "#101A2C", "#18273F", "#1F2D49" },
    low  = { "#1A2940", "#223450", "#2A3E5D" },
}

local BLDG_BG = {
    far  = { "#080E1A", "#0A1120", "#0C1425" },
    mid  = { "#0C1422", "#101A2B", "#131F33", "#152137" },
    fore = { "#060A12", "#090F1A", "#0C1422" },
}

local BLDG_EDGE = {
    far  = "#152236",
    mid  = "#1E304B",
    fore = "#223654",
}

local WIN_COLORS = {
    "#4DE1F7", -- cool cyan office glow
    "#F3B85C", -- warm amber room
    "#7CB8FF", -- pale ice blue monitor light
    "#D474E3", -- muted magenta/violet apartment
    "#9AD2E6", -- soft pale slate-white
    "#4B6488", -- dim ambient blind
}

local NEON_SIGNS = {
    { text = "雨夜", fg = "#56ECFF", glow = "#134154", bg = "#091E2A" },
    { text = "電脳", fg = "#E86CE6", glow = "#3F1748", bg = "#1F0D26" },
    { text = "NEON", fg = "#62E4FF", glow = "#163D52", bg = "#0A1C29" },
    { text = "珈琲", fg = "#F5BA62", glow = "#4A2E14", bg = "#21150B" },
    { text = "24H",  fg = "#FF6D8E", glow = "#471729", bg = "#210B14" },
    { text = "零式", fg = "#7AA8FF", glow = "#1A2B52", bg = "#0D162B" },
    { text = "夢街", fg = "#DF70F0", glow = "#3C184A", bg = "#1E0D26" },
    { text = "CYBR", fg = "#52E6C8", glow = "#13423A", bg = "#09211E" },
}

local RAIN_COLS = {
    far  = { "#2D425E", "#375070" },
    mid  = { "#4F749B", "#628BB8" },
    near = { "#89B6DC", "#A9D5F5", "#65D8EE" },
}

local SIG_COLORS = {
    red   = { on = "#FF4B66", glow = "#5B1824", dim = "#2C161D" },
    amber = { on = "#FFBE4E", glow = "#563D12", dim = "#2A2112" },
    green = { on = "#48E6A8", glow = "#134733", dim = "#132920" },
}

-- Deterministic integer hash in [0, 1)
local function hash01(a, b, c)
    local n = (a * 374761393 + b * 668265263 + (c or 0) * 2147483647) % 1048573
    if n < 0 then n = -n end
    local x = sin(n * 12.9898 + (b or 1) * 78.233) * 43758.5453
    return x - floor(x)
end

-- World building definitions in normalized [0..1] world X coordinates
-- Far layer (depth 0.25), Mid layer (depth 0.55), Fore edge layer (depth 0.88)
local FAR_TOWERS = {
    { u = 0.04, w = 0.08, h = 0.44, spire = 0.11, step = 1, beacon = 1 },
    { u = 0.13, w = 0.10, h = 0.56, spire = 0.15, step = 2, beacon = 0 },
    { u = 0.25, w = 0.09, h = 0.49, spire = 0.08, step = 1, beacon = 1 },
    { u = 0.36, w = 0.12, h = 0.63, spire = 0.17, step = 2, beacon = 1 },
    { u = 0.49, w = 0.08, h = 0.46, spire = 0.07, step = 0, beacon = 0 },
    { u = 0.59, w = 0.11, h = 0.59, spire = 0.14, step = 2, beacon = 1 },
    { u = 0.72, w = 0.09, h = 0.51, spire = 0.09, step = 1, beacon = 0 },
    { u = 0.83, w = 0.10, h = 0.55, spire = 0.13, step = 1, beacon = 1 },
    { u = 0.94, w = 0.07, h = 0.42, spire = 0.07, step = 0, beacon = 0 },
}

local MID_TOWERS = {
    { u = 0.02, w = 0.09, h = 0.37, roof = "slant_r", sign = 1, pal = 1, seed = 11 },
    { u = 0.12, w = 0.11, h = 0.47, roof = "flat_ac", sign = 2, pal = 2, seed = 23 },
    { u = 0.24, w = 0.08, h = 0.33, roof = "crown",   sign = 3, pal = 3, seed = 37 },
    { u = 0.34, w = 0.10, h = 0.44, roof = "spire",   sign = 4, pal = 4, seed = 41 },
    { u = 0.46, w = 0.12, h = 0.52, roof = "stepped", sign = 5, pal = 1, seed = 53 },
    { u = 0.60, w = 0.09, h = 0.41, roof = "slant_l", sign = 6, pal = 2, seed = 67 },
    { u = 0.70, w = 0.11, h = 0.48, roof = "flat_ac", sign = 7, pal = 3, seed = 79 },
    { u = 0.82, w = 0.10, h = 0.39, roof = "crown",   sign = 8, pal = 4, seed = 89 },
    { u = 0.93, w = 0.08, h = 0.35, roof = "flat_ac", sign = 1, pal = 2, seed = 97 },
}

local FORE_TOWERS = {
    { u = -0.02, w = 0.12, h = 0.58, pal = 1, seed = 101 },
    { u = 0.89,  w = 0.13, h = 0.60, pal = 2, seed = 109 },
}

local CLOUD_BANKS = {
    -- layer: 1 far, 2 mid, 3 low
    { layer = 1, u0 = 0.10, v = 0.12, rx = 0.16, ry = 0.045, speed = 0.008, seed = 1 },
    { layer = 1, u0 = 0.48, v = 0.09, rx = 0.21, ry = 0.050, speed = 0.008, seed = 2 },
    { layer = 1, u0 = 0.82, v = 0.15, rx = 0.17, ry = 0.042, speed = 0.008, seed = 3 },
    { layer = 2, u0 = 0.20, v = 0.20, rx = 0.15, ry = 0.040, speed = 0.015, seed = 4 },
    { layer = 2, u0 = 0.62, v = 0.18, rx = 0.19, ry = 0.046, speed = 0.015, seed = 5 },
    { layer = 2, u0 = 0.92, v = 0.23, rx = 0.14, ry = 0.036, speed = 0.015, seed = 6 },
    { layer = 3, u0 = 0.05, v = 0.27, rx = 0.14, ry = 0.032, speed = 0.023, seed = 7 },
    { layer = 3, u0 = 0.44, v = 0.29, rx = 0.16, ry = 0.034, speed = 0.023, seed = 8 },
    { layer = 3, u0 = 0.77, v = 0.26, rx = 0.15, ry = 0.030, speed = 0.023, seed = 9 },
}

local VEHICLES = {
    -- lane 1: right -> left (upper far lane)
    { lane = 1, dir = -1, u0 = 0.08, speed = 0.095, len = 3, col = "#FF617B", head = "#FF99AA", kind = "sedan" },
    { lane = 1, dir = -1, u0 = 0.37, speed = 0.110, len = 4, col = "#FF5370", head = "#FFAA77", kind = "van" },
    { lane = 1, dir = -1, u0 = 0.69, speed = 0.090, len = 3, col = "#E855B8", head = "#FF8AD6", kind = "coupe" },
    { lane = 1, dir = -1, u0 = 0.91, speed = 0.105, len = 3, col = "#FF6C54", head = "#FFB088", kind = "sedan" },
    -- lane 2: left -> right (foreground avenue)
    { lane = 2, dir = 1,  u0 = 0.14, speed = 0.120, len = 4, col = "#8BEBFF", head = "#E6FBFF", kind = "coupe" },
    { lane = 2, dir = 1,  u0 = 0.45, speed = 0.105, len = 5, col = "#F3C36A", head = "#FFF2C8", kind = "truck" },
    { lane = 2, dir = 1,  u0 = 0.78, speed = 0.130, len = 3, col = "#74D8FF", head = "#DCF7FF", kind = "sedan" },
    -- lane 3: right -> left fast lane
    { lane = 3, dir = -1, u0 = 0.22, speed = 0.145, len = 3, col = "#FF5B7D", head = "#FF9EB4", kind = "bike" },
    { lane = 3, dir = -1, u0 = 0.56, speed = 0.135, len = 4, col = "#F5A056", head = "#FFD299", kind = "taxi" },
    { lane = 3, dir = -1, u0 = 0.84, speed = 0.140, len = 3, col = "#FF4F70", head = "#FF8FA6", kind = "sedan" },
}

-- Map normalized city world coordinates (u, v) to screen cell coordinates under camera zoom/pitch
local function project_city(u, v, w, h, zoom, cam_x, cam_y)
    local sx = (u - cam_x) * zoom + 0.5
    local sy = (v - cam_y) * zoom + 0.52
    return floor(sx * w), floor(sy * h), sx, sy
end

local function project_span_w(du, w, zoom)
    return max(2, floor(du * zoom * w + 0.5))
end

-- Draw sky bands & atmospheric horizon glow domes
local function draw_sky(canvas, w, h, zoom, cam_y, window_rect)
    local x0 = window_rect and window_rect.x0 or 0
    local x1 = window_rect and window_rect.x1 or (w - 1)
    local y0 = window_rect and window_rect.y0 or 0
    local y1 = window_rect and window_rect.y1 or (h - 1)
    local span_w = x1 - x0 + 1
    if span_w <= 0 or y1 < y0 then return end

    local n_bands = #SKY_BANDS
    local _, horizon_y = project_city(0.5, 0.77, w, h, zoom, 0.5, cam_y)
    local _, sky_top_y = project_city(0.5, 0.0, w, h, zoom, 0.5, cam_y)
    local sky_span = max(1, horizon_y - sky_top_y)

    for y = y0, min(y1, horizon_y + 1) do
        local frac = clamp((y - sky_top_y) / sky_span, 0.0, 1.0)
        local idx = clamp(floor(frac * (n_bands - 1)) + 1, 1, n_bands)
        canvas:fill(x0, y, span_w, 1, " ", SKY_BANDS[idx], SKY_BANDS[idx])
    end

    -- Soft volumetric cyan/violet atmospheric glow fields over city core
    -- Uses exact Egotop Canvas `radial_field` schema (u, v, radius, halo_radius, inner_color, outer_color, halo_color, halo_strength, z, ramp)
    if canvas.radial_field then
        local _, _, cx1, cy1 = project_city(0.32, 0.66, w, h, zoom, 0.5, cam_y)
        local _, _, cx2, cy2 = project_city(0.68, 0.64, w, h, zoom, 0.5, cam_y)
        canvas:radial_field({
            u = clamp(cx1, 0.05, 0.95),
            v = clamp(cy1, 0.15, 0.85),
            radius = 0.04 * zoom,
            halo_radius = 0.28 * zoom,
            aspect = 1.9,
            inner_color = "#133A4F",
            outer_color = "#0A1B2C",
            halo_color = "#103044",
            halo_strength = 0.24,
            noise_scale = 36.0,
            z = 0.14,
            ramp = " .:-",
        })
        canvas:radial_field({
            u = clamp(cx2, 0.05, 0.95),
            v = clamp(cy2, 0.15, 0.85),
            radius = 0.035 * zoom,
            halo_radius = 0.26 * zoom,
            aspect = 1.9,
            inner_color = "#29153D",
            outer_color = "#120B21",
            halo_color = "#221236",
            halo_strength = 0.22,
            noise_scale = 38.0,
            z = 0.14,
            ramp = " .:-",
        })
    end
end

-- Draw 3 layers of drifting storm clouds
local function draw_clouds(canvas, w, h, t, zoom, cam_x, cam_y, bounds)
    local x_min, x_max = bounds.x0, bounds.x1
    local y_min, y_max = bounds.y0, bounds.y1

    for i = 1, #CLOUD_BANKS do
        local cb = CLOUD_BANKS[i]
        local u = (cb.u0 + t * cb.speed) % 1.3 - 0.15
        local cx, cy = project_city(u, cb.v, w, h, zoom, cam_x, cam_y)
        local rx = max(3, floor(cb.rx * zoom * w))
        local ry = max(1, floor(cb.ry * zoom * h))
        local pal = (cb.layer == 1) and CLOUD_COLORS.far
            or ((cb.layer == 2) and CLOUD_COLORS.mid or CLOUD_COLORS.low)
        local z = 0.22 + cb.layer * 0.03

        for dy = -ry, ry do
            local py = cy + dy
            if py >= y_min and py <= y_max then
                local ny = dy / max(1, ry)
                local row_span = floor(rx * sqrt(max(0.0, 1.0 - ny * ny)))
                local ch = (dy == -ry) and "░" or ((dy >= ry - 1) and "▒" or "▓")
                local col = (dy >= 1) and pal[3] or ((dy == 0) and pal[2] or pal[1])
                for dx = -row_span, row_span do
                    local px = cx + dx
                    if px >= x_min and px <= x_max then
                        local edge = abs(dx) / max(1, row_span)
                        if edge < 0.72 or ((px + py + cb.seed) % 2 == 0) then
                            local draw_ch = (edge > 0.78) and "░" or ch
                            canvas:put_z(px, py, z, draw_ch, col, nil, 1.0)
                        end
                    end
                end
            end
        end
    end
end

-- Draw one skyscraper with facade ribs, varied lit windows, and optional crown/spire/sign
local function draw_tower(canvas, x0, y0, tw, th, z, bg_col, edge_col, bldg, t, bounds, draw_windows, draw_sign)
    local bx0 = max(bounds.x0, x0)
    local bx1 = min(bounds.x1, x0 + tw - 1)
    local by0 = max(bounds.y0, y0)
    local by1 = min(bounds.y1, y0 + th - 1)
    if bx1 < bx0 or by1 < by0 then return end

    -- Base building silhouette fill
    canvas:fill(bx0, by0, bx1 - bx0 + 1, by1 - by0 + 1, " ", bg_col, bg_col)

    -- Left & right crisp architectural edges + subtle vertical ribs
    for y = by0, by1 do
        if x0 >= bounds.x0 and x0 <= bounds.x1 then
            canvas:put_z(x0, y, z + 0.005, "│", edge_col, bg_col, 1.0)
        end
        local rx = x0 + tw - 1
        if rx > x0 and rx >= bounds.x0 and rx <= bounds.x1 then
            canvas:put_z(rx, y, z + 0.005, "│", edge_col, bg_col, 1.0)
        end
        if draw_windows and tw >= 8 then
            local rib = x0 + floor(tw * 0.5)
            if rib >= bx0 and rib <= bx1 then
                canvas:put_z(rib, y, z + 0.003, "┆", edge_col, bg_col, 0.65)
            end
        end
    end

    -- Rooftop cornice / crown details
    if y0 >= bounds.y0 and y0 <= bounds.y1 then
        for x = bx0, bx1 do
            local ch = "▀"
            if bldg.roof == "slant_r" and x > x0 + tw * 0.6 then ch = "▄" end
            if bldg.roof == "slant_l" and x < x0 + tw * 0.4 then ch = "▄" end
            canvas:put_z(x, y0, z + 0.01, ch, edge_col, bg_col, 1.0)
        end
    end

    -- Lit windows grid
    if draw_windows and tw >= 5 and th >= 4 then
        local step_x = 2
        for wy = by0 + 1, by1 - 1, 2 do
            for wx = x0 + 1, x0 + tw - 2, step_x do
                if wx >= bounds.x0 and wx <= bounds.x1 then
                    local hval = hash01(wx - x0 + bldg.seed, wy - y0, bldg.seed)
                    -- Dynamic slow flicker on a small subset of windows
                    local flicker = 1.0
                    if hval > 0.86 then
                        flicker = (sin(t * 2.3 + hval * 40.0) > -0.35) and 1.0 or 0.0
                    end
                    if hval > 0.56 and flicker > 0.5 then
                        local c_idx = (floor(hval * 100) % #WIN_COLORS) + 1
                        local wcol = WIN_COLORS[c_idx]
                        local glyph = (hval > 0.82) and "▪" or ((hval > 0.68) and "▫" or "·")
                        canvas:put_z(wx, wy, z + 0.012, glyph, wcol, bg_col, 1.0)
                    end
                end
            end
        end
    end

    -- Glowing cyberpunk neon billboard/vertical kanji sign (wide-char safe clipping)
    if draw_sign and bldg.sign and tw >= 7 and th >= 7 then
        local sg = NEON_SIGNS[((bldg.sign - 1) % #NEON_SIGNS) + 1]
        local sx = x0 + max(1, floor(tw * 0.25))
        local sy = y0 + max(2, floor(th * 0.22))
        local flick = sin(t * 7.5 + bldg.seed) * sin(t * 19.0 + bldg.seed * 0.3)
        local alive = (flick > -0.82)
        local fg = alive and sg.fg or sg.glow
        local bg = alive and sg.bg or bg_col
        if sy >= bounds.y0 and sy <= bounds.y1 then
            local label = sg.text
            local max_col = min(bounds.x1, x0 + tw - 2)
            local col_x = sx
            for _, code in utf8.codes(label) do
                local char_w = (code > 127) and 2 or 1
                if col_x >= bounds.x0 and (col_x + char_w - 1) <= max_col then
                    canvas:put_z(col_x, sy, z + 0.025, utf8.char(code), fg, bg, 1.0)
                end
                col_x = col_x + char_w
            end
        end
    end
end

-- Draw far & mid & fore skyscrapers
local function draw_skyline(canvas, w, h, t, zoom, cam_x, cam_y, bounds)
    local _, base_y = project_city(0.5, 0.77, w, h, zoom, cam_x, cam_y)

    -- 1. Far megastructures
    for i = 1, #FAR_TOWERS do
        local ft = FAR_TOWERS[i]
        local x0, y0 = project_city(ft.u, 0.77 - ft.h, w, h, zoom, cam_x, cam_y)
        local tw = project_span_w(ft.w, w, zoom)
        local th = max(2, base_y - y0)
        local pal = BLDG_BG.far[((i - 1) % #BLDG_BG.far) + 1]
        draw_tower(canvas, x0, y0, tw, th, 0.32, pal, BLDG_EDGE.far, { seed = i * 17 }, t, bounds, false, false)

        -- Spire & blinking aircraft warning beacon
        if ft.spire and ft.spire > 0 then
            local sp_x = x0 + floor(tw * 0.5)
            local _, sp_top = project_city(ft.u, 0.77 - ft.h - ft.spire, w, h, zoom, cam_x, cam_y)
            if sp_x >= bounds.x0 and sp_x <= bounds.x1 then
                for sy = max(bounds.y0, sp_top + 1), min(bounds.y1, y0 - 1) do
                    canvas:put_z(sp_x, sy, 0.33, "│", "#253A57", nil, 1.0)
                end
                if ft.beacon == 1 and sp_top >= bounds.y0 and sp_top <= bounds.y1 then
                    local pulse = (sin(t * 3.1 + i * 1.9) > 0.15)
                    canvas:put_z(sp_x, sp_top, 0.34, pulse and "●" or "·", pulse and "#FF4A6E" or "#4E2230", nil, 1.0)
                end
            end
        end
    end

    -- 2. Midground cyber towers + lit rooms + neon signs
    for i = 1, #MID_TOWERS do
        local mt = MID_TOWERS[i]
        local x0, y0 = project_city(mt.u, 0.77 - mt.h, w, h, zoom, cam_x, cam_y)
        local tw = project_span_w(mt.w, w, zoom)
        local th = max(3, base_y - y0)
        local pal = BLDG_BG.mid[((mt.pal - 1) % #BLDG_BG.mid) + 1]
        draw_tower(canvas, x0, y0, tw, th, 0.48, pal, BLDG_EDGE.mid, mt, t, bounds, true, true)
    end

    -- 3. Flanking foreground dark towers framing the night canyon
    for i = 1, #FORE_TOWERS do
        local bt = FORE_TOWERS[i]
        local x0, y0 = project_city(bt.u, 0.80 - bt.h, w, h, zoom, cam_x, cam_y)
        local tw = project_span_w(bt.w, w, zoom)
        local th = max(4, base_y + 2 - y0)
        local pal = BLDG_BG.fore[((bt.pal - 1) % #BLDG_BG.fore) + 1]
        draw_tower(canvas, x0, y0, tw, th, 0.60, pal, BLDG_EDGE.fore, bt, t, bounds, true, false)
    end
end

-- Draw elevated metro monorail + moving lighted train + city traffic avenue + wet reflections
local function draw_infrastructure_and_traffic(canvas, w, h, t, zoom, cam_x, cam_y, bounds)
    -- 1. Elevated Viaduct & gliding monorail train at v = 0.725
    local _, rail_y = project_city(0.5, 0.725, w, h, zoom, cam_x, cam_y)
    if rail_y >= bounds.y0 and rail_y + 1 <= bounds.y1 then
        local span_w = bounds.x1 - bounds.x0 + 1
        canvas:fill(bounds.x0, rail_y, span_w, 1, "━", "#22344D", "#0A101D")
        -- Pillars beneath viaduct
        for px = bounds.x0, bounds.x1, 14 do
            for py = rail_y + 1, min(bounds.y1, rail_y + 3) do
                canvas:put_z(px, py, 0.64, "┃", "#19283D", nil, 1.0)
            end
        end
        -- Gliding cyber monorail (cycles smoothly left->right)
        local train_u = ((t * 0.085) % 1.35) - 0.18
        local tx = select(1, project_city(train_u, 0.725, w, h, zoom, cam_x, cam_y))
        local train_len = max(10, floor(0.11 * zoom * w))
        if rail_y - 1 >= bounds.y0 then
            for k = 0, train_len - 1 do
                local cx = tx + k
                if cx >= bounds.x0 and cx <= bounds.x1 then
                    local ch, fg, bg
                    if k == train_len - 1 then
                        ch, fg, bg = "▶", "#E6FCFF", "#1E4B63"
                    elseif k == 0 then
                        ch, fg, bg = "◀", "#FF5470", "#2A121D"
                    elseif k % 3 == 0 then
                        ch, fg, bg = "▌", "#1A2C44", "#0C1524"
                    else
                        ch, fg, bg = "▀", "#72E6FA", "#18394E"
                    end
                    canvas:put_z(cx, rail_y - 1, 0.66, ch, fg, bg, 1.0)
                end
            end
        end
    end

    -- 2. Ground Multi-Lane Wet Asphalt Avenue (v = 0.77 .. 0.99)
    local _, road_top = project_city(0.5, 0.77, w, h, zoom, cam_x, cam_y)
    local _, road_bot = project_city(0.5, 1.00, w, h, zoom, cam_x, cam_y)
    local ry0 = max(bounds.y0, road_top)
    local ry1 = min(bounds.y1, max(road_bot, h - 1))
    if ry1 < ry0 then return end

    for y = ry0, ry1 do
        local frac = (y - road_top) / max(1, (road_bot - road_top))
        local road_bg = (frac < 0.25) and "#080D18" or ((frac < 0.6) and "#060A13" or "#04070E")
        canvas:fill(bounds.x0, y, bounds.x1 - bounds.x0 + 1, 1, " ", road_bg, road_bg)
    end

    -- Dashed highway lane dividers
    local _, div1_y = project_city(0.5, 0.825, w, h, zoom, cam_x, cam_y)
    local _, div2_y = project_city(0.5, 0.875, w, h, zoom, cam_x, cam_y)
    for _, ly in ipairs({ div1_y, div2_y }) do
        if ly >= bounds.y0 and ly <= bounds.y1 then
            for x = bounds.x0, bounds.x1 do
                if (x % 5) < 2 then
                    canvas:put_z(x, ly, 0.69, "─", "#2D4260", "#060A13", 1.0)
                end
            end
        end
    end

    -- Streetlight poles + cyan/amber neon halo on wet sidewalk top
    local _, curb_y = project_city(0.5, 0.775, w, h, zoom, cam_x, cam_y)
    if curb_y >= bounds.y0 and curb_y <= bounds.y1 then
        for u = 0.10, 0.92, 0.20 do
            local lx = select(1, project_city(u, 0.775, w, h, zoom, cam_x, cam_y))
            if lx >= bounds.x0 and lx <= bounds.x1 then
                local lamp_col = (floor(u * 10) % 2 == 0) and "#52D8F2" or "#F2B65A"
                if curb_y - 2 >= bounds.y0 then
                    canvas:put_z(lx, curb_y - 2, 0.71, "┭", "#334A68", nil, 1.0)
                    canvas:put_z(lx, curb_y - 1, 0.71, "│", "#253750", nil, 1.0)
                    if lx + 1 <= bounds.x1 then
                        canvas:put_z(lx + 1, curb_y - 2, 0.72, "●", lamp_col, nil, 1.0)
                    end
                end
                canvas:put_z(lx, curb_y, 0.71, "┴", "#2C425E", nil, 1.0)
            end
        end
    end

    -- Intersection Traffic Signals (at u = 0.35 & u = 0.66) cycling green -> amber -> red -> green
    local cycle = (t * 0.25) % 10.0
    local ns_state = (cycle < 4.5) and "green" or ((cycle < 5.7) and "amber" or "red")
    local sig_positions = { 0.35, 0.66 }
    for idx = 1, #sig_positions do
        local su = sig_positions[idx]
        local sx, sy = project_city(su, 0.79, w, h, zoom, cam_x, cam_y)
        if sx >= bounds.x0 and sx <= bounds.x1 then
            local state = (idx == 1) and ns_state
                or ((ns_state == "red") and "green" or ((ns_state == "green") and "red" or "amber"))
            local st_c = SIG_COLORS[state]
            for py = max(bounds.y0, sy - 2), min(bounds.y1, sy) do
                canvas:put_z(sx, py, 0.74, "┃", "#1E2D42", nil, 1.0)
            end
            if sy - 3 >= bounds.y0 and sy - 3 <= bounds.y1 then
                canvas:put_z(sx, sy - 3, 0.75, "●", st_c.on, st_c.glow, 1.0)
            end
            -- Vertical reflection shimmering on wet road below traffic light
            for rdy = 2, 5 do
                local py = sy + rdy
                if py >= bounds.y0 and py <= bounds.y1 then
                    local sway = floor(sin(t * 3.0 + py + idx) * 0.7 + 0.5)
                    local rx = sx + sway
                    if rx >= bounds.x0 and rx <= bounds.x1 then
                        canvas:put_z(rx, py, 0.73, (rdy % 2 == 0) and "│" or ":", st_c.dim, nil, 1.0)
                    end
                end
            end
        end
    end

    -- Moving vehicles across 3 lanes + headlight/taillight streaks + road puddle reflection
    local lane_vs = { 0.805, 0.850, 0.900 }
    local stop_factor = (ns_state == "red") and 0.72 or 1.0
    for i = 1, #VEHICLES do
        local v = VEHICLES[i]
        local lane_v = lane_vs[v.lane]
        local u = (v.u0 + v.dir * t * v.speed * stop_factor) % 1.16
        if u < -0.08 then u = u + 1.16 elseif u > 1.08 then u = u - 1.16 end

        local vx, vy = project_city(u, lane_v, w, h, zoom, cam_x, cam_y)
        if vy >= bounds.y0 and vy <= bounds.y1 then
            local vlen = max(2, floor(v.len * zoom))
            for k = 0, vlen - 1 do
                local px = vx + k
                if px >= bounds.x0 and px <= bounds.x1 then
                    local is_front = (v.dir == 1 and k == vlen - 1) or (v.dir == -1 and k == 0)
                    local is_rear  = (v.dir == 1 and k == 0) or (v.dir == -1 and k == vlen - 1)
                    local ch = is_front and "▸" or (is_rear and "▪" or "▄")
                    if v.dir == -1 and is_front then ch = "◂" end
                    local fg = is_front and v.head or v.col
                    canvas:put_z(px, vy, 0.76, ch, fg, "#080E1A", 1.0)
                end
            end
            -- Headlight beam forward on wet asphalt
            local beam_dir = v.dir
            local beam_x = (beam_dir == 1) and (vx + vlen) or (vx - 1)
            for b = 0, 2 do
                local bx = beam_x + beam_dir * b
                if bx >= bounds.x0 and bx <= bounds.x1 then
                    local bch = (b == 0) and "═" or "·"
                    canvas:put_z(bx, vy, 0.74, bch, v.col, nil, 0.75)
                end
            end
            -- Wet asphalt puddle shimmer directly below vehicle
            for rdy = 1, 2 do
                local py = vy + rdy
                if py >= bounds.y0 and py <= bounds.y1 then
                    local rx = vx + floor(vlen * 0.5) + floor(sin(t * 3.4 + py * 1.5 + i) * 0.8 + 0.5)
                    if rx >= bounds.x0 and rx <= bounds.x1 then
                        canvas:put_z(rx, py, 0.72, (rdy == 1) and "~" or ":", v.col, nil, 0.55)
                    end
                end
            end
        end
    end

    -- Soft wet asphalt reflection columns from upper city neon signs
    for i = 1, 8 do
        local ru = 0.08 + (i - 1) * 0.12
        local rx = select(1, project_city(ru, 0.92, w, h, zoom, cam_x, cam_y))
        local rcol = (i % 3 == 0) and "#3E1B46" or ((i % 2 == 0) and "#174258" or "#3D2B16")
        for rdy = 0, 3 do
            local py = road_bot - 1 - rdy
            if py >= ry0 and py <= ry1 then
                local sx = rx + floor(sin(t * 2.7 + py * 1.3 + i) * 1.2 + 0.5)
                if sx >= bounds.x0 and sx <= bounds.x1 then
                    canvas:put_z(sx, py, 0.71, (rdy % 2 == 0) and "░" or "▒", rcol, nil, 1.0)
                end
            end
        end
    end
end

-- Draw 3 layers of angled rainfall + ground/sill/rooftop splashes
local function draw_rain(canvas, w, h, t, density, bounds)
    local x0, x1 = bounds.x0, bounds.x1
    local y0, y1 = bounds.y0, bounds.y1
    local span_w = x1 - x0 + 1
    local span_h = y1 - y0 + 1
    if span_w <= 2 or span_h <= 2 then return end

    local far_n  = floor(clamp(density, 0.1, 1.0) * span_w * 0.48)
    local mid_n  = floor(clamp(density, 0.1, 1.0) * span_w * 0.36)
    local near_n = floor(clamp(density, 0.1, 1.0) * span_w * 0.22)

    -- Layer 1: fine distant drizzle (steep angle)
    for i = 1, far_n do
        local seed = i * 31
        local speed = 9.0 + (i % 5) * 1.4
        local ry = y0 + floor((hash01(i, 1, 7) * span_h + t * speed) % span_h)
        local drift = floor((ry - y0) * -0.18)
        local rx = x0 + floor((hash01(i, 2, 13) * span_w + drift + t * -1.8) % span_w)
        if rx >= x0 and rx <= x1 and ry >= y0 and ry <= y1 then
            local col = RAIN_COLS.far[(seed % 2) + 1]
            canvas:put_z(rx, ry, 0.80, "╵", col, nil, 1.0)
        end
    end

    -- Layer 2: mid diagonal cyber rain streaks
    for i = 1, mid_n do
        local speed = 15.0 + (i % 4) * 2.2
        local ry = y0 + floor((hash01(i, 4, 29) * span_h + t * speed) % span_h)
        local drift = floor((ry - y0) * -0.28)
        local rx = x0 + floor((hash01(i, 5, 37) * span_w + drift + t * -3.5) % span_w)
        if rx >= x0 and rx <= x1 and ry >= y0 and ry <= y1 then
            local col = RAIN_COLS.mid[(i % 2) + 1]
            canvas:put_z(rx, ry, 0.83, "╱", col, nil, 1.0)
        end
    end

    -- Layer 3: foreground sharp fast bright streaks + occasional neon-lit droplet + ground splashes
    for i = 1, near_n do
        local speed = 22.0 + (i % 3) * 3.0
        local ry = y0 + floor((hash01(i, 8, 53) * span_h + t * speed) % span_h)
        local drift = floor((ry - y0) * -0.35)
        local rx = x0 + floor((hash01(i, 9, 61) * span_w + drift + t * -5.2) % span_w)
        if rx >= x0 and rx <= x1 and ry >= y0 and ry <= y1 then
            local col = RAIN_COLS.near[(i % 3) + 1]
            canvas:put_z(rx, ry, 0.86, "╱", col, nil, 1.0)
            if ry - 1 >= y0 and rx + 1 <= x1 and (i % 3 == 0) then
                canvas:put_z(rx + 1, ry - 1, 0.86, "╱", RAIN_COLS.mid[1], nil, 1.0)
            end
        end
        -- Tiny street splash rings near bottom edge
        if (i % 4 == 0) and y1 > y0 + 2 then
            local phase = (t * 4.5 + i * 0.7) % 1.0
            if phase < 0.45 then
                local sx = x0 + floor(hash01(i, 12, 71) * span_w)
                local sy = y1 - (i % 3)
                local sch = (phase < 0.2) and "∘" or "~"
                if sx >= x0 and sx <= x1 and sy >= y0 and sy <= y1 then
                    canvas:put_z(sx, sy, 0.87, sch, "#6CAAD4", nil, 1.0)
                end
            end
        end
    end
end

-- Draw Scene 1-4 apartment frame, subtle interior lamp glow, rain-streaked glass & sliding window sash
local function draw_apartment_window(canvas, w, h, t, interior_alpha, window_open, window_rect, hint_alpha)
    if interior_alpha <= 0.01 then return end

    local wx0, wx1 = window_rect.x0, window_rect.x1
    local wy0, wy1 = window_rect.y0, window_rect.y1

    -- Room wall border framing around window aperture
    local wall_dark = "#05070D"
    local wall_mid  = "#0A0F1A"
    local lamp_glow = "#362617"
    local frame_col = "#24344B"
    local sill_top  = "#2E435E"
    local sill_body = "#121B29"

    -- Top wall
    if wy0 > 0 then
        canvas:fill(0, 0, w, wy0, " ", wall_dark, wall_dark)
    end
    -- Left & right walls (left side gets subtle warm desk/lamp amber rim glow)
    for y = wy0, wy1 do
        if wx0 > 0 then
            canvas:fill(0, y, wx0, 1, " ", wall_dark, wall_dark)
            if wx0 >= 3 and y > wy0 + floor((wy1 - wy0) * 0.45) then
                canvas:put_z(wx0 - 1, y, 0.91, "░", lamp_glow, wall_mid, 1.0)
            end
        end
        if wx1 + 1 < w then
            canvas:fill(wx1 + 1, y, w - (wx1 + 1), 1, " ", wall_dark, wall_dark)
            canvas:put_z(wx1 + 1, y, 0.91, "│", wall_mid, wall_dark, 1.0)
        end
    end

    -- Bottom interior wall & concrete windowsill
    local sill_y = min(h - 1, wy1 + 1)
    if sill_y < h then
        local floor_h = h - sill_y
        canvas:fill(0, sill_y, w, floor_h, " ", "#04060B", "#04060B")
        local sx0 = max(0, wx0 - 1)
        local sx1 = min(w - 1, wx1 + 1)
        for x = sx0, sx1 do
            -- Rim lighting from outside rain cyan + left subtle amber lamp reflection
            local rim_col = (x < sx0 + floor((sx1 - sx0) * 0.28)) and "#6C5642" or sill_top
            canvas:put_z(x, sill_y, 0.93, "▀", rim_col, sill_body, 1.0)
            if sill_y + 1 < h then
                canvas:put_z(x, sill_y + 1, 0.93, "▄", "#0B111C", "#05070D", 1.0)
            end
        end
    end

    -- Outer window casement trim
    for x = max(0, wx0 - 1), min(w - 1, wx1 + 1) do
        if wy0 - 1 >= 0 then
            canvas:put_z(x, wy0 - 1, 0.92, "═", frame_col, wall_mid, 1.0)
        end
    end
    for y = wy0, wy1 do
        if wx0 - 1 >= 0 then canvas:put_z(wx0 - 1, y, 0.92, "║", frame_col, wall_mid, 1.0) end
        if wx1 + 1 < w  then canvas:put_z(wx1 + 1, y, 0.92, "║", frame_col, wall_mid, 1.0) end
    end
    if wy0 - 1 >= 0 and wx0 - 1 >= 0 then canvas:put_z(wx0 - 1, wy0 - 1, 0.92, "╔", frame_col, wall_mid, 1.0) end
    if wy0 - 1 >= 0 and wx1 + 1 < w  then canvas:put_z(wx1 + 1, wy0 - 1, 0.92, "╗", frame_col, wall_mid, 1.0) end

    -- Sliding upper window sash & wet glass reflection streaks (retracts upward cleanly as window_open -> 1.0)
    local open_frac = clamp(window_open or 0.0, 0.0, 1.0)
    local glass_bot = wy0 + floor((wy1 - wy0) * (1.0 - open_frac * 0.84))
    if glass_bot >= wy0 + 1 then
        -- Sash bottom horizontal rail moving up
        for x = max(0, wx0), min(w - 1, wx1) do
            canvas:put_z(x, glass_bot, 0.935, "━", "#375275", nil, 1.0)
        end
        -- Faint window pane mullions & sliding raindrop condensation beads on closed pane
        local mid_mull = floor((wx0 + wx1) * 0.5)
        for y = max(0, wy0), min(h - 1, glass_bot - 1) do
            if mid_mull >= 0 and mid_mull < w then
                canvas:put_z(mid_mull, y, 0.932, "│", "#263B56", nil, 0.85)
            end
        end
        -- Slow dripping raindrop beads on closed glass portion
        if open_frac < 0.78 then
            local pane_w = wx1 - wx0 + 1
            local pane_h = max(1, glass_bot - wy0)
            for k = 1, 14 do
                local gx = wx0 + floor(hash01(k, 1, 5) * pane_w)
                local drip_speed = 1.6 + (k % 3) * 0.6
                local gy = wy0 + floor((hash01(k, 2, 9) * pane_h + t * drip_speed) % pane_h)
                if gx >= wx0 and gx <= wx1 and gy >= wy0 and gy < glass_bot then
                    canvas:put_z(gx, gy, 0.931, (k % 2 == 0) and "•" or "╷", "#7BB0D8", nil, 0.75)
                end
            end
        end
    end

    -- Subtle skip hint below the windowsill in Scene 1 (matches Egotop's skippable intro bindings)
    if hint_alpha and hint_alpha > 0.05 and h - 2 > sill_y then
        local msg = "CYBER-RAIN  ·  [ESC / ENTER / SPACE] SKIP INTRO"
        if #msg > w - 4 then
            msg = "[ESC / SPACE] SKIP INTRO"
        end
        if #msg <= w - 2 then
            local tx = max(1, floor((w - #msg) * 0.5))
            local ty = min(h - 2, sill_y + max(1, floor((h - sill_y) * 0.52)))
            local pulse = 0.55 + 0.45 * sin(t * 2.8)
            local fg = (hint_alpha * pulse > 0.62) and "#8ADCF0" or "#4E7894"
            canvas:text(tx, ty, msg, fg, "#04060B")
        end
    end
end

-- Draw articulated silhouetted + rim-lit cat in Scene 3 & 4
local function draw_cat(canvas, w, h, t, cat)
    if not cat or not cat.visible then return end
    local cx = floor(cat.x_u * w + 0.5)
    local cy = floor(cat.y_v * h + 0.5)
    if cx < -8 or cx > w + 8 or cy < -4 or cy > h + 4 then return end

    local body_bg = "#0A0E18"
    local fur_col = "#182336"
    local rim_col = "#56C2DE"
    local eye_col = cat.blink and "#182336" or "#6DF2FF"
    local z = 0.96

    local function put(dx, dy, ch, fg, bg)
        local px, py = cx + dx, cy + dy
        if px >= 0 and px < w and py >= 0 and py < h then
            canvas:put_z(px, py, z, ch, fg, bg or nil, 1.0)
        end
    end

    local breath = (sin(t * 2.4) > 0.55) and 1 or 0
    local tail_wave = sin(t * 3.1)

    if cat.pose == "walk" or cat.pose == "crouch" or cat.pose == "leap" then
        local lift = (cat.pose == "leap") and -1 or 0
        local stride = floor(sin(t * 14.0) * 1.2 + 0.5)
        -- Facing right toward the window
        -- Ears & head
        put(2, -2 + lift, "▲", rim_col, nil)
        put(3, -2 + lift, "▲", fur_col, nil)
        put(2, -1 + lift, "█", fur_col, body_bg)
        put(3, -1 + lift, "∙", eye_col, body_bg)
        -- Torso
        put(-1, 0 + lift, "▄", rim_col, nil)
        put(0,  0 + lift, "█", fur_col, body_bg)
        put(1,  0 + lift, "█", fur_col, body_bg)
        put(2,  0 + lift, "▀", rim_col, nil)
        -- Articulated paws
        if cat.pose == "crouch" then
            put(-1, 1, "▄", fur_col, nil)
            put(1,  1, "▄", rim_col, nil)
        elseif cat.pose == "leap" then
            put(-2, 0, "╱", fur_col, nil)
            put(3, -1, "╲", rim_col, nil)
        else
            put(-1 + (stride > 0 and 1 or 0), 1, "│", fur_col, nil)
            put(1  - (stride > 0 and 1 or 0), 1, "│", rim_col, nil)
        end
        -- Curved upright tail
        put(-2, -1 + lift, "╰", fur_col, nil)
        put(-3, -2 + lift, (tail_wave > 0) and "╭" or "│", rim_col, nil)
    elseif cat.pose == "settle" then
        -- Turning and tucking paws onto the windowsill before curling down
        put(1, -2, "▲", fur_col, nil)
        put(2, -2, "▲", rim_col, nil)
        put(1, -1, "█", fur_col, body_bg)
        put(2, -1, "∙", eye_col, body_bg)
        put(-2, -1, "▄", fur_col, nil)
        put(-1, -1, "█", fur_col, body_bg)
        put(0,  -1, "▀", rim_col, body_bg)
        put(-2, 0, "█", fur_col, body_bg)
        put(-1, 0, "█", fur_col, body_bg)
        put(0,  0, "█", fur_col, body_bg)
        put(1,  0, "█", rim_col, body_bg)
        put(-3, -1, "╭", fur_col, nil)
        put(-3, 0,  "│", rim_col, nil)
    else
        -- Curled resting silhouette on windowsill (`cy` sits right on `sill_y`)
        -- Pointed cat ears with cyan rim highlight from rainy window
        put(1, -2, "▲", fur_col, nil)
        put(2, -2, "▲", rim_col, nil)
        -- Head + glowing cyan eye looking out
        put(1, -1, "█", fur_col, body_bg)
        put(2, -1, cat.blink and "─" or "✦", eye_col, body_bg)
        -- Curved back with subtle breathing expansion
        put(-2, -1, "▄", fur_col, nil)
        put(-1, -1, (breath == 1) and "█" or "▄", fur_col, nil)
        put(0,  -1, (breath == 1) and "█" or "▀", rim_col, body_bg)
        -- Lower resting flanks & tucked paws on sill
        put(-2, 0, "█", fur_col, body_bg)
        put(-1, 0, "█", fur_col, body_bg)
        put(0,  0, "█", fur_col, body_bg)
        put(1,  0, "█", rim_col, body_bg)
        put(2,  0, "▄", rim_col, nil)
        -- Graceful hanging tail gently swaying down over windowsill edge
        local tip_dx = (tail_wave > 0.35) and -3 or ((tail_wave < -0.35) and -1 or -2)
        put(-3, 0, "╮", fur_col, nil)
        put(-3, 1, "│", fur_col, nil)
        put(tip_dx, 2, (tail_wave > 0) and "╯" or "╰", rim_col, nil)
    end
end

-- Shared window aperture geometry for intro Scenes 1-4 so apartment frame & cat stay pixel-locked
function M.window_rect(w, h, interior_alpha)
    local a = clamp(interior_alpha or 0.0, 0.0, 1.0)
    if a <= 0.01 then
        return { x0 = 0, x1 = w - 1, y0 = 0, y1 = h - 1, sill_y = h }
    end
    local ap_half_w = floor(w * clamp(0.36 + 0.22 * (1.0 - a), 0.36, 0.56))
    local ap_top = floor(h * clamp(0.11 * a, 0.0, 0.14))
    local ap_bot = floor(h * clamp(1.0 - 0.24 * a, 0.72, 1.0))
    return {
        x0 = clamp(floor(w * 0.5) - ap_half_w, 0, w - 1),
        x1 = clamp(floor(w * 0.5) + ap_half_w, 0, w - 1),
        y0 = clamp(ap_top, 0, h - 1),
        y1 = clamp(ap_bot, 0, h - 1),
        sill_y = min(h, clamp(ap_bot, 0, h - 1) + 1),
    }
end

-- Master render entrypoint shared by intro & background effect
function M.render(canvas, ctx, opts)
    local w = canvas.width
    local h = canvas.height
    if w < 12 or h < 6 then return end

    opts = opts or {}
    local t = opts.t or (ctx and ctx.time) or 0.0
    local density = opts.density or 0.90
    local zoom = opts.zoom or 1.0
    local cam_x = opts.cam_x or 0.5
    local cam_y = opts.cam_y or 0.52
    local interior_alpha = opts.interior_alpha or 0.0
    local window_open = opts.window_open
    local hint_alpha = opts.hint_alpha or 0.0

    local bounds = M.window_rect(w, h, interior_alpha)

    draw_sky(canvas, w, h, zoom, cam_y, bounds)
    draw_clouds(canvas, w, h, t, zoom, cam_x, cam_y, bounds)
    draw_skyline(canvas, w, h, t, zoom, cam_x, cam_y, bounds)
    draw_infrastructure_and_traffic(canvas, w, h, t, zoom, cam_x, cam_y, bounds)
    draw_rain(canvas, w, h, t, density, bounds)

    if interior_alpha > 0.01 then
        draw_apartment_window(canvas, w, h, t, interior_alpha, window_open, bounds, hint_alpha)
    end
    if opts.cat and opts.cat.visible then
        draw_cat(canvas, w, h, t, opts.cat)
    end
end

return M
