local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local BagLogic = ns.BagLogic
local S = ns.BagShared
local ACT_GAP, ACT_SIZE, COL_FLOOR, COL_MIN = S.ACT_GAP, S.ACT_SIZE, S.COL_FLOOR, S.COL_MIN

local ACT_W = #BagLogic.ACTIONS * (ACT_SIZE + ACT_GAP) + 10
local HIDDEN_AT_FIRST = { req = true }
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
local NAME_ROOM = 230

function Win.pulse(b)
    if b.glow then
        return b.glow
    end
    local g = b:CreateTexture(nil, "OVERLAY", nil, 3)
    g:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    g:SetBlendMode("ADD")
    g:SetVertexColor(1, 0.85, 0.2)
    g:SetSize(ACT_SIZE * 1.9, ACT_SIZE * 1.9)
    g:SetPoint("CENTER", b, "CENTER", 0, 0)
    local anim = b.CreateAnimationGroup and b:CreateAnimationGroup()
    if anim then
        anim:SetLooping("BOUNCE")
        local fade = anim:CreateAnimation("Alpha")
        if fade then
            fade:SetTarget(g)
            fade:SetFromAlpha(0.35)
            fade:SetToAlpha(1)
            fade:SetDuration(0.8)
        end
    end
    g.anim = anim or false
    b.glow = g
    return g
end

function Win.paintRec(b, on)
    if not (on or b.glow) then
        return
    end
    local g = Win.pulse(b)
    g:SetShown(on and true or false)
    if g.anim then
        if on then
            g.anim:Play()
        else
            g.anim:Stop()
        end
    end
end

function Win.paintHeld(box)
    box.tex:SetDesaturated(box.held or false)
end

function Win.paintCooldown(bags, r, e)
    local cd = r.icon and r.icon.cd
    if not cd then
        return
    end
    local start, dur, on
    if e and e.bag and e.slot and not bags.isGuild and not bags.offline and C_Container.GetContainerItemCooldown then
        start, dur, on = C_Container.GetContainerItemCooldown(e.bag, e.slot)
    end
    if start and dur and dur > 1.5 and on ~= 0 and on ~= false then
        cd:SetCooldown(start, dur)
    else
        cd:Clear()
    end
end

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

function Win.resizable(col)
    return col[1] ~= "actions"
end

function Win.colHidden(bags, key)
    local s = Win.state(bags)
    local h = s.hiddenCols and s.hiddenCols[key]
    if h == nil then
        return HIDDEN_AT_FIRST[key] or false
    end
    return h
end

function Win.baseW(bags, col, all)
    if col[1] == "unqueue" then
        return 0
    end
    local s = Win.state(bags)
    if all and col[4] then
        return 0
    end
    if not all and Win.colHidden(bags, col[1]) then
        return 0
    end
    if not Win.resizable(col) then
        return col[3]
    end
    local saved = s.colWidths and s.colWidths[col[1]]
    return math.max(COL_FLOOR[col[1]] or COL_MIN, saved or col[3])
end

function Win.colW(bags, col, all)
    local w = Win.baseW(bags, col, all)
    if w == 0 or bags.squeeze >= 1 or not Win.resizable(col) then
        return w
    end
    return math.max(COL_FLOOR[col[1]] or COL_MIN, math.floor(w * bags.squeeze))
end

function Api.fitColumns(bags, width, all)
    bags.squeeze = 1
    if not width or width <= 0 then
        return
    end
    local values, fixed = 0, 0
    for _, col in ipairs(bags.COLS) do
        local w = Win.baseW(bags, col, all)
        if Win.resizable(col) then
            values = values + w
        else
            fixed = fixed + w
        end
    end
    local room = width - fixed - NAME_ROOM
    if values > room and values > 0 then
        bags.squeeze = math.max(0, room / values)
    end
end

function Win.areaNow(bags)
    return bags.drawTarget and bags.drawTarget.area or Win.state(bags).area
end

function Win.colShown(bags, col)
    if not bags.drawTarget then
        return Win.colW(bags, col)
    end
    if not bags.drawTarget.cols[col[1]] then
        return 0
    end
    local own = bags.drawTarget.widths and bags.drawTarget.widths[col[1]]
    if own then
        return own
    end
    local saved = Win.resizable(col) and Win.state(bags).colWidths and Win.state(bags).colWidths[col[1]]
    return saved or col[3]
end

function Win.columns(bags)
    local cols = {
        { "tags", "Tags", 110, true },
        { "ilvl", "iLvl", 44, true },
        { "req", "Req", 44, true },
        { "count", "#", 50 },
        { "vendor", "Vendor", 96 },
        { "ah", "Auction", 96 },
        { "profit", "Profit", 90 },
    }
    if bags.hasActs then
        cols[#cols + 1] = { "actions", "Actions", ACT_W }
        cols[#cols + 1] = { "unqueue", "", 150, true }
    end
    return cols
end
