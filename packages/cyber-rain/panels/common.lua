-- Shared palette and formatting helpers for Cyber-Rain dashboard panels.
local M = {}

M.C = {
    bg = "#070B14",
    bg_sel = "#142238",
    bg_bar = "#0D1624",
    primary = "#56D8F2",
    accent = "#C86DD7",
    info = "#6CA6FF",
    success = "#4EE2B8",
    warning = "#F2B65A",
    danger = "#FF5E7E",
    text = "#E6EEF8",
    secondary = "#9AB0CC",
    muted = "#6E7F9C",
    dim = "#3D4F6B",
    sep = "#20324A",
    bar_empty = "#162336",
}

function M.clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function M.lerp(a, b, t)
    return a + (b - a) * M.clamp(t, 0.0, 1.0)
end

function M.text_w(ctx, s)
    if not s then return 0 end
    if ctx and ctx.text_width then
        return ctx.text_width(s)
    end
    return #s
end

function M.text_win(ctx, s, max_len, scroll_x)
    if not s or max_len <= 0 then return "" end
    if ctx and ctx.text_window then
        return ctx.text_window(s, max_len, scroll_x or 0)
    end
    if #s <= max_len then return s end
    if max_len <= 1 then return "…" end
    return string.sub(s, 1, max_len - 1) .. "…"
end

function M.fmt_rate(bps)
    if not bps or bps < 0 then return "0 B/s" end
    if bps < 1024 then
        return string.format("%.0f B/s", bps)
    elseif bps < 1024 * 1024 then
        return string.format("%.1f KiB/s", bps / 1024)
    elseif bps < 1024 * 1024 * 1024 then
        return string.format("%.2f MiB/s", bps / (1024 * 1024))
    else
        return string.format("%.2f GiB/s", bps / (1024 * 1024 * 1024))
    end
end

function M.fmt_bytes(bytes)
    if not bytes or bytes < 0 then return "0 B" end
    if bytes < 1024 then
        return string.format("%.0f B", bytes)
    elseif bytes < 1024 * 1024 then
        return string.format("%.1f KiB", bytes / 1024)
    elseif bytes < 1024 * 1024 * 1024 then
        return string.format("%.1f MiB", bytes / (1024 * 1024))
    elseif bytes < 1024 * 1024 * 1024 * 1024 then
        return string.format("%.2f GiB", bytes / (1024 * 1024 * 1024))
    else
        return string.format("%.2f TiB", bytes / (1024 * 1024 * 1024 * 1024))
    end
end

function M.fmt_uptime(secs)
    if not secs or secs <= 0 then return "N/A" end
    local d = math.floor(secs / 86400)
    local h = math.floor((secs % 86400) / 3600)
    local m = math.floor((secs % 3600) / 60)
    if d > 0 then
        return string.format("%dd %dh %dm", d, h, m)
    elseif h > 0 then
        return string.format("%dh %dm", h, m)
    else
        return string.format("%dm", m)
    end
end

function M.usage_color(pct)
    if not pct or pct < 50 then
        return M.C.primary
    elseif pct < 80 then
        return M.C.warning
    else
        return M.C.danger
    end
end

function M.draw_bar(canvas, x, y, w, ratio, gradient)
    if w < 3 then return end
    canvas:bar({
        x = x,
        y = y,
        w = w,
        ratio = M.clamp(ratio or 0.0, 0.0, 1.0),
        filled_char = "━",
        empty_char = "─",
        gradient = gradient or { "#216A8C", "#56D8F2", "#C86DD7" },
        empty_color = M.C.bar_empty,
        z = 0.5,
    })
end

return M
