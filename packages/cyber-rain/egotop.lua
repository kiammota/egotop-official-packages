-- Egotop — Cyber-Rain Dashboard
-- Rainy night cyberpunk metropolis viewed from an apartment window, transitioning
-- smoothly into a translucent nocturnal telemetry workspace over the living city.

local registry = egotop.container_registry()
local cyber_rain_theme = require("themes.cyber_rain")

egotop.config({
    name = "cyber-rain",
    greeting = "Cyber-Rain",
    message = "Nocturnal cyberpunk telemetry dashboard",
    refresh_rate_ms = 1000,
    fps = 24,
    time_format = "%H:%M:%S",
    date_format = "%Y-%m-%d",
    view_mode = "dashboard",
    startup_animation = "none",
    use_nerd_fonts = true,
    border = {
        enabled = true,
        style = "rounded",
        color = "#20324A",
    },
})

egotop.theme({ theme = cyber_rain_theme.setup })

egotop.input_cursor({
    style = "line",
    blink = true,
    blink_ms = 530,
})

-- Five-stage cinematic apartment-window, cat & city-zoom intro (skippable with Esc/Enter/Space)
egotop.intro({
    enabled = true,
    script = "animations.cyber_rain_intro",
    duration_ms = 13000,
    skippable = true,
})

-- Continuous living cyberpunk metropolis background behind the dashboard
egotop.background({
    color = "#04070E",
    opacity = 1.0,
    effect = {
        name = "cyber_rain_city",
        fps = 24,
        speed = 1.0,
        density = 0.90,
    },
})

egotop.header({
    enabled = true,
    format = "◈ {name}  │  {time}  │  CPU {cpu}%  │  MEM {mem}%",
    color = "#56D8F2",
    align = "center",
})

egotop.footer({
    enabled = false,
})

registry:register("header", egotop.container({
    region = "top",
    height = 1,
    transparent = true,
    effects = "allow",
    border = { enabled = false },
    kind = "header",
}))

-- Top-Left: System Information (Host, OS, Kernel, Arch, Uptime, CPU, GPU, IPv4, Load)
registry:register("system_info", egotop.container({
    title = "◈ System Information",
    padding = 1,
    transparent = true,
    backdrop = { dim = 0.78, blur = 3, tint = "#070B14" },
    effects = "exclude",
    border = {
        enabled = true,
        style = "rounded",
        color = "#2A4A6B",
    },
    layout = {
        direction = "vertical",
        gap = 0,
    },
    content = {
        egotop.animation({
            type = "script",
            script = "panels.system_info",
            fps = 4,
        }),
    },
}))

-- Bottom-Left: Storage mounts, Disk I/O & Live Network RX/TX throughput
registry:register("network_storage", egotop.container({
    title = "◈ Storage & Network",
    padding = 1,
    transparent = true,
    backdrop = { dim = 0.78, blur = 3, tint = "#070B14" },
    effects = "exclude",
    border = {
        enabled = true,
        style = "rounded",
        color = "#2A4A6B",
    },
    layout = {
        direction = "vertical",
        gap = 0,
    },
    content = {
        egotop.animation({
            type = "script",
            script = "panels.network_storage",
            fps = 6,
        }),
    },
}))

-- Top-Right: Live Telemetry (CPU Braille plot, Per-Core meters, Memory, Swap, GPU, Sensors)
registry:register("live_telemetry", egotop.container({
    title = "◈ Live Telemetry",
    padding = 1,
    transparent = true,
    backdrop = { dim = 0.78, blur = 3, tint = "#070B14" },
    effects = "exclude",
    border = {
        enabled = true,
        style = "rounded",
        color = "#3B6E8C",
    },
    layout = {
        direction = "vertical",
        gap = 0,
    },
    content = {
        egotop.animation({
            type = "script",
            script = "panels.live_telemetry",
            fps = 8,
        }),
    },
}))

-- Bottom-Right: Interactive Process Monitor with fuzzy filter & drill-down page stack
registry:register("processes", egotop.container({
    title = "◈ Processes",
    padding = 1,
    transparent = true,
    backdrop = { dim = 0.78, blur = 3, tint = "#070B14" },
    effects = "exclude",
    border = {
        enabled = true,
        style = "rounded",
        color = "#4A3A6B",
    },
    layout = {
        direction = "vertical",
        gap = 0,
    },
    content = {
        egotop.animation({
            type = "script",
            script = "panels.processes",
            fps = 6,
        }),
    },
}))

-- 2-column Mosaic layout matching Scene 5 container emergence:
-- Left column (42%): System Information / Storage & Network
-- Right column (58%): Live Telemetry / Interactive Processes
registry:layout(egotop.mosaic({
    padding = 1,
    gap = 1,
    direction = "horizontal",
    ratio = 0.42,
    children = {
        {
            direction = "vertical",
            ratio = 0.52,
            children = { "system_info", "network_storage" },
        },
        {
            direction = "vertical",
            ratio = 0.54,
            children = { "live_telemetry", "processes" },
        },
    },
}))

registry:start({ "header", "system_info", "network_storage", "live_telemetry", "processes" })
