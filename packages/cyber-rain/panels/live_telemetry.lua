-- Cyber-Rain — Live Telemetry Panel
-- Real-time smoothed CPU utilization, Braille history plot, per-core bars,
-- Memory & Swap meters, GPU telemetry, and thermal/battery sensors.
local ui = require("panels.common")
local C = ui.C

local M = {}

local SPARK = { "▁", "▂", "▃", "▄", "▅", "▆", "▇", "█" }

local function spark_char(pct)
    local idx = math.floor(ui.clamp((pct or 0.0) / 100.0, 0.0, 1.0) * (#SPARK - 1) + 0.5) + 1
    return SPARK[ui.clamp(idx, 1, #SPARK)]
end

function M.render(canvas, ctx)
    local w = canvas.width
    local h = canvas.height
    if w < 16 or h < 4 then
        return
    end

    ctx.state = ctx.state or {}
    local sys = ctx.metrics or {}
    local cpu = sys.cpu or {}
    local mem = sys.memory or sys.mem or {}
    local gpus = sys.gpus or {}
    local sens = sys.sensors or {}
    local cpu_hist = sys.cpu_history or {}
    local per_core = cpu.per_core or {}
    local topo = cpu.topology or {}

    local raw_cpu = cpu.usage or 0.0
    local smooth_cpu = ui.lerp(ctx.state.smooth_cpu or raw_cpu, raw_cpu, 0.35)
    ctx.state.smooth_cpu = smooth_cpu

    local raw_mem = mem.usage or 0.0
    local smooth_mem = ui.lerp(ctx.state.smooth_mem or raw_mem, raw_mem, 0.35)
    ctx.state.smooth_mem = smooth_mem

    local max_scroll_x = 0
    local scroll_x = ctx.scroll_x or 0
    local function fit(s, max_len)
        local sw = ui.text_w(ctx, s)
        if max_len > 0 and sw > max_len and (sw - max_len) > max_scroll_x then
            max_scroll_x = sw - max_len
        end
        return ui.text_win(ctx, s, max_len, scroll_x)
    end

    local rows = {}

    -- Row 0: CPU total bar + freq/temp
    local freq_str = cpu.freq_ghz and string.format("%.2f GHz", cpu.freq_ghz) or nil
    local temp_str = cpu.temp and string.format("%.1f°C", cpu.temp) or nil
    local topo_str = nil
    if topo.performance_cores and topo.efficiency_cores then
        topo_str = string.format("%dP+%dE", topo.performance_cores, topo.efficiency_cores)
    elseif topo.physical_cores and topo.logical_cores then
        topo_str = string.format("%dc/%dt", topo.physical_cores, topo.logical_cores)
    elseif cpu.cores and cpu.cores > 0 then
        topo_str = string.format("%d cores", cpu.cores)
    end

    table.insert(rows, function(y)
        local head = string.format("CPU  %5.1f%% ", smooth_cpu)
        local extras = {}
        if freq_str then table.insert(extras, freq_str) end
        if temp_str then table.insert(extras, temp_str) end
        if topo_str then table.insert(extras, topo_str) end
        local tail = (#extras > 0) and ("  " .. table.concat(extras, " · ")) or ""
        canvas:text(0, y, head, ui.usage_color(smooth_cpu))
        local bar_w = w - #head - #tail
        if bar_w >= 6 then
            ui.draw_bar(canvas, #head, y, bar_w, smooth_cpu / 100.0)
            canvas:text(#head + bar_w, y, tail, C.muted)
        else
            ui.draw_bar(canvas, #head, y, math.max(3, w - #head), smooth_cpu / 100.0)
        end
    end)

    -- CPU Braille history plot
    local plot_h = (h >= 12) and 3 or ((h >= 8) and 2 or 0)
    if plot_h > 0 and #cpu_hist >= 2 then
        table.insert(rows, function(y)
            canvas:plot({
                x = 0,
                y = y,
                w = w,
                h = plot_h,
                values = cpu_hist,
                min = 0.0,
                max = 100.0,
                mode = "braille_area",
                gradient = { "#1A4D6B", "#56D8F2", "#C86DD7", "#FF5E7E" },
                z = 0.4,
            })
        end)
        for _ = 2, plot_h do
            table.insert(rows, function() end)
        end
    end

    -- Per-core compact sparkline strip
    if #per_core > 0 then
        table.insert(rows, function(y)
            local prefix = string.format("Cores (%d) ", #per_core)
            canvas:text(0, y, prefix, C.muted)
            local x = #prefix
            for i = 1, #per_core do
                if x >= w then break end
                local cp = per_core[i] or 0.0
                canvas:text(x, y, spark_char(cp), ui.usage_color(cp))
                x = x + 1
                if x < w and #per_core <= 16 then
                    x = x + 1
                end
            end
        end)
    end

    -- Separator
    table.insert(rows, function(y)
        canvas:text(0, y, string.rep("─", w), C.sep)
    end)

    -- Memory bar
    local mem_used = mem.used_human or ui.fmt_bytes(mem.used or 0)
    local mem_tot = mem.total_human or ui.fmt_bytes(mem.total or 0)
    table.insert(rows, function(y)
        local head = string.format("Mem  %5.1f%% ", smooth_mem)
        local tail = string.format("  %s / %s", mem_used, mem_tot)
        canvas:text(0, y, head, ui.usage_color(smooth_mem))
        local bar_w = w - #head - #tail
        if bar_w >= 6 then
            ui.draw_bar(canvas, #head, y, bar_w, smooth_mem / 100.0, { "#2A5E7A", "#4EE2B8", "#F2B65A" })
            canvas:text(#head + bar_w, y, tail, C.secondary)
        else
            canvas:text(#head, y, fit(tail, math.max(1, w - #head)), C.secondary)
        end
    end)

    -- Swap bar (if configured)
    if mem.swap_total and mem.swap_total > 0 then
        local swap_pct = ((mem.swap_used or 0) / mem.swap_total) * 100.0
        table.insert(rows, function(y)
            local head = string.format("Swap %5.1f%% ", swap_pct)
            local tail = string.format("  %s / %s", ui.fmt_bytes(mem.swap_used or 0), ui.fmt_bytes(mem.swap_total))
            canvas:text(0, y, head, C.accent)
            local bar_w = w - #head - #tail
            if bar_w >= 6 then
                ui.draw_bar(canvas, #head, y, bar_w, swap_pct / 100.0, { "#3A2963", "#C86DD7", "#FF5E7E" })
                canvas:text(#head + bar_w, y, tail, C.muted)
            else
                canvas:text(#head, y, fit(tail, math.max(1, w - #head)), C.muted)
            end
        end)
    end

    -- GPU line (if available)
    local gpu = gpus[1]
    if gpu and (gpu.busy or gpu.vram_total or gpu.name) then
        table.insert(rows, function(y)
            local parts = {}
            if gpu.busy then
                table.insert(parts, string.format("%.0f%%", gpu.busy))
            end
            if gpu.vram_used and gpu.vram_total and gpu.vram_total > 0 then
                table.insert(parts, string.format("VRAM %s/%s", ui.fmt_bytes(gpu.vram_used), ui.fmt_bytes(gpu.vram_total)))
            elseif gpu.name then
                table.insert(parts, gpu.name)
            end
            local line = "GPU  " .. table.concat(parts, "  ·  ")
            canvas:text(0, y, fit(line, w), C.info)
        end)
    end

    -- Battery / Fan line (if present)
    if sens.battery and sens.battery.percent then
        local bat = sens.battery
        local state_lbl = bat.charging and "Charging" or "Discharging"
        table.insert(rows, function(y)
            local line = string.format("Battery  %.0f%% (%s)", bat.percent, state_lbl)
            canvas:text(0, y, fit(line, w), (bat.percent < 20) and C.danger or C.success)
        end)
    end

    local total = #rows
    local needs_scroll = total > h
    local vis = needs_scroll and math.max(1, h - 1) or h
    local max_scroll = math.max(0, total - vis)
    if ctx.set_scroll_max then
        ctx.set_scroll_max(needs_scroll and max_scroll or 0)
    end
    local scroll = needs_scroll and math.min(ctx.scroll or 0, max_scroll) or 0

    for i = 0, vis - 1 do
        local fn = rows[scroll + i + 1]
        if fn then
            fn(i)
        end
    end

    if ctx.set_scroll_x_max then
        ctx.set_scroll_x_max(max_scroll_x)
    end

    if needs_scroll then
        canvas:text(0, h - 1, ui.text_win(ctx, string.format("↑/↓ %d/%d", scroll + 1, max_scroll + 1), w, 0), C.dim)
    end
end

return M
