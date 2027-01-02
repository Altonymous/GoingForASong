local _, ns = ...
local Logic, BagLogic, Skin = ns.Logic, ns.BagLogic, ns.Skin

-- Free slots per bag, for BagLogic.splitTargets.
function ns.bagSpace()
    local list = {}
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        local _, fam = C_Container.GetContainerNumFreeSlots(bag)
        list[#list + 1] = {
            bag = bag,
            family = fam or 0,
            free = C_Container.GetContainerFreeSlots(bag) or {},
            reagent = bag > (NUM_BAG_SLOTS or 4),
        }
    end
    return list
end

-- GetItemInfo's isCraftingReagent; an item not yet known is kept out of the reagent bag.
function ns.isReagent(itemID)
    local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    return getInfo and select(17, getInfo(itemID)) == true or false
end

local rowOfButton = setmetatable({}, { __mode = "k" })

-- FojjiCore's Quick Disenchant lays a secure Alt+click button over the bag slot under the tooltip; it knows
-- nothing of Protect, so over a protected row it is hidden again. It only shows out of combat.
local deState = {}
local function guardQuickDE()
    local de = _G.FojjiCoreQuickDisenchant
    if not de or deState.guarded then
        return
    end
    deState.guarded = true
    local function protectedOwner(owner)
        local r = owner and rowOfButton[owner]
        local e = r and r.rec and r.rec.e
        return e and ns.db().ignore[e.itemID] ~= nil
    end
    hooksecurefunc(de, "SetAllPoints", function(self, owner)
        deState.owner = owner
        if protectedOwner(owner) and not InCombatLockdown() then
            self:Hide()
        end
    end)
    de:HookScript("OnShow", function(self)
        if protectedOwner(deState.owner) and not InCombatLockdown() then
            self:Hide()
        end
    end)
    local _, anchor = de:GetPoint()
    deState.owner = anchor
    if de:IsShown() and protectedOwner(anchor) and not InCombatLockdown() then
        de:Hide()
    end
end
local deWatch = CreateFrame("Frame")
deWatch:RegisterEvent("MODIFIER_STATE_CHANGED")
-- Fojji makes its button on the first Alt press, in the same event, so the check waits a frame.
deWatch:SetScript("OnEvent", function(self)
    C_Timer.After(0, function()
        guardQuickDE()
        if deState.guarded then
            self:UnregisterAllEvents()
        end
    end)
end)
ns.guardQuickDE = guardQuickDE
function ns.claimRowFrame(f, r)
    rowOfButton[f] = r
end

