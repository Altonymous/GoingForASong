local _, ns = ...

local Dock = {}
ns.Dock = Dock

Dock.SNAP = 20
Dock.opposite = { left = "right", right = "left", top = "bottom", bottom = "top" }

local function edges(r)
    return r.left, r.top, r.left + r.width, r.top - r.height
end

function Dock.snapSide(moving, fixed, snap, screenH, gap)
    snap, gap = snap or Dock.SNAP, gap or 0
    local ml, mt, mr, mb = edges(moving)
    local fl, ft, fr, fb = edges(fixed)
    local alongY = math.min(mt, ft) > math.max(mb, fb)
    local alongX = math.min(mr, fr) > math.max(ml, fl)
    local stacks = not screenH or moving.height + fixed.height <= screenH
    local best, bestGap
    local function try(side, off, ok)
        off = math.abs(off)
        if ok and off <= snap and (not bestGap or off < bestGap) then
            best, bestGap = side, off
        end
    end
    try("right", ml - fr - gap, alongY)
    try("left", fl - mr - gap, alongY)
    try("top", mb - ft, alongX and stacks)
    try("bottom", fb - mt, alongX and stacks)
    return best
end

function Dock.place(side, fixed, w, h, gap)
    gap = gap or 0
    local beside = side == "right" or side == "left"
    if beside then
        h = fixed.height
    else
        w = fixed.width
    end
    local r = { width = w, height = h, left = fixed.left, top = fixed.top }
    if side == "right" then
        r.left = fixed.left + fixed.width + gap
    elseif side == "left" then
        r.left = fixed.left - w - gap
    elseif side == "top" then
        r.top = fixed.top + h
    else
        r.top = fixed.top - fixed.height
    end
    return r
end

Dock.anchors = {
    right = { { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" } },
    left = { { "TOPRIGHT", "TOPLEFT" }, { "BOTTOMRIGHT", "BOTTOMLEFT" } },
    top = { { "BOTTOMLEFT", "TOPLEFT" }, { "BOTTOMRIGHT", "TOPRIGHT" } },
    bottom = { { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } },
}
Dock.offset = { right = 1, left = -1, top = 0, bottom = 0 }

function Dock.beside(side)
    return side == "right" or side == "left"
end

local function onScreen(r, screenW, screenH)
    return r.left >= 0 and r.left + r.width <= screenW and r.top <= screenH and r.top - r.height >= 0
end

function Dock.firstSide(inv, w, h, screenW, screenH, gap)
    for _, side in ipairs({ "right", "left" }) do
        if onScreen(Dock.place(side, inv, w, h, gap), screenW, screenH) then
            return side
        end
    end
    return nil
end
