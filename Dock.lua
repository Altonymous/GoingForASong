local _, ns = ...

-- How Inventory and the Activity panel join: pure rectangle math, so it can be checked without the game.
-- A rect is { left, top, width, height } in one scale, y growing upward as the game's is.
local Dock = {}
ns.Dock = Dock

Dock.SNAP = 20
Dock.opposite = { left = "right", right = "left", top = "bottom", bottom = "top" }

local function edges(r)
    return r.left, r.top, r.left + r.width, r.top - r.height
end

-- The side of fixed that moving would join, or nil: a facing edge within snap units, with the two overlapping along it.
-- Above and below are offered only when both heights fit the screen together.
function Dock.snapSide(moving, fixed, snap, screenH)
    snap = snap or Dock.SNAP
    local ml, mt, mr, mb = edges(moving)
    local fl, ft, fr, fb = edges(fixed)
    local alongY = math.min(mt, ft) > math.max(mb, fb)
    local alongX = math.min(mr, fr) > math.max(ml, fl)
    local stacks = not screenH or moving.height + fixed.height <= screenH
    local best, bestGap
    local function try(side, gap, ok)
        gap = math.abs(gap)
        if ok and gap <= snap and (not bestGap or gap < bestGap) then
            best, bestGap = side, gap
        end
    end
    try("right", ml - fr, alongY)
    try("left", fl - mr, alongY)
    try("top", mb - ft, alongX and stacks)
    try("bottom", fb - mt, alongX and stacks)
    return best
end

-- Where a panel of w x h sits on side of fixed: flush against it, sharing its top and bottom edges beside it,
-- or its left and right edges above or below.
function Dock.place(side, fixed, w, h)
    local beside = side == "right" or side == "left"
    if beside then
        h = fixed.height
    else
        w = fixed.width
    end
    local r = { width = w, height = h, left = fixed.left, top = fixed.top }
    if side == "right" then
        r.left = fixed.left + fixed.width
    elseif side == "left" then
        r.left = fixed.left - w
    elseif side == "top" then
        r.top = fixed.top + h
    else
        r.top = fixed.top - fixed.height
    end
    return r
end

-- The anchors that keep the Activity panel on side of Inventory, two per side so the shared edges stay shared:
-- { its point, Inventory's point } each.
Dock.anchors = {
    right = { { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" } },
    left = { { "TOPRIGHT", "TOPLEFT" }, { "BOTTOMRIGHT", "BOTTOMLEFT" } },
    top = { { "BOTTOMLEFT", "TOPLEFT" }, { "BOTTOMRIGHT", "TOPRIGHT" } },
    bottom = { { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } },
}
function Dock.beside(side)
    return side == "right" or side == "left"
end

local function onScreen(r, screenW, screenH)
    return r.left >= 0 and r.left + r.width <= screenW and r.top <= screenH and r.top - r.height >= 0
end

-- The first time: the right of Inventory, else the left, else nil (opens separated) when neither fits on screen.
function Dock.firstSide(inv, w, h, screenW, screenH)
    for _, side in ipairs({ "right", "left" }) do
        if onScreen(Dock.place(side, inv, w, h), screenW, screenH) then
            return side
        end
    end
    return nil
end
