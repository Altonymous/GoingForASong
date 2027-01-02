local _, ns = ...
local Buy, Skin = ns.buy, ns.Skin

Buy.FILTERS_H = 54
local SUGGEST_MAX = 8

local TYPES = {
    { "Weapons", 2 },
    { "Weapons, One-Handed Axes", 2, 0 },
    { "Weapons, Two-Handed Axes", 2, 1 },
    { "Weapons, Bows", 2, 2 },
    { "Weapons, Guns", 2, 3 },
    { "Weapons, One-Handed Maces", 2, 4 },
    { "Weapons, Two-Handed Maces", 2, 5 },
    { "Weapons, Polearms", 2, 6 },
    { "Weapons, One-Handed Swords", 2, 7 },
    { "Weapons, Two-Handed Swords", 2, 8 },
    { "Weapons, Staves", 2, 10 },
    { "Weapons, Fist Weapons", 2, 13 },
    { "Weapons, Daggers", 2, 15 },
    { "Weapons, Thrown", 2, 16 },
    { "Weapons, Crossbows", 2, 18 },
    { "Weapons, Wands", 2, 19 },
    { "Armor", 4 },
    { "Armor, Miscellaneous", 4, 0 },
    { "Armor, Cloth", 4, 1 },
    { "Armor, Leather", 4, 2 },
    { "Armor, Mail", 4, 3 },
    { "Armor, Plate", 4, 4 },
    { "Armor, Shields", 4, 6 },
    { "Containers", 1 },
    { "Consumables", 0 },
    { "Consumables, Potions", 0, 1 },
    { "Consumables, Elixirs", 0, 2 },
    { "Consumables, Flasks", 0, 3 },
    { "Consumables, Food", 0, 5 },
    { "Consumables, Bandages", 0, 7 },
    { "Trade Goods", 7 },
    { "Ammo", 6 },
    { "Recipes", 9 },
    { "Recipes, Leatherworking", 9, 1 },
    { "Recipes, Tailoring", 9, 2 },
    { "Recipes, Engineering", 9, 3 },
    { "Recipes, Blacksmithing", 9, 4 },
    { "Recipes, Cooking", 9, 5 },
    { "Recipes, Alchemy", 9, 6 },
    { "Recipes, First Aid", 9, 7 },
    { "Recipes, Enchanting", 9, 8 },
    { "Recipes, Fishing", 9, 9 },
    { "Quest Items", 12 },
    { "Miscellaneous", 15 },
}
Buy.TYPES = TYPES

function Buy.typeOf(key)
    for _, t in ipairs(TYPES) do
        if t[1] == key then
            return t
        end
    end
end

function Buy.typeLabel(key)
    local t = Buy.typeOf(key)
    return t and t[1] or key
end

function Buy.matchTypes(text)
    local out, low = {}, (text or ""):lower()
    if low == "" then
        return out
    end
    for _, t in ipairs(TYPES) do
        if t[1]:lower():find(low, 1, true) and #out < SUGGEST_MAX then
            out[#out + 1] = t[1]
        end
    end
    return out
end

local function label(parent, text, anchor, x)
    local fs = Skin.fs(parent, 12, "dim", "LEFT")
    fs:SetPoint("LEFT", anchor, anchor == parent and "LEFT" or "RIGHT", x, 0)
    fs:SetText(text)
    return fs
end

local function suggestions(f, box)
    local menu = CreateFrame("Frame", nil, f)
    menu:SetFrameStrata("DIALOG")
    menu:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -1)
    menu:SetSize(box:GetWidth() + 60, SUGGEST_MAX * 18 + 2)
    Skin.tex(menu, "BACKGROUND", "bg"):SetAllPoints()
    Skin.border(menu)
    menu.items = {}
    for i = 1, SUGGEST_MAX do
        local b = Skin.button(menu, "", box:GetWidth() + 58, 18, 11)
        b:SetPoint("TOPLEFT", menu, "TOPLEFT", 1, -1 - (i - 1) * 18)
        b.dumpName = "entry"
        b:SetScript("OnClick", function(self)
            Buy.setType(self.value)
            menu:Hide()
        end)
        menu.items[i] = b
    end
    menu:Hide()
    return menu
end

