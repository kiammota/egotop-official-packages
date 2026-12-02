-- Cyber-Rain Background Effect
-- Renders the living rainy cyberpunk metropolis continuously behind the dashboard.
local scene = require("effects.cyber_rain_scene")

local M = {}

function M.init(ctx)
    local _ = ctx
end

function M.update(dt, elapsed, ctx)
    local _ = dt
    local _2 = elapsed
    local _3 = ctx
end

function M.render(canvas, ctx)
    local w = canvas.width
    local h = canvas.height
    if w < 12 or h < 6 then return end

    local t = (ctx and ctx.time) or 0.0
    local speed = (ctx and ctx.speed) or 1.0
    local density = (ctx and ctx.density) or 0.90

    scene.render(canvas, ctx, {
        t = t * speed,
        density = density,
        zoom = 1.0,
        cam_x = 0.5,
        cam_y = 0.52,
        interior_alpha = 0.0,
    })
end

return M
