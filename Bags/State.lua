local _, ns = ...
local Win = ns.BagWin

local AREAS = {
    ["gfas:recent"] = true,
    ["gfas:protected"] = true,
    ["gfas:cheapest"] = true,
    ["gfas:autosell"] = true,
    ["gfas:auction"] = true,
    ["gfas:vendor"] = true,
    ["gfas:history"] = true,
    ["gfas:mail"] = true,
    ["gfas:inbox"] = true,
    ["gfas:guildlog"] = true,
    ["gfas:moneylog"] = true,
    ["gfas:guildinfo"] = true,
}

function Win.db()
    return ns.db()
end

function Win.state(bags)
    local d = Win.db()
    d[bags.kind] = d[bags.kind] or {}
    local s = d[bags.kind]
    s.collapsed = s.collapsed or {}
    if s.selected and AREAS[s.selected] then
        s.area, s.selected = s.selected, nil
    end
    return s
end
