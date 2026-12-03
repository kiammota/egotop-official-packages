-- Render Core v2 shared cyberpunk metropolis + rain + lightning + wet reflection scene.
-- Purely procedural GPU-style parallel Kernel + SoA Points + HDR Bloom + ACES Tone Mapping.

local M = {}

local K = egotop.K

local function build_city_kernel()
    local u_time = K.uniform("time", "float")
    local u_flash = K.uniform("flash", "float")
    local u_zoom = K.uniform("zoom", "float")
    local u_fade = K.uniform("fade", "float")

    return K.compile(function(p)
        -- Apply camera zoom centered on the skyline horizon
        local center = K.vec2(0.5, 0.56)
        local uv = (p.uv - center) / K.max(u_zoom, 0.25) + center
        local x = uv.x
        local y = uv.y

        -- 1. Nocturnal sky + FBM storm clouds + lightning under-glow
        local sky_t = K.clamp(y / 0.78, 0.0, 1.0)
        local sky_top = K.vec3(0.012, 0.018, 0.045)
        local sky_hor = K.vec3(0.035, 0.075, 0.145)
        local sky = K.mix(sky_top, sky_hor, sky_t * sky_t)

        local cloud_uv = K.vec3(x * 3.2 + u_time * 0.018, y * 4.5, u_time * 0.01)
        local cloud = K.fbm(cloud_uv, 4, 2.1, 0.5, 17)
        local cloud_mask = K.smoothstep(0.42, 0.78, cloud) * (1.0 - K.smoothstep(0.55, 0.80, y))
        local cloud_col = K.vec3(0.06, 0.11, 0.22) + K.vec3(0.35, 0.58, 0.95) * (u_flash * 1.4)
        sky = K.mix(sky, cloud_col, cloud_mask * 0.55)

        -- Horizon neon haze
        local haze = K.exp(-K.abs(y - 0.76) * 14.0)
        sky = sky + K.vec3(0.08, 0.24, 0.36) * haze * (0.45 + u_flash * 0.5)

        -- 2. Wet street reflection coordinate (mirrored below horizon y = 0.78)
        local is_road = K.step(0.78, y)
        local road_y = K.max(y - 0.78, 0.001)
        local ripple = K.sin(x * 90.0 + u_time * 5.0) * 0.004 + K.sin(y * 140.0 - u_time * 7.0) * 0.003
        local sample_y = K.mix(y, 0.78 - road_y * 1.15, is_road)
        local sample_x = x + ripple * is_road

        -- 3. Multi-layer cyberpunk skyline silhouettes & neon windows
        local function layer_buildings(lx, ly, scale_x, base_h, seed, parallax, tint_neon)
            local px = lx + u_time * parallax
            local col_id = K.floor(px * scale_x)
            local cell_u = K.fract(px * scale_x)
            local h_rand = K.hash(K.vec2(col_id, seed))
            local b_top = base_h - h_rand * 0.30
            local in_b = K.step(b_top, ly) * K.step(ly, 0.785)

            -- Procedural window grid
            local wx = K.floor(cell_u * 6.0)
            local wy = K.floor((ly - b_top) * 52.0)
            local w_pad_x = K.smoothstep(0.18, 0.26, K.fract(cell_u * 6.0)) * (1.0 - K.smoothstep(0.74, 0.82, K.fract(cell_u * 6.0)))
            local w_pad_y = K.smoothstep(0.20, 0.28, K.fract((ly - b_top) * 52.0)) * (1.0 - K.smoothstep(0.72, 0.80, K.fract((ly - b_top) * 52.0)))
            local w_on = K.step(0.62, K.hash(K.vec3(col_id * 13.0 + wx, wy, seed + 5.0)))
            local flicker = 0.85 + 0.15 * K.sin(u_time * 3.0 + col_id * 2.1 + wy)
            local win_mask = in_b * w_pad_x * w_pad_y * w_on * flicker

            -- Vertical neon strip on select towers
            local has_neon = K.step(0.68, K.hash(K.vec2(col_id, seed + 19.0)))
            local strip = (1.0 - K.smoothstep(0.06, 0.12, K.abs(cell_u - 0.16))) * has_neon * in_b

            local body_col = K.vec3(0.015, 0.022, 0.042) * (1.0 + u_flash * 0.6)
            local win_col = K.mix(K.vec3(0.95, 0.72, 0.35), tint_neon, K.step(0.5, K.hash(K.vec2(col_id, wy))))
            local col = body_col + win_col * win_mask * 0.95 + tint_neon * strip * 1.45
            return col, in_b
        end

        local b_far, m_far = layer_buildings(sample_x, sample_y, 18.0, 0.56, 11.0, 0.0, K.vec3(0.20, 0.82, 1.0))
        local b_mid, m_mid = layer_buildings(sample_x, sample_y, 11.0, 0.64, 37.0, 0.0, K.vec3(1.0, 0.22, 0.62))
        local b_near, m_near = layer_buildings(sample_x, sample_y, 6.5, 0.72, 73.0, 0.0, K.vec3(0.28, 0.92, 0.85))

        local scene = sky
        scene = K.mix(scene, b_far, m_far * 0.85)
        scene = K.mix(scene, b_mid, m_mid * 0.92)
        scene = K.mix(scene, b_near, m_near)

        -- 4. Traffic light streaks along the horizon road
        local car_u = K.fract(sample_x * 1.8 - u_time * 0.22)
        local car_streak = K.exp(-K.abs(sample_y - 0.772) * 180.0) * K.exp(-K.abs(car_u - 0.5) * 28.0)
        local car_u2 = K.fract(sample_x * 1.4 + u_time * 0.17)
        local car_streak2 = K.exp(-K.abs(sample_y - 0.766) * 180.0) * K.exp(-K.abs(car_u2 - 0.5) * 24.0)
        scene = scene + K.vec3(1.0, 0.25, 0.35) * car_streak * 1.6 + K.vec3(0.35, 0.90, 1.0) * car_streak2 * 1.4

        -- Darken & fresnel-tint wet road reflection
        local road_col = scene * (0.42 + 0.30 * K.smoothstep(0.0, 0.22, road_y)) + K.vec3(0.02, 0.04, 0.08)
        scene = K.mix(scene, road_col, is_road)

        -- Lightning sky flash wash
        scene = scene + K.vec3(0.45, 0.65, 1.0) * (u_flash * 0.35)

        return K.vec4(scene * u_fade, 1.0)
    end)
