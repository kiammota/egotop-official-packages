-- Cyber-Rain — Interactive Process Monitor Panel
-- Live process table using egotop.processes(), fuzzy search (/ via line_editor),
-- sortable columns (s), keyboard/mouse selection, and drill-down page stack (Enter / double-click).
local ui = require("panels.common")
local C = ui.C
local details_page = require("panels.process_details")

local M = {}
local list_page = {}

local SORT_CYCLE = { "cpu", "memory", "pid", "name", "status" }

local function fmt_cpu(cpu)
    if cpu == nil then
        return "   -- "
    end
    return string.format("%5.1f%%", cpu)
end

local function fmt_mem(p)
    if p.memory_human then
        return p.memory_human
    end
    if p.memory then
        return ui.fmt_bytes(p.memory)
    end
    return "--"
end

local function find_pid_index(entries, pid)
    if not pid then return nil end
    for i = 1, #entries do
        if entries[i].pid == pid then
            return i
        end
    end
    return nil
end

local function get_filtered_entries(st)
    if not st.proc_view then
        return {}
    end
    local entries = st.proc_view:get() or {}
    local query = st.editor and st.editor:value() or ""
    if query == "" or not (egotop and egotop.fuzzy) then
        return entries
    end
    local matches = egotop.fuzzy(query, entries, { key = "name" }) or {}
    local seen = {}
    for i = 1, #matches do
        seen[matches[i].pid] = true
    end
    local q_low = string.lower(query)
    for i = 1, #entries do
        local p = entries[i]
        if not seen[p.pid] then
            local pid_s = tostring(p.pid or "")
            local user_s = string.lower(p.user or "")
            if string.find(pid_s, q_low, 1, true) or string.find(user_s, q_low, 1, true) then
                table.insert(matches, p)
                seen[p.pid] = true
            end
        end
    end
    return matches
end

local function apply_sort(st, field)
    if st.sort_field == field then
        st.sort_order = (st.sort_order == "desc") and "asc" or "desc"
    else
        st.sort_field = field
        st.sort_order = (field == "pid" or field == "name" or field == "status") and "asc" or "desc"
    end
    if st.proc_view then
        st.proc_view:set_sort(st.sort_field, st.sort_order)
    end
end

local function ensure_selection_visible(st, ctx, entries, visible_rows)
    if #entries == 0 then
        st.selected_pid = nil
        if ctx.set_scroll then ctx.set_scroll(0) end
        return
    end
    local idx = find_pid_index(entries, st.selected_pid) or 1
    st.selected_pid = entries[idx].pid
    local scroll = ctx.scroll or 0
    local vis = math.max(1, visible_rows or 8)
    if idx - 1 < scroll then
        if ctx.set_scroll then ctx.set_scroll(idx - 1) end
    elseif idx > scroll + vis then
        if ctx.set_scroll then ctx.set_scroll(idx - vis) end
    end
end

local function init_state(ctx)
    local st = ctx.state
    if st.initialized then
        return st
    end
    st.initialized = true
    st.sort_field = "cpu"
    st.sort_order = "desc"
    st.selected_pid = nil
    st.visible_rows = 8

    if egotop and egotop.processes then
        st.proc_view = egotop.processes({
            refresh_interval = 1000,
            fields = {
                "pid", "ppid", "name", "cpu", "memory", "memory_human",
                "memory_percent", "user", "status", "threads",
            },
            sort = { field = st.sort_field, order = st.sort_order },
        })
    end

    if egotop and egotop.line_editor then
        st.editor = egotop.line_editor({
            id = "cyber_rain_proc_filter",
            placeholder = "Filter by name, PID, or user...",
            max_len = 64,
        })
    end
    return st
end

function M.init(ctx)
    init_state(ctx)
end

