-- Continuous living cyberpunk metropolis background effect (Render Core v2).
local scene_mod = require("effects.cyber_rain_scene")

local M = {}
local state = nil

function M.init(ctx)
    local w = math.max(120, (ctx and ctx.width or 100) * 2)
    local h = math.max(60, (ctx and ctx.height or 36) * 3)
    state = scene_mod.new(w, h)
end

function M.update(dt, elapsed, ctx)
    if not state then
        M.init(ctx)
    end
    scene_mod.update(state, dt, elapsed or 0.0)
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
    scene_mod.render_to_surface(state, (ctx and ctx.elapsed) or 0.0, 1.0, 1.0)
    scene_mod.post_and_present(state, canvas)
end

return M
