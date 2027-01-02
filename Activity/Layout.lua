local _, ns = ...
local Dock = ns.Dock
local Activity = ns.activity
local Shared = ns.ActivityShared
local W, H, NARROW_W, inv = Shared.W, Shared.H, Shared.NARROW_W, Shared.inv

local function rect(f)
    local l, t = f:GetLeft(), f:GetTop()
    if not (l and t) then
        return nil
    end
    return { left = l, top = t, width = f:GetWidth(), height = f:GetHeight() }
end

local function screen(f)
    local ratio = (UIParent:GetEffectiveScale() or 1) / (f:GetEffectiveScale() or 1)
    return UIParent:GetWidth() * ratio, UIParent:GetHeight() * ratio
end

local function sizeKey(s)
    if s.view == "auction" and (s.sections.auction or "Buy") == "Sell" then
        return "auction:Sell", NARROW_W
    end
    return s.view or "bank", W
end
Activity.sizeKey = sizeKey

local function sizeOf(s)
    local key, startW = sizeKey(s)
    local saved = s.sizes and s.sizes[key] or {}
    local minW, minH = Activity.minSize()
    return math.max(minW, saved.w or startW), math.max(minH, saved.h or (s.size and s.size.h) or H)
end
Activity.sizeOf = sizeOf

function Activity.apply()
    local f, host = Activity.frame, inv()
    if not (f and host) then
        return
    end
    local s = Activity.state()
    if not s.size and ns.bags.compactOpen then
        s.size = { h = 560 }
    end
    local w, h = sizeOf(s)
    Activity.fitBounds(f)
    f:SetSize(w, h)
    if s.docked and not s.side then
        local r = rect(host)
        local sw, sh = screen(f)
        if not r then
            return
        end
        s.side = Dock.firstSide(r, w, h, sw, sh, Activity.laneWidth())
        if not s.side then
            s.docked = false
            s.pos = { left = 40, top = r and r.top or (sh - 110) }
        end
    end
    f:ClearAllPoints()
    if s.docked then
        if Dock.beside(s.side) then
            f:SetWidth(w)
        else
            f:SetHeight(h)
        end
        local x = Dock.offset[s.side] * Activity.laneGap(s)
        for _, a in ipairs(Dock.anchors[s.side]) do
            f:SetPoint(a[1], host, a[2], x, 0)
        end
    else
        local pos = s.pos or { left = 40, top = select(2, screen(f)) - 110 }
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.left, pos.top)
    end
end

local function moveTo(f, r)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", r.left, r.top)
end

local function separate()
    local s, f = Activity.state(), Activity.frame
    local r = rect(f)
    s.docked = false
    if r then
        s.pos = { left = r.left, top = r.top }
    end
    moveTo(f, s.pos or { left = 40, top = 600 })
end

local function snapTarget()
    local f, host = Activity.frame, inv()
    local moving, fixed = Activity.moving == "inventory" and host or f, Activity.moving == "inventory" and f or host
    local m, x = rect(moving), rect(fixed)
    if not (m and x) then
        return nil
    end
    local _, sh = screen(f)
    local gap = Activity.laneWidth()
    local side = Dock.snapSide(m, x, Dock.SNAP, sh, gap)
    return side, side and Dock.place(side, x, m.width, m.height, gap)
end

local function previewTick()
    local side, at = snapTarget()
    local p = Activity.preview
    if not side then
        p:Hide()
        return
    end
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at.left, at.top)
    p:SetSize(at.width, at.height)
    p:Show()
end

local function startPreview()
    Activity.frame:SetScript("OnUpdate", previewTick)
end

local function finish()
    local f, s = Activity.frame, Activity.state()
    f:SetScript("OnUpdate", nil)
    Activity.preview:Hide()
    local side, at = snapTarget()
    if side and Activity.moving == "inventory" then
        if ns.bags.moveTo then
            ns.bags.moveTo(at.left, at.top)
        end
        s.docked, s.side = true, Dock.opposite[side]
    elseif side then
        s.docked, s.side = true, side
    else
        local r = rect(f)
        if r then
            s.pos = { left = r.left, top = r.top }
        end
    end
    Activity.moving = nil
    Activity.apply()
end

function Activity.invDragStart(button)
    if not (Activity.frame and Activity.frame:IsShown()) then
        return button ~= "RightButton"
    end
    local s = Activity.state()
    if s.docked and button ~= "RightButton" then
        return true
    end
    if s.docked then
        separate()
    end
    Activity.moving = "inventory"
    startPreview()
    return true
end

function Activity.invDragStop()
    if Activity.moving == "inventory" then
        finish()
    end
    Activity.placeTabs()
end

Shared.rect = rect
Shared.separate = separate
Shared.startPreview = startPreview
Shared.finish = finish