end

function M.new(w, h)
    local surf = egotop.surface(w, h)
    local enc = egotop.encoder({ mode = "sextant", dither = "bayer" })
    local kernel = build_city_kernel()

    local wind = egotop.field({ width = 16, height = 8, channels = 2, address = "wrap" })
    wind:fill(K.compile(function(p)
        return K.vec2(-0.18 + K.sin(p.uv.y * 6.28) * 0.04, 1.35)
    end))

    local rain = egotop.points({ capacity = 12000 })
    rain:emit({
        count = 12000,
        pos_min = { 0.0, 0.0, 0.1 },
        pos_max = { 1.0, 1.0, 1.0 },
        vel_min = { -0.22, 1.15, 0.0 },
        vel_max = { -0.14, 1.65, 0.0 },
        color = "#7CE8FF",
        color_b = "#3868A8",
        size = 0.9,
        size_max = 1.4,
        life = 9999.0,
        seed = 42,
    })

    return {
        surf = surf,
        enc = enc,
        kernel = kernel,
        wind = wind,
        rain = rain,
        flash = 0.0,
        next_flash = 3.2,
    }
end

function M.resize(state, w, h)
    if state.surf:size() ~= w then
        state.surf:resize(w, h)
    end
end

function M.update(state, dt, elapsed)
    local d = math.min(dt or 0.016, 0.05)
    if elapsed >= state.next_flash then
        state.flash = 0.85
        state.next_flash = elapsed + 5.5 + (math.sin(elapsed * 1.7) * 0.5 + 0.5) * 4.5
    else
        state.flash = math.max(0.0, state.flash - d * 3.8)
    end
    state.rain:step({
        dt = d,
        wind = state.wind,
        bounds = "wrap",
    })
end

function M.render_to_surface(state, elapsed, zoom, fade)
    state.surf:run(state.kernel, {
        time = elapsed,
        flash = state.flash,
        zoom = zoom or 1.0,
        fade = fade or 1.0,
    })
    state.surf:points(state.rain, {
        shape = "streak",
        streak_scale = 0.018,
        blend = "screen",
        opacity = 0.42 * (fade or 1.0),
    })
end

function M.post_and_present(state, canvas)
    state.surf:bloom({ threshold = 0.72, knee = 0.25, intensity = 0.85, radius = 5.0 })
    state.surf:tone_map({ mode = "aces", exposure = 1.05 })
    state.surf:vignette({ strength = 0.35, radius = 0.80, softness = 0.40 })
    state.surf:present(canvas, { encoder = state.enc })
end

return M