-- The bag window and the bank window are one design; window() builds either, kind "bags" or "bank".
local function window(bags, kind)
    local isBank = kind == "bank"
    local isGuild = kind == "guild"
    -- only your own bags act on items; the bank and the guild bank just hold them
    local hasActs = kind == "bags"
    if hasActs then
        ns.onProtectedClick = function(r, act)
            if act == "auction" then
                return bags.postProtected(r)
            end
            bags.onAction(r, act, "LeftButton")
        end
    end

    local W, H = 1020, 600
    local MIN_W, MIN_H, MAX_W, MAX_H = 640, 360, 1800, 1200
    local TOP_H, FOOT_H, HEAD_H = 44, 30, 26
    local SIDE_W, RAIL_W = 184, 46
    local ITEM_H, GROUP_H = 44, 28
    local SIDE_ROW_H = 30
    local ACT_SIZE, ACT_GAP = 30, 3
    local QUEUE_ONCE = "Interface\\RaidFrame\\ReadyCheck-Ready"
    local QUEUE_ALWAYS = "Interface\\Buttons\\UI-RefreshButton"
    local function pulse(b)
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

    local function paintRec(b, on)
        if not (on or b.glow) then
            return
        end
        local g = pulse(b)
        g:SetShown(on and true or false)
        if g.anim then
            if on then
                g.anim:Play()
            else
                g.anim:Stop()
            end
        end
    end

    ns.PROTECT_ICON = "Interface\\AddOns\\GoingForASong\\media\\Protected.png"

    local function paintHeld(box)
        box.tex:SetDesaturated(box.held or false)
    end

    -- Only live slots have a cooldown to ask for: alts, saved banks and guild bank slots are no container slots.
    -- Anything up to 1.5 s is the global cooldown, which would flash every row at each cast.
    local function paintCooldown(r, e)
        local cd = r.icon and r.icon.cd
        if not cd then
            return
        end
        local start, dur, on
        if e and e.bag and e.slot and not isGuild and not bags.offline and C_Container.GetContainerItemCooldown then
            start, dur, on = C_Container.GetContainerItemCooldown(e.bag, e.slot)
        end
        if start and dur and dur > 1.5 and on ~= 0 and on ~= false then
            cd:SetCooldown(start, dur)
        else
            cd:Clear()
        end
    end
    local ACT_W = #BagLogic.ACTIONS * (ACT_SIZE + ACT_GAP) + 10
    -- the fourth field marks a column of the item lists only: History and the logs have no use for it
    local COLS = {
        { "tags", "Tags", 110, true },
        { "ilvl", "iLvl", 44, true },
        { "req", "Req", 44, true },
        { "count", "#", 50 },
        { "vendor", "Vendor", 96 },
        { "ah", "Auction", 96 },
        { "profit", "Profit", 90 },
    }
    local HIDDEN_AT_FIRST = { req = true }
    -- nothing can be done to an item while it is in the bank, so the bank has no Actions column
    if hasActs then
        COLS[#COLS + 1] = { "actions", "Actions", ACT_W }
    end
    -- only the Activity panel's away lists show it, beside each queued item
    if hasActs then
        COLS[#COLS + 1] = { "unqueue", "", 150, true }
    end

    local function db()
        return ns.db()
    end
    local sideArea
    local VIEW_LIST = {
        [false] = true,
        ["gfas:recent"] = true,
        ["gfas:protected"] = true,
        ["gfas:cheapest"] = true,
        ["gfas:auction"] = true,
    }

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

    local function state()
        local d = db()
        d[kind] = d[kind] or {}
        local s = d[kind]
        s.collapsed = s.collapsed or {}
        -- a pinned view used to be saved as the sidebar pick; it is the area now, and the pick is a category filter
        if s.selected and AREAS[s.selected] then
            s.area, s.selected = s.selected, nil
        end
        return s
    end

    -- Actions is as wide as its buttons, so only the value columns resize; Name takes whatever is left.
    local COL_MIN, COL_MAX = 30, 240
    local function resizable(col)
        return col[1] ~= "actions"
    end
    -- all: History and the logs use every column, as their columns mean other things there
    local function colHidden(key)
        local s = state()
        local h = s.hiddenCols and s.hiddenCols[key]
        if h == nil then
            return HIDDEN_AT_FIRST[key] or false
        end
        return h
    end
    bags.colHidden = colHidden

    -- the narrowest each column's text still fits at; # needs room for "2 stacks" under its count
    local COL_FLOOR = { tags = 60, ilvl = 34, req = 34, count = 60, vendor = 64, ah = 72, profit = 72 }
    -- room Name keeps for the icon, the category indent and about twenty letters before the value columns give way
    local NAME_ROOM = 230
    local squeeze = 1
    local function baseW(col, all)
        if col[1] == "unqueue" then
            return 0
        end
        local s = state()
        if all and col[4] then
            return 0
        end
        if not all and colHidden(col[1]) then
            return 0
        end
        if not resizable(col) then
            return col[3]
        end
        local saved = s.colWidths and s.colWidths[col[1]]
        return math.max(COL_FLOOR[col[1]] or COL_MIN, saved or col[3])
    end
    local function colW(col, all)
        local w = baseW(col, all)
        if w == 0 or squeeze >= 1 or not resizable(col) then
            return w
        end
        return math.max(COL_FLOOR[col[1]] or COL_MIN, math.floor(w * squeeze))
    end
    bags.colW = colW

    -- a narrow window shrinks the value columns toward their floors before it cuts item names
    function bags.fitColumns(width, all)
        squeeze = 1
        if not width or width <= 0 then
            return
        end
        local values, fixed = 0, 0
        for _, col in ipairs(COLS) do
            local w = baseW(col, all)
            if resizable(col) then
                values = values + w
            else
                fixed = fixed + w
            end
        end
        local room = width - fixed - NAME_ROOM
        if values > room and values > 0 then
            squeeze = math.max(0, room / values)
        end
    end

    -- The Activity panel's place lists are drawn with Inventory's own rows; while one draws, drawTarget is that list.
    local drawTarget
    local function areaNow()
        return drawTarget and drawTarget.area or state().area
    end
    local function colShown(col)
        if not drawTarget then
            return colW(col)
        end
        if not drawTarget.cols[col[1]] then
            return 0
        end
        -- a list's own width for a column whose text runs longer there, such as Undercut
        local own = drawTarget.widths and drawTarget.widths[col[1]]
        if own then
            return own
        end
        local saved = resizable(col) and state().colWidths and state().colWidths[col[1]]
        return saved or col[3]
    end

    function bags.readBank()
        bags.offline = ns.where() ~= "bank"
        -- away from the banker, the bank as Syndicator last saw it
        if bags.offline then
            local items, free, total = ns.characterItems(nil, "bank")
            bags.known = items ~= nil
            bags.free, bags.total, bags.freeCounts = free or 0, total or 0, nil
            bags.entries = BagLogic.merge(items or {})
            return bags.entries
        end
        local out, space = {}, {}
        for _, bag in ipairs(ns.bankBags()) do
            local n = C_Container.GetContainerNumSlots(bag) or 0
            for slot = 1, n do
                local e = ns.readSlot(bag, slot)
                if e then
                    out[#out + 1] = e
                end
            end
            if n > 0 then
                local free, family = C_Container.GetContainerNumFreeSlots(bag)
                space[#space + 1] = {
                    free = free or 0,
                    slots = n,
                    family = family or 0,
                    reagent = Enum and Enum.BagIndex and bag == Enum.BagIndex.Reagentbank or false,
                }
            end
        end
        bags.freeCounts = BagLogic.freeCounts(space)
        bags.entries = BagLogic.merge(out)
        bags.free, bags.total = bags.freeCounts.general, bags.freeCounts.generalSlots
        return bags.entries
    end

    local function qualityHex(q)
        local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
        if c and c.hex then
            return c.hex
        end
        if c and c.r then
            return ("|cff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255)
        end
        return "|cffffffff"
    end

    local function signed(n)
        if n >= 0 then
            return "|cff78d088+|r" .. Logic.money(n)
        end
        return Logic.loss(n)
    end

    -- Protect asks how many only of an item that can stack.
    local function stackable(e)
        local most = C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(e.itemID)
        return (most or 1) > 1
    end

    local function cell(e, key)
        local count = e.count or 1
        if key == "count" then
            local stacks = e.stacks and #e.stacks or 1
            return count > 1 and tostring(count) or "", stacks > 1 and (stacks .. " stacks") or ""
        end
        if key == "tags" then
            local t = Logic.tags(db(), e)
            return t[1] and ("|cffc8c0a8" .. t[1] .. "|r") or "", t[2] and table.concat(t, ", ", 2) or ""
        end
        if key == "ilvl" then
            return tostring(BagLogic.gearLevel(e) or ""), ""
        end
        if key == "req" then
            return (e.reqLevel or 0) > 1 and tostring(e.reqLevel) or "", ""
        end
        if key == "vendor" then
            -- the repair is paid before posting, so it sits under the vendor price that profit is measured against
            local repair = e.damaged and e.repair and not e.bound and ("|cffff9933repair|r " .. Logic.money(e.repair))
                or nil
            if not e.vendorUnit or e.vendorUnit == 0 then
                return "|cff8898a8-|r", repair or ""
            end
            return Logic.money(e.vendorUnit * count),
                repair or (count > 1 and e.vendorUnit >= 1 and (Logic.money(e.vendorUnit) .. " ea")) or ""
        end
        if key == "ah" then
            if e.bound then
                return "|cff8898a8-|r", ""
            end
            local unit, o = Logic.unitPrice(e), db().opts
            local age = not e.liveUnit and ns.ahAge and ns.ahAge(e)
            local old = (not unit or (o.staleOn and age and age > Logic.staleSeconds(o)))
                and "|cff8898a8no recent price|r"
            if not unit then
                return "|cff8898a8-|r", old
            end
            return Logic.money(unit * count), old or count > 1 and unit >= 1 and (Logic.money(unit) .. " ea") or ""
        end
        if key == "profit" then
            local p = (not e.bound and e.vendorUnit) and Logic.profitEa(e, db().opts)
            if not p then
                return "|cff8898a8-|r", ""
            end
            return signed(p * count), count > 1 and math.abs(p) >= 1 and (signed(p) .. " ea") or ""
        end
        return "", ""
    end

    function bags.ownerName()
        if bags.viewing then
            return ns.characterLabel(bags.viewing, kind)
        end
        return bags.myName()
    end

    function bags.myName()
        local name = SignedSealedDelivered.API.FullName("player") or ns.me or ""
        local class = select(2, UnitClass("player"))
        local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if color and color.colorStr then
            return "|c" .. color.colorStr .. name .. "|r"
        end
        return name
    end

    -- another character's items, as Syndicator or a saved bank copy last saw them; nothing in them can be clicked
    local function readOther()
        local items, free, total = ns.characterItems(bags.viewing, kind)
        if not items then
            bags.viewing = nil
            return bags.read()
        end
        bags.offline = true
        bags.free, bags.total, bags.freeCounts = free, total, nil
        bags.entries = BagLogic.merge(items)
        return bags.entries
    end

    function bags.read()
        if bags.viewing then
            return readOther()
        end
        if isBank then
            return bags.readBank()
        end
        if isGuild then
            local items, free, total = ns.readGuild(bags)
            bags.free, bags.total = free, total
            bags.entries = BagLogic.merge(items)
            return bags.entries
        end
        bags.offline = false
        local out, space = {}, {}
        local first, last = ns.bagRange()
        for bag = first, last do
            local n = C_Container.GetContainerNumSlots(bag) or 0
            for slot = 1, n do
                local e = ns.readSlot(bag, slot)
                -- the Hearthstone has its own button in the top bar
                if e and not (bags.hearthBtn and e.itemID == ns.hearthID()) then
                    out[#out + 1] = e
                end
            end
            if n > 0 then
                local free, family = C_Container.GetContainerNumFreeSlots(bag)
                space[#space + 1] =
                    { free = free or 0, slots = n, family = family or 0, reagent = bag > (NUM_BAG_SLOTS or 4) }
            end
        end
        bags.freeCounts = BagLogic.freeCounts(space)
        local free = bags.freeCounts.general
        if ns.keyringShown and ns.keyringShown() then
            local keyring = ns.keyringBag()
            for slot = 1, C_Container.GetContainerNumSlots(keyring) or 0 do
                local e = ns.readSlot(keyring, slot)
                if e then
                    out[#out + 1] = e
                end
            end
        end
        bags.entries, bags.free = BagLogic.merge(out), free
        return bags.entries
    end

    local function iconBox(parent, size)
        local box = CreateFrame("Frame", nil, parent)
        box:SetSize(size, size)
        box.edge = Skin.tex(box, "BORDER", "border")
        box.edge:SetAllPoints()
        box.tex = box:CreateTexture(nil, "ARTWORK")
        box.tex:SetPoint("TOPLEFT", 1, -1)
        box.tex:SetPoint("BOTTOMRIGHT", -1, 1)
        box.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        box.cd = CreateFrame("Cooldown", nil, box, "CooldownFrameTemplate")
        box.cd:SetAllPoints(box.tex)
        if box.cd.SetHideCountdownNumbers then
            box.cd:SetHideCountdownNumbers(false)
        end
        -- the game sizes its countdown for 36 px action buttons, too big for a row icon
        local cdText = box.cd.GetCountdownFontString and box.cd:GetCountdownFontString()
        if cdText then
            cdText:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
            -- the template's own anchor leaves smaller text left of and below the middle
            cdText:ClearAllPoints()
            cdText:SetPoint("CENTER", box.tex, "CENTER", 1, 0)
            cdText:SetJustifyH("CENTER")
        end
        box.count = box:CreateFontString(nil, "OVERLAY")
        box.count:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
        box.count:SetPoint("BOTTOMRIGHT", -2, 2)
        box.held = false
        function box:Set(icon, quality, count)
            self.tex:SetTexture(icon or 134400)
            self.tex:SetVertexColor(1, 1, 1)
            local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
            if c and (quality or 1) >= 2 then
                self.edge:SetColorTexture(c.r, c.g, c.b, 1)
            else
                self.edge:SetColorTexture(0.23, 0.25, 0.28, 1)
            end
            self.count:SetText((count or 1) > 1 and count or "")
        end
        return box
    end

    -- rec: the list row, when it is one stack of a merged item; its queue is that stack's share.
    local function actionContext(e, rec)
        local d = db()
        local protected = d.ignore[e.itemID] ~= nil
        local queued, always = Logic.queueOf(d, e.itemID, e)
        local part
        if rec and rec.stack then
            local info = Logic.stackActs(d, e.itemID, rec.parent.stacks, rec.parent)[rec.index] or {}
            queued, always = info.act, info.always
        elseif d.queueAmt and d.queueAmt[e.itemID] then
            part = {}
            for k, a in pairs(d.queueAmt[e.itemID]) do
                if k ~= "keep" then
                    part[k] = a.n
                end
            end
        end
        local held = (rec and rec.stack and rec.parent or e).count or 1
        local kept = Logic.partProtect(d, e.itemID)
        local allKept = (kept or 0) >= held
        return {
            protected = protected,
            queued = queued,
            always = always,
            part = part,
            partProtect = kept,
            held = held,
            override = d.override and d.override[e.itemID] or nil,
            rec = not protected and not allKept and ns.recommendation(e) or nil,
        }
    end

    -- Protect holds for the whole item, so a stack row leaves it to its item's row.
    local function wholeOnly(key)
        return key == "protect"
    end

    -- the amount a partly protected item holds, on its Protect button
    local amtOf = setmetatable({}, { __mode = "k" })

    local function paintAction(b, e, ctx)
        local enabled, queued, rec, pressed = BagLogic.actionState(e, b.key, ctx)
        if not queued and enabled and ctx.part and ctx.part[b.key] then
            queued = "once"
        end
        b.enabled = enabled
        b:SetAlpha(enabled and 1 or 0.25)
        b.tex:SetDesaturated(not enabled)
        -- a queued action dims its icon under a mark, so the mark reads at a glance
        local shade = queued and 0.35 or (rec or pressed) and 1 or 0.75
        paintRec(b, rec and not queued)
        b.tex:SetVertexColor(shade, shade, shade)
        b.mark:SetShown(queued ~= nil)
        if queued then
            local always = queued == "always"
            b.mark:SetTexture(always and QUEUE_ALWAYS or QUEUE_ONCE)
            -- the refresh arrows are yellow in the game's art; green ties them to the once tick
            b.mark:SetDesaturated(always)
            if always then
                b.mark:SetVertexColor(0.35, 1, 0.45)
            else
                b.mark:SetVertexColor(1, 1, 1)
            end
        end
        if pressed then
            b.edge:SetColorTexture(0.53, 0.6, 0.66, 1)
        else
            b.edge:SetColorTexture(0.16, 0.18, 0.2, 1)
        end
        if amtOf[b] then
            amtOf[b]:SetText(ctx.partProtect and tostring(ctx.partProtect) or "")
        end
    end

    -- another character's item: the buttons stay, greyed and blank, since none of them can act on it
    local function restAction(b)
        b.enabled = false
        b:SetAlpha(0.25)
        b.tex:SetDesaturated(true)
        b.tex:SetVertexColor(0.75, 0.75, 0.75)
        paintRec(b, false)
        b.mark:Hide()
        b.edge:SetColorTexture(0.16, 0.18, 0.2, 1)
        if amtOf[b] then
            amtOf[b]:SetText("")
        end
    end

    -- what can be mailed: all of it, less any protected amount
    local function mailFree(e)
        return math.max(0, (e.count or 1) - (Logic.partProtect(db(), e.itemID) or 0))
    end

    local function actionTip(b)
        local row = b:GetParent().rec
        local e = row and row.e
        if not e then
            return
        end
        local a = b.action
        local ctx = actionContext(e, row)
        local _, queued = BagLogic.actionState(e, b.key, ctx)
        GameTooltip:SetOwner(b, "ANCHOR_TOP")
        GameTooltip:SetText(a.label)
        if b.key == "protect" then
            if ctx.partProtect then
                GameTooltip:AddLine(ctx.partProtect .. " protected", 0.47, 0.82, 0.53)
            end
            local d = db()
            local v = d.ignore[e.itemID]
            if v ~= nil then
                local left = Logic.ignoreLeft(v, time())
                GameTooltip:AddLine(
                    "Protected: " .. Logic.ignoreScope(d, e.itemID, d.charName, 3) .. (left and (", " .. left) or ""),
                    0.47,
                    0.82,
                    0.53
                )
            elseif type(Logic.protectedWhere(d, e.itemID)) == "table" then
                GameTooltip:AddLine("Protected on: " .. Logic.ignoreScope(d, e.itemID, d.charName, 3), 0.6, 0.6, 0.6)
            end
            if stackable(e) and not row.stack then
                GameTooltip:AddLine(
                    "Click: protect an amount, or All for here or every character, for a time",
                    0.6,
                    0.6,
                    0.6
                )
            else
                GameTooltip:AddLine(
                    ctx.protected and "Click: stop protecting"
                        or "Click: protect it (no selling, mailing, trading or deleting)",
                    0.6,
                    0.6,
                    0.6
                )
                if not row.stack then
                    GameTooltip:AddLine("Right-click: choose where and for how long", 0.6, 0.6, 0.6)
                end
            end
        elseif ctx.part and ctx.part[b.key] and ctx.queued ~= b.key then
            GameTooltip:AddLine(ctx.part[b.key] .. " of " .. (e.count or 1) .. " queued", 0.47, 0.82, 0.53)
        elseif queued then
            GameTooltip:AddLine(queued == "always" and "Queued every visit" or "Queued once", 0.47, 0.82, 0.53)
        end
        if b.key == "mail" and not row.stack then
            local line = Logic.mailLine(Logic.mailRecipients(db(), e.itemID), mailFree(e))
            if line then
                GameTooltip:AddLine(line:gsub("^Mail to", "Goes to"), 1, 1, 1)
                GameTooltip:AddLine("Click the line under the name to choose someone else", 0.6, 0.6, 0.6)
            else
                GameTooltip:AddLine("No one is set to get " .. (e.name or "it") .. " yet.", 1, 1, 1)
                GameTooltip:AddLine("Click: choose who, and queue it once", 0.6, 0.6, 0.6)
                GameTooltip:AddLine("Right-click: choose who, every visit", 0.6, 0.6, 0.6)
            end
        end
        if b.key == "vendor" and not queued and not row.stack then
            GameTooltip:AddLine("Right-click: sell it every vendor visit", 0.6, 0.6, 0.6)
        end
        if row.stack and not wholeOnly(b.key) then
            GameTooltip:AddLine("This stack only", 0.6, 0.6, 0.6)
        end
        GameTooltip:Show()
    end

    local function actionButton(r, a)
        local b = CreateFrame("Button", nil, r)
        b:SetSize(ACT_SIZE, ACT_SIZE)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b.key, b.action = a.key, a
        b.edge = b:CreateTexture(nil, "BORDER")
        b.edge:SetAllPoints()
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetPoint("TOPLEFT", 1, -1)
        b.tex:SetPoint("BOTTOMRIGHT", -1, 1)
        if a.key == "protect" then
            -- the shield has a see-through outline, so without a backing the pressed edge colour fills the button
            b.back = b:CreateTexture(nil, "BORDER", nil, 1)
            b.back:SetPoint("TOPLEFT", 1, -1)
            b.back:SetPoint("BOTTOMRIGHT", -1, 1)
            b.back:SetColorTexture(0.08, 0.09, 0.1, 1)
            b.tex:SetTexture(ns.PROTECT_ICON)
            amtOf[b] = Skin.fs(b, 10, "accent", "RIGHT")
            amtOf[b]:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 3, -3)
        else
            b.tex:SetTexture(a.icon)
            if type(a.icon) == "number" or a.icon:find("Icons", 1, true) then
                b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            end
        end
        b.hl = b:CreateTexture(nil, "HIGHLIGHT")
        b.hl:SetAllPoints()
        b.hl:SetColorTexture(1, 1, 1, 0.15)
        b.mark = b:CreateTexture(nil, "OVERLAY")
        b.mark:SetPoint("TOPLEFT", 2, -2)
        b.mark:SetPoint("BOTTOMRIGHT", -2, 2)
        b.mark:Hide()
        b.glow = false
        b:SetScript("OnClick", function(self, button)
            bags.onAction(self:GetParent(), self.key, button, self)
            if GameTooltip:IsOwned(self) then
                actionTip(self)
            end
        end)
        b:SetScript("OnEnter", actionTip)
        b:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        return b
    end

    -- /gfas debug click: what a bag-slot button sees on a click, to find why a right-click at a merchant does not sell.
    -- Hooked only once asked for, so normal play never runs extra code on the game's button.
    local clickHooked = setmetatable({}, { __mode = "k" })
    local function say(...)
        print("|cff66ccffGoing for a Song:|r", ...)
    end
    local function hookClicks(btn)
        if clickHooked[btn] then
            return
        end
        clickHooked[btn] = true
        btn:HookScript("PreClick", function(self, button)
            local bag = self:GetParent():GetID()
            local okBag, bagID = pcall(function()
                return self.GetBagID and self:GetBagID()
            end)
            local id = C_Container.GetContainerItemID(bag, self:GetID())
            local mf = _G.MerchantFrame
            say(
                ("click %s: frame bag %s slot %s, GetBagID %s, item %s, OnClick %s, MerchantFrame %s tab %s, combat %s"):format(
                    tostring(button),
                    tostring(bag),
                    tostring(self:GetID()),
                    okBag and tostring(bagID) or "error",
                    tostring(id),
                    self:GetScript("OnClick") and "set" or "none",
                    mf and tostring(mf:IsShown()) or "missing",
                    mf and tostring(mf.selectedTab) or "-",
                    tostring(InCombatLockdown())
                )
            )
        end)
        btn:HookScript("PostClick", function(self)
            local bag, slot = self:GetParent():GetID(), self:GetID()
            C_Timer.After(0.5, function()
                say(
                    ("after the click: slot %s:%s holds %s"):format(
                        bag,
                        slot,
                        tostring(C_Container.GetContainerItemID(bag, slot))
                    )
                )
            end)
        end)
    end

    function bags.debugClicks()
        bags.clickDebug = true
        for _, r in ipairs(bags.rows or {}) do
            if r.slot then
                hookClicks(r.slot.btn)
            end
        end
        say("logging bag-slot clicks until /reload: right-click an item at the merchant")
    end

    -- Ctrl+Shift+click sends the link straight to chat; Shift is the split and Ctrl the dressing room.
    local function linkClick()
        return IsControlKeyDown() and IsShiftKeyDown()
    end

    local function linkToChat(link)
        ns.sendLink(link)
    end

    -- The game's own bag-slot button, so clicks, drags and modified clicks behave exactly as in the bags.
    -- One built in combat is tainted (using its item is then blocked), so rows made in a fight get theirs later.
    local function addSlot(r)
        -- a guild bank slot is no container slot: its rows pick up and store through the guild bank's own calls
        if isGuild or r.slot or InCombatLockdown() then
            return
        end
        local slot = CreateFrame("Frame", nil, r)
        local btn = CreateFrame("ItemButton", nil, slot, "ContainerFrameItemButtonTemplate")
        btn:SetAllPoints(slot)
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        btn:RegisterForDrag("LeftButton")
        -- Only methods on the template's parts: writing its fields taints it.
        for _, key in ipairs({
            "NormalTexture",
            "IconBorder",
            "icon",
            "Count",
            "NewItemTexture",
            "BattlepayItemTexture",
            "flash",
            "searchOverlay",
            "ItemContextOverlay",
            "Cooldown",
        }) do
            if btn[key] then
                btn[key]:SetAlpha(0)
            end
        end
        if btn.newitemglowAnim then
            btn.newitemglowAnim:Stop()
        end
        -- the row's own highlight spans every column, so the button lights that instead of just itself
        local hl = btn:GetHighlightTexture()
        if hl then
            hl:SetAlpha(0)
        end
        -- the slot takes no middle-click itself, so it is passed on to the row (Middle-click protects)
        btn:HookScript("OnMouseUp", function(_, button)
            if button == "MiddleButton" then
                bags.onRowClick(r, button)
            end
        end)
        btn:HookScript("OnEnter", function()
            r:LockHighlight()
        end)
        btn:HookScript("OnLeave", function()
            r:UnlockHighlight()
        end)
        local pushed = btn:GetPushedTexture()
        if pushed then
            pushed:SetTexture(nil)
            pushed:SetColorTexture(1, 1, 1, 0.04)
            pushed:ClearAllPoints()
            pushed:SetAllPoints(btn)
        end
        slot.btn = btn
        rowOfButton[btn] = r
        -- the game opens its split popup in the click itself; the window's own Split box takes its place after it
        if hasActs then
            btn:HookScript("PostClick", function(self)
                if ns.takeSplit and not linkClick() then
                    ns.takeSplit(self, r)
                end
            end)
        end
        -- the game still takes Ctrl+Shift for its split popup on a stack, so that is closed again
        btn:HookScript("PostClick", function()
            if not (linkClick() and r.rec and r.rec.e) then
                return
            end
            if StackSplitFrame and StackSplitFrame:IsShown() then
                StackSplitFrame:Hide()
            end
            linkToChat(r.rec.e.link)
        end)
        r.slot = slot
        if bags.clickDebug then
            hookClicks(btn)
        end
    end

    function bags.addSlots()
        for _, r in ipairs(bags.rows or {}) do
            addSlot(r)
        end
    end

    local function makeRow(i)
        local r = CreateFrame("Button", nil, drawTarget and drawTarget.list or bags.list)
        r.target = drawTarget or false
        r:RegisterForClicks("AnyUp")
        r:EnableMouseWheel(true)
        r.bg = Skin.tex(r, "BACKGROUND", (i % 2 == 0) and "rowA" or "rowB")
        r.bg:SetAllPoints()
        r.hdr = Skin.tex(r, "BACKGROUND", "header")
        r.hdr:SetAllPoints()
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetAllPoints()
        r.hl:SetColorTexture(1, 1, 1, 0.06)
        r.icon = iconBox(r, ITEM_H - 10)
        r.name = Skin.fs(r, 14, "text", "LEFT")
        r.name:SetWordWrap(false)
        r.title = Skin.fs(r, 14, "accent", "LEFT")
        r.title:SetWordWrap(false)
        r.fail = r:CreateTexture(nil, "BACKGROUND", nil, 1)
        r.fail:SetAllPoints()
        r.fail:SetColorTexture(0.17, 0.15, 0.06, 1)
        r.next = r:CreateTexture(nil, "BACKGROUND", nil, 2)
        r.next:SetAllPoints()
        r.next:SetColorTexture(0.165, 0.145, 0.043, 1)
        r.nextBar = r:CreateTexture(nil, "ARTWORK")
        r.nextBar:SetColorTexture(1, 0.82, 0, 1)
        r.nextBar:SetPoint("TOPLEFT")
        r.nextBar:SetPoint("BOTTOMLEFT")
        r.nextBar:SetWidth(3)
        r.acts = {}
        if hasActs then
            for n, a in ipairs(BagLogic.ACTIONS) do
                r.acts[n] = actionButton(r, a)
            end
        end
        r.cells = {}
        for c = 1, #COLS do
            r.cells[c] = { main = Skin.fs(r, 12, "text", "RIGHT"), sub = Skin.fs(r, 10, "dim", "RIGHT") }
        end
        r:SetScript("OnClick", function(self, button)
            bags.onRowClick(self, button)
        end)
        r:RegisterForDrag("LeftButton")
        if isGuild then
            r:SetScript("OnDragStart", function(self)
                bags.onRowClick(self, "LeftButton")
            end)
            r:SetScript("OnReceiveDrag", function(self)
                bags.onRowClick(self, "LeftButton")
            end)
        else
            -- in the Auction view the row takes the clicks from its bag slot (whose right-click would open the Sell tab)
            r:SetScript("OnDragStart", function(self)
                local e = self.rec and self.rec.pick and self.rec.e
                if e and not InCombatLockdown() then
                    C_Container.PickupContainerItem(e.bag, e.slot)
                end
            end)
        end
        r:SetScript("OnEnter", function(self)
            local rec = self.rec
            if rec and rec.kind == "log" and rec.mail then
                return ns.inboxTip(self, rec)
            end
            if rec and rec.kind == "log" and rec.rule then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetHyperlink("item:" .. rec.itemID)
                GameTooltip:AddLine(
                    rec.rule == "protect" and "Click: stop protecting it" or "Click: take it off the Auto-Sell List",
                    0.6,
                    0.6,
                    0.6
                )
                GameTooltip:Show()
                return
            end
            if rec and rec.kind == "log" then
                if not (rec.link or rec.itemID) then
                    return
                end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetHyperlink(rec.link or ("item:" .. rec.itemID))
                GameTooltip:Show()
                return
            end
            local e = rec and rec.e
            if not e then
                return
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if bags.offline then
                GameTooltip:SetHyperlink(e.link or ("item:" .. e.itemID))
            elseif isGuild then
                GameTooltip:SetGuildBankItem(e.tab, e.slot)
            else
                GameTooltip:SetBagItem(e.bag, e.slot)
            end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        r:SetScript("OnMouseWheel", function(self, delta)
            if self.target then
                self.target.scroll(-delta)
            else
                bags.scroll(-delta)
            end
        end)
        r.slot, r.guard, r.fold, r.hdrArrow = false, false, false, false
        -- the tooltip's owner is the row itself when the name is hovered
        rowOfButton[r] = r
        addSlot(r)
        return r
    end

    local EUI_ARROW = "Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-arrow-left.png"
    local function euiArrow()
        return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUI")
    end

    -- the art points left: a half turn points it right (folded), a quarter turn down (open)
    local function turnArrow(t, open)
        t:SetRotation(open and math.pi / 2 or math.pi)
    end

    -- The sidebar's fold chevron, shared by every fold so they read as one control.
    local function chevron(btn, size, tip)
        btn.arrow, btn.text = false, false
        if euiArrow() then
            btn.arrow = btn:CreateTexture(nil, "OVERLAY")
            btn.arrow:SetSize(size, size)
            btn.arrow:SetPoint("CENTER")
            btn.arrow:SetTexture(EUI_ARROW)
            btn.arrow:SetAlpha(0.4)
        else
            btn.text = Skin.fs(btn, 13, "dim", "CENTER")
            btn.text:SetAllPoints()
        end
        btn:SetScript("OnEnter", function(self)
            if self.arrow then
                self.arrow:SetAlpha(0.9)
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            tip(self)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function(self)
            if self.arrow then
                self.arrow:SetAlpha(0.4)
            end
            GameTooltip:Hide()
        end)
    end

    local function headArrow(r)
        if r.hdrArrow then
            return r.hdrArrow
        end
        local t = r:CreateTexture(nil, "OVERLAY")
        t:SetSize(12, 12)
        t:SetTexture(EUI_ARROW)
        t:SetAlpha(0.6)
        r.hdrArrow = t
        return t
    end

    -- Above the slot button and the Protect guard, which both cover the left of the row.
    local function foldFor(r)
        if r.fold then
            return r.fold
        end
        local f = CreateFrame("Button", nil, r)
        f:SetFrameLevel((r:GetFrameLevel() or 1) + 25)
        f.arrow, f.text = false, false
        -- the sidebar's EllesmereUI arrow, so both folds look alike; without it, a plain + or -
        if euiArrow() then
            f.arrow = f:CreateTexture(nil, "OVERLAY")
            f.arrow:SetSize(12, 12)
            f.arrow:SetPoint("CENTER", f, "CENTER", 0, 0)
            f.arrow:SetTexture(EUI_ARROW)
            f.arrow:SetAlpha(0.4)
        else
            f.text = Skin.fs(f, 14, "text", "CENTER")
            f.text:SetAllPoints()
        end
        f:SetScript("OnClick", function()
            local e = r.rec and r.rec.e
            if not e then
                return
            end
            local key = BagLogic.stackKey(e)
            bags.openStacks = bags.openStacks or {}
            bags.openStacks[key] = not bags.openStacks[key] or nil
            bags.update()
        end)
        f:SetScript("OnEnter", function(self)
            if self.arrow then
                self.arrow:SetAlpha(0.9)
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(
                bags.openStacks and r.rec and bags.openStacks[BagLogic.stackKey(r.rec.e)] and "Hide the stacks"
                    or "Show each stack"
            )
            GameTooltip:Show()
        end)
        f:SetScript("OnLeave", function(self)
            if self.arrow then
                self.arrow:SetAlpha(0.4)
            end
            GameTooltip:Hide()
        end)
        r.fold = f
        return f
    end

    local function layoutRow(r, y, height, width)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", r.target and r.target.list or bags.list, "TOPLEFT", 0, -y)
        r:SetSize(width, height)
    end

    local function logCell(rec, key)
        if key == "count" then
            return rec.count and tostring(rec.count) or ""
        end
        if key == "vendor" then
            return rec.how or ""
        end
        if key == "ah" then
            return date("%b %d %H:%M", rec.t)
        end
        if key == "profit" then
            if rec.gold and rec.gold < 0 then
                return Logic.loss(rec.gold)
            end
            return rec.gold and rec.gold > 0 and Logic.money(rec.gold) or "|cff8898a8-|r"
        end
        return ""
    end
    bags.logCell, bags.itemCell = logCell, cell

    -- Buttons only some rows need (Buy back, Repair), made on first use and kept per row.
    local extras = setmetatable({}, { __mode = "k" })

    local function extraButton(r, field, w, onClick)
        extras[r] = extras[r] or {}
        if not extras[r][field] then
            local b = Skin.button(r, "", w, 22, 11)
            b:SetScript("OnClick", function()
                onClick(r.rec)
            end)
            extras[r][field] = b
        end
        return extras[r][field]
    end

    local function keepLine(r)
        extras[r] = extras[r] or {}
        if not extras[r].keepLine then
            extras[r].keepLine = Skin.fs(r, 11, "accent", "LEFT")
        end
        return extras[r].keepLine
    end

    -- Protection for every character can be lifted here only or everywhere; anything else is lifted here at once.
    local function liftBox()
        if bags.liftBox then
            return bags.liftBox
        end
        local f = CreateFrame("Frame", nil, bags.frame)
        f:SetSize(270, 150)
        f:SetFrameStrata("DIALOG")
        f:EnableMouse(true)
        local bg = Skin.tex(f, "BACKGROUND", "bg")
        bg:SetAllPoints()
        Skin.border(f)
        f.title = Skin.fs(f, 13, "text", "LEFT")
        f.title:SetPoint("TOPLEFT", 12, -10)
        f.title:SetText("Unprotect")
        f.desc = Skin.fs(f, 11, "dim", "LEFT")
        f.desc:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
        f.desc:SetWidth(246)
        local box = CreateFrame("Frame", nil, f)
        box:SetPoint("TOPLEFT", f.desc, "BOTTOMLEFT", 8, -10)
        box:SetPoint("RIGHT", f, "RIGHT", -12, 0)
        box:SetHeight(64)
        Skin.border(box)
        local function choose(where)
            f:Hide()
            if f.onPick then
                f.onPick(where)
            end
        end
        f.here = Skin.button(box, "On this character", 150, 22)
        f.here:SetPoint("TOPLEFT", 10, -8)
        f.here:SetScript("OnClick", function()
            choose("here")
        end)
        f.everywhere = Skin.button(box, "On all characters", 150, 22)
        f.everywhere:SetPoint("TOPLEFT", f.here, "BOTTOMLEFT", 0, -6)
        f.everywhere:SetScript("OnClick", function()
            choose("all")
        end)
        f.cancel = Skin.button(f, "Cancel", 60, 22)
        f.cancel:SetPoint("BOTTOMRIGHT", -10, 10)
        f.cancel:SetScript("OnClick", function()
            f:Hide()
        end)
        f:Hide()
        bags.liftBox = f
        return f
    end

    -- Lifts the item's whole-item protection, asking where when it is protected for every character, then runs andThen.
    function bags.liftProtection(e, anchor, andThen)
        local d = db()
        local function lift(where)
            Logic.setIgnored(d, e.itemID, false)
            if where == "all" then
                Logic.setIgnoreScope(d, e.itemID, "none", d.charName)
            end
            if andThen then
                andThen()
            end
            bags.update()
        end
        local rec = Logic.protection(d, e.itemID)
        if not (rec and rec.mode == "all") then
            return lift("here")
        end
        local f = liftBox()
        f.desc:SetText((e.name or "This item") .. " is protected on all characters. Unprotect it:")
        f.onPick = lift
        f:ClearAllPoints()
        f:SetPoint("RIGHT", anchor or bags.frame, "LEFT", -4, 0)
        f:Show()
    end

    local function protectBox()
        if bags.protectBox then
            return bags.protectBox
        end
        local f = CreateFrame("Frame", nil, bags.frame)
        f:SetSize(310, 318)
        f:SetFrameStrata("DIALOG")
        f:EnableMouse(true)
        local bg = Skin.tex(f, "BACKGROUND", "bg")
        bg:SetAllPoints()
        Skin.border(f)
        f.title = Skin.fs(f, 13, "text", "LEFT")
        f.title:SetPoint("TOPLEFT", 12, -10)
        f.title:SetText("Protect an amount")
        f.desc = Skin.fs(f, 11, "dim", "LEFT")
        f.desc:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
        f.desc:SetWidth(286)
        local lbl = Skin.fs(f, 12, "text", "LEFT")
        lbl:SetPoint("TOPLEFT", f.desc, "BOTTOMLEFT", 0, -12)
        lbl:SetText("Protect")
        local function freeLine(n)
            f.info:SetText(math.max(0, (f.total or 0) - n) .. " can be sold, mailed or posted.")
        end
        f.amount = Skin.stepper(f, 40, 1, 1, freeLine)
        f.amount:SetPoint("LEFT", lbl, "RIGHT", 8, 0)
        f.eb = f.amount.eb
        f.of = Skin.fs(f, 12, "dim", "LEFT")
        f.of:SetPoint("LEFT", f.amount, "RIGHT", 8, 0)
        f.info = Skin.fs(f, 11, "dim", "LEFT")
        f.info:SetPoint("TOPLEFT", lbl, "BOTTOMLEFT", 0, -14)
        f.info:SetWidth(286)
        -- Where and how long belong to All alone, so they sit in a box of their own under it; an amount is kept here for good
        local box = CreateFrame("Frame", nil, f)
        box:SetPoint("TOPLEFT", f.info, "BOTTOMLEFT", 0, -10)
        box:SetPoint("RIGHT", f, "RIGHT", -12, 0)
        box:SetHeight(170)
        Skin.border(box)
        local head = Skin.fs(box, 11, "dim", "LEFT")
        head:SetPoint("TOPLEFT", 10, -8)
        head:SetText("When you protect All")
        local function label(text, y)
            local l = Skin.fs(box, 12, "dim", "LEFT")
            l:SetPoint("TOPLEFT", 10, y)
            l:SetText(text)
        end
        local function radio(key, text, y)
            local b = Skin.radio(box, text, 130)
            b:SetPoint("TOPLEFT", 80, y)
            b.key = key
            return b
        end
        label("Where", -28)
        f.here = radio("here", "This character", -28)
        f.everywhere = radio("all", "All characters", -48)
        f.someRadio = radio("some", "Some characters", -68)
        f.whoBtn = Skin.button(box, "Choose...", 76, 20, 11)
        f.whoBtn:SetPoint("LEFT", f.someRadio, "RIGHT", 4, 0)
        label("How long", -98)
        f.forever = radio("forever", "Until I unprotect it", -98)
        f.daysRadio = radio("days", "For", -118)
        f.daysRadio:SetWidth(40)
        f.days = Skin.stepper(box, 30, 1, 30, function()
            f.howTouched = true
        end)
        f.days:SetPoint("LEFT", f.daysRadio, "RIGHT", 2, 0)
        local daysWord = Skin.fs(box, 12, "text", "LEFT")
        daysWord:SetPoint("LEFT", f.days, "RIGHT", 6, 0)
        daysWord:SetText("days")
        f.levelsRadio = radio("levels", "Until I gain", -140)
        f.levelsRadio:SetWidth(82)
        f.levels = Skin.stepper(box, 30, 1, 15, function()
            f.howTouched = true
        end)
        f.levels:SetPoint("LEFT", f.levelsRadio, "RIGHT", 2, 0)
        local levelsWord = Skin.fs(box, 12, "text", "LEFT")
        levelsWord:SetPoint("LEFT", f.levels, "RIGHT", 6, 0)
        levelsWord:SetText("levels")

        local function chosenNames()
            local names = {}
            for _, name in ipairs(f.names) do
                if f.some[name] then
                    names[#names + 1] = name
                end
            end
            return names
        end
        function f.paintChoices()
            local some = f.where == "some"
            f.whoBtn:SetAlpha(some and 1 or 0.4)
            f.whoBtn:EnableMouse(some)
            local names = chosenNames()
            f.whoBtn.text:SetText(
                some and #names > 0 and (#names == 1 and names[1] or (#names .. " chosen")) or "Choose..."
            )
            f.days:SetOn(f.how == "days")
            f.levels:SetOn(f.how == "levels")
            f.all:SetAlpha((some and #names == 0) and 0.4 or 1)
            if not some then
                f.pick:Hide()
            end
        end
        f.whereGroup = Skin.radioGroup({ f.here, f.everywhere, f.someRadio }, function(key)
            f.where = key
            if f.paintChoices then
                f.paintChoices()
            end
        end)
        f.howGroup = Skin.radioGroup({ f.forever, f.daysRadio, f.levelsRadio }, function(key)
            f.how, f.howTouched = key, true
            if f.paintChoices then
                f.paintChoices()
            end
        end)
        f.pick = CreateFrame("Frame", nil, f)
        f.pick:SetFrameStrata("FULLSCREEN_DIALOG")
        f.pick:EnableMouse(true)
        local pbg = Skin.tex(f.pick, "BACKGROUND", "bg")
        pbg:SetAllPoints()
        Skin.border(f.pick)
        f.pick.rows = {}
        f.pick:Hide()
        function f.paintPick()
            for i, name in ipairs(f.names) do
                local b = f.pick.rows[i]
                if not b then
                    b = CreateFrame("CheckButton", nil, f.pick, "UICheckButtonTemplate")
                    b:SetSize(20, 20)
                    b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 22)
                    Skin.widget("check", b)
                    b.label = Skin.fs(f.pick, 12, "text", "LEFT")
                    b.label:SetPoint("LEFT", b, "RIGHT", 4, 0)
                    b:SetScript("OnClick", function(self)
                        f.some[self.name] = self:GetChecked() and true or nil
                        f.paintChoices()
                    end)
                    f.pick.rows[i] = b
                end
                b.name = name
                b.label:SetText(name == f.me and (name .. " (this character)") or name)
                b:SetChecked(f.some[name] == true)
                b:Show()
                b.label:Show()
            end
            for i = #f.names + 1, #f.pick.rows do
                f.pick.rows[i]:Hide()
                f.pick.rows[i].label:Hide()
            end
            f.pick:SetSize(180, 12 + #f.names * 22)
        end
        f.whoBtn:SetScript("OnClick", function()
            if f.pick:IsShown() then
                return f.pick:Hide()
            end
            f.paintPick()
            f.pick:ClearAllPoints()
            f.pick:SetPoint("TOPLEFT", f.whoBtn, "TOPRIGHT", 4, 0)
            f.pick:Show()
        end)
        function f.rule()
            if not f.howTouched and f.limited then
                return "keep"
            end
            if f.how == "days" then
                return { days = f.days:GetValue() }
            end
            if f.how == "levels" then
                return { levels = f.levels:GetValue() }
            end
            return nil
        end
        -- All is today's whole-item Protect, which also covers what is picked up later; an amount leaves the rest free
        local function save(n, all)
            local d = db()
            if all and f.where == "some" and not next(f.some) then
                return ns.notice("Choose who to protect it for.")
            end
            f:Hide()
            f.pick:Hide()
            if all then
                Logic.setKeep(d, f.itemID, 0)
                local where = f.where == "some" and f.some or f.where
                Logic.protectWhole(d, f.itemID, where, f.rule(), time(), UnitLevel and UnitLevel("player") or 1)
                return bags.update()
            end
            if d.ignore[f.itemID] == nil then
                Logic.setKeep(d, f.itemID, n)
                return bags.update()
            end
            bags.liftProtection(f.e, f.anchor, function()
                Logic.setKeep(d, f.itemID, n)
            end)
        end
        f.all = Skin.button(f, "All", 44, 22)
        f.all:SetPoint("LEFT", f.of, "RIGHT", 10, 0)
        f.all:SetScript("OnClick", function()
            save(0, true)
        end)
        f.save = Skin.button(f, "Save", 60, 22)
        f.save:SetPoint("BOTTOMRIGHT", -10, 10)
        f.save:SetScript("OnClick", function()
            save(f.amount:GetValue())
        end)
        f.clear = Skin.button(f, "Unprotect", 76, 22)
        f.clear:SetPoint("RIGHT", f.save, "LEFT", -6, 0)
        f.clear:SetScript("OnClick", function()
            save(0)
        end)
        f.eb:SetScript("OnEnterPressed", function()
            save(f.amount:GetValue())
        end)
        f.eb:SetScript("OnEscapePressed", function()
            f:Hide()
        end)
        f:Hide()
        bags.protectBox = f
        return f
    end

    function bags.openProtect(r, anchor)
        local e = r.rec and r.rec.e
        if not e then
            return
        end
        local d = db()
        local f = protectBox()
        f.itemID, f.total, f.e, f.anchor = e.itemID, e.count or 1, e, anchor or r
        f.desc:SetText((e.name or "This item") .. ": protected ones are never sold, mailed or posted.")
        f.of:SetText("of " .. f.total)
        f.amount:SetRange(1, math.max(1, f.total))
        local where = Logic.protectedWhere(d, e.itemID)
        f.me, f.names, f.some = d.charName, Logic.characterNames(d, d.charName), {}
        if type(where) == "table" then
            for name in pairs(where) do
                f.some[name] = true
            end
            where = "some"
        end
        f.pick:Hide()
        local rec = Logic.protection(d, e.itemID)
        local level = UnitLevel and UnitLevel("player") or 1
        f.limited = rec and (rec.untilAt or rec.untilLevel) and true or false
        f.days:SetValue(rec and rec.untilAt and math.ceil(math.max(0, rec.untilAt - time()) / 86400) or 7)
        f.levels:SetValue(rec and rec.untilLevel and (rec.untilLevel - level) or 5)
        f.whereGroup.pick(where)
        f.howGroup.pick(rec and rec.untilAt and "days" or rec and rec.untilLevel and "levels" or "forever")
        f.howTouched = false
        f.paintChoices()
        f:ClearAllPoints()
        f:SetPoint("RIGHT", anchor or r, anchor and "LEFT" or "RIGHT", -4, 0)
        f:Show()
        f.amount:SetValue(d.keep[e.itemID] or f.total)
        f.eb:SetFocus()
        f.eb:HighlightText()
    end

    local function hideExtras(r)
        for _, b in pairs(extras[r] or {}) do
            b:Hide()
        end
    end

    local function fillLog(r, rec, width)
        hideExtras(r)
        r.bg:Show()
        r.hdr:Hide()
        r.title:Hide()
        r.fail:Hide()
        r.next:Hide()
        r.nextBar:Hide()
        if r.slot then
            r.slot:Hide()
        end
        for _, b in ipairs(r.acts) do
            b:Hide()
        end
        paintHeld(r.icon)
        paintCooldown(r)
        if r.guard then
            r.guard:Hide()
        end
        if r.fold then
            r.fold:Hide()
        end
        if r.hdrArrow then
            r.hdrArrow:Hide()
        end
        r.icon:SetAlpha(1)
        r.name:SetAlpha(1)
        local x = width
        for c = #COLS, 1, -1 do
            local col, cl = COLS[c], r.cells[c]
            -- an Activity list picks its own columns; History and the logs use every column
            local w = drawTarget and colShown(col) or colW(col, true)
            x = x - w
            cl.main:ClearAllPoints()
            cl.sub:ClearAllPoints()
            cl.main:SetAlpha(1)
            cl.main:SetShown(w > 0)
            cl.sub:SetShown(w > 0)
            cl.main:SetWidth(math.max(1, w - 8))
            cl.sub:SetWidth(math.max(1, w - 8))
            local main, sub = "", ""
            if rec.cells then
                local v = rec.cells[col[1]]
                if type(v) == "table" then
                    main, sub = v[1] or "", v[2] or ""
                else
                    main = v or ""
                end
            else
                main = logCell(rec, col[1])
            end
            if sub ~= "" then
                cl.main:SetPoint("BOTTOMLEFT", r, "LEFT", x, 1)
                cl.sub:SetPoint("TOPLEFT", r, "LEFT", x, -1)
            else
                cl.main:SetPoint("LEFT", r, "LEFT", x, 0)
            end
            cl.main:SetText(main)
            cl.sub:SetText(sub)
            if col[1] == "unqueue" and rec.button and w > 0 then
                local spec = rec.button
                local b = extraButton(r, "logBtn", w - 8, function(it)
                    if it.button and it.button.enabled then
                        it.button.onClick(it)
                    end
                end)
                b.text:SetText(spec.label)
                b:SetAlpha(spec.enabled and 1 or 0.45)
                b:SetScript("OnEnter", function(self)
                    local it = r.rec and r.rec.button
                    if not (it and it.tip) then
                        return
                    end
                    GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
                    GameTooltip:AddLine(it.label, 1, 1, 1)
                    GameTooltip:AddLine(it.tip, 0.8, 0.8, 0.8, true)
                    GameTooltip:Show()
                end)
                b:SetScript("OnLeave", function()
                    GameTooltip:Hide()
                end)
                b:ClearAllPoints()
                b:SetPoint("LEFT", r, "LEFT", x + 4, 0)
                b:Show()
            end
        end
        r.icon:Show()
        r.icon:ClearAllPoints()
        r.icon:SetPoint("LEFT", r, "LEFT", 10 + (rec.indent or 0), 0)
        r.icon:Set(rec.icon, rec.quality, 1)
        r.icon.tex:SetDesaturated(false)
        r.name:Show()
        r.name:ClearAllPoints()
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
        r.name:SetPoint("RIGHT", r, "LEFT", x - 6, 0)
        r.name:SetText(qualityHex(rec.quality) .. (rec.name or "?") .. "|r")
    end

    local function fillRow(r, rec, width)
        r.rec = rec
        if rec.kind == "log" then
            return fillLog(r, rec, width)
        end
        local isItem = rec.kind == "item"
        hideExtras(r)
        r.bg:SetShown(isItem)
        r.hdr:SetShown(not isItem)
        r.icon:SetShown(isItem)
        r.name:SetShown(isItem)
        r.title:SetShown(not isItem)
        local ctx = isItem and actionContext(rec.e, rec)
        r.fail:SetShown(isItem and not ctx.protected and ns.failWarn(rec.e) and true or false)
        local isNext = isItem
                and not rec.stack
                and bags.postNextE
                and areaNow() == "gfas:auction"
                and BagLogic.stackKey(rec.e) == BagLogic.stackKey(bags.postNextE)
            or false
        r.next:SetShown(isNext)
        r.nextBar:SetShown(isNext)
        local moved = isItem and bags.footFilter and BagLogic.footMoved(bags.footFilter, rec.e, ctx)
        local noFit = isItem
            and ns.dropSlot
            and ns.dropSlot()
            and not BagLogic.slotTakes(ns.dropSlot(), select(4, C_Item.GetItemInfoInstant(rec.e.itemID)))
        -- an item with nothing spare above its protected amount is dimmed a little, but only where it could be sold,
        -- posted or mailed: out in the world protection stops nothing, so a dimmed row would only look broken
        local canAct = ns.merchantOpen or ns.ahOpen or SignedSealedDelivered.API.IsMailboxOpen()
        local allKept = isItem and hasActs and canAct and (ctx.protected or (ctx.partProtect or 0) >= (ctx.held or 1))
        -- a pass through protection, said yes to, makes the item this view's to act on until the pass ends
        local passed = isItem and ctx.override ~= nil and ("gfas:" .. ctx.override) == areaNow()
        if passed then
            allKept = false
        end
        local fade = (moved or noFit) and 0.35 or allKept and 0.5 or 1
        r.icon:SetAlpha(fade)
        r.name:SetAlpha(fade)
        for _, cl in ipairs(r.cells) do
            cl.main:SetAlpha(fade)
            cl.sub:SetAlpha(fade)
        end
        local x = width
        for c = #COLS, 1, -1 do
            local col = COLS[c]
            local cl = r.cells[c]
            x = x - colShown(col)
            cl.main:ClearAllPoints()
            cl.sub:ClearAllPoints()
            local hidden = colShown(col) == 0
            cl.main:SetShown(not hidden)
            cl.sub:SetShown(not hidden)
            cl.main:SetWidth(math.max(1, colShown(col) - 8))
            cl.sub:SetWidth(math.max(1, colShown(col) - 8))
            if col[1] == "actions" then
                local n = 0
                for _, b in ipairs(r.acts) do
                    local shown = isItem and not hidden and not (rec.stack and wholeOnly(b.key))
                    if shown then
                        n = n + 1
                    end
                    b:ClearAllPoints()
                    b:SetPoint("LEFT", r, "LEFT", x + 4 + (n - 1) * (ACT_SIZE + ACT_GAP), 0)
                    b:SetShown(shown)
                    b:EnableMouse(not bags.offline)
                    if shown and bags.offline then
                        restAction(b)
                    elseif shown then
                        paintAction(b, rec.e, ctx)
                    end
                end
            elseif col[1] == "unqueue" then
                cl.main:SetText("")
                cl.sub:SetText("")
                if isItem and not hidden and not rec.stack then
                    local b = extraButton(r, "unqueueBtn", colShown(col) - 8, function(it)
                        bags.unqueue(it, r.target and r.target.area)
                    end)
                    -- queue controls work away, in their own blue, where everything else waits for the place
                    b.text:SetText("|cff8cbcffRemove from queue|r")
                    b:ClearAllPoints()
                    b:SetPoint("LEFT", r, "LEFT", x + 4, 0)
                    b:Show()
                end
            elseif isItem then
                local main, sub = cell(rec.e, col[1])
                cl.main:SetText(main)
                cl.sub:SetText(sub)
                if sub ~= "" then
                    cl.main:SetPoint("BOTTOMLEFT", r, "LEFT", x, 1)
                    cl.sub:SetPoint("TOPLEFT", r, "LEFT", x, -1)
                else
                    cl.main:SetPoint("LEFT", r, "LEFT", x, 0)
                end
            else
                cl.main:SetText("")
                cl.sub:SetText("")
            end
        end
        local indent = 10 + (rec.depth or 0) * 16
        -- the icon lines up with the name in its group's header, past the fold mark
        if not bags.markW then
            bags.markProbe = bags.markProbe or Skin.fs(r, 14, "text", "LEFT")
            bags.markProbe:SetText("- ")
            bags.markProbe:Hide()
            local w = math.floor((bags.markProbe:GetStringWidth() or 0) + 0.5)
            -- the font can still be loading on the first draw, which measures 0
            if w > 0 then
                bags.markW = w
            end
        end
        if isItem then
            if r.hdrArrow then
                r.hdrArrow:Hide()
            end
            local e = rec.e
            local many = not rec.stack and e.stacks and #e.stacks > 1
            if many then
                local f = foldFor(r)
                f:ClearAllPoints()
                f:SetPoint("TOPLEFT", r, "TOPLEFT", indent - 8, 0)
                f:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT", indent + (bags.markW or 8) - 1, 0)
                local open = bags.openStacks and bags.openStacks[BagLogic.stackKey(e)]
                if f.arrow then
                    turnArrow(f.arrow, open)
                else
                    f.text:SetText(open and "-" or "+")
                end
                f:Show()
            elseif r.fold then
                r.fold:Hide()
            end
            indent = indent + (bags.markW or 8) + (rec.stack and 16 or 0)
            r.icon:ClearAllPoints()
            r.icon:SetPoint("LEFT", r, "LEFT", indent, 0)
            r.icon:Set(e.icon, e.quality, e.count)
            if e.unusable then
                r.icon.tex:SetVertexColor(1, 0.1, 0.1)
            end
            paintCooldown(r, e)
            local at = BagLogic.freeStack(e, function(bag, slot)
                local info = C_Container.GetContainerItemInfo(bag, slot)
                return info and info.isLocked
            end)
            r.icon.held = at.locked
            -- how it binds goes under the name; protection is in the Tags column
            local shown = hasActs and not rec.stack
            local under = BagLogic.underLine(e)
            local mailTo = shown
                and Logic.queueOf(db(), e.itemID) == "mail"
                and Logic.mailLine(Logic.mailRecipients(db(), e.itemID), mailFree(e))
            if mailTo then
                under = (under and (under .. "  ") or "") .. "|cffc9a0ff" .. mailTo .. "|r"
            end
            r.name:ClearAllPoints()
            r.name:SetPoint(under and "BOTTOMLEFT" or "LEFT", r.icon, "RIGHT", 8, under and 1 or 0)
            r.name:SetPoint(under and "BOTTOMRIGHT" or "RIGHT", r, "LEFT", x - 6, under and 1 or 0)
            if under then
                local k = keepLine(r)
                k:ClearAllPoints()
                k:SetPoint("TOPLEFT", r.icon, "RIGHT", 8, -1)
                k:SetPoint("RIGHT", r, "LEFT", x - 6, 0)
                k:SetText(under)
                k:Show()
                -- the mail line opens the picker again, to choose someone else
                if mailTo then
                    extras[r] = extras[r] or {}
                    local hit = extras[r].mailHit
                    if not hit then
                        hit = CreateFrame("Button", nil, r)
                        hit:SetScript("OnClick", function(self)
                            local it = r.rec and r.rec.e
                            if it then
                                ns.openMailPick(it, self, Logic.mailAlways(db(), it.itemID), mailFree(it))
                            end
                        end)
                        extras[r].mailHit = hit
                    end
                    hit:ClearAllPoints()
                    hit:SetAllPoints(k)
                    hit:Show()
                end
            end
            local label = e.name or (e.link and e.link:match("%[(.-)%]")) or "Loading..."
            local tag = ""
            if
                areaNow() == "gfas:auction"
                and not rec.stack
                and bags.skipped
                and bags.skipped[BagLogic.stackKey(e)]
            then
                tag = "  |cff8898a8skipped|r"
            elseif passed then
                tag = "  |cff8898a8pass|r"
            elseif areaNow() == "gfas:vendor" and bags.repairStale and bags.repairStale[BagLogic.stackKey(e)] then
                tag = "  |cffffe14dprice over "
                    .. (db().opts.repairFreshMins or 15)
                    .. " min old: scan the auction house|r"
            end
            -- nothing spare to act on: the name goes grey as well, as dimming alone is easy to miss
            r.name:SetText((allKept and "|cff8a8a8a" or qualityHex(e.quality)) .. label .. "|r" .. tag)
            paintHeld(r.icon)
            if ns.placeGuard then
                ns.placeGuard(r, x, ctx.protected, ctx.partProtect)
            end
            rec.pick = hasActs and areaNow() == "gfas:auction" or false
            -- a saved copy's slots are not there to click
            if r.slot and (bags.offline or rec.pick) then
                if not InCombatLockdown() then
                    r.slot:Hide()
                end
            elseif r.slot then
                r.slot:ClearAllPoints()
                r.slot:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
                r.slot:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT", x, 0)
                r.slot:SetID(at.bag)
                r.slot.btn:SetID(at.slot)
                r.slot:Show()
                -- The template starts its button hidden.
                r.slot.btn:Show()
            end
        else
            local n = rec.node
            local open = not state().collapsed[n.key]
            local markW = bags.markW or 8
            local arrow = euiArrow() and headArrow(r)
            local mark = ""
            r.title:ClearAllPoints()
            if arrow then
                arrow:ClearAllPoints()
                arrow:SetPoint("CENTER", r, "LEFT", indent + markW / 2 - 1, 0)
                turnArrow(arrow, open)
                arrow:Show()
                r.title:SetPoint("LEFT", r, "LEFT", indent + markW, 0)
            else
                mark = open and "- " or "+ "
                r.title:SetPoint("LEFT", r, "LEFT", indent, 0)
            end
            r.title:SetPoint("RIGHT", r, "RIGHT", -10, 0)
            local size = rec.kind == "parent" and 14 or 13
            Skin.font(r.title, size, rec.kind == "parent" and "accent" or "text")
            r.title:SetText(mark .. n.name .. "  |cff8898a8" .. rec.count .. "|r")
            local fresh = n.key == "gfas:sec:repair" and bags.repairFresh or {}
            if #fresh > 0 then
                local total = 0
                for _, e in ipairs(fresh) do
                    total = total + e.repair
                end
                local b = extraButton(r, "repairBtn", 170, function()
                    ns.offerRepairs()
                end)
                b.text:SetText("Repair " .. #fresh .. " for " .. Logic.money(total))
                b:ClearAllPoints()
                b:SetPoint("RIGHT", r, "RIGHT", -10, 0)
                b:Show()
            end
            if r.fold then
                r.fold:Hide()
            end
            if r.slot then
                r.slot:Hide()
            end
            if r.guard then
                r.guard:Hide()
            end
        end
    end

    function bags.onRowClick(row, button)
        local rec = row.rec
        if not rec then
            return
        end
        if linkClick() then
            local link = rec.kind == "log" and rec.link or rec.e and rec.e.link
            if link then
                return linkToChat(link)
            end
        end
        if rec.onClick then
            return rec.onClick(rec, button, row)
        end
        if rec.kind == "log" and rec.mail then
            return ns.inboxClick(rec, button, row)
        end
        if rec.kind == "log" and rec.rule then
            return bags.ruleClick(rec, row)
        end
        if rec.kind == "log" then
            if
                button == "LeftButton"
                and IsModifiedClick
                and IsModifiedClick()
                and rec.link
                and HandleModifiedItemClick
            then
                HandleModifiedItemClick(rec.link)
            end
            return
        end
        if rec.kind ~= "item" then
            local c = state().collapsed
            c[rec.node.key] = not c[rec.node.key] or nil
            bags.update()
            return
        end
        local e = rec.e
        if hasActs and not rec.stack and button == "MiddleButton" then
            return bags.toggleProtect(row)
        end
        local area = row.target and row.target.area or state().area
        if hasActs and area == "gfas:mail" and button == "RightButton" and ns.attachToCurrentMail then
            return ns.attachToCurrentMail(e)
        end
        -- the Activity panel's Auto-Sell list has no action buttons: a click there takes the item off the list
        if
            row.target
            and area == "gfas:autosell"
            and button == "LeftButton"
            and not (IsModifiedClick and IsModifiedClick())
        then
            Logic.setAuto(db(), e.itemID, false)
            bags.update()
            return
        end
        if
            hasActs
            and not rec.stack
            and IsAltKeyDown
            and IsAltKeyDown()
            and not IsControlKeyDown()
            and not IsShiftKeyDown()
        then
            return bags.queueRecommended(row, button)
        end
        if button == "LeftButton" and IsModifiedClick and IsModifiedClick() and e.link and HandleModifiedItemClick then
            HandleModifiedItemClick(e.link)
            return
        end
        if rec.pick and button == "LeftButton" then
            if not InCombatLockdown() then
                C_Container.PickupContainerItem(e.bag, e.slot)
            end
            return
        end
        if rec.pick and button == "RightButton" then
            bags.chosenNext = BagLogic.stackKey(e)
            if bags.skipped then
                bags.skipped[bags.chosenNext] = nil
            end
            bags.update()
            return
        end
        if isGuild and not bags.offline and ns.guildRowClick then
            ns.guildRowClick(row, button)
        end
    end

    -- Middle-click: the whole item, protected or not, as the Protect button does for an item that does not stack
    function bags.toggleProtect(row)
        local e = row.rec and row.rec.e
        if not e then
            return
        end
        local d = db()
        if d.ignore[e.itemID] ~= nil then
            return bags.liftProtection(e, row)
        end
        Logic.setIgnored(d, e.itemID, true)
        bags.update()
    end

    -- Alt+click queues what is recommended, once (left) or every visit (right), without selling or posting it there and then
    function bags.queueRecommended(row, button)
        local e = row.rec and row.rec.e
        if not e then
            return
        end
        local act = ns.recommendation(e)
        if act ~= "auction" and act ~= "vendor" then
            return ns.notice(
                act == "scan" and "Scan the auction house first: there is no recommendation yet."
                    or "Nothing is recommended for this item."
            )
        end
        local d = db()
        local ctx = actionContext(e, row.rec)
        if not BagLogic.actionState(e, act, ctx) then
            return
        end
        if BagLogic.needsConfirm(act, ctx) then
            return bags.onAction(row, act, button)
        end
        d.queueAmt[e.itemID] = nil
        Logic.cycleQueue(d, e.itemID, act, button, e)
        bags.update()
    end

    function bags.onAction(row, act, button, from)
        local rec = row.rec
        local e = rec and rec.e
        if not e then
            return
        end
        local d = db()
        if act == "protect" and not rec.stack and (stackable(e) or button == "RightButton") then
            return bags.openProtect(row, from)
        end
        if act == "protect" then
            if d.ignore[e.itemID] ~= nil then
                return bags.liftProtection(e, from or row)
            end
            Logic.setIgnored(d, e.itemID, true)
            bags.update()
            return
        end
        local ctx = actionContext(e, rec)
        if not BagLogic.actionState(e, act, ctx) then
            return
        end
        if
            act == "mail"
            and not rec.stack
            and Logic.queueOf(d, e.itemID) ~= "mail"
            and #Logic.mailRecipients(d, e.itemID) == 0
            and not BagLogic.needsConfirm(act, ctx)
        then
            local guess = ns.mailGuess and ns.mailGuess(e)
            if not guess then
                return ns.openMailPick(e, from or row, button == "RightButton", mailFree(e))
            end
            Logic.addMailRecipient(d, e.itemID, guess, nil, false, true)
            -- a guess is not the gamer's pick, so it never becomes every visit; only the picker can make it so
            Logic.setQueue(d, e.itemID, "mail", false)
            bags.update()
            return
        end
        if BagLogic.needsConfirm(act, ctx) then
            return ns.confirmProtected(e, act, ctx, function(remove)
                if remove then
                    Logic.setKeep(d, e.itemID, 0)
                    Logic.setIgnored(d, e.itemID, false)
                else
                    Logic.setOverride(d, e.itemID, act)
                end
                -- a pass through protection is for one go, so it queues once whichever button asked
                bags.onAction(row, act, remove and button or "LeftButton", from)
            end)
        end
        if button == "LeftButton" then
            local where = ns.where()
            if act == "vendor" and where == "vendor" then
                return ns.sellItem(e)
            end
            if act == "bank" and where == "bank" then
                return ns.bankItem(e)
            end
        end
        if rec.stack then
            Logic.toggleStack(d, e.itemID, rec.parent.stacks, rec.index, act, rec.parent)
            bags.update()
            return
        end
        -- the item's row queues all of it, so any part queued by amount gives way
        d.queueAmt[e.itemID] = nil
        Logic.cycleQueue(d, e.itemID, act, button, e)
        bags.update()
    end

    -- A right-click on a protected item at the auction house posts it next, as on any other item, once the gamer has
    -- said yes to the pass through protection; the pass lasts until it posts or leaves the queue.
    function bags.postProtected(row)
        local rec = row.rec
        local e = rec and rec.e
        if not e then
            return
        end
        local d = db()
        local function postNext()
            if Logic.queueOf(d, e.itemID) ~= "auction" then
                Logic.setQueue(d, e.itemID, "auction")
            end
            bags.chosenNext = BagLogic.stackKey(e)
            if bags.skipped then
                bags.skipped[bags.chosenNext] = nil
            end
            bags.update()
        end
        local ctx = actionContext(e, rec)
        local asks = ctx.override ~= "auction" and (ctx.protected or (ctx.partProtect or 0) >= (ctx.held or 1))
        if not asks then
            return postNext()
        end
        ns.confirmProtected(e, "auction", ctx, function(remove)
            if remove then
                Logic.setKeep(d, e.itemID, 0)
                Logic.setIgnored(d, e.itemID, false)
            else
                Logic.setOverride(d, e.itemID, "auction")
            end
            postNext()
        end)
    end

    function bags.scroll(step)
        if bags.protectBox then
            bags.protectBox:Hide()
        end
        bags.offset = math.max(0, math.min((bags.offset or 0) + step, math.max(0, #(bags.data or {}) - 1)))
        bags.drawList()
    end

    local function paintFold(f, open)
        if f.arrow then
            turnArrow(f.arrow, open)
        else
            f.text:SetText(open and "-" or "+")
        end
    end

    local RESET_KEY = "gfas:reset"
    local RESET_ICON = "Interface\\Buttons\\UI-RefreshButton"

    local function filingDrag()
        local kind = GetCursorInfo()
        return kind == "item"
    end

    -- An item dropped on a Songbook category is filed there; it goes back to its bag slot, since only its category changes.
    function bags.fileDropped(b)
        local key = b.key
        -- dropping an item on Protected or Auto-Sell puts it on that list, carried or not
        if hasActs and (key == "gfas:protected" or key == "gfas:autosell") then
            local kind, itemID, link = GetCursorInfo()
            if kind ~= "item" or not itemID then
                return false
            end
            ClearCursor()
            local d = db()
            if key == "gfas:protected" then
                Logic.setIgnored(d, itemID, true)
                ns.notice(("Protected %s."):format(link or "the item"))
            else
                Logic.setAuto(d, itemID, true)
                ns.notice(("%s is on the Auto-Sell List."):format(link or "The item"))
            end
            bags.update()
            return true
        end
        if key == RESET_KEY and not filingDrag() then
            return true
        end
        if
            hasActs == false
            or b.isArea
            or b.isHeading
            or type(key) ~= "string"
            or (key:find("^gfas:") and key ~= RESET_KEY)
        then
            return false
        end
        local kind, itemID, link = GetCursorInfo()
        if kind ~= "item" or not itemID then
            return false
        end
        local api = _G.Songbook and _G.Songbook.API
        if not (api and api.SetItemCategory) then
            return false
        end
        ClearCursor()
        local item = link or "the item"
        -- Songbook files nothing into its catch-all, so a drop there, or on Reset Category, hands it back to Songbook's rules
        if (key == RESET_KEY or key == "miscellaneous") and api.RemoveItemCategory then
            api.RemoveItemCategory(itemID)
            ns.notice(("%s is filed automatically again."):format(item))
        elseif api.SetItemCategory(itemID, key) then
            ns.notice(("Moved %s to %s."):format(item, b.name or key))
        else
            ns.alert(("Going for a Song: Songbook could not file %s in %s."):format(item, b.name or key))
        end
        return true
    end

    local function sideButton(i)
        local b = CreateFrame("Button", nil, bags.side)
        b:SetHeight(SIDE_ROW_H)
        b:EnableMouseWheel(true)
        b.on = Skin.tex(b, "BACKGROUND", "hover")
        b.on:SetAllPoints()
        b.bar = b:CreateTexture(nil, "ARTWORK")
        b.bar:SetColorTexture(1, 0.82, 0, 1)
        b.bar:SetPoint("TOPLEFT")
        b.bar:SetPoint("BOTTOMLEFT")
        b.bar:SetWidth(2)
        b.hl = b:CreateTexture(nil, "HIGHLIGHT")
        b.hl:SetAllPoints()
        b.hl:SetColorTexture(1, 1, 1, 0.06)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(24, 24)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.label = Skin.fs(b, 14, "text", "LEFT")
        b.label:SetWordWrap(false)
        b.count = Skin.fs(b, 13, "dim", "RIGHT")
        b.rule = Skin.tex(b, "BORDER", "border")
        b.rule:SetHeight(1)
        b.rule:SetPoint("BOTTOMLEFT", 8, 0)
        b.rule:SetPoint("BOTTOMRIGHT", -8, 0)
        b.rule:Hide()
        b.fold = CreateFrame("Button", nil, b)
        b.fold:SetSize(16, SIDE_ROW_H)
        b.fold:SetPoint("RIGHT", b, "RIGHT", -4, 0)
        chevron(b.fold, 10, function()
            GameTooltip:SetText(state().sideFold[b.key] and "Show its sub-categories" or "Hide its sub-categories")
        end)
        b.fold:SetScript("OnClick", function()
            local folds = state().sideFold
            folds[b.key] = not folds[b.key] or nil
            bags.drawSide()
        end)
        b.fold:SetScript("OnMouseWheel", function(_, delta)
            bags.scrollSide(-delta)
        end)
        b:SetScript("OnReceiveDrag", function(self)
            bags.fileDropped(self)
        end)
        b:SetScript("OnClick", function(self)
            if self.isHeading then
                return
            end
            if bags.fileDropped(self) then
                return
            end
            local s = state()
            if self.isArea then
                -- All Items again is the way back to every category
                if (s.area == self.key and not self.key) or not db().opts.keepFilter then
                    s.selected = nil
                end
                s.area = self.key
            else
                s.selected = s.selected ~= self.key and self.key or nil
            end
            bags.offset = 0
            bags.update()
        end)
        b:SetScript("OnEnter", function(self)
            if not bags.isRail() then
                return
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.name or "")
            GameTooltip:AddLine((self.total or 0) .. ((self.total or 0) == 1 and " item" or " items"), 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        b:SetScript("OnMouseWheel", function(_, delta)
            bags.scrollSide(-delta)
        end)
        return b
    end

    function bags.isRail()
        return state().rail and true or false
    end

    function bags.scrollSide(step)
        bags.sideOffset = math.max(0, (bags.sideOffset or 0) + step)
        bags.drawSide()
    end

    function bags.drawSide()
        local side = bags.side
        local rail = bags.isRail()
        side:SetWidth(rail and RAIL_W or SIDE_W)
        local chev = bags.chevronButton
        chev:ClearAllPoints()
        if chev.arrow then
            chev.arrow:SetRotation(rail and math.pi or 0)
            if rail then
                chev:SetPoint("TOP", side, "TOP", 0, -10)
            else
                chev:SetPoint("TOPRIGHT", side, "TOPRIGHT", -8, -8)
            end
        else
            bags.chevron:SetText(rail and ">" or "<")
            chev:SetPoint("TOPRIGHT", side, "TOPRIGHT", -8, -4)
        end
        bags.sideTitle:SetShown(not rail)
        local picker = hasActs and not rail
        -- with the View pick list, its four views leave the rows; the rail keeps them as icons
        function sideArea(key)
            if not hasActs then
                return true
            end
            return not picker and VIEW_LIST[key or false] or false
        end
        local items = {}
        if sideArea(nil) then
            items[1] = {
                key = nil,
                name = "All Items",
                icon = "Interface\\Icons\\INV_Misc_Bag_10",
                total = bags.counts and bags.counts.all or 0,
                depth = 0,
                isArea = true,
            }
        end
        -- while an item is held every category shows, empty ones too, so any of them can take the drop
        local dragging = hasActs and filingDrag()
        local hideEmpty = db().opts.bagsHideEmpty and not dragging
        local s0 = state()
        s0.sideFold = s0.sideFold or {}
        local folds = s0.sideFold
        local function add(n, depth)
            local counts = n.pinned and bags.counts or bags.catCounts or bags.counts
            local total = counts and counts[n.key] or 0
            if hideEmpty and total == 0 and not n.pinned then
                return
            end
            local kids = 0
            for _, c in ipairs(n.children) do
                if not (hideEmpty and (counts and counts[c.key] or 0) == 0) then
                    kids = kids + 1
                end
            end
            if n.pinned and not sideArea(n.key) then
                return
            end
            items[#items + 1] = {
                key = n.key,
                name = n.name,
                icon = n.icon,
                depth = depth,
                total = n.noCount and "" or total,
                kids = kids > 0,
                folded = folds[n.key],
                isArea = n.pinned,
            }
            if kids > 0 and folds[n.key] then
                return
            end
            for _, c in ipairs(n.children) do
                add(c, depth + 1)
            end
        end
        local ruled = false
        for _, n in ipairs(bags.tree or {}) do
            if not n.pinned and not ruled then
                if items[#items] then
                    items[#items].rule = true
                end
                if not rail then
                    items[#items + 1] = { heading = "Categories", depth = 0, name = "Categories", total = "" }
                end
                if dragging then
                    items[#items + 1] =
                        { key = RESET_KEY, name = "Reset Category", icon = RESET_ICON, depth = 0, total = "" }
                end
                ruled = true
            end
            add(n, 0)
        end
        local lead = picker and SIDE_ROW_H or 0
        bags.paintViewPick(picker)
        local fit = math.floor((side:GetHeight() - 30 - lead) / SIDE_ROW_H)
        bags.sideOffset = math.max(0, math.min(bags.sideOffset or 0, #items - fit))
        bags.sideCount = #items
        bags.sideButtons = bags.sideButtons or {}
        local selected, area = state().selected, state().area
        for i = 1, math.max(fit, #bags.sideButtons) do
            local b = bags.sideButtons[i]
            local it = items[i + bags.sideOffset]
            if i <= fit and it then
                b = b or sideButton(i)
                bags.sideButtons[i] = b
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", side, "TOPLEFT", 0, -28 - lead - (i - 1) * SIDE_ROW_H)
                b:SetPoint("TOPRIGHT", side, "TOPRIGHT", 0, -28 - lead - (i - 1) * SIDE_ROW_H)
                b.key, b.name, b.total, b.isArea, b.isHeading =
                    it.key, it.name, it.total, it.isArea or false, it.heading and true or false
                local on
                if it.heading then
                    on = false
                elseif it.isArea then
                    on = it.key == area
                else
                    on = it.key == selected
                end
                b.on:SetShown(on)
                b.bar:SetShown(on)
                b.icon:SetTexture(it.icon or 134400)
                -- only Interface\Icons art has the rim the crop trims; a full path such as the quest "!" does not
                local framed = type(it.icon) ~= "string" or it.icon:find("Icons", 1, true)
                if framed then
                    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                else
                    b.icon:SetTexCoord(0, 1, 0, 1)
                end
                b.icon:SetShown((rail or it.icon ~= nil) and not it.heading)
                b.icon:ClearAllPoints()
                b.icon:SetPoint("LEFT", b, "LEFT", rail and 11 or (10 + it.depth * 16), 0)
                b.label:SetShown(not rail)
                b.count:SetShown(not rail)
                b.label:ClearAllPoints()
                if it.icon then
                    b.label:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
                else
                    b.label:SetPoint("LEFT", b, "LEFT", 10 + it.depth * 16, 0)
                end
                b.label:SetPoint("RIGHT", b, "RIGHT", -34, 0)
                b.label:SetText(it.name)
                Skin.font(b.label, it.heading and 12 or 14, it.heading and "dim" or "text")
                b.hl:SetAlpha(it.heading and 0 or 1)
                b.count:ClearAllPoints()
                -- every count keeps clear of the fold arrow's column, so they all line up
                b.count:SetPoint("RIGHT", b, "RIGHT", -22, 0)
                b.count:SetText(it.total)
                b.fold:SetShown(it.kids and not rail or false)
                if it.kids then
                    paintFold(b.fold, not it.folded)
                end
                b.rule:SetShown(it.rule and not rail or false)
                if it.heading and picker then
                    bags.paintFoldAll(b)
                end
                b:Show()
            elseif b then
                b:Hide()
            end
        end
        bags.sideUp:SetShown(bags.sideOffset > 0)
        bags.sideDown:SetShown(bags.sideOffset + fit < #items)
        if
            bags.foldAll
            and not (picker and bags.foldAll.row and bags.foldAll.row:IsShown() and bags.foldAll.row.isHeading)
        then
            bags.foldAll:Hide()
        end
    end

    local VIEW_CHOICES = {
        { "all", "All Items" },
        { "gfas:recent", "Recent Items" },
        { "gfas:protected", "Protected" },
        { "gfas:cheapest", "Cheapest" },
        { "gfas:auction", "Auction" },
    }
    function bags.paintViewPick(on)
        if not on then
            if bags.viewPick then
                bags.viewPick:Hide()
            end
            return
        end
        if not bags.viewPick then
            bags.viewPick = Skin.dropdown(bags.side, SIDE_W - 16, VIEW_CHOICES, function(v)
                local s = state()
                s.area = v ~= "all" and v or nil
                if not db().opts.keepFilter then
                    s.selected = nil
                end
                bags.offset = 0
                bags.update()
            end)
            bags.viewPick:SetPoint("TOPLEFT", bags.side, "TOPLEFT", 8, -28 - 4)
            local vp = bags.viewPick
            -- the same arrow as the column's and the folds', not the list's own letter
            vp.arrow:Hide()
            vp.chev = Skin.arrow(vp, 12)
            vp.chev.region:SetPoint("RIGHT", vp, "RIGHT", -6, 0)
            vp.menu:HookScript("OnShow", function()
                vp.chev.Point("up")
            end)
            vp.menu:HookScript("OnHide", function()
                vp.chev.Point("down")
            end)
        end
        local area = state().area
        bags.viewPick:SetValue(area or "all")
        local name
        for _, c in ipairs(VIEW_CHOICES) do
            if c[1] == (area or "all") then
                name = c[2]
            end
        end
        -- a place's own area shows by name, though the pick list does not offer it
        if not name then
            for _, n in ipairs(bags.tree or {}) do
                if n.key == area then
                    name = n.name
                end
            end
        end
        bags.viewPick.text:SetText(name or "All Items")
        bags.viewPick.chev.Point(bags.viewPick.menu:IsShown() and "up" or "down")
        bags.viewPick:Show()
    end

    -- one toggle for every category with sub-categories: Collapse all while any is open, else Expand all
    local function parents()
        local out = {}
        local function walk(list)
            for _, n in ipairs(list or {}) do
                if not n.pinned and n.children and #n.children > 0 then
                    out[#out + 1] = n.key
                    walk(n.children)
                end
            end
        end
        walk(bags.tree)
        return out
    end
    function bags.paintFoldAll(row)
        if not bags.foldAll then
            local b = CreateFrame("Button", nil, bags.side)
            b:SetSize(20, 20)
            b.chev = Skin.arrow(b, 12)
            b.chev.region:SetPoint("CENTER")
            b:SetScript("OnEnter", function(self)
                self.chev.Lit(true)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(self.chev.dir == "down" and "Fold all categories" or "Unfold all categories")
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function(self)
                self.chev.Lit(false)
                GameTooltip:Hide()
            end)
            b:SetScript("OnClick", function()
                local folds = state().sideFold
                local anyOpen = false
                for _, key in ipairs(parents()) do
                    if not folds[key] then
                        anyOpen = true
                    end
                end
                for _, key in ipairs(parents()) do
                    folds[key] = anyOpen or nil
                end
                bags.drawSide()
            end)
            bags.foldAll = b
        end
        local b = bags.foldAll
        local folds = state().sideFold
        local anyOpen = false
        for _, key in ipairs(parents()) do
            if not folds[key] then
                anyOpen = true
            end
        end
        b.chev.Point(anyOpen and "down" or "right")
        b:ClearAllPoints()
        b:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        b:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
        b.row = row
        b:Show()
    end

    local HISTORY_HEAD = { name = "Item", count = "Count", vendor = "How", ah = "When", profit = "Gold", actions = "" }

    -- the guild bank's logs share History's columns
    local LOG_VIEWS = { ["gfas:history"] = true, ["gfas:guildlog"] = true, ["gfas:moneylog"] = true }
    local function inHistory()
        return LOG_VIEWS[state().area] or false
    end

    local function historyGroupOf(mode)
        if mode == "category" then
            return function(rec)
                local key, name = ns.categoryOf(rec.link or rec.itemID)
                return key or "other", name or "Other"
            end
        end
        local today, yesterday = date("%Y-%m-%d", time()), date("%Y-%m-%d", time() - 86400)
        return function(rec)
            local key = date("%Y-%m-%d", rec.t or 0)
            return key, key == today and "Today" or key == yesterday and "Yesterday" or date("%A %d %B", rec.t or 0)
        end
    end

    -- Right-click a column header: show or hide the value columns, or put every column back as it started
    local HIDEABLE = {
        { "tags", "Tags" },
        { "ilvl", "iLvl" },
        { "req", "Required level" },
        { "count", "#" },
        { "vendor", "Vendor" },
        { "ah", "Auction" },
        { "profit", "Profit" },
    }
    if hasActs then
        HIDEABLE[#HIDEABLE + 1] = { "actions", "Actions" }
    end
    function bags.columnMenu(anchor)
        local m = bags.colMenu
        if not m then
            m = CreateFrame("Frame", nil, bags.frame)
            m:SetFrameStrata("DIALOG")
            m:SetSize(150, #HIDEABLE * 22 + 44)
            m:EnableMouse(true)
            local bg = Skin.tex(m, "BACKGROUND", "bg")
            bg:SetAllPoints()
            Skin.border(m)
            m.checks = {}
            for i, h in ipairs(HIDEABLE) do
                local c = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
                c:SetSize(22, 22)
                c:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 22)
                Skin.widget("check", c)
                local l = Skin.fs(m, 12, "text", "LEFT")
                l:SetPoint("LEFT", c, "RIGHT", 4, 0)
                l:SetText(h[2])
                c:SetScript("OnClick", function(self)
                    local s = state()
                    s.hiddenCols = s.hiddenCols or {}
                    s.hiddenCols[h[1]] = not self:GetChecked()
                    if s.sortKey == h[1] and s.hiddenCols[h[1]] then
                        s.sortKey, s.descending = nil, nil
                    end
                    bags.update()
                end)
                m.checks[i] = c
            end
            m.reset = Skin.button(m, "Reset Columns", 138, 20, 11)
            m.reset:SetPoint("BOTTOMLEFT", 6, 8)
            m.reset:SetScript("OnClick", function()
                local s = state()
                s.hiddenCols, s.colWidths = nil, nil
                m:Hide()
                bags.update()
            end)
            m:SetScript("OnShow", function(self)
                local s = state()
                for i, h in ipairs(HIDEABLE) do
                    self.checks[i]:SetChecked(not colHidden(h[1]))
                end
            end)
            m:Hide()
            bags.colMenu = m
        end
        if inHistory() then
            return
        end
        m:ClearAllPoints()
        m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
        if m:IsShown() then
            m:Hide()
        else
            m:Show()
        end
    end

    local HIST_GROUPS = { { "day", "Group: Day" }, { "category", "Group: Category" }, { "none", "Group: None" } }

    -- Vendored history is this addon's own; auction and mail history belong to their libraries and stay
    local function itemInfo(item)
        local name, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(item)
        return name, icon, quality
    end

    -- the new design's History, from the events where they are stored; place narrows it to one Activity view
    function bags.eventHistory(place, query)
        local s = state()
        local rows = BagLogic.eventRows(ns.historyEvents(), itemInfo, place, query, Logic.matches)
        BagLogic.sortHistory(rows, s.histSort, s.histDesc)
        return BagLogic.historyGroups(rows, s.histGroup or "day", s.collapsed, historyGroupOf(s.histGroup or "day"))
    end

    function bags.clearHistory()
        local d = db()
        for i = #d.sold, 1, -1 do
            d.sold[i] = nil
        end
        d.bought = {}
    end

    -- Group and Clear sit over the Actions header, which History leaves empty
    local function historyTools(head)
        local t = CreateFrame("Frame", nil, head)
        t:SetAllPoints()
        t.group = Skin.dropdown(t, 100, HIST_GROUPS, function(v)
            state().histGroup = v
            bags.offset = 0
            bags.update()
        end)
        t.group:SetHeight(18)
        t.group:SetPoint("LEFT", 4, 0)
        t.clear = Skin.button(t, "Clear history", 96, 18, 11)
        t.clear:SetPoint("LEFT", t.group, "RIGHT", 4, 0)
        local armedAt
        t.clear:SetScript("OnClick", function(self)
            if armedAt and GetTime() - armedAt < 3 then
                armedAt = nil
                self.text:SetText("Clear history")
                bags.clearHistory()
                bags.update()
            else
                local mine = GetTime()
                armedAt = mine
                self.text:SetText("Click again")
                C_Timer.After(3, function()
                    if armedAt == mine then
                        armedAt = nil
                        self.text:SetText("Clear history")
                    end
                end)
            end
        end)
        t.clear:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText("Clear history")
            GameTooltip:AddLine(
                "Clears what you sold to vendors on this character. Auctioned and Mailed history stay: their libraries keep them.",
                1,
                1,
                1,
                true
            )
            GameTooltip:Show()
        end)
        t.clear:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        function t.paint()
            local on = state().area == "gfas:history"
            t:SetShown(on)
            if on then
                t.group:SetValue(state().histGroup or "day")
            end
        end
        t:Hide()
        return t
    end

    local function paintHeader()
        local s = state()
        local hist = inHistory()
        for _, h in ipairs(bags.headButtons) do
            local on, desc
            if hist then
                on = (s.histSort or "ah") == h.key
                desc = s.histSort == nil or s.histDesc
            else
                on, desc = s.sortKey == h.key, s.descending
            end
            local arrow = on and (desc and " v" or " ^") or ""
            h.label:SetText((hist and HISTORY_HEAD[h.key] or h.text) .. arrow)
            Skin.font(h.label, 12, on and "text" or "dim")
            h:SetEnabled(not (hist and h.key == "actions"))
        end
        if bags.histTools then
            bags.histTools.paint()
        end
        if bags.layoutHead then
            bags.layoutHead()
        end
    end

    local function drawRows(list, rows, data, offset)
        local width, height = list:GetWidth(), list:GetHeight()
        if drawTarget then
            squeeze = 1
        else
            bags.fitColumns(width, inHistory())
        end
        offset = math.max(0, math.min(offset or 0, math.max(0, #data - 1)))
        local y, used = 0, 0
        for i = 1 + offset, #data do
            local rec = data[i]
            local h = (rec.kind == "item" or rec.kind == "log") and ITEM_H or GROUP_H
            if y + h > height then
                break
            end
            used = used + 1
            local r = rows[used] or makeRow(used)
            rows[used] = r
            layoutRow(r, y, h, width)
            fillRow(r, rec, width)
            r:Show()
            y = y + h
        end
        for i = used + 1, #rows do
            rows[i]:Hide()
        end
        return offset
    end

    -- t: a list of the Activity panel ({ list, area, cols, data, scroll, empty }), drawn with Inventory's rows
    function bags.drawInto(t)
        drawTarget = t
        t.rows = t.rows or {}
        local ok, err = pcall(function()
            t.offset = drawRows(t.list, t.rows, t.data or {}, t.offset)
            if t.head then
                -- the titles sit where fillRow puts each column's cells, counted from the right
                t.heads = t.heads or {}
                local x = t.list:GetWidth()
                for c = #COLS, 1, -1 do
                    local col = COLS[c]
                    local w = colShown(col)
                    x = x - w
                    local fs = t.heads[c] or Skin.fs(t.head, 12, "dim", "RIGHT")
                    t.heads[c] = fs
                    fs:ClearAllPoints()
                    fs:SetPoint("LEFT", t.head, "LEFT", x, 0)
                    fs:SetWidth(math.max(1, w - 8))
                    fs:SetText(w > 0 and (t.labels and t.labels[col[1]] or col[2]) or "")
                end
            end
        end)
        drawTarget = nil
        if not ok then
            error(err, 0)
        end
        if t.empty then
            t.empty:SetShown(#(t.data or {}) == 0)
            if t.emptyText then
                t.empty:SetText(t.emptyText())
            end
        end
    end

    function bags.unqueue(rec, area)
        local e = rec and rec.e
        if not e then
            return
        end
        local d = db()
        d.queueAmt[e.itemID] = nil
        if area == "gfas:vendor" and d.auto[e.itemID] then
            Logic.setAuto(d, e.itemID, false)
        end
        Logic.setQueue(d, e.itemID, nil)
        bags.update()
    end

    function bags.addTarget(t)
        bags.targets = bags.targets or {}
        bags.targets[#bags.targets + 1] = t
    end

    function bags.drawList()
        local data = bags.data or {}
        bags.rows = bags.rows or {}
        bags.offset = drawRows(bags.list, bags.rows, data, bags.offset)
        bags.empty:SetShown(#data == 0)
        for _, t in ipairs(bags.targets or {}) do
            if t.data and t.list:IsVisible() then
                bags.drawInto(t)
            end
        end
    end

    local function netAH(ahUnit)
        return Logic.netAH(ahUnit, db().opts)
    end

    -- Skip leaves the item queued and moves posting on to the next one.
    function bags.skipNext()
        local e = bags.postNextE
        if not e then
            return
        end
        bags.skipped = bags.skipped or {}
        bags.skipped[BagLogic.stackKey(e)] = true
        bags.chosenNext = nil
        bags.update()
    end

    local function currencyLabel(icon, quantity)
        return "|T" .. icon .. ":14:14:0:0|t " .. (BreakUpLargeNumbers and BreakUpLargeNumbers(quantity) or quantity)
    end

    -- EllesmereUI keeps its own list of footer currencies per character, apart from the game's backpack tracking;
    -- showing that list keeps the two windows alike until the customization panel picks them.
    local function euiCurrencies()
        local eui = _G.EllesmereUI
        local order = eui and eui.CharData and eui.CharData("bagCurrency")
        if not (order and next(order) and C_CurrencyInfo.GetCurrencyInfo) then
            return nil
        end
        local ids = {}
        for id in pairs(order) do
            ids[#ids + 1] = id
        end
        table.sort(ids, function(a, b)
            return order[a] < order[b]
        end)
        local parts = {}
        for _, id in ipairs(ids) do
            local info = C_CurrencyInfo.GetCurrencyInfo(id)
            if info then
                parts[#parts + 1] = currencyLabel(info.iconFileID, info.quantity)
            end
        end
        return parts
    end

    local function currencyText()
        if not C_CurrencyInfo then
            return ""
        end
        local parts = euiCurrencies()
        if not parts then
            parts = {}
            for i = 1, 10 do
                local info = C_CurrencyInfo.GetBackpackCurrencyInfo and C_CurrencyInfo.GetBackpackCurrencyInfo(i)
                if not info then
                    break
                end
                parts[#parts + 1] = currencyLabel(info.iconFileID, info.quantity)
            end
        end
        return table.concat(parts, "   ")
    end

    function bags.drawFoot()
        local money = GetMoney and GetMoney() or 0
        if bags.viewing then
            money = ns.characterMoney(bags.viewing, kind)
        end
        -- the bank's gold is the character's, already in the bag window's footer
        if money and not isBank then
            bags.money:SetText(GetCoinTextureString and GetCoinTextureString(money) or Logic.money(money))
        else
            bags.money:SetText("")
        end
        if bags.visit then
            bags.visit:SetText(bags.offline and ns.visitText(bags.viewing, kind) or "")
        end
        if isGuild and ns.drawGuildFoot then
            ns.drawGuildFoot(bags)
        end
        if not hasActs then
            return
        end
        bags.currency:SetText(currencyText())
        local fc = bags.footCounts
        local right = bags.money
        for i = #bags.footBtns, 1, -1 do
            local b = bags.footBtns[i]
            local c = fc and (b.key == "protect" and { queued = fc.protected, rec = 0 } or fc[b.key])
            local shown = c and (c.queued > 0 or c.rec > 0) or bags.footFilter == b.key
            b:SetShown(shown and true or false)
            if shown then
                c = c or { queued = 0, rec = 0 }
                b.text:SetText(c.queued .. (c.rec > 0 and ("|cff8898a8 (" .. c.rec .. ")|r") or ""))
                Skin.font(b.text, 12, bags.footFilter == b.key and "accent" or "text")
                b.on:SetShown(bags.footFilter == b.key)
                b:SetWidth(22 + b.text:GetStringWidth() + 6)
                b:ClearAllPoints()
                b:SetPoint("RIGHT", right, "LEFT", -10, 0)
                right = b
            end
        end
    end

    local function footTip(self)
        local fc = bags.footCounts
        GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
        GameTooltip:AddLine(self.label)
        if self.key == "protect" then
            GameTooltip:AddLine(fc.protected .. " protected", 1, 1, 1)
        else
            local c = fc[self.key]
            GameTooltip:AddLine(c.queued .. " queued", 1, 1, 1)
            if c.rec > 0 then
                GameTooltip:AddLine(c.rec .. " recommended", 1, 1, 1)
            end
        end
        GameTooltip:AddLine(
            bags.footFilter == self.key and "Click to show everything" or "Click to show only these",
            0.53,
            0.6,
            0.66
        )
        GameTooltip:Show()
    end

    local TIP_ROWS = {
        { "vendor", "Vendor" },
        { "auction", "Auction" },
        { "gain", "Gain", true },
        { "now", "Current Gold" },
        { "total", "Projected Gold", true },
    }

    local function moneyTip(owner)
        local tip = bags.moneyTip
        if not tip then
            tip = CreateFrame("Frame", nil, owner)
            tip:SetFrameStrata("TOOLTIP")
            tip:SetSize(400, 40)
            tip.bg = Skin.tex(tip, "BACKGROUND", "bg")
            tip.bg:SetAllPoints()
            Skin.border(tip)
            tip.title = Skin.fs(tip, 13, "accent", "LEFT")
            tip.title:SetPoint("TOPLEFT", 10, -8)
            tip.title:SetText("What is waiting")
            tip.colQ = Skin.fs(tip, 11, "dim", "RIGHT")
            tip.colR = Skin.fs(tip, 11, "dim", "RIGHT")
            tip.colQ:SetText("Queued")
            tip.colR:SetText("Recommended")
            tip.colQ:SetPoint("TOPRIGHT", tip, "TOPRIGHT", -150, -28)
            tip.colR:SetPoint("TOPRIGHT", tip, "TOPRIGHT", -10, -28)
            tip.rows = {}
            local y = -28
            for _, def in ipairs(TIP_ROWS) do
                y = y - 17
                if def[3] then
                    -- a total sits under a rule, as in the mockup
                    y = y - 6
                    local rule = Skin.tex(tip, "BORDER", "border")
                    rule:SetHeight(1)
                    rule:SetPoint("TOPLEFT", tip, "TOPLEFT", 10, y + 4)
                    rule:SetPoint("TOPRIGHT", tip, "TOPRIGHT", -10, y + 4)
                end
                local r = {
                    label = Skin.fs(tip, 12, "text", "LEFT"),
                    q = Skin.fs(tip, 12, "text", "RIGHT"),
                    rec = Skin.fs(tip, 12, "text", "RIGHT"),
                }
                r.label:SetPoint("TOPLEFT", tip, "TOPLEFT", 10, y)
                r.label:SetText(def[3] and ("|cffffffff" .. def[2] .. "|r") or def[2])
                r.q:SetPoint("TOPRIGHT", tip, "TOPRIGHT", -150, y)
                r.rec:SetPoint("TOPRIGHT", tip, "TOPRIGHT", -10, y)
                tip.rows[def[1]] = r
            end
            tip.bottom = -y + 17 + 6
            tip.note = Skin.fs(tip, 11, "dim", "LEFT")
            tip.note:SetPoint("TOPLEFT", tip, "TOPLEFT", 10, -tip.bottom)
            tip.note:SetWidth(380)
            tip.note:SetText(
                "Queued is what happens at your next visits. Recommended is what following every recommendation would bring, whatever is queued. Mail and Bank have no value, so they are not listed."
            )
            tip.session = Skin.fs(tip, 12, "text", "LEFT")
            tip.session:SetPoint("TOPLEFT", tip.note, "BOTTOMLEFT", 0, -8)
            tip.session:SetWidth(380)
            bags.moneyTip = tip
        end
        local fc = bags.footCounts
        local money = GetMoney and GetMoney() or 0
        local coin = function(n)
            return GetCoinTextureString and GetCoinTextureString(n) or Logic.money(n)
        end
        local q, r = fc.value.queued, fc.value.rec
        local gq, gr = q.vendor + q.auction, r.vendor + r.auction
        local cells = {
            vendor = { coin(q.vendor), coin(r.vendor) },
            auction = { coin(q.auction), coin(r.auction) },
            gain = { coin(gq), coin(gr) },
            now = { coin(money), "" },
            total = { coin(money + gq), coin(money + gr) },
        }
        for key, row in pairs(tip.rows) do
            row.q:SetText(cells[key][1])
            row.rec:SetText(cells[key][2])
        end
        local d = db()
        local t = BagLogic.sessionTotals(
            BagLogic.history(d.sold, ns.mailHistory(), ns.auctionLog(), ns.me, d.known),
            ns.sessionStart or 0
        )
        local function part(label, x, withGold)
            return label
                .. " "
                .. x.items
                .. (x.items == 1 and " item" or " items")
                .. (withGold and x.gold > 0 and (" " .. coin(x.gold)) or "")
        end
        tip.session:SetText(
            "|cffffd100This session:|r "
                .. part("Sold", t.sold, true)
                .. ", "
                .. part("Auctioned", t.auctioned, true)
                .. ", "
                .. part("Mailed", t.mailed)
        )
        bags.sessionTotals = t
        tip:SetHeight(tip.bottom + tip.note:GetStringHeight() + 18 + tip.session:GetStringHeight() + 10)
        tip:ClearAllPoints()
        tip:SetPoint("BOTTOMRIGHT", owner, "TOPRIGHT", 0, 6)
        tip:Show()
    end

    -- Counted straight from the bags, not through readSlot, so items whose info has not loaded yet still count
    -- and do not turn up later as gains.
    function bags.trackRecent()
        local held = {}
        local first, last = ns.bagRange()
        for bag = first, last do
            for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if info and info.itemID then
                    held[#held + 1] = { itemID = info.itemID, count = info.stackCount }
                end
            end
        end
        local s = state()
        s.recent = s.recent or {}
        bags.lastCounts = BagLogic.trackRecent(s.recent, bags.lastCounts, held)
    end

    local function pinnedViews(entries)
        local d = db()
        local protected = {}
        for _, e in ipairs(entries) do
            if d.ignore[e.itemID] ~= nil or d.keep[e.itemID] then
                protected[e.itemID] = true
            end
        end
        local protectedView = { key = "gfas:protected", name = "Protected", icon = ns.PROTECT_ICON, items = protected }
        local autoSold = {}
        for _, e in ipairs(entries) do
            if d.auto[e.itemID] then
                autoSold[e.itemID] = true
            end
        end
        if isBank then
            return { protectedView }
        end
        if isGuild then
            return ns.guildViews and ns.guildViews() or {}
        end
        local views = {
            {
                key = "gfas:recent",
                name = "Recent Items",
                icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
                items = BagLogic.idSet(state().recent or {}),
            },
            protectedView,
        }
        views[#views + 1] = {
            key = "gfas:cheapest",
            name = "Cheapest",
            icon = "Interface\\Icons\\INV_Misc_Coin_02",
            items = {},
            noCount = true,
        }
        for _, v in ipairs({
            { key = "gfas:autosell", name = "Auto-Sell", icon = 133784, items = autoSold },
            {
                key = "gfas:history",
                name = "History",
                icon = "Interface\\Icons\\INV_Scroll_03",
                items = {},
                noCount = true,
            },
        }) do
            views[#views + 1] = v
        end
        -- both stay in the sidebar away from the auction house and the vendor, so the recommendations can be read anywhere;
        -- fully protected items are listed too, dimmed and behind the confirm, so one just bought back does not vanish
        if not bags.offline then
            local sellable = {}
            for _, e in ipairs(entries) do
                if not e.bound then
                    sellable[e.itemID] = true
                end
            end
            views[#views + 1] = { key = "gfas:auction", name = "Auction", icon = 463874, items = sellable }
        end
        if not bags.offline then
            local sellable = {}
            for _, e in ipairs(entries) do
                if (e.vendorUnit or 0) > 0 then
                    sellable[e.itemID] = true
                end
            end
            views[#views + 1] = { key = "gfas:vendor", name = "Vendor", icon = 133785, items = sellable }
        end
        -- the Mail view is for a mailbox visit only, as sending needs the mailbox open
        if not bags.offline and hasActs and ns.where() == "mail" then
            local mailable = {}
            for _, e in ipairs(entries) do
                if not e.bound then
                    mailable[e.itemID] = true
                end
            end
            views[#views + 1] = {
                key = "gfas:inbox",
                name = "Inbox",
                icon = "Interface\\Icons\\INV_Letter_02",
                items = {},
                noCount = true,
            }
            views[#views + 1] =
                { key = "gfas:mail", name = "Mail", icon = "Interface\\Icons\\INV_Letter_15", items = mailable }
        end
        return views
    end

    local function auctionDefs()
        return {
            {
                key = "gfas:sec:queued",
                name = "Queued for Auction",
                has = function(e)
                    local c = actionContext(e)
                    -- a protected item joins only with a pass the gamer said yes to
                    if c.protected and c.override ~= "auction" then
                        return false
                    end
                    return c.queued == "auction" or (c.part and c.part.auction) and true or false
                end,
            },
            {
                key = "gfas:sec:recommended",
                name = "Recommended for Auction",
                has = function(e)
                    local c = actionContext(e)
                    return c.rec == "auction" and (BagLogic.actionState(e, "auction", c)) and true or false
                end,
            },
            {
                key = "gfas:sec:other",
                name = "Other Auctionable Items",
                has = function()
                    return true
                end,
            },
        }
    end

    local function vendorDefs(repairKeys)
        return {
            {
                key = "gfas:sec:repair",
                name = "Repair for Auction",
                has = function(e)
                    return repairKeys[BagLogic.stackKey(e)] or false
                end,
            },
            {
                key = "gfas:sec:vrecommended",
                name = "Recommended for Vendor",
                has = function(e)
                    local c = actionContext(e)
                    return c.rec == "vendor" and (BagLogic.actionState(e, "vendor", c)) and true or false
                end,
            },
            {
                key = "gfas:sec:vother",
                name = "Other Sellable Items",
                has = function()
                    return true
                end,
            },
        }
    end

    local function mailDefs(groups)
        local defs = {}
        for i, g in ipairs(groups) do
            local inGroup = {}
            for _, it in ipairs(g.items) do
                inGroup[it.row.itemID] = true
            end
            local name = g.forPost and ("To " .. g.name .. " (to post)")
                or g.name and ("To " .. g.name)
                or "Queued, nobody picked yet"
            defs[#defs + 1] = {
                key = "gfas:sec:mail" .. i,
                name = name,
                has = function(e)
                    return inGroup[e.itemID] or false
                end,
            }
        end
        defs[#defs + 1] = {
            key = "gfas:sec:mother",
            name = "Other Mailable Items",
            has = function(e)
                return not e.bound
            end,
        }
        return defs
    end

    local function sectionOpts()
        local s = state()
        return {
            hideEmpty = true,
            collapsed = s.collapsed,
            openStacks = bags.openStacks,
            sortKey = s.sortKey,
            descending = s.descending,
        }
    end

    local function vendorData(pool, selected, matches)
        local fresh, stale = {}, {}
        if CanMerchantRepair and CanMerchantRepair() then
            fresh, stale = Logic.toRepair(ns.entries or {}, db(), db().opts, ns.ahAge)
        end
        local keys = {}
        bags.repairFresh, bags.repairStale = fresh, {}
        for _, e in ipairs(fresh) do
            keys[BagLogic.stackKey(e)] = true
        end
        for _, e in ipairs(stale) do
            keys[BagLogic.stackKey(e)] = true
            bags.repairStale[BagLogic.stackKey(e)] = true
        end
        return BagLogic.sections(pool, bags.tree, selected, matches, sectionOpts(), vendorDefs(keys))
    end

    local function mailData(pool, selected, matches)
        bags.mailGroups = Logic.mailGroups(db(), bags.mailRows(), bags.mailFree, ns.postCharacter())
        return BagLogic.sections(pool, bags.tree, selected, matches, sectionOpts(), mailDefs(bags.mailGroups))
    end

    -- what an Activity panel list shows: the place's view, whole, whatever Inventory is filtered to
    -- away, each place's list is what is queued for it there
    local function awayData(area, allEntries)
        local d = db()
        local defs
        if area == "gfas:vendor" then
            defs = {
                {
                    key = "gfas:sec:vqueued",
                    name = "Queued for Vendor and Auto-Sell",
                    has = function(e)
                        return Logic.queueOf(d, e.itemID, e) == "vendor"
                    end,
                },
            }
        elseif area == "gfas:mail" then
            bags.mailGroups = Logic.mailGroups(d, bags.mailRows(), bags.mailFree, ns.postCharacter())
            defs = mailDefs(bags.mailGroups)
            defs[#defs] = nil
        else
            return {}
        end
        return BagLogic.sections(allEntries, bags.tree, nil, nil, sectionOpts(), defs)
    end

    local function targetData(t, allEntries)
        if t.source then
            return t.source()
        end
        local area = t.area
        -- the inbox is the mail as last seen, at a mailbox or away
        if area == "gfas:inbox" then
            return ns.inboxRows("")
        end
        if t.away then
            return awayData(area, allEntries)
        end
        if not BagLogic.find(bags.tree, area) then
            return {}
        end
        local pool = BagLogic.inArea(allEntries, bags.tree, area)
        if area == "gfas:vendor" then
            return vendorData(pool)
        end
        if area == "gfas:mail" then
            return mailData(pool)
        end
        local data = BagLogic.rows(pool, bags.tree, nil, nil, sectionOpts())
        if area == "gfas:autosell" and not bags.offline then
            local carried = {}
            for _, e in ipairs(allEntries) do
                carried[e.itemID] = true
            end
            for _, rec in ipairs(BagLogic.ruleRows("auto", db(), carried, "", state().collapsed)) do
                data[#data + 1] = rec
            end
        end
        return data
    end

    -- what can be mailed of an item, one row for all its stacks, above any protected amount
    function bags.mailRows()
        local rows, seen = {}, {}
        for _, e in ipairs(ns.entries or {}) do
            if not seen[e.itemID] then
                seen[e.itemID] = true
                rows[#rows + 1] = ns.stackedRow(e)
            end
        end
        return rows
    end

    function bags.mailFree(row)
        return math.max(0, (row.count or 1) - (Logic.partProtect(db(), row.itemID) or 0))
    end

    function bags.auctionClosed()
        bags.skipped, bags.posted, bags.chosenNext, bags.done = {}, 0, nil, {}
    end

    -- The auction house shows Inventory's Auction view for the visit, and leaving gives back the view from before,
    -- unless another view was picked during the visit. Called at the start of a redraw, which then draws the view.
    function bags.showAuctionView()
        local s = state()
        if s.area == "gfas:auction" then
            return
        end
        bags.areaBefore = s.area or false
        s.area = "gfas:auction"
        bags.offset = 0
    end

    function bags.leaveAuctionView()
        local before = bags.areaBefore
        bags.areaBefore = nil
        local s = state()
        if before == nil or s.area ~= "gfas:auction" then
            return
        end
        s.area = before or nil
        bags.offset = 0
    end

    function bags.ruleClick(rec, row)
        local d = db()
        if rec.rule == "protect" then
            Logic.setKeep(d, rec.itemID, 0)
            if d.ignore[rec.itemID] ~= nil then
                return bags.liftProtection({ itemID = rec.itemID, name = rec.name }, row)
            end
        else
            Logic.setAuto(d, rec.itemID, false)
        end
        bags.update()
    end

    function bags.state()
        return state()
    end

    -- The merchant's buyback list in a panel beside the window, where the post panel sits at the auction house.
    local BB_ROW, BB_PAD = 34, 10

    local function buybackPanel()
        if bags.buybackPanel then
            return bags.buybackPanel
        end
        local p = CreateFrame("Frame", "GoingForASongBuybackPanel", bags.frame)
        p:SetWidth(260)
        p:EnableMouse(true)
        local bg = Skin.tex(p, "BACKGROUND", "bg")
        bg:SetAllPoints()
        Skin.border(p)
        local topLine = Skin.tex(p, "BORDER", "accent")
        topLine:SetPoint("TOPLEFT")
        topLine:SetPoint("TOPRIGHT")
        topLine:SetHeight(2)
        topLine:SetAlpha(0.6)
        p.title = Skin.fs(p, 13, "text", "LEFT")
        p.title:SetPoint("TOPLEFT", BB_PAD, -BB_PAD)
        p.title:SetText("Buyback")
        p.count = Skin.fs(p, 12, "dim", "RIGHT")
        p.count:SetPoint("TOPRIGHT", -BB_PAD, -BB_PAD)
        p.hint = Skin.fs(p, 11, "dim", "LEFT")
        p.hint:SetWidth(240)
        bags.buybackRows = {}
        bags.buybackPanel = p
        p:Hide()
        ns.activity.adopt(p, "vendor", "Buyback")
        return p
    end

    local function buybackRow(p, i)
        local r = bags.buybackRows[i]
        if r then
            return r
        end
        r = CreateFrame("Button", nil, p)
        r:SetHeight(BB_ROW)
        r:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -(BB_PAD + 22 + (i - 1) * BB_ROW))
        r:SetPoint("RIGHT", p, "RIGHT", 0, 0)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(26, 26)
        r.icon:SetPoint("LEFT", BB_PAD, 0)
        r.price = Skin.fs(r, 12, "text", "RIGHT")
        r.price:SetPoint("RIGHT", -BB_PAD, 0)
        r.name = Skin.fs(r, 12, "text", "LEFT")
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
        r.name:SetPoint("RIGHT", r.price, "LEFT", -8, 0)
        r.name:SetWordWrap(false)
        r:SetScript("OnClick", function(self)
            if not self.sale then
                return
            end
            if linkClick() then
                return linkToChat(self.sale.link)
            end
            ns.buyBack({ buyback = self.sale })
        end)
        r:SetScript("OnEnter", function(self)
            if not self.sale then
                return
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self.sale.link then
                GameTooltip:SetHyperlink(self.sale.link)
            else
                GameTooltip:AddLine(self.sale.name or "?")
            end
            GameTooltip:AddLine("Click to buy it back for " .. Logic.money(self.sale.price or 0), 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        bags.buybackRows[i] = r
        return r
    end

    function bags.paintBuyback()
        local on = hasActs and not bags.offline and ns.where() == "vendor" and bags.frame and bags.frame:IsShown()
        if not on then
            if bags.buybackPanel then
                bags.buybackPanel:Hide()
            end
            return
        end
        local p = buybackPanel()
        local list = ns.readBuyback()
        p.count:SetText(#list == 1 and "1 item" or (#list .. " items"))
        -- the game adds each sale at the end, so the newest is drawn first
        local n = 0
        for i = #list, 1, -1 do
            n = n + 1
            local b, r = list[i], buybackRow(p, n)
            local quality = b.link and select(3, C_Item.GetItemInfo(b.link))
            local hex = quality
                    and ITEM_QUALITY_COLORS
                    and ITEM_QUALITY_COLORS[quality]
                    and ITEM_QUALITY_COLORS[quality].hex
                or "|cffffffff"
            r.sale = b
            r.icon:SetTexture(b.icon)
            r.name:SetText(
                hex .. (b.name or "?") .. "|r" .. ((b.qty or 1) > 1 and ("  |cff8898a8x" .. b.qty .. "|r") or "")
            )
            r.price:SetText(Logic.money(b.price or 0))
            r:Show()
        end
        for i = n + 1, #bags.buybackRows do
            bags.buybackRows[i].sale = nil
            bags.buybackRows[i]:Hide()
        end
        p.hint:ClearAllPoints()
        p.hint:SetPoint("TOPLEFT", p, "TOPLEFT", BB_PAD, -(BB_PAD + 22 + n * BB_ROW + 8))
        p.hint:SetText(n == 0 and "Nothing to buy back." or "Click a row to buy it back.")
        p:Show()
    end

    -- The Cheapest view: the bag stacks to destroy first, top row first, laid over the item list. Only plain bags, since
    -- destroying from the reagent bag or a profession bag frees none of the room you need.
    local MR_HEAD, MR_FOOT = 34, 34

    local function plainStacks()
        local plain = {}
        for bag = 0, NUM_BAG_SLOTS or 4 do
            local _, family = C_Container.GetContainerNumFreeSlots(bag)
            plain[bag] = (family or 0) == 0
        end
        local out = {}
        for _, e in ipairs(bags.entries or {}) do
            for _, st in ipairs(e.stacks or { e }) do
                if st.bag and plain[st.bag] then
                    out[#out + 1] = st
                end
            end
        end
        return out
    end

    local function ignoredHere()
        local d = db()
        d.makeRoomIgnore = d.makeRoomIgnore or {}
        return d.makeRoomIgnore
    end

    local function makeRoomList()
        local d, ig = db(), ignoredHere()
        return BagLogic.makeRoom(plainStacks(), d.opts, function(id)
            return d.ignore[id] ~= nil
        end, function(id)
            return ig[id] ~= nil
        end)
    end

    local function ignoredList()
        local out = {}
        for id, name in pairs(ignoredHere()) do
            local n, _, q, _, _, _, _, _, _, icon = C_Item.GetItemInfo(id)
            out[#out + 1] =
                { id = id, name = n or (type(name) == "string" and name) or ("item " .. id), quality = q, icon = icon }
        end
        table.sort(out, function(a, b)
            return a.name < b.name
        end)
        return out
    end

    local function visibleRows(p)
        return math.max(1, math.floor((p:GetHeight() - MR_HEAD - MR_FOOT) / BB_ROW))
    end

    local function worthTip(r)
        local e = r.e
        GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
        if e.link then
            GameTooltip:SetHyperlink(e.link)
        else
            GameTooltip:AddLine(e.name or "?")
        end
        GameTooltip:AddLine(" ")
        for _, line in ipairs(BagLogic.worthLines(e, db().opts, ns.ahAge(e), Logic.money)) do
            GameTooltip:AddLine(line, 0.85, 0.82, 0.7, true)
        end
        GameTooltip:Show()
    end

    local function makeRoomRow(p, i)
        local r = p.rows[i]
        if r then
            return r
        end
        r = CreateFrame("Button", nil, p)
        r:SetHeight(BB_ROW)
        r:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -(MR_HEAD + (i - 1) * BB_ROW))
        r:SetPoint("RIGHT", p, "RIGHT", -12, 0)
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(26, 26)
        r.icon:SetPoint("LEFT", BB_PAD, 0)
        r.act = Skin.button(r, "Ignore", 62, 18, 10)
        r.act:SetPoint("RIGHT", -4, 0)
        r.worth = Skin.fs(r, 12, "text", "RIGHT")
        r.worth:SetPoint("TOPRIGHT", r.act, "TOPLEFT", -8, 4)
        r.won = Skin.fs(r, 11, "accent", "RIGHT")
        r.won:SetPoint("BOTTOMRIGHT", r.act, "BOTTOMLEFT", -8, -4)
        r.name = Skin.fs(r, 12, "text", "LEFT")
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
        r.name:SetPoint("RIGHT", r.act, "LEFT", -76, 0)
        r.name:SetWordWrap(false)
        r:SetScript("OnClick", function(self)
            if self.e and self.e.link and linkClick() then
                linkToChat(self.e.link)
            end
        end)
        r:SetScript("OnEnter", function(self)
            if self.e then
                return worthTip(self)
            end
            if self.ignored then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetItemByID(self.ignored.id)
                GameTooltip:Show()
            end
        end)
        r:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        r:SetScript("OnMouseWheel", function(_, delta)
            bags.scrollMakeRoom(-delta)
        end)
        r.e, r.ignored = false, false
        r.act:SetScript("OnClick", function()
            local ig = ignoredHere()
            if r.e then
                ig[r.e.itemID] = r.e.name or true
            elseif r.ignored then
                ig[r.ignored.id] = nil
            end
            bags.paintMakeRoom()
        end)
        r.act:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(
                r.e and "Leave this item out of Cheapest on this character. It is not protected."
                    or "Show this item in Cheapest again.",
                1,
                1,
                1,
                true
            )
            GameTooltip:Show()
        end)
        r.act:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        p.rows[i] = r
        return r
    end

    local function makeRoomPanel()
        if bags.makeRoomPanel then
            return bags.makeRoomPanel
        end
        local p = CreateFrame("Frame", "GoingForASongCheapestPanel", bags.frame)
        p:SetAllPoints(bags.main)
        p:SetFrameLevel((bags.main:GetFrameLevel() or 1) + 10)
        p:SetClipsChildren(true)
        p:EnableMouse(true)
        p:Hide()
        Skin.tex(p, "BACKGROUND", "bg"):SetAllPoints()
        Skin.border(p)
        p.title = Skin.fs(p, 13, "text", "LEFT")
        p.title:SetPoint("TOPLEFT", p, "TOPLEFT", 10, -8)
        local rule = Skin.tex(p, "BORDER", "border")
        rule:SetPoint("TOPLEFT", 1, -30)
        rule:SetPoint("TOPRIGHT", -1, -30)
        rule:SetHeight(1)
        p:EnableMouseWheel(true)
        p:SetScript("OnMouseWheel", function(_, delta)
            bags.scrollMakeRoom(-delta)
        end)
        p.count = Skin.fs(p, 12, "dim", "RIGHT")
        p.count:SetPoint("TOPLEFT", BB_PAD + 150, -BB_PAD)
        p.count:SetPoint("TOPRIGHT", -(BB_PAD + 30), -BB_PAD)
        p.empty = Skin.fs(p, 11, "dim", "LEFT")
        p.empty:SetPoint("TOPLEFT", BB_PAD, -(MR_HEAD + 4))
        p.empty:SetPoint("TOPRIGHT", -BB_PAD, -(MR_HEAD + 4))
        p.bar = CreateFrame("Slider", nil, p)
        p.bar:SetOrientation("VERTICAL")
        p.bar:SetWidth(8)
        p.bar:SetPoint("TOPRIGHT", p, "TOPRIGHT", -3, -MR_HEAD)
        p.bar:SetPoint("BOTTOM", p, "BOTTOM", 0, MR_FOOT)
        local track = p.bar:CreateTexture(nil, "BACKGROUND")
        track:SetAllPoints()
        track:SetColorTexture(1, 1, 1, 0.05)
        local thumb = p.bar:CreateTexture(nil, "OVERLAY")
        thumb:SetSize(8, 30)
        thumb:SetColorTexture(0.8, 0.65, 0.2, 0.7)
        p.bar:SetThumbTexture(thumb)
        p.bar:SetValueStep(1)
        p.bar:SetObeyStepOnDrag(true)
        p.bar:SetScript("OnValueChanged", function(_, v)
            v = math.floor(v + 0.5)
            if v ~= (bags.makeRoomOffset or 0) then
                bags.makeRoomOffset = v
                bags.paintMakeRoom()
            end
        end)
        p.foot = Skin.fs(p, 11, "dim", "LEFT")
        p.foot:SetPoint("BOTTOMLEFT", BB_PAD, 12)
        p.foot:SetPoint("BOTTOMRIGHT", -(BB_PAD + 110), 12)
        p.ignoredBtn = Skin.button(p, "Ignored", 100, 20, 11)
        p.ignoredBtn:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -BB_PAD, 8)
        p.ignoredBtn:SetScript("OnClick", function()
            bags.makeRoomIgnored, bags.makeRoomOffset = true, 0
            bags.paintMakeRoom()
        end)
        p.backBtn = Skin.button(p, "Back to the list", 100, 20, 11)
        p.backBtn:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -BB_PAD, 8)
        p.backBtn:SetScript("OnClick", function()
            bags.makeRoomIgnored, bags.makeRoomOffset = false, 0
            bags.paintMakeRoom()
        end)
        p.rows = {}
        bags.makeRoomPanel = p
        return p
    end

    function bags.scrollMakeRoom(step)
        bags.makeRoomOffset = (bags.makeRoomOffset or 0) + step
        bags.paintMakeRoom()
    end

    local function cheapestOn()
        return hasActs
            and state().area == "gfas:cheapest"
            and not bags.offline
            and not bags.viewing
            and bags.frame
            and bags.frame:IsShown()
    end
    function bags.paintMakeRoom()
        if not cheapestOn() then
            if bags.makeRoomPanel then
                bags.makeRoomPanel:Hide()
            end
            return
        end
        local p = makeRoomPanel()
        p:Show()
        local here = "Cheapest"
        local showIgnored = bags.makeRoomIgnored
        local list = showIgnored and ignoredList() or makeRoomList()
        local ignoredCount = 0
        for _ in pairs(ignoredHere()) do
            ignoredCount = ignoredCount + 1
        end
        local fits = visibleRows(p)
        local maxOff = math.max(0, #list - fits)
        local off = math.max(0, math.min(bags.makeRoomOffset or 0, maxOff))
        bags.makeRoomOffset = off
        p.title:SetText(showIgnored and "Ignored here" or here)
        local noun = showIgnored and "item" or "stack"
        p.count:SetText(#list .. " " .. noun .. (#list == 1 and "" or "s"))
        local n = 0
        for i = 1, math.min(fits, #list - off) do
            local it, r = list[off + i], makeRoomRow(p, i)
            n = i
            if showIgnored then
                local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.quality or 1]
                r.e, r.ignored = false, it
                r.icon:SetTexture(it.icon)
                r.name:SetText((q and q.hex or "|cffffffff") .. it.name .. "|r")
                r.worth:SetText("")
                r.won:SetText("")
                r.act.text:SetText("Unignore")
            else
                local e = it.e
                local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality or 1]
                r.e, r.ignored = e, false
                r.icon:SetTexture(e.icon)
                r.name:SetText(
                    (q and q.hex or "|cffffffff")
                        .. (e.name or "?")
                        .. "|r"
                        .. ((e.count or 1) > 1 and ("  |cff8898a8x" .. e.count .. "|r") or "")
                        .. (e.bound and "  |cff8898a8Soulbound|r" or "")
                )
                r.worth:SetText(it.worth and Logic.money(it.worth) or "|cff8898a8no price|r")
                r.won:SetText(it.worth and (it.won == "auction" and "auction" or "vendor") or "")
                r.act.text:SetText("Ignore")
            end
            r:Show()
        end
        for i = n + 1, #p.rows do
            p.rows[i].e, p.rows[i].ignored = false, false
            p.rows[i]:Hide()
        end
        p.bar:SetShown(maxOff > 0)
        p.bar:SetMinMaxValues(0, maxOff)
        if math.floor((p.bar:GetValue() or 0) + 0.5) ~= off then
            p.bar:SetValue(off)
        end
        if showIgnored then
            p.empty:SetText(#list == 0 and "Nothing is ignored on this character." or "")
            p.foot:SetText("Ignored items are left out of " .. here .. " on this character only.")
        else
            p.empty:SetText(
                #list == 0 and "Nothing to offer: every stack is protected, ignored, a quest item or in a set." or ""
            )
            p.foot:SetText("Point at a row to see how its Worth is worked out.")
        end
        p.ignoredBtn.text:SetText("Ignored (" .. ignoredCount .. ")")
        p.ignoredBtn:SetShown(not showIgnored)
        p.backBtn:SetShown(showIgnored and true or false)
    end

    function bags.update()
        -- protecting or unprotecting a grey at a merchant changes whether the game's Sell All Junk may be pressed
        if ns.holdJunkButton then
            ns.holdJunkButton()
        end
        local f = bags.frame
        if not (f and f:IsShown()) then
            return
        end
        bags.lastUpdate = time()
        if hasActs and ns.activity then
            ns.activity.onUpdate()
        end
        if hasActs then
            bags.trackRecent()
        end
        local entries = bags.read()
        local cats = ns.allCategories and ns.allCategories() or {}
        bags.tree = BagLogic.tree(cats, ns.gearSets(), pinnedViews(entries))
        bags.counts = BagLogic.counts(entries, bags.tree)
        local s = state()
        if s.selected and not BagLogic.find(bags.tree, s.selected) then
            s.selected = nil
        end
        -- an area that has gone (Auction once the auction house closes) falls back to All Items
        if s.area and not BagLogic.find(bags.tree, s.area) then
            s.area = nil
        end
        local allEntries = entries
        entries = BagLogic.inArea(entries, bags.tree, s.area)
        bags.catCounts = BagLogic.counts(entries, bags.tree)
        -- a filter the view has nothing in would leave an empty list with no way back on screen
        if s.selected and (bags.catCounts[s.selected] or 0) == 0 then
            s.selected = nil
        end
        local query = bags.query or ""
        local search = query ~= ""
                and function(e)
                    return Logic.matches(query, e.name, e.categoryName)
                end
            or nil
        bags.footCounts =
            BagLogic.footCounts(BagLogic.shown(entries, bags.tree, s.selected, search), actionContext, netAH)
        local act = bags.footFilter
        local matches = search
        if act then
            -- The filter keeps the rows it started with, so acting on one does not pull it out from under the mouse.
            if not bags.footSet then
                bags.footSet = {}
                for _, e in ipairs(entries) do
                    if BagLogic.footMatch(act, e, actionContext(e)) then
                        bags.footSet[e.link or e.itemID] = true
                    end
                end
            end
            matches = function(e)
                return (not search or search(e)) and bags.footSet[e.link or e.itemID]
            end
        end
        -- the post panel works through the whole queue in the Sell list's order
        if hasActs and BagLogic.find(bags.tree, "gfas:auction") then
            local auctionPool = BagLogic.inArea(allEntries, bags.tree, "gfas:auction")
            local _, order = BagLogic.sections(auctionPool, bags.tree, nil, nil, {
                hideEmpty = true,
                collapsed = s.collapsed,
                openStacks = bags.openStacks,
                sortKey = s.sortKey,
                descending = s.descending,
            }, auctionDefs())
            bags.skipped = bags.skipped or {}
            bags.postQueue = order["gfas:sec:queued"]
            bags.done = bags.done or {}
            bags.postNextE = BagLogic.postNext(bags.postQueue, bags.skipped, bags.chosenNext, auctionPool, bags.done)
        else
            bags.postQueue, bags.postNextE = {}, nil
        end
        if hasActs and ns.watchNext then
            ns.watchNext(ns.where() == "auction" and bags.postNextE or nil)
        end
        if s.area == "gfas:history" then
            bags.data = bags.eventHistory(nil, query)
        elseif LOG_VIEWS[s.area] then
            bags.data = {}
            for _, rec in ipairs(ns.guildLog(s.area)) do
                if query == "" or Logic.matches(query, rec.name or "", rec.how or "") then
                    bags.data[#bags.data + 1] = rec
                end
            end
            BagLogic.sortHistory(bags.data, s.histSort, s.histDesc)
        elseif s.area == "gfas:auction" and hasActs then
            -- the list Post works through: Queued, then Recommended and Other Auctionable Items
            bags.data = BagLogic.sections(entries, bags.tree, s.selected, matches, {
                hideEmpty = true,
                collapsed = s.collapsed,
                openStacks = bags.openStacks,
                sortKey = s.sortKey,
                descending = s.descending,
            }, auctionDefs())
        else
            bags.data = BagLogic.rows(entries, bags.tree, s.selected, matches, {
                hideEmpty = (act or s.area) and true or db().opts.bagsHideEmpty,
                collapsed = s.collapsed,
                openStacks = bags.openStacks,
                sortKey = s.sortKey,
                descending = s.descending,
            })
            -- the lists hold items you are not carrying too, which can only be seen and taken off here
            if (s.area == "gfas:protected" or s.area == "gfas:autosell") and hasActs and not bags.offline then
                local carried = {}
                for _, e in ipairs(allEntries) do
                    carried[e.itemID] = true
                end
                for _, rec in
                    ipairs(
                        BagLogic.ruleRows(
                            s.area == "gfas:protected" and "protect" or "auto",
                            db(),
                            carried,
                            query,
                            s.collapsed
                        )
                    )
                do
                    bags.data[#bags.data + 1] = rec
                end
            end
        end
        if isGuild then
            if ns.paintGuildTop then
                ns.paintGuildTop(bags)
            end
        elseif isBank then
            bags.titleText:SetText(bags.ownerName() .. "'s Bank")
            local slots = bags.freeCounts and BagLogic.usedLabel(bags.freeCounts)
                or BagLogic.allBagsLabel((bags.total - bags.free) .. " / " .. bags.total .. " Slots")
            if not bags.offline or bags.viewing then
                bags.freeText:SetText(slots)
            elseif bags.known then
                bags.freeText:SetText(slots)
            elseif not ns.hasSyndicator() then
                bags.freeText:SetText("|cff8898a8install Syndicator to see it here|r")
            else
                bags.freeText:SetText("|cff8898a8visit a banker to see it here|r")
            end
            for _, b in ipairs({ bags.sortBtn or false, bags.bagBtn or false, bags.depositBtn or false }) do
                if b then
                    ns.restButton(b, bags.offline)
                end
            end
            if bags.offline and bags.bagBar then
                bags.bagBar:Hide()
            end
        else
            bags.titleText:SetText(bags.ownerName() .. "'s Inventory")
            bags.freeText:SetText(
                bags.freeCounts and BagLogic.freeLabel(bags.freeCounts)
                    or BagLogic.allBagsLabel(bags.free .. " Slots Free")
            )
            -- these work on your own bags, not the ones being looked at
            for _, b in ipairs({ bags.sortBtn or false, bags.bagBtn or false, bags.keyBtn or false }) do
                if b then
                    ns.restButton(b, bags.offline)
                end
            end
            if bags.offline and bags.bagBar then
                bags.bagBar:Hide()
            end
        end
        bags.drawSide()
        paintHeader()
        for _, t in ipairs(bags.targets or {}) do
            t.data = t.list:IsVisible() and targetData(t, allEntries) or nil
        end
        bags.drawList()
        bags.drawFoot()
        if hasActs and ns.postPanelInit then
            ns.postPanelInit()
            ns.postRefresh()
        end
        bags.paintBuyback()
        bags.paintMakeRoom()
        if bags.historyBtn then
            local on = state().area == "gfas:history"
            bags.historyBtn.on:SetShown(on)
            bags.historyBtn.lit:SetShown(on)
            if bags.historyBtn.text then
                Skin.font(bags.historyBtn.text, 12, on and "accent" or "text")
            end
        end
        if ns.paintMailPanel then
            ns.paintMailPanel()
        end
        if ns.paintInboxPanel then
            ns.paintInboxPanel()
        end
    end

    local function savePlace(f)
        local left, top = f:GetLeft(), f:GetTop()
        if left and top then
            state().pos = { left = left, top = top }
        end
    end

    -- The default spot, bottom right, held by its top-left corner as a saved one is, so a new scale keeps that corner.
    local function defaultPos(scale)
        local size = state().size
        if not hasActs then
            return { left = 40 / scale, top = (UIParent:GetHeight() - 110) / scale }
        end
        return {
            left = (UIParent:GetWidth() - 40) / scale - (size and size.w or W),
            top = 90 / scale + (size and size.h or H),
        }
    end

    function bags.savePlace()
        if bags.frame then
            savePlace(bags.frame)
        end
    end

    function bags.resizeTo(w, h)
        local f = bags.frame
        if not f then
            return
        end
        state().size = { w = w, h = h }
        f:SetSize(w, h)
        savePlace(f)
        bags.update()
    end

    function bags.moveTo(left, top)
        local f = bags.frame
        if not f then
            return
        end
        state().pos = { left = left, top = top }
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    end

    local function place(f)
        local s = state()
        local scale = db().opts.bagScale or 1
        f:SetScale(scale)
        f:ClearAllPoints()
        local pos = s.pos or defaultPos(scale)
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.left, pos.top)
        local size = s.size
        f:SetSize(size and size.w or W, size and size.h or H)
    end

    function bags.build()
        if bags.frame then
            return
        end
        Skin.detect()
        local name = isGuild and "GoingForASongGuildBank" or isBank and "GoingForASongBank" or "GoingForASongBags"
        local f = CreateFrame("Frame", name, UIParent)
        bags.frame = f
        f:SetFrameStrata("HIGH")
        f:SetToplevel(true)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:SetResizable(true)
        f:SetClampedToScreen(true)
        if f.SetResizeBounds then
            f:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
        elseif f.SetMinResize then
            f:SetMinResize(MIN_W, MIN_H)
        end
        if UISpecialFrames then
            tinsert(UISpecialFrames, name)
        end
        f.bg = Skin.tex(f, "BACKGROUND", "bg")
        f.bg:SetAllPoints()
        Skin.border(f)
        f:Hide()

        local top = CreateFrame("Frame", nil, f)
        top:SetPoint("TOPLEFT", 1, -1)
        top:SetPoint("TOPRIGHT", -1, -1)
        top:SetHeight(TOP_H)
        top:EnableMouse(true)
        -- the right button only matters to the Activity panel, which decides whether Inventory moves
        top:RegisterForDrag("LeftButton", "RightButton")
        top:SetScript("OnDragStart", function(_, button)
            if state().locked or bags.hosted then
                return
            end
            local act = hasActs and ns.activity
            if act and not act.invDragStart(button) then
                return
            end
            if not act and button == "RightButton" then
                return
            end
            f:StartMoving()
            bags.moving = true
        end)
        top:SetScript("OnDragStop", function()
            if not bags.moving then
                return
            end
            bags.moving = nil
            f:StopMovingOrSizing()
            savePlace(f)
            if hasActs and ns.activity then
                ns.activity.invDragStop()
            end
        end)
        local line = Skin.tex(top, "BORDER", "border")
        line:SetPoint("BOTTOMLEFT")
        line:SetPoint("BOTTOMRIGHT")
        line:SetHeight(1)
        bags.titleText = Skin.fs(top, 20, "text", "LEFT")
        -- the sidebar starts 1 px in and its text 10 px past that; the bigger title font's own lead-in takes 1 more
        bags.titleText:SetPoint("LEFT", top, "LEFT", 10, 0)
        bags.freeText = Skin.fs(top, 16, "dim", "LEFT")
        bags.freeText:SetPoint("LEFT", bags.titleText, "RIGHT", 10, 0)

        local close = CreateFrame("Button", nil, top)
        close:SetPoint("RIGHT", top, "RIGHT", -12, 0)
        local euiClose = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUI")
        if euiClose then
            close:SetSize(16, 16)
            close.icon = close:CreateTexture(nil, "OVERLAY")
            close.icon:SetAllPoints()
            close.icon:SetTexture("Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-close.png")
            close.icon:SetAlpha(0.7)
            close:SetScript("OnEnter", function()
                close.icon:SetAlpha(0.9)
            end)
            close:SetScript("OnLeave", function()
                close.icon:SetAlpha(0.7)
            end)
        else
            close:SetSize(24, 24)
            close.label = Skin.fs(close, 22, "dim", "CENTER")
            close.label:SetAllPoints()
            close.label:SetText("\195\151")
        end
        close:SetScript("OnClick", function()
            f:Hide()
        end)

        -- drawn as EllesmereUI's own search box: a dark field under a one-pixel grey edge
        local search = CreateFrame("EditBox", nil, top)
        search:SetSize(200, 32)
        search:SetPoint("RIGHT", close, "LEFT", -14, 0)
        search:SetAutoFocus(false)
        search.bg = search:CreateTexture(nil, "BACKGROUND")
        search.bg:SetAllPoints()
        search.bg:SetColorTexture(0.02, 0.02, 0.02, 1)
        local searchEdge = CreateFrame("Frame", nil, search)
        searchEdge:SetAllPoints()
        for _, side in ipairs({
            { "TOPLEFT", "TOPRIGHT", nil, 1 },
            { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
            { "TOPLEFT", "BOTTOMLEFT", 1, nil },
            { "TOPRIGHT", "BOTTOMRIGHT", 1, nil },
        }) do
            local t = searchEdge:CreateTexture(nil, "OVERLAY")
            t:SetColorTexture(0.25, 0.25, 0.25, 1)
            t:SetPoint(side[1])
            t:SetPoint(side[2])
            if side[3] then
                t:SetWidth(side[3])
            else
                t:SetHeight(side[4])
            end
        end
        search.hint = Skin.fs(search, 14, "dim", "LEFT")
        search.hint:SetPoint("LEFT", search, "LEFT", 8, 0)
        search.hint:SetText("Search...")
        search.hint:SetTextColor(0.4, 0.4, 0.4)
        -- a clear X shown while typing or holding text: EllesmereUI's plain "x" under its skin, else the game's own
        local clear = CreateFrame("Button", nil, search)
        if euiClose then
            clear:SetSize(22, 22)
            clear:SetPoint("RIGHT", search, "RIGHT", -2, 0)
            clear.icon = Skin.fs(clear, 14, "text", "CENTER")
            clear.icon:SetPoint("CENTER", 0, 1)
            clear.icon:SetText("x")
            clear.icon:SetTextColor(0.8, 0.8, 0.8)
        else
            clear:SetSize(16, 16)
            clear:SetPoint("RIGHT", search, "RIGHT", -6, 0)
            clear.icon = clear:CreateTexture(nil, "ARTWORK")
            clear.icon:SetAllPoints()
            clear.icon:SetTexture("Interface\\FriendsFrame\\ClearBroadcastIcon")
        end
        clear.icon:SetAlpha(0.6)
        clear:SetScript("OnEnter", function(self)
            self.icon:SetAlpha(1)
        end)
        clear:SetScript("OnLeave", function(self)
            self.icon:SetAlpha(0.6)
        end)
        clear:Hide()
        search.clear = clear
        search:SetTextInsets(8, 26, 0, 0)
        local function paintClear(self)
            self.clear:SetShown(self:HasFocus() or self:GetText() ~= "")
        end
        local function reset(self)
            self:SetText("")
            self.hint:Show()
            bags.query = ""
            self:ClearFocus()
            paintClear(self)
            bags.update()
        end
        clear:SetScript("OnClick", function()
            reset(search)
        end)
        search:SetScript("OnEditFocusGained", function(self)
            self.hint:Hide()
            paintClear(self)
        end)
        search:SetScript("OnEditFocusLost", function(self)
            self.hint:SetShown(self:GetText() == "")
            paintClear(self)
        end)
        search:SetScript("OnTextChanged", function(self, byUser)
            if self:GetText() ~= "" then
                self.hint:Hide()
            end
            paintClear(self)
            if not byUser then
                return
            end
            bags.query = self:GetText()
            bags.offset = 0
            bags.update()
        end)
        search:SetScript("OnEscapePressed", reset)
        search:SetScript("OnEnterPressed", function(self)
            self:ClearFocus()
        end)
        Skin.font(search, 14, "text")
        bags.search = search
        if isGuild then
            if ns.buildGuildBar then
                ns.buildGuildBar(top, search, bags)
            end
        elseif isBank then
            if ns.buildBankBar then
                ns.buildBankBar(top, search, bags)
            end
        elseif ns.buildTopBar then
            ns.buildTopBar(top, search)
        end

        local side = CreateFrame("Frame", nil, f)
        side:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -(TOP_H + 1))
        side:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, FOOT_H + 1)
        side:SetWidth(SIDE_W)
        side:EnableMouseWheel(true)
        side:SetScript("OnMouseWheel", function(_, delta)
            bags.scrollSide(-delta)
        end)
        local sideEdge = Skin.tex(side, "BORDER", "border")
        sideEdge:SetPoint("TOPRIGHT")
        sideEdge:SetPoint("BOTTOMRIGHT")
        sideEdge:SetWidth(1)
        bags.side = side
        bags.sideTitle = Skin.fs(side, 12, "dim", "LEFT")
        bags.sideTitle:SetPoint("TOPLEFT", side, "TOPLEFT", 10, -8)
        bags.sideTitle:SetText("Views")
        local chev = CreateFrame("Button", nil, side)
        bags.chevronButton = chev
        chev.arrow = false
        -- EllesmereUI's own 12 px sidebar arrow, turned round while folded; without it, a plain < or >
        if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUI") then
            chev:SetSize(12, 12)
            chev.arrow = chev:CreateTexture(nil, "OVERLAY")
            chev.arrow:SetAllPoints()
            chev.arrow:SetTexture("Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-arrow-left.png")
            chev.arrow:SetAlpha(0.4)
        else
            chev:SetSize(20, 20)
            bags.chevron = Skin.fs(chev, 13, "dim", "CENTER")
            bags.chevron:SetAllPoints()
        end
        chev:SetScript("OnEnter", function(self)
            if self.arrow then
                self.arrow:SetAlpha(0.9)
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(bags.isRail() and "Show this column" or "Hide this column")
            GameTooltip:Show()
        end)
        chev:SetScript("OnLeave", function(self)
            if self.arrow then
                self.arrow:SetAlpha(0.4)
            end
            GameTooltip:Hide()
        end)
        chev:SetScript("OnClick", function()
            local s = state()
            s.rail = not s.rail or nil
            bags.update()
        end)
        -- More categories above or below: a fade with an arrow at that edge, which scrolls on a click.
        local function hint(up)
            local h = CreateFrame("Button", nil, side)
            h:SetHeight(18)
            h:SetFrameLevel((side:GetFrameLevel() or 1) + 10)
            if up then
                h:SetPoint("TOPLEFT", side, "TOPLEFT", 0, -28)
                h:SetPoint("TOPRIGHT", side, "TOPRIGHT", -1, -28)
            else
                h:SetPoint("BOTTOMLEFT", side, "BOTTOMLEFT", 0, 0)
                h:SetPoint("BOTTOMRIGHT", side, "BOTTOMRIGHT", -1, 0)
            end
            h.fade = h:CreateTexture(nil, "BACKGROUND")
            h.fade:SetAllPoints()
            h.fade:SetColorTexture(1, 1, 1, 1)
            local dark, clear = { 0.06, 0.06, 0.07, 0.95 }, { 0.06, 0.06, 0.07, 0 }
            if h.fade.SetGradient and CreateColor then
                local a, b = CreateColor(unpack(up and clear or dark)), CreateColor(unpack(up and dark or clear))
                h.fade:SetGradient("VERTICAL", a, b)
            else
                h.fade:SetColorTexture(unpack(dark))
            end
            h.arrow, h.text = false, false
            if euiArrow() then
                h.arrow = h:CreateTexture(nil, "OVERLAY")
                h.arrow:SetSize(10, 10)
                h.arrow:SetPoint("CENTER")
                h.arrow:SetTexture(EUI_ARROW)
                h.arrow:SetRotation(up and -math.pi / 2 or math.pi / 2)
                h.arrow:SetAlpha(0.6)
            else
                h.text = Skin.fs(h, 12, "dim", "CENTER")
                h.text:SetAllPoints()
                h.text:SetText(up and "^" or "v")
            end
            h:SetScript("OnClick", function()
                bags.scrollSide(up and -3 or 3)
            end)
            h:SetScript("OnMouseWheel", function(_, delta)
                bags.scrollSide(-delta)
            end)
            h:Hide()
            return h
        end
        bags.sideUp, bags.sideDown = hint(true), hint(false)

        local main = CreateFrame("Frame", nil, f)
        bags.main = main
        main:SetPoint("TOPLEFT", side, "TOPRIGHT", 0, 0)
        main:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, FOOT_H + 1)
        -- Queued for Auction stays under the column headers while the list scrolls under it
        local head = CreateFrame("Frame", nil, main)
        head:SetPoint("TOPLEFT")
        head:SetPoint("TOPRIGHT")
        head:SetHeight(HEAD_H)
        bags.head = head
        local headBg = Skin.tex(head, "BACKGROUND", "header")
        headBg:SetAllPoints()
        bags.headButtons = {}
        local function headButton(key, text, width, anchorRight)
            local b = CreateFrame("Button", nil, head)
            b:SetHeight(HEAD_H)
            b.key, b.text = key, text
            b.label = Skin.fs(b, 12, "dim", key == "name" and "LEFT" or "RIGHT")
            b.label:SetPoint("LEFT", 4, 0)
            b.label:SetPoint("RIGHT", -8, 0)
            b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            b:SetScript("OnClick", function(self, button)
                if button == "RightButton" then
                    return bags.columnMenu(self)
                end
                local s = state()
                -- History keeps its own sort: its columns mean other things
                local kf, df = "sortKey", "descending"
                if inHistory() then
                    kf, df = "histSort", "histDesc"
                end
                local textCol = self.key == "name" or (kf == "histSort" and self.key == "vendor")
                if s[kf] ~= self.key then
                    s[kf], s[df] = self.key, not textCol
                elseif s[df] == not textCol then
                    s[df] = not s[df]
                else
                    s[kf], s[df] = nil, nil
                end
                bags.update()
            end)
            bags.headButtons[#bags.headButtons + 1] = b
            return b
        end
        local colHeads = {}
        local nameHead
        local function layoutHead()
            local x = 0
            local all = inHistory()
            bags.fitColumns(head:GetWidth(), all)
            for c = #COLS, 1, -1 do
                local b = colHeads[c]
                local w = colW(COLS[c], all)
                b:ClearAllPoints()
                b:SetWidth(math.max(1, w))
                b:SetShown(w > 0)
                b:SetPoint("TOPRIGHT", head, "TOPRIGHT", -x, 0)
                x = x + w
            end
            nameHead:ClearAllPoints()
            nameHead:SetPoint("TOPLEFT", head, "TOPLEFT", 10, 0)
            nameHead:SetPoint("TOPRIGHT", head, "TOPRIGHT", -x, 0)
        end
        bags.layoutHead = layoutHead
        -- the grip sits on a column's left edge: values are right-aligned, so that is the edge that moves
        local function grip(b, col)
            local g = CreateFrame("Button", nil, b)
            g:SetWidth(14)
            g:SetPoint("TOPLEFT", b, "TOPLEFT", -7, 0)
            g:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", -7, 0)
            g:SetFrameLevel((b:GetFrameLevel() or 1) + 2)
            -- a faint rule always marks the edge, so there is something to aim at; it brightens under the mouse
            g.rule = g:CreateTexture(nil, "ARTWORK")
            g.rule:SetWidth(1)
            g.rule:SetPoint("TOP", 0, -5)
            g.rule:SetPoint("BOTTOM", 0, 5)
            g.rule:SetColorTexture(1, 1, 1, 0.18)
            g.line = g:CreateTexture(nil, "HIGHLIGHT")
            g.line:SetWidth(2)
            g.line:SetPoint("TOP")
            g.line:SetPoint("BOTTOM")
            g.line:SetColorTexture(1, 1, 1, 0.5)
            g:SetScript("OnMouseDown", function(self)
                self.from = GetCursorPosition() / (self:GetEffectiveScale() or 1)
                self.start = baseW(col)
                self:SetScript("OnUpdate", function(me)
                    local at = GetCursorPosition() / (me:GetEffectiveScale() or 1)
                    local w = math.floor(
                        math.max(COL_FLOOR[col[1]] or COL_MIN, math.min(COL_MAX, me.start + me.from - at)) + 0.5
                    )
                    if w == baseW(col) then
                        return
                    end
                    local s = state()
                    s.colWidths = s.colWidths or {}
                    s.colWidths[col[1]] = w
                    layoutHead()
                    bags.drawList()
                end)
            end)
            g:SetScript("OnMouseUp", function(self)
                self:SetScript("OnUpdate", nil)
            end)
            g:SetScript("OnDoubleClick", function()
                local s = state()
                if s.colWidths then
                    s.colWidths[col[1]] = nil
                end
                layoutHead()
                bags.drawList()
            end)
            g:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText("Drag to resize")
                GameTooltip:AddLine("Double-click: back to its default width", 0.6, 0.6, 0.6)
                GameTooltip:Show()
            end)
            g:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)
            b.grip = g
        end
        for c = #COLS, 1, -1 do
            local col = COLS[c]
            local b = headButton(col[1], col[2])
            if col[1] == "actions" then
                bags.histTools = historyTools(b)
            end
            if resizable(col) then
                grip(b, col)
            end
            colHeads[c] = b
        end
        nameHead = headButton("name", "Name")
        layoutHead()

        local list = CreateFrame("Frame", nil, main)
        list:SetPoint("TOPLEFT", head, "BOTTOMLEFT")
        list:SetPoint("BOTTOMRIGHT", main, "BOTTOMRIGHT")
        list:EnableMouseWheel(true)
        list:SetScript("OnMouseWheel", function(_, delta)
            bags.scroll(-delta)
        end)
        bags.list = list
        bags.empty = Skin.fs(list, 13, "dim", "CENTER")
        bags.empty:SetPoint("CENTER")
        bags.empty:SetText("Nothing here.")

        local foot = CreateFrame("Frame", nil, f)
        foot:SetPoint("BOTTOMLEFT", 1, 1)
        foot:SetPoint("BOTTOMRIGHT", -1, 1)
        foot:SetHeight(FOOT_H)
        local footLine = Skin.tex(foot, "BORDER", "border")
        footLine:SetPoint("TOPLEFT")
        footLine:SetPoint("TOPRIGHT")
        footLine:SetHeight(1)
        local lock = CreateFrame("Button", nil, foot)
        lock:SetSize(FOOT_H - 8, FOOT_H - 8)
        lock:SetPoint("RIGHT", foot, "RIGHT", -24, 0)
        lock.edge = lock:CreateTexture(nil, "BORDER")
        lock.edge:SetAllPoints()
        lock.tex = lock:CreateTexture(nil, "ARTWORK")
        lock.tex:SetPoint("TOPLEFT", 1, -1)
        lock.tex:SetPoint("BOTTOMRIGHT", -1, 1)
        lock.tex:SetTexture("Interface\\PetBattles\\PetBattle-LockIcon")
        local lockHl = lock:CreateTexture(nil, "HIGHLIGHT")
        lockHl:SetAllPoints()
        lockHl:SetColorTexture(1, 1, 1, 0.15)
        -- drawn like the Protect button: pressed when locked
        local function paintLock()
            local on = state().locked
            local shade = on and 1 or 0.6
            lock.tex:SetVertexColor(shade, shade, shade)
            lock.tex:SetDesaturated(not on)
            if on then
                lock.edge:SetColorTexture(0.53, 0.6, 0.66, 1)
            else
                lock.edge:SetColorTexture(0.16, 0.18, 0.2, 1)
            end
        end
        local function lockTip(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
            GameTooltip:AddLine(state().locked and "Window locked" or "Window unlocked")
            GameTooltip:Show()
        end
        lock:SetScript("OnClick", function(self)
            state().locked = not state().locked or nil
            paintLock()
            lockTip(self)
        end)
        lock:SetScript("OnEnter", lockTip)
        lock:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        paintLock()
        if hasActs then
            -- the new design's way to History, which leaves the sidebar
            local hist = Skin.button(foot, "History", 64, 22, 12)
            hist:SetPoint("RIGHT", foot, "RIGHT", -24, 0)
            hist.on = Skin.tex(hist, "BORDER", "tabOn")
            hist.on:SetAllPoints()
            hist.on:Hide()
            hist.lit = CreateFrame("Frame", nil, hist)
            hist.lit:SetAllPoints()
            Skin.border(hist.lit, "accent")
            hist.lit:Hide()
            hist:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
                GameTooltip:AddLine("History", 1, 1, 1)
                GameTooltip:AddLine(
                    "Shows what you sold, bought, posted and mailed, at every place, in this list. Click again to go back to your items.",
                    0.8,
                    0.8,
                    0.8,
                    true
                )
                GameTooltip:Show()
            end)
            hist:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)
            hist:SetScript("OnClick", function()
                local s = state()
                s.area = s.area ~= "gfas:history" and "gfas:history" or nil
                bags.offset = 0
                bags.update()
            end)
            hist:Hide()
            bags.historyBtn, bags.lockBtn, bags.footFrame = hist, lock, foot
        end
        bags.money = Skin.fs(foot, 13, "text", "RIGHT")
        bags.money:SetPoint("RIGHT", lock, "LEFT", -8, 0)
        if isBank or isGuild then
            bags.visit = Skin.fs(foot, 12, "dim", "LEFT")
            bags.visit:SetPoint("LEFT", foot, "LEFT", 10, 0)
        end
        if isGuild then
            if ns.buildGuildFoot then
                ns.buildGuildFoot(foot, bags)
            end
        elseif isBank then
            if ns.buildBankFoot then
                ns.buildBankFoot(foot, bags)
            end
        else
            local moneyHit = CreateFrame("Frame", nil, foot)
            moneyHit:SetAllPoints(bags.money)
            moneyHit:EnableMouse(true)
            moneyHit:SetScript("OnEnter", moneyTip)
            bags.moneyHit = moneyHit
            moneyHit:SetScript("OnLeave", function()
                if bags.moneyTip then
                    bags.moneyTip:Hide()
                end
            end)
            bags.currency = Skin.fs(foot, 12, "text", "LEFT")
            bags.currency:SetPoint("LEFT", foot, "LEFT", 10, 0)
            bags.footBtns = {}
            for _, a in ipairs(BagLogic.ACTIONS) do
                local b = CreateFrame("Button", nil, foot)
                b:SetHeight(FOOT_H - 6)
                b.key, b.label = a.key, a.key == "protect" and "Protected" or a.label
                b.on = b:CreateTexture(nil, "BACKGROUND")
                b.on:SetAllPoints()
                b.on:SetColorTexture(1, 1, 1, 0.08)
                b.icon = b:CreateTexture(nil, "ARTWORK")
                b.icon:SetSize(16, 16)
                b.icon:SetPoint("LEFT", 3, 0)
                if a.key == "protect" then
                    b.icon:SetTexture(ns.PROTECT_ICON)
                else
                    b.icon:SetTexture(a.icon)
                    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                end
                b.text = Skin.fs(b, 12, "text", "LEFT")
                b.text:SetPoint("LEFT", b.icon, "RIGHT", 4, 0)
                b:SetScript("OnClick", function(self)
                    bags.footFilter = bags.footFilter ~= self.key and self.key or nil
                    bags.footSet = nil
                    bags.offset = 0
                    bags.update()
                    if GameTooltip:IsOwned(self) then
                        footTip(self)
                    end
                end)
                b:SetScript("OnEnter", footTip)
                b:SetScript("OnLeave", function()
                    GameTooltip:Hide()
                end)
                bags.footBtns[#bags.footBtns + 1] = b
            end
        end

        local sizer = CreateFrame("Button", nil, f)
        bags.sizer = sizer
        sizer:SetSize(16, 16)
        sizer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
        sizer:SetFrameLevel((f:GetFrameLevel() or 1) + 20)
        sizer:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
        sizer:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
        sizer:SetScript("OnMouseDown", function()
            if not state().locked then
                f:StartSizing("BOTTOMRIGHT")
            end
        end)
        sizer:SetScript("OnMouseUp", function()
            f:StopMovingOrSizing()
            state().size = { w = f:GetWidth(), h = f:GetHeight() }
            savePlace(f)
            bags.update()
        end)
        sizer:SetScript("OnDoubleClick", function()
            state().size = nil
            place(f)
            bags.update()
        end)
        f:SetScript("OnSizeChanged", function()
            if bags.resizePending then
                return
            end
            bags.resizePending = true
            C_Timer.After(0.05, function()
                bags.resizePending = nil
                bags.update()
            end)
        end)
        f:SetScript("OnShow", function()
            bags.update()
            if hasActs and ns.activity then
                ns.activity.sync()
            end
            if not isBank and ns.updateDrop then
                ns.updateDrop()
            end
        end)
        f:SetScript("OnHide", function()
            -- a closed window opens again on the character playing, not the one last looked at
            bags.viewing = nil
            if bags.protectBox then
                bags.protectBox:Hide()
            end
            if isGuild then
                if ns.guildClosedByWindow then
                    ns.guildClosedByWindow()
                end
                return
            end
            if isBank then
                if ns.bankClosedByWindow then
                    ns.bankClosedByWindow()
                end
                return
            end
            if ns.updateDrop then
                ns.updateDrop()
            end
            if ns.endSplits then
                ns.endSplits()
            end
        end)
        f:SetScript("OnMouseWheel", function(_, delta)
            bags.scroll(-delta)
        end)

        local events = CreateFrame("Frame", nil, f)
        events:RegisterEvent("PLAYER_MONEY")
        events:RegisterEvent("ITEM_LOCK_CHANGED")
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        events:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
        if hasActs then
            events:RegisterEvent("CURSOR_CHANGED")
        end
        if not isGuild then
            events:RegisterEvent("BAG_UPDATE_COOLDOWN")
        end
        local GATHERED = {
            BAG_UPDATE_DELAYED = true,
            PLAYERBANKSLOTS_CHANGED = true,
            GET_ITEM_INFO_RECEIVED = true,
            GUILDBANKBAGSLOTS_CHANGED = true,
            GUILDBANK_UPDATE_TABS = true,
            GUILDBANK_UPDATE_MONEY = true,
            GUILDBANK_UPDATE_WITHDRAWMONEY = true,
            GUILDBANKLOG_UPDATE = true,
            GUILDBANK_UPDATE_TEXT = true,
        }
        if isBank then
            events:RegisterEvent("BAG_UPDATE_DELAYED")
            events:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
            events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
        elseif isGuild then
            for _, ev in ipairs({
                "GUILDBANKBAGSLOTS_CHANGED",
                "GUILDBANK_UPDATE_TABS",
                "GUILDBANK_UPDATE_MONEY",
                "GUILDBANK_UPDATE_WITHDRAWMONEY",
                "GUILDBANKLOG_UPDATE",
                "GUILDBANK_UPDATE_TEXT",
                "GET_ITEM_INFO_RECEIVED",
            }) do
                events:RegisterEvent(ev)
            end
        end
        events:SetScript("OnEvent", function(_, event)
            if event == "PLAYER_REGEN_ENABLED" then
                bags.addSlots()
            end
            if not f:IsShown() then
                return
            end
            if event == "BAG_UPDATE_COOLDOWN" then
                for _, r in ipairs(bags.rows or {}) do
                    if r:IsShown() and r.rec and r.rec.kind == "item" then
                        paintCooldown(r, r.rec.e)
                    end
                end
                return
            end
            if event == "CURSOR_CHANGED" then
                local held = filingDrag()
                if held ~= bags.sideDragging then
                    bags.sideDragging = held
                    bags.drawSide()
                end
                return
            end
            if GATHERED[event] then
                -- item info arrives one item at a time, so the redraws are gathered up
                if bags.pending then
                    return
                end
                bags.pending = true
                C_Timer.After(0.1, function()
                    bags.pending = nil
                    bags.update()
                end)
                return
            end
            if event == "PLAYER_MONEY" or event == "CURRENCY_DISPLAY_UPDATE" then
                bags.drawFoot()
            else
                bags.drawList()
            end
        end)
        place(f)
    end

    -- GF-10: a bag key in combat sometimes leaves the window shut; this records what each toggle did, for checks to read.
    local toggles = { count = 0 }

    function bags.toggle()
        bags.build()
        local f = bags.frame
        if f:IsShown() then
            f:Hide()
        else
            f:Show()
        end
        if kind == "bags" then
            toggles.count, toggles.lastAt = toggles.count + 1, time()
            toggles.lastResult = f:IsShown() and "shown" or "hidden"
            toggles.lastInCombat = InCombatLockdown() and true or false
        end
    end

    GoingForASongDebug = GoingForASongDebug or {}
    if kind == "bags" then
        function GoingForASongDebug.bagToggles()
            return {
                count = toggles.count,
                lastAt = toggles.lastAt,
                lastResult = toggles.lastResult,
                lastInCombat = toggles.lastInCombat,
            }
        end

        -- How Cheapest values the stack in one bag slot, line by line, for checking the numbers against the game.
        function GoingForASongDebug.worthOf(bag, slot)
            if type(bag) ~= "number" or type(slot) ~= "number" then
                return nil
            end
            local e = ns.readSlot(bag, slot)
            if not e then
                return nil
            end
            return BagLogic.worthLines(e, db().opts, ns.ahAge(e), Logic.plainMoney)
        end
    end

    -- the saved spot is in the window's own scale, so it is converted to keep the top-left corner where it was
    function bags.applyScale()
        local f = bags.frame
        if not f or bags.hosted then
            return
        end
        local old, new = f:GetScale() or 1, db().opts.bagScale or 1
        if old == new then
            return
        end
        local s = state()
        local pos = s.pos or defaultPos(old)
        s.pos = { left = pos.left * old / new, top = pos.top * old / new }
        place(f)
    end

    -- Inside the Activity panel the window fills its tab: the panel already carries the scale and the size
    function bags.hostIn(pane)
        local f = bags.frame
        if not f then
            return
        end
        bags.hosted = pane
        f:SetParent(pane)
        f:SetToplevel(false)
        if bags.sizer then
            bags.sizer:Hide()
        end
        f:SetScale(1)
        f:ClearAllPoints()
        f:SetAllPoints(pane)
    end

    local SMALL_W = 1860
    -- Inventory beside the Activity panel. The first time on a screen too narrow for both panels at full size,
    -- Inventory opens compact: 600 x 560, the sidebar as a rail, only Item, Vendor, Auction and Actions.
    function bags.applyLayout()
        local f = bags.frame
        if not (hasActs and f) then
            return
        end
        local s = state()
        if not s.newDesignOpened then
            s.newDesignOpened = true
            local ratio = (UIParent:GetEffectiveScale() or 1) / (f:GetEffectiveScale() or 1)
            if not s.size and UIParent:GetWidth() * ratio < SMALL_W then
                s.size, s.rail = { w = 600, h = 560 }, true
                s.hiddenCols = s.hiddenCols or {}
                for _, key in ipairs({ "tags", "ilvl", "count", "profit" }) do
                    s.hiddenCols[key] = true
                end
                place(f)
                bags.compactOpen = true
            end
        end
        if bags.historyBtn then
            bags.historyBtn:Show()
            bags.lockBtn:ClearAllPoints()
            bags.lockBtn:SetPoint("RIGHT", bags.historyBtn, "LEFT", -8, 0)
        end
        bags.update()
    end

    function bags.setShown(shown)
        bags.build()
        bags.frame:SetShown(shown)
    end
end

local bags, bank, guild = {}, {}, {}
ns.bags, ns.bank, ns.guild = bags, bank, guild
window(bags, "bags")
window(bank, "bank")
window(guild, "guild")
ns.updateBags, ns.toggleBags, ns.setBagsShown = bags.update, bags.toggle, bags.setShown
function ns.applyScale()
    for _, w in ipairs({ bags, bank, guild }) do
        w.applyScale()
    end
end

local recentWatch = CreateFrame("Frame")
recentWatch:RegisterEvent("PLAYER_ENTERING_WORLD")
recentWatch:RegisterEvent("BAG_UPDATE_DELAYED")
recentWatch:SetScript("OnEvent", function()
    bags.trackRecent()
end)

-- What the bag window was showing and why, for a check that cannot see the screen. itemID is optional.
function ns.viewState(itemID)
    local d = ns.db()
    local s = d.bags or {}
    local out = {
        now = time(),
        lastRescan = ns.lastRescan,
        lastUpdate = bags.lastUpdate,
        shown = bags.frame and bags.frame:IsShown() or false,
        area = s.area or "all",
        selected = s.selected,
        query = bags.query or "",
        footFilter = bags.footFilter,
        viewing = bags.viewing,
    }
    if not itemID then
        return out
    end
    out.itemID = itemID
    -- an amount kept back leaves the rest to sell and post, so only a whole-item protection counts as protected
    out.protected = d.ignore[itemID] ~= nil
    local keep = not out.protected and (d.keep[itemID] or 0) > 0 and d.keep[itemID] or nil
    out.keep = keep
    local held = 0
    local first, last = ns.bagRange()
    for bag = first, last do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            if C_Container.GetContainerItemID(bag, slot) == itemID then
                out.inBags = true
                local info = C_Container.GetContainerItemInfo(bag, slot)
                held = held + (info and info.stackCount or 1)
            end
        end
    end
    out.held = held
    out.spare = out.protected and 0 or math.max(0, held - (keep or 0))
    out.sellable = out.spare > 0
    for _, e in ipairs(bags.entries or {}) do
        if e.itemID == itemID then
            out.inScan, out.category = true, e.category
        end
    end
    for _, rec in ipairs(bags.data or {}) do
        if rec.kind == "item" and rec.e and rec.e.itemID == itemID then
            out.inList = true
        end
    end
    for _, b in ipairs(bags.sideButtons or {}) do
        if out.category and b:IsShown() and b.key == out.category then
            out.categoryInSidebar = true
        end
    end
    out.inList, out.inBags, out.inScan = out.inList or false, out.inBags or false, out.inScan or false
    out.categoryInSidebar = out.categoryInSidebar or false
    return out
end
GoingForASong_ViewState = ns.viewState

function ns.debugView(arg)
    local id = tonumber(arg) or (arg and tonumber(arg:match("item:(%d+)")))
    local v = ns.viewState(id)
    local keys = {
        "now",
        "lastRescan",
        "lastUpdate",
        "shown",
        "area",
        "selected",
        "query",
        "footFilter",
        "viewing",
        "itemID",
        "protected",
        "keep",
        "held",
        "spare",
        "sellable",
        "inBags",
        "inScan",
        "inList",
        "category",
        "categoryInSidebar",
    }
    local parts = {}
    for _, k in ipairs(keys) do
        if v[k] ~= nil then
            parts[#parts + 1] = k .. "=" .. tostring(v[k])
        end
    end
    print("|cff66ccffGoing for a Song:|r " .. table.concat(parts, ", "))
end
