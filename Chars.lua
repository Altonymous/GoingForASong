local _, ns = ...
local Skin = ns.Skin

-- Every character's bags and bank, and every guild bank, come from Syndicator, which saves their slots as each
-- character plays; this addon keeps no copies of its own.
local function synd()
    local api = _G.Syndicator and _G.Syndicator.API
    return api and api.GetAllCharacters and api.GetByCharacterFullName and api or nil
end
ns.hasSyndicator = function()
    return synd() ~= nil
end

-- Bags of an alt get bag numbers no real container has, so a lookup of a live slot finds nothing.
local FAKE_BAG = 1000

local function classColored(name, class)
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if color and color.colorStr then
        return "|c" .. color.colorStr .. name .. "|r"
    end
    return name
end

local function containers(c, kind)
    if kind == "bags" then
        return c.bags or {}
    end
    local out = {}
    for _, tab in ipairs(c.bankTabs or {}) do
        out[#out + 1] = tab.slots or {}
    end
    for _, bag in ipairs(c.bank or {}) do
        out[#out + 1] = bag
    end
    return out
end

local function hasItems(c, kind)
    for _, bag in ipairs(containers(c, kind)) do
        for _, s in ipairs(bag) do
            if s.itemID then
                return true
            end
        end
    end
    return false
end

local function myKey()
    local api = synd()
    return api and api.GetCurrentCharacter and api.GetCurrentCharacter() or nil
end

local function myGuildKey()
    local api = synd()
    return api and api.GetCurrentGuild and api.GetCurrentGuild() or nil
end

local function guildData(key)
    local api = synd()
    return api and api.GetByGuildFullName and key and api.GetByGuildFullName(key) or nil
end

-- every guild bank Syndicator has seen but your own, which is the window's own entry
local function otherGuilds()
    local out = {}
    local api = synd()
    if not (api and api.GetAllGuilds) then
        return out
    end
    local mine = myGuildKey()
    for _, key in ipairs(api.GetAllGuilds() or {}) do
        local g = key ~= mine and guildData(key)
        if g and not (g.details and g.details.hidden) and (g.details and g.details.visited or #(g.bank or {}) > 0) then
            local gname = g.details and g.details.guild or key
            out[#out + 1] = { key = key, name = gname, title = gname, label = gname }
        end
    end
    return out
end

function ns.otherCharacters(kind)
    if kind == "guild" then
        local out = otherGuilds()
        table.sort(out, function(a, b)
            return a.name < b.name
        end)
        return out
    end
    local out = {}
    local api = synd()
    if not api then
        return out
    end
    local me = myKey()
    for _, key in ipairs(api.GetAllCharacters() or {}) do
        local c = api.GetByCharacterFullName(key)
        local d = c and c.details or {}
        if key ~= me and c and not d.hidden and hasItems(c, kind) then
            out[#out + 1] = { key = key, name = d.character or key:match("^[^-]+") or key, class = d.className }
        end
    end
    table.sort(out, function(a, b)
        return a.name < b.name
    end)
    return out
end

function ns.characterLabel(key, kind)
    for _, k in ipairs(kind and { kind } or { "bags", "bank" }) do
        for _, c in ipairs(ns.otherCharacters(k)) do
            if c.key == key then
                return c.title or classColored(c.name, c.class)
            end
        end
    end
    return key
end

local function entryOf(s, bag, slot)
    local name, link, quality, ilvl, _, _, _, _, _, icon, sellPrice, classID =
        C_Item.GetItemInfo(s.itemLink or s.itemID)
    local e = {
        bag = bag,
        slot = slot,
        itemID = s.itemID,
        link = s.itemLink or link,
        name = name,
        quality = s.quality or quality or 1,
        icon = s.iconTexture or icon,
        count = s.itemCount or 1,
        ilvl = ilvl,
        classID = classID,
        vendorUnit = sellPrice,
        bound = s.isBound and true or false,
        boe = false,
        inSet = false,
    }
    e.ahUnit = ns.ahUnitPrice and ns.ahUnitPrice(e.link, e.itemID) or nil
    e.category, e.categoryName = ns.categoryOf(e.link or e.itemID)
    e.unusable = ns.cannotUseLink(e.link)
    return e
end

local function fromSlots(bags)
    local out, free, total = {}, 0, 0
    for b, bag in ipairs(bags) do
        for slot, s in ipairs(bag) do
            total = total + 1
            if s.itemID then
                out[#out + 1] = entryOf(s, FAKE_BAG + b, slot)
            else
                free = free + 1
            end
        end
    end
    return out, free, total
end

-- Returns the items, free slots and total slots Syndicator last saw, or nil when it knows nothing of them.
-- A nil key is your own character, or your own guild for the guild bank.
function ns.characterItems(key, kind)
    if kind == "guild" then
        local g = guildData(key or myGuildKey())
        if not g then
            return nil
        end
        local tabs = {}
        for t, tab in ipairs(g.bank or {}) do
            tabs[t] = tab.slots or {}
        end
        return fromSlots(tabs)
    end
    local api = synd()
    local c = api and api.GetByCharacterFullName(key or myKey() or "")
    if not c then
        return nil
    end
    return fromSlots(containers(c, kind))
end

-- Syndicator keeps no time of a visit, so the time alone is saved here, account-wide, by its Syndicator key.
local function visits(kind)
    if not SaibaSelloutDB then
        return {}
    end
    SaibaSelloutDB.lastVisit = SaibaSelloutDB.lastVisit or {}
    SaibaSelloutDB.lastVisit[kind] = SaibaSelloutDB.lastVisit[kind] or {}
    return SaibaSelloutDB.lastVisit[kind]
end

function ns.noteVisit(kind)
    local key = kind == "guild" and myGuildKey() or myKey()
    if key then
        visits(kind)[key] = time()
    end
end

function ns.visitText(key, kind)
    local t = visits(kind)[key or (kind == "guild" and myGuildKey() or myKey()) or ""]
    if not t then
        return "Last visit: unknown"
    end
    return "Last visit: " .. date("%b ", t) .. tonumber(date("%d", t)) .. date(", %H:%M", t)
end

function ns.characterMoney(key, kind)
    if kind == "guild" then
        local g = guildData(key or myGuildKey())
        return g and g.money
    end
    local api = synd()
    local c = api and api.GetByCharacterFullName(key or myKey() or "")
    return c and c.money or nil
end

-- A small list of characters under the icon; the game's dropdown menus taint secure frames when opened from here.
local menu
local function row(i)
    local b = menu.rows[i]
    if b then
        return b
    end
    b = CreateFrame("Button", nil, menu)
    b:SetHeight(22)
    b:SetPoint("TOPLEFT", menu, "TOPLEFT", 4, -4 - (i - 1) * 22)
    b:SetPoint("RIGHT", menu, "RIGHT", -4, 0)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.1)
    b.text = Skin.fs(b, 13, "text", "LEFT")
    b.text:SetPoint("LEFT", 8, 0)
    b.text:SetPoint("RIGHT", -8, 0)
    menu.rows[i] = b
    return b
end

local function openMenu(owner, w, kind)
    if not menu then
        menu = CreateFrame("Frame", nil, UIParent)
        menu:SetFrameStrata("DIALOG")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        menu.bg = Skin.tex(menu, "BACKGROUND", "bg")
        menu.bg:SetAllPoints()
        Skin.border(menu)
        menu.rows = {}
        menu:Hide()
    end
    if menu:IsShown() and menu.owner == owner then
        menu:Hide()
        return
    end
    menu.owner = owner
    local own = kind == "guild" and ((GetGuildInfo and GetGuildInfo("player")) or "No guild") or w.myName()
    local list = { { key = nil, label = own } }
    for _, c in ipairs(ns.otherCharacters(kind)) do
        list[#list + 1] = { key = c.key, label = c.label or classColored(c.name, c.class) }
    end
    for i, item in ipairs(list) do
        local b = row(i)
        b.text:SetText((w.viewing == item.key and "|cffffd100>|r " or "   ") .. item.label)
        b:SetScript("OnClick", function()
            menu:Hide()
            w.viewing = item.key
            w.offset = 0
            w.update()
        end)
        b:Show()
    end
    for i = #list + 1, #menu.rows do
        menu.rows[i]:Hide()
    end
    local width = 160
    for i = 1, #list do
        width = math.max(width, menu.rows[i].text:GetStringWidth() + 24)
    end
    menu:SetSize(width, #list * 22 + 8)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -4)
    menu:Show()
end

function ns.buildSwitch(top, w, kind, place)
    local b = ns.iconButton(top, 134148, "Switch character", function(self)
        openMenu(self, w, kind)
    end, function()
        if #ns.otherCharacters(kind) == 0 then
            if not synd() then
                return "Install Syndicator to see your other characters."
            end
            if kind == "guild" then
                return "Syndicator has seen no other guild bank yet."
            end
            return "No other character has been seen yet."
        end
        if kind == "guild" then
            return "Shows the guild bank another character saw at their last visit."
        end
        return "Shows another character's " .. (kind == "bank" and "bank" or "bags") .. ", as they last left it."
    end)
    place(b)
    top:HookScript("OnHide", function()
        if menu and menu.owner == b then
            menu:Hide()
        end
    end)
    w.switchBtn = b
    return b
end

function ns.closeSwitchMenu()
    if menu then
        menu:Hide()
    end
end
