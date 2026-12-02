-- Cyber-Rain — System Information Panel
-- Displays Host, OS, Kernel, Arch, Uptime, CPU, GPU, Display, Session, IPv4, and Load.
-- Automatically reflows and enables smooth scrolling on compact terminals.
local ui = require("panels.common")
local C = ui.C

local M = {}

local function primary_ipv4(net)
    if not net or not net.interfaces then
        return nil, nil
    end
    for i = 1, #net.interfaces do
        local iface = net.interfaces[i]
        if iface and iface.ipv4 and iface.name ~= "lo" and iface.name ~= "lo0" then
            return iface.ipv4, iface.name
        end
    end
    return nil, nil
end

function M.render(canvas, ctx)
    local w = canvas.width
    local h = canvas.height
    if w < 14 or h < 2 then
        return
    end

    local sys = ctx.metrics or {}
    local os_t = sys.os or {}
    local cpu = sys.cpu or {}
    local gpus = sys.gpus or {}
    local act = sys.activity or {}
    local sess = sys.session or {}

    local host = os_t.hostname or "localhost"
    local user = os_t.username or "user"
    local os_str = os_t.distro or "Unknown OS"
    local kernel = os_t.kernel or "N/A"
    local arch = os_t.arch or "unknown"
    local uptime = act.uptime_human or ui.fmt_uptime(act.uptime)
    local cpu_model = cpu.model or "Unknown CPU"
    local gpu_name = (gpus[1] and gpus[1].name) or nil
    local ip, iface_name = primary_ipv4(sys.network)
    local env_str = sess.wm or sess.desktop or sess.type

    local rows = {
        { label = "User",    value = string.format("%s@%s", user, host), color = C.primary },
        { label = "OS",      value = os_str,                             color = C.text },
        { label = "Kernel",  value = kernel,                             color = C.secondary },
        { label = "Arch",    value = arch,                               color = C.secondary },
        { label = "Uptime",  value = uptime,                             color = C.success },
        { label = "CPU",     value = cpu_model,                          color = C.text },
    }
    if gpu_name then
        table.insert(rows, { label = "GPU", value = gpu_name, color = C.secondary })
    end
    if os_t.shell and os_t.shell ~= "" then
        table.insert(rows, { label = "Shell", value = os_t.shell, color = C.secondary })
    end
    if env_str and env_str ~= "" then
        table.insert(rows, { label = "Session", value = env_str, color = C.accent })
    end
    if os_t.terminal and os_t.terminal ~= "" then
        table.insert(rows, { label = "Term", value = os_t.terminal, color = C.secondary })
    end
    if ip then
        local net_lbl = iface_name and (ip .. " (" .. iface_name .. ")") or ip
        table.insert(rows, { label = "IPv4", value = net_lbl, color = C.info })
    end
    if act.load1 then
        table.insert(rows, {
            label = "Load",
            value = string.format("%.2f  %.2f  %.2f", act.load1 or 0, act.load5 or 0, act.load15 or 0),
            color = C.warning,
        })
    end
    if os_t.packages_human and os_t.packages_human ~= "" then
        table.insert(rows, { label = "Pkgs", value = os_t.packages_human, color = C.muted })
    end

    local total = #rows
    local needs_scroll = total > h
    local vis = needs_scroll and math.max(1, h - 1) or h
    local max_scroll = math.max(0, total - vis)
    if ctx.set_scroll_max then
        ctx.set_scroll_max(needs_scroll and max_scroll or 0)
    end
    local scroll = needs_scroll and math.min(ctx.scroll or 0, max_scroll) or 0

    local label_w = (w >= 26) and 8 or 6
    local val_x = label_w + 2
    local val_w = math.max(1, w - val_x)

    local max_scroll_x = 0
    for i = 1, total do
        local vw = ui.text_w(ctx, rows[i].value)
        if vw > val_w and (vw - val_w) > max_scroll_x then
            max_scroll_x = vw - val_w
        end
    end
    if ctx.set_scroll_x_max then
        ctx.set_scroll_x_max(max_scroll_x)
    end
    local scroll_x = math.min(ctx.scroll_x or 0, max_scroll_x)

    for i = 0, vis - 1 do
        local item = rows[scroll + i + 1]
        if not item then break end
        local lbl = string.format("%-" .. tostring(label_w) .. "s", item.label)
        canvas:text(0, i, ui.text_win(ctx, lbl, label_w, 0), C.muted)
        canvas:text(label_w, i, "│ ", C.sep)
        canvas:text(val_x, i, ui.text_win(ctx, item.value, val_w, scroll_x), item.color)
    end

    if needs_scroll then
        local ind = string.format("↑/↓ %d/%d", scroll + 1, max_scroll + 1)
        canvas:text(0, h - 1, ui.text_win(ctx, ind, w, 0), C.dim)
    end
end

return M