function list_page.on_event(ev, ctx)
    local st = init_state(ctx)
    local entries = get_filtered_entries(st)

    -- Active text filter mode
    if ctx.capture == "text" and st.editor then
        if ev.type == "key" and (ev.key == "esc" or ev.key == "enter") then
            if ev.key == "esc" then
                st.editor:clear()
            end
            if ctx.set_capture then ctx.set_capture("none") end
            if ctx.request_redraw then ctx.request_redraw() end
            return true
        end
        if st.editor:handle(ev) then
            ensure_selection_visible(st, ctx, get_filtered_entries(st), st.visible_rows)
            if ctx.request_redraw then ctx.request_redraw() end
            return true
        end
        return false
    end

    if ev.type == "text" then
        if ev.text == "/" and st.editor then
            if ctx.set_capture then ctx.set_capture("text") end
            if ctx.request_redraw then ctx.request_redraw() end
            return true
        elseif ev.text == "s" or ev.text == "S" then
            local next_idx = 1
            for i = 1, #SORT_CYCLE do
                if SORT_CYCLE[i] == st.sort_field then
                    next_idx = (i % #SORT_CYCLE) + 1
                    break
                end
            end
            apply_sort(st, SORT_CYCLE[next_idx])
            if ctx.request_redraw then ctx.request_redraw() end
            return true
        elseif ev.text == "j" then
            if #entries > 0 then
                local idx = find_pid_index(entries, st.selected_pid) or 0
                local next_i = math.min(#entries, idx + 1)
                st.selected_pid = entries[next_i].pid
                ensure_selection_visible(st, ctx, entries, st.visible_rows)
                if ctx.request_redraw then ctx.request_redraw() end
            end
            return true
        elseif ev.text == "k" then
            if #entries > 0 then
                local idx = find_pid_index(entries, st.selected_pid) or 2
                local prev_i = math.max(1, idx - 1)
                st.selected_pid = entries[prev_i].pid
                ensure_selection_visible(st, ctx, entries, st.visible_rows)
                if ctx.request_redraw then ctx.request_redraw() end
            end
            return true
        end
    elseif ev.type == "key" then
        if ev.key == "down" then
            if #entries > 0 then
                local idx = find_pid_index(entries, st.selected_pid) or 0
                st.selected_pid = entries[math.min(#entries, idx + 1)].pid
                ensure_selection_visible(st, ctx, entries, st.visible_rows)
                if ctx.request_redraw then ctx.request_redraw() end
            end
            return true
        elseif ev.key == "up" then
            if #entries > 0 then
                local idx = find_pid_index(entries, st.selected_pid) or 2
                st.selected_pid = entries[math.max(1, idx - 1)].pid
                ensure_selection_visible(st, ctx, entries, st.visible_rows)
                if ctx.request_redraw then ctx.request_redraw() end
            end
            return true
        elseif ev.key == "enter" then
            if st.selected_pid and ctx.push then
                ctx.push("details", { pid = st.selected_pid })
                return true
            end
        elseif ev.key == "esc" and st.editor and st.editor:value() ~= "" then
            st.editor:clear()
            if ctx.request_redraw then ctx.request_redraw() end
            return true
        end
    elseif ev.type == "mouse" and ev.kind == "down" and ev.button == "left" then
        if ev.region == "filter_bar" and st.editor then
            if ctx.set_capture then ctx.set_capture("text") end
            if ctx.request_redraw then ctx.request_redraw() end
            return true
        elseif ev.region == "sort_btn" then
            local next_idx = 1
            for i = 1, #SORT_CYCLE do
                if SORT_CYCLE[i] == st.sort_field then
                    next_idx = (i % #SORT_CYCLE) + 1
                    break
                end
            end
            apply_sort(st, SORT_CYCLE[next_idx])
            if ctx.request_redraw then ctx.request_redraw() end
            return true
        elseif ev.region == "proc_row" and ev.region_data then
            local clicked_pid = ev.region_data
            if ev.clicks and ev.clicks >= 2 and ctx.push then
                st.selected_pid = clicked_pid
                ctx.push("details", { pid = clicked_pid })
                return true
            end
            st.selected_pid = clicked_pid
            if ctx.request_redraw then ctx.request_redraw() end
            return true
        end
    end

    return false
end

function list_page.render(canvas, ctx)
    local w = canvas.width
    local h = canvas.height
    if w < 20 or h < 4 then
        return
    end

    local st = init_state(ctx)
    local entries = get_filtered_entries(st)
    local meta = st.proc_view and st.proc_view:meta() or {}

    -- Top toolbar: filter input + sort indicator
    local is_typing = (ctx.capture == "text")
    local filter_val = ""
    if st.editor then
        if is_typing and st.editor.render_value then
            filter_val = st.editor:render_value(ctx.time or 0.0)
        else
            filter_val = st.editor:value() or ""
        end
    end
    local arrow = (st.sort_order == "desc") and "▼" or "▲"
    local sort_lbl = string.format("Sort:%s %s", st.sort_field, arrow)
    local count_lbl = string.format("%d/%d", #entries, meta.total or #entries)
    local right_str = count_lbl .. " │ " .. sort_lbl
    local left_max = math.max(6, w - #right_str - 2)

    local filter_txt = (filter_val ~= "" or is_typing)
        and ("/ " .. filter_val)
        or "[/] Filter  [s] Sort  [Enter] Details"
    local filter_col = is_typing and C.primary or ((filter_val ~= "") and C.text or C.muted)
    canvas:text_region("filter_bar", 0, 0, ui.text_win(ctx, filter_txt, left_max, 0), filter_col, is_typing and C.bg_sel or nil)

    local sort_x = math.max(left_max + 1, w - #right_str)
    canvas:text_region("sort_btn", sort_x, 0, ui.text_win(ctx, right_str, w - sort_x, 0), C.accent)

    -- Column header
    local show_status = (w >= 46)
    local show_mem = (w >= 34)
    local pid_w = 6
    local cpu_w = 7
    local mem_w = show_mem and 10 or 0
    local st_w = show_status and 9 or 0
    local fixed_w = pid_w + 1 + cpu_w + (show_mem and (mem_w + 1) or 0) + (show_status and (st_w + 1) or 0) + 1
    local name_w = math.max(6, w - fixed_w)

    local hdr = string.format("%6s %-" .. tostring(name_w) .. "s %6s", "PID", "Process", "CPU")
    if show_mem then
        hdr = hdr .. string.format(" %9s", "Memory")
    end
    if show_status then
        hdr = hdr .. string.format(" %-8s", "Status")
    end
    canvas:text(0, 1, ui.text_win(ctx, hdr, w, 0), C.primary)
    canvas:text(0, 2, string.rep("─", w), C.sep)

    -- Scrollable table body
    local body_top = 3
    local vis = math.max(1, h - body_top)
    st.visible_rows = vis
    local total = #entries
    local max_scroll = math.max(0, total - vis)
    if ctx.set_scroll_max then
        ctx.set_scroll_max(max_scroll)
    end
    local scroll = math.min(ctx.scroll or 0, max_scroll)

    if total == 0 then
        canvas:text(0, body_top, "No matching processes", C.muted)
        return
    end

    if not st.selected_pid and entries[1] then
        st.selected_pid = entries[1].pid
    end

    local max_scroll_x = 0
    local scroll_x = ctx.scroll_x or 0
    for i = 0, vis - 1 do
        local p = entries[scroll + i + 1]
        if not p then break end
        local nw = ui.text_w(ctx, p.name or "")
        if nw > name_w and (nw - name_w) > max_scroll_x then
            max_scroll_x = nw - name_w
        end
    end
    if ctx.set_scroll_x_max then
        ctx.set_scroll_x_max(max_scroll_x)
    end
    scroll_x = math.min(scroll_x, max_scroll_x)

    for i = 0, vis - 1 do
        local p = entries[scroll + i + 1]
        if not p then break end
        local y = body_top + i
        local is_sel = (p.pid == st.selected_pid)
        local bg = is_sel and C.bg_sel or nil
        if is_sel then
            canvas:fill(0, y, w, 1, " ", C.text, C.bg_sel)
        end

        local pname = ui.text_win(ctx, p.name or "?", name_w, scroll_x)
        local pad_n = math.max(0, name_w - ui.text_w(ctx, pname))
        local cpu_s = fmt_cpu(p.cpu)
        local row_s = string.format("%6d %s%s %s", p.pid or 0, pname, string.rep(" ", pad_n), cpu_s)
        if show_mem then
            row_s = row_s .. string.format(" %9s", ui.text_win(ctx, fmt_mem(p), 9, 0))
        end
        if show_status then
            row_s = row_s .. string.format(" %-8s", ui.text_win(ctx, p.status or "?", 8, 0))
        end

        local fg = is_sel and C.primary or ((p.cpu and p.cpu >= 50.0) and C.warning or C.text)
        canvas:text(0, y, ui.text_win(ctx, row_s, w, 0), fg, bg)
        canvas:region({
            id = "proc_row",
            x = 0,
            y = y,
            w = w,
            h = 1,
            scrollable = false,
            data = p.pid,
        })
    end
end

M.initial_page = "list"
M.pages = {
    list = list_page,
    details = details_page,
}

return M
