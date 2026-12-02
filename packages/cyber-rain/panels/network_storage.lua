-- Cyber-Rain — Storage & Network Panel
-- Displays active network RX/TX rates, Braille throughput sparkline, disk I/O, and mounted volumes.
local ui = require("panels.common")
local C = ui.C

local M = {}

function M.render(canvas, ctx)
    local w = canvas.width
    local h = canvas.height
    if w < 16 or h < 4 then
        return
    end

    local sys = ctx.metrics or {}
    local net = sys.network or {}
    local disks = sys.disks or {}
    local dio = sys.disk_io or {}
    local rx_hist = sys.net_rx_history or {}
    local tx_hist = sys.net_tx_history or {}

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

    -- Network RX / TX summary
    local rx_str = ui.fmt_rate(net.rx_bps or 0)
    local tx_str = ui.fmt_rate(net.tx_bps or 0)
    table.insert(rows, function(y)
        local line = string.format("Net  ▼ %-11s  ▲ %s", rx_str, tx_str)
        canvas:text(0, y, fit(line, w), C.primary)
    end)

    -- Network totals
    local rx_tot = ui.fmt_bytes(net.rx_bytes or 0)
    local tx_tot = ui.fmt_bytes(net.tx_bytes or 0)
    table.insert(rows, function(y)
        local line = string.format("     RX %-10s  TX %s", rx_tot, tx_tot)
        canvas:text(0, y, fit(line, w), C.muted)
    end)

    -- Combined RX+TX Braille throughput waveform when vertical space permits
    if h >= 8 and (#rx_hist >= 2 or #tx_hist >= 2) then
        local combined = {}
        local n = math.max(#rx_hist, #tx_hist)
        for i = 1, n do
            combined[i] = (rx_hist[i] or 0) + (tx_hist[i] or 0)
        end
        table.insert(rows, function(y)
            canvas:plot({
                x = 0,
                y = y,
                w = w,
                h = 2,
                values = combined,
                min = 0.0,
                mode = "braille_area",
                gradient = { "#1A4D6B", "#56D8F2", "#C86DD7" },
                z = 0.4,
            })
        end)
        table.insert(rows, function() end) -- reserve row 2 of plot
    end

    -- Separator
    table.insert(rows, function(y)
        canvas:text(0, y, string.rep("─", w), C.sep)
    end)

    -- Disk I/O line (when supported on Linux)
    if dio.status == "available" then
        local r_io = ui.fmt_rate(dio.read_bps or 0)
        local w_io = ui.fmt_rate(dio.write_bps or 0)
        table.insert(rows, function(y)
            local line = string.format("Disk I/O  R %-10s  W %s", r_io, w_io)
            canvas:text(0, y, fit(line, w), C.accent)
        end)
    end

    -- Mounted filesystems
    local shown_disks = 0
    for i = 1, #disks do
        local d = disks[i]
        if d and d.mount then
            shown_disks = shown_disks + 1
            local pct = d.usage or 0.0
            local used_h = d.used_human or ui.fmt_bytes(d.used or 0)
            local tot_h = d.total_human or ui.fmt_bytes(d.total or 0)
            local mount_lbl = d.mount
            table.insert(rows, function(y)
                local head = string.format("%-8s %5.1f%% ", ui.text_win(ctx, mount_lbl, 8, 0), pct)
                local tail = string.format(" %s/%s", used_h, tot_h)
                canvas:text(0, y, head, ui.usage_color(pct))
                local bar_w = w - #head - #tail
                if bar_w >= 4 then
                    ui.draw_bar(canvas, #head, y, bar_w, pct / 100.0, { "#216A8C", "#56D8F2", "#F2B65A" })
                    canvas:text(#head + bar_w, y, tail, C.muted)
                else
                    canvas:text(#head, y, fit(tail, math.max(1, w - #head)), C.muted)
                end
            end)
        end
    end

    if shown_disks == 0 then
        table.insert(rows, function(y)
            canvas:text(0, y, "No mounted volumes detected", C.muted)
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