local function paintSuggestions(menu, text)
    local found = Buy.matchTypes(text)
    for i, b in ipairs(menu.items) do
        b.value = found[i] or false
        b.text:SetText(found[i] or "")
        b:SetShown(found[i] ~= nil)
    end
    menu:SetHeight(math.max(1, #found) * 18 + 2)
    menu:SetShown(#found > 0 and Buy.typedType ~= text)
    Buy.suggested = found
end

local function buildType(f)
    local l = label(f, "Type", f, 0)
    local box = Skin.textBox(f, 130, 40, 22)
    box:SetPoint("LEFT", l, "RIGHT", 6, 0)
    box.dumpName = "type"
    local menu = suggestions(f, box)
    box:SetScript("OnTextChanged", function(self, byUser)
        if byUser then
            Buy.typedType = false
            paintSuggestions(menu, self:GetText())
        end
    end)
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        local first = (Buy.suggested or {})[1]
        Buy.setType(self:GetText() == "" and false or first or false)
        menu:Hide()
    end)
    Buy.typeBox, Buy.typeMenu = box, menu
    return box
end

local function tick(parent, text, anchor, x)
    local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    c:SetSize(22, 22)
    c:SetPoint("LEFT", anchor, "RIGHT", x, 0)
    Skin.widget("check", c)
    c.dumpName = "tick"
    c.label = label(parent, text, c, 2)
    return c
end

local function stepper(parent, w, hi, anchor, x)
    local st = Skin.stepper(parent, w, 0, hi)
    st:SetPoint("LEFT", anchor, "RIGHT", x, 0)
    st:SetValue(0, true)
    return st
end

local function buildRowA(f)
    local box = buildType(f)
    Buy.usable = tick(f, "Usable by me, or within", box, 14)
    Buy.levelsAbove = stepper(f, 24, 20, Buy.usable.label, 6)
    local lv = label(f, "levels", Buy.levelsAbove, 4)
    local req = label(f, "Required level", lv, 14)
    Buy.minReq = stepper(f, 24, 99, req, 6)
    Buy.maxReq = stepper(f, 24, 99, label(f, "to", Buy.minReq, 4), 4)
end

local function buildCoins(f, anchor)
    Buy.priceCoins = {}
    local prev = anchor
    for i, most in ipairs({ 99999, 99, 99 }) do
        local st = stepper(f, i == 1 and 44 or 22, most, prev, i == 1 and 6 or 4)
        local coin = f:CreateTexture(nil, "OVERLAY")
        coin:SetSize(13, 13)
        coin:SetTexture(Buy.COIN[i])
        coin:SetPoint("LEFT", st, "RIGHT", 2, 0)
        Buy.priceCoins[i], st.coin = st, coin
        prev = coin
    end
    return prev
end

local function buildRowB(f)
    local row = CreateFrame("Frame", nil, f)
    row:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -30)
    row:SetPoint("RIGHT", f, "RIGHT")
    row:SetHeight(22)
    local il = label(row, "Item level", row, 0)
    Buy.minIlvl = stepper(row, 30, 999, il, 6)
    Buy.maxIlvl = stepper(row, 30, 999, label(row, "to", Buy.minIlvl, 4), 4)
    local coins = buildCoins(row, label(row, "Up to", Buy.maxIlvl, 14))
    local choices = { { false, "any" } }
    for q, name in ipairs(Buy.RARITY) do
        choices[#choices + 1] = { q - 1, name .. " and up" }
    end
    Buy.rarity = Skin.dropdown(row, 130, choices, function(v)
        Buy.rarity:SetValue(v)
    end)
    Buy.rarity:SetPoint("LEFT", label(row, "Rarity", coins, 14), "RIGHT", 6, 0)
    Buy.rarity:SetValue(false)
end

function Buy.buildFilters(pane, top)
    local f = CreateFrame("Frame", nil, pane)
    f:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -8)
    f:SetPoint("RIGHT", pane, "RIGHT", -8, 0)
    f:SetHeight(Buy.FILTERS_H)
    buildRowA(f)
    buildRowB(f)
    Buy.filters = f
    return f
end

function Buy.setType(key)
    Buy.typedType = key and key or ""
    Buy.typeKey = key or false
    Buy.typeBox:SetText(key or "")
end

local function num(st)
    local n = st.GetValue()
    return n > 0 and n or nil
end

function Buy.priceLimit()
    local c = Buy.priceCoins
    local n = c[1].GetValue() * 10000 + c[2].GetValue() * 100 + c[3].GetValue()
    return n > 0 and n or nil
end

function Buy.current()
    return {
        text = Buy.box:GetText() or "",
        exact = Buy.exactTick:GetChecked() and true or nil,
        typeKey = Buy.typeKey or nil,
        usable = Buy.usable:GetChecked() and true or nil,
        levelsAbove = Buy.usable:GetChecked() and num(Buy.levelsAbove) or nil,
        minReq = num(Buy.minReq),
        maxReq = num(Buy.maxReq),
        minIlvl = num(Buy.minIlvl),
        maxIlvl = num(Buy.maxIlvl),
        maxPrice = Buy.priceLimit(),
        rarity = Buy.rarity:GetValue() or nil,
    }
end

function Buy.setPrice(copper)
    local c = Buy.priceCoins
    copper = copper or 0
    c[1]:SetValue(math.floor(copper / 10000), true)
    c[2]:SetValue(math.floor(copper % 10000 / 100), true)
    c[3]:SetValue(copper % 100, true)
end

function Buy.apply(search)
    Buy.box:SetText(search.text or "")
    Buy.setExact(search.exact)
    Buy.setType(search.typeKey or false)
    Buy.usable:SetChecked(search.usable and true or false)
    Buy.levelsAbove:SetValue(search.levelsAbove or 0, true)
    Buy.minReq:SetValue(search.minReq or 0, true)
    Buy.maxReq:SetValue(search.maxReq or 0, true)
    Buy.minIlvl:SetValue(search.minIlvl or 0, true)
    Buy.maxIlvl:SetValue(search.maxIlvl or 0, true)
    Buy.setPrice(search.maxPrice)
    Buy.rarity:SetValue(search.rarity or false)
end

function Buy.clearFilters()
    Buy.apply({ text = Buy.box:GetText() or "" })
end
