-- Cyber-Rain Theme for Egotop
-- Nocturnal obsidian & deep indigo atmosphere with crisp ice-white typography,
-- muted slate secondaries, electric cyan primary accents, and restrained amber/magenta signals.
local M = {}

function M.setup()
    return {
        name = "cyber-rain",
        background = "#04070E",
        panel_background = "#070B14",
        primary = "#56D8F2",
        secondary = "#7B8CA8",
        accent = "#C86DD7",
        text = "#E6EEF8",
        muted = "#6E7F9C",
        border = "#20324A",
        danger = "#FF5E7E",
        warning = "#F2B65A",
        success = "#4EE2B8",
        info = "#6CA6FF",
        border_type = "rounded",
        borders = {
            top_left = "╭",
            top_right = "╮",
            bottom_left = "╰",
            bottom_right = "╯",
            horizontal = "─",
            vertical = "│",
        },
    }
end

return M
