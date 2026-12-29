local _, ns = ...
local Skin = ns.Skin

-- Other characters' bags and bank come from Syndicator, which saves every character's slots as it plays;
-- without it, only the bank copies this addon saved itself are known.
local function synd()
    local api = _G.Syndicator and _G.Syndicator.API
    return api and api.GetAllCharacters and api.GetByCharacterFullName and api or nil
end

-- Bags of an alt get bag numbers no real container has, so a lookup of a live slot finds nothing.
local FAKE_BAG = 1000

local function classColored(name, class)
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if color and color.colorStr then return "|c" .. color.colorStr .. name .. "|r" end
    return name
end

local function containers(c, kind)
    if kind == "bags" then return c.bags or {} end
    local out = {}
    for _, tab in ipairs(c.bankTabs or {}) do out[#out + 1] = tab.slots or {} end
    for _, bag in ipairs(c.bank or {}) do out[#out + 1] = bag end
    return out
end

local function hasItems(c, kind)
    for _, bag in ipairs(containers(c, kind)) do
        for _, s in ipairs(bag) do if s.itemID then return true end end
    end
    return false
end

local function myKey()
    local api = synd()
    return api and api.GetCurrentCharacter and api.GetCurrentCharacter() or nil
end

-- Another character's guild bank: the copies this addon saved on each character's visits, and any guild bank
-- Syndicator has seen; your own guild's copy is what the window already shows.
-- One entry per guild by its name: the newest copy a character saved here wins, then Syndicator's; your own
-- guild is the window's own entry.
local function otherGuilds()
    local out, byName = {}, {}
    local mine = GetGuildInfo and GetGuildInfo("player")
    for name, p in pairs(SaibaSelloutDB and SaibaSelloutDB.profiles or {}) do
        local saved = name ~= ns.me and p.guild and p.guild.saved
        local gname = saved and saved.guildName
        if gname and gname ~= mine and (not byName[gname] or (saved.at or 0) > byName[gname].at) then
            byName[gname] = { key = "gfas:" .. name, name = gname, title = gname, label = gname, at = saved.at or 0 }
        end
    end
    local api = synd()
    if api and api.GetAllGuilds and api.GetByGuildFullName then
        local mineKey = api.GetCurrentGuild and api.GetCurrentGuild()
        for _, key in ipairs(api.GetAllGuilds() or {}) do
            local g = key ~= mineKey and api.GetByGuildFullName(key)
            local any = false
            for _, tab in ipairs(g and g.bank or {}) do
                for _, s in ipairs(tab.slots or {}) do if s.itemID then any = true end end
            end
            local gname = g and (g.details and g.details.guild or key)
            if any and gname ~= mine and not byName[gname] then
                byName[gname] = { key = "sguild:" .. key, name = gname, title = gname, label = gname }
            end
        end
    end
    for _, entry in pairs(byName) do out[#out + 1] = entry end
    return out
end

function ns.otherCharacters(kind)
    local out = {}
    local api = synd()
    if kind == "guild" then
        out = otherGuilds()
    elseif api then
        local me = myKey()
        for _, key in ipairs(api.GetAllCharacters() or {}) do
            local c = api.GetByCharacterFullName(key)
            local d = c and c.details or {}
            if key ~= me and c and not d.hidden and hasItems(c, kind) then
                out[#out + 1] = { key = key, name = d.character or key:match("^[^-]+") or key, class = d.className }
            end
        end
    elseif kind == "bank" then
        for name, p in pairs(SaibaSelloutDB and SaibaSelloutDB.profiles or {}) do
            if name ~= ns.me and p.bank and p.bank.saved then out[#out + 1] = { key = "gfas:" .. name, name = name } end
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

function ns.characterLabel(key, kind)
    for _, k in ipairs(kind and { kind } or { "bags", "bank" }) do
        for _, c in ipairs(ns.otherCharacters(k)) do
            if c.key == key then return c.title or classColored(c.name, c.class) end
        end
    end
    return key
end

local function entryOf(s, bag, slot)
    local name, link, quality, ilvl, _, _, _, _, _, icon, sellPrice, classID = C_Item.GetItemInfo(s.itemLink or s.itemID)
    local e = {
        bag = bag, slot = slot, itemID = s.itemID, link = s.itemLink or link, name = name,
        quality = s.quality or quality or 1, icon = s.iconTexture or icon, count = s.itemCount or 1, ilvl = ilvl,
        classID = classID, vendorUnit = sellPrice, bound = s.isBound and true or false, boe = false, inSet = false,
    }
    e.ahUnit = ns.ahUnitPrice and ns.ahUnitPrice(e.link, e.itemID) or nil
    e.category, e.categoryName = ns.categoryOf(e.link or e.itemID)
    return e
end

-- Returns the alt's items, free slots and total slots, or nil when nothing is known of them.
local function rehydrate(saved)
    local out = {}
    for i, s in ipairs(saved.items or {}) do
        local e = {}
        for k, v in pairs(s) do e[k] = v end
        e.bag = FAKE_BAG
        local name, _, quality, _, _, _, _, _, _, icon, sellPrice = C_Item.GetItemInfo(e.link or e.itemID)
        e.name, e.quality, e.icon = e.name or name, e.quality or quality, e.icon or icon
        if e.vendorUnit == nil then e.vendorUnit = sellPrice end
        e.ahUnit = ns.ahUnitPrice and ns.ahUnitPrice(e.link, e.itemID) or nil
        local cat, catName = ns.categoryOf(e.link or e.itemID)
        if cat then e.category, e.categoryName = cat, catName end
        out[i] = e
    end
    return out
end

function ns.characterItems(key, kind)
    local own = key:match("^gfas:(.+)$")
    if own and kind == "guild" then
        local p = SaibaSelloutDB.profiles[own]
        local saved = p and p.guild and p.guild.saved
        if not saved then return nil end
        return rehydrate(saved), saved.free or 0, saved.total or 0
    end
    local guildKey = key:match("^sguild:(.+)$")
    if guildKey then
        local api = synd()
        local g = api and api.GetByGuildFullName(guildKey)
        if not g then return nil end
        local out, free, total = {}, 0, 0
        for t, tab in ipairs(g.bank or {}) do
            for slot, s in ipairs(tab.slots or {}) do
                total = total + 1
                if s.itemID then out[#out + 1] = entryOf(s, FAKE_BAG + t, slot) else free = free + 1 end
            end
        end
        return out, free, total
    end
    if own then
        local p = SaibaSelloutDB.profiles[own]
        local saved = p and p.bank and p.bank.saved
        if not saved then return nil end
        local out = {}
        for i, s in ipairs(saved.items or {}) do
            out[i] = entryOf({ itemID = s.itemID, itemLink = s.link, itemCount = s.count, iconTexture = s.icon,
                quality = s.quality, isBound = s.bound }, FAKE_BAG, i)
        end
        return out, saved.free or 0, saved.total or 0
    end
    local api = synd()
    local c = api and api.GetByCharacterFullName(key)
    if not c then return nil end
    local out, free, total = {}, 0, 0
    for b, bag in ipairs(containers(c, kind)) do
        for slot, s in ipairs(bag) do
            total = total + 1
            if s.itemID then out[#out + 1] = entryOf(s, FAKE_BAG + b, slot) else free = free + 1 end
        end
    end
    return out, free, total
end

function ns.characterMoney(key, kind)
    if kind == "guild" then
        local own = key:match("^gfas:(.+)$")
        local p = own and SaibaSelloutDB.profiles[own]
        if p then return p.guild and p.guild.saved and p.guild.saved.money end
        local api = synd()
        local g = api and api.GetByGuildFullName and api.GetByGuildFullName(key:match("^sguild:(.+)$") or "")
        return g and g.money
    end
    local api = synd()
    local c = api and not key:match("^gfas:") and api.GetByCharacterFullName(key)
    return c and c.money or nil
end

-- A small list of characters under the icon; the game's dropdown menus taint secure frames when opened from here.
local menu
local function row(i)
    local b = menu.rows[i]
    if b then return b end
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
    if menu:IsShown() and menu.owner == owner then menu:Hide() return end
    menu.owner = owner
    local own = kind == "guild" and ((GetGuildInfo and GetGuildInfo("player")) or "No guild") or w.myName()
    local list = { { key = nil, label = own .. "  |cff8898a8(" .. (kind == "guild" and "yours" or "you") .. ")|r" } }
    for _, c in ipairs(ns.otherCharacters(kind)) do list[#list + 1] = { key = c.key, label = c.label or classColored(c.name, c.class) } end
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
    for i = #list + 1, #menu.rows do menu.rows[i]:Hide() end
    local width = 160
    for i = 1, #list do width = math.max(width, menu.rows[i].text:GetStringWidth() + 24) end
    menu:SetSize(width, #list * 22 + 8)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -4)
    menu:Show()
end

function ns.buildSwitch(top, w, kind, place)
    local b = ns.iconButton(top, 134148, "Switch character", function(self) openMenu(self, w, kind) end, function()
        if #ns.otherCharacters(kind) == 0 then
            if kind == "guild" then return "No other character has visited a guild bank yet." end
            return synd() and "No other character has been seen yet." or "Install Syndicator to see your other characters."
        end
        if kind == "guild" then return "Shows the guild bank another character saw at their last visit." end
        return "Shows another character's " .. (kind == "bank" and "bank" or "bags") .. ", as they last left it."
    end)
    place(b)
    top:HookScript("OnHide", function() if menu and menu.owner == b then menu:Hide() end end)
    w.switchBtn = b
    return b
end

function ns.closeSwitchMenu() if menu then menu:Hide() end end
