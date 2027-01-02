local _, ns = ...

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

function ns.isReagent(itemID)
    local getInfo = C_Item and C_Item.GetItemInfo or _G.GetItemInfo
    return getInfo and select(17, getInfo(itemID)) == true or false
end

local rowOfButton = ns.BagShared.rowOfButton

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

local bags, bank, guild = {}, {}, {}
ns.bags, ns.bank, ns.guild = bags, bank, guild
ns.bagWindow(bags, "bags")
ns.bagWindow(bank, "bank")
ns.bagWindow(guild, "guild")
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

local function windowView(d)
    local s = d.bags or {}
    return {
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
end

local function heldInBags(itemID)
    local held, found = 0, nil
    local first, last = ns.bagRange()
    for bag = first, last do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            if C_Container.GetContainerItemID(bag, slot) == itemID then
                found = true
                local info = C_Container.GetContainerItemInfo(bag, slot)
                held = held + (info and info.stackCount or 1)
            end
        end
    end
    return held, found
end

local function shownIn(out, itemID)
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
end

function ns.viewState(itemID)
    local d = ns.db()
    local out = windowView(d)
    if not itemID then
        return out
    end
    out.itemID = itemID
    out.protected = d.ignore[itemID] ~= nil
    local keep = not out.protected and (d.keep[itemID] or 0) > 0 and d.keep[itemID] or nil
    out.keep = keep
    local held, found = heldInBags(itemID)
    out.inBags = found
    out.held = held
    out.spare = out.protected and 0 or math.max(0, held - (keep or 0))
    out.sellable = out.spare > 0
    shownIn(out, itemID)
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
