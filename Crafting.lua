local _, ns = ...
local Logic = ns.Logic

local Crafting = {}
ns.Crafting = Crafting

local DAY = 86400
local GREY = "|cff9d9d9d"

local function usable(v)
    return v ~= nil and not (issecretvalue and issecretvalue(v))
end

-- The game tells a vendor's price only while its window is open, so what was seen is kept.
function Crafting.recordMerchant(store, now)
    if not (GetMerchantNumItems and GetMerchantItemInfo and GetMerchantItemID) then
        return
    end
    for i = 1, GetMerchantNumItems() do
        local itemID = GetMerchantItemID(i)
        local _, _, price, stack, _, _, _, extendedCost = GetMerchantItemInfo(i)
        if usable(itemID) and usable(price) and type(price) == "number" and price > 0 and not extendedCost then
            store[itemID] = { unitPrice = price / math.max(1, stack or 1), seenAt = now }
        end
    end
end

-- reagents: { { itemID, quantity } }; product: { itemID, link, count }
-- look: { auction(link, itemID) -> unit, seenAt; vendorBuy(itemID) -> unit; vendorSell(itemID) -> unit; now }
function Crafting.summary(reagents, product, look)
    local cost, unpriced, oldest = 0, 0, nil
    local function age(at)
        if at and (not oldest or at < oldest) then
            oldest = at
        end
    end
    for _, r in ipairs(reagents) do
        local unit, at = look.auction(nil, r.itemID)
        local vendor = look.vendorBuy(r.itemID)
        if vendor and (not unit or vendor <= unit) then
            unit, at = vendor, nil
        end
        if unit and unit > 0 then
            cost = cost + unit * r.quantity
            age(at)
        else
            unpriced = unpriced + 1
        end
    end
    local sells, sellsAt, cut
    local unit, at = look.auction(product.link, product.itemID)
    if unit and unit > 0 then
        sells, sellsAt, cut = unit * product.count, at, Logic.AH_CUT
    else
        local vendor = look.vendorSell(product.itemID)
        if vendor and vendor > 0 then
            sells, cut = vendor * product.count, 0
        end
    end
    local out = { cost = cost, unpriced = unpriced, sells = sells }
    if sells then
        out.profit = math.floor(sells * (1 - cut) - cost)
    end
    local stale = function(t)
        return t and look.now - t > DAY
    end
    out.costAge = stale(oldest) and look.now - oldest or nil
    out.sellsAge = stale(sellsAt) and look.now - sellsAt or nil
    return out
end

local function days(seconds)
    local d = math.floor(seconds / DAY)
    return d == 1 and "1 day old" or (d .. " days old")
end

-- { label, value, colour } rows; colour "good", "bad" or nil (white)
-- loss(n), when given, formats a negative amount itself, so its minus can sit beside the digits inside a padded field
function Crafting.lines(s, money, loss)
    local out = {}
    local costAge = s.costAge and ("  " .. GREY .. days(s.costAge) .. "|r") or ""
    local floor = s.unpriced > 0 and (GREY .. "at least|r ") or ""
    out[#out + 1] = { "Cost to craft" .. costAge, floor .. money(s.cost) }
    if s.unpriced > 0 then
        out[#out + 1] = {
            GREY .. (s.unpriced == 1 and "1 reagent has no price" or (s.unpriced .. " reagents have no price")) .. "|r",
            "",
        }
    end
    if s.sells then
        local sellsAge = s.sellsAge and ("  " .. GREY .. days(s.sellsAge) .. "|r") or ""
        out[#out + 1] = { "Sells for" .. sellsAge, money(s.sells) }
        local p = s.profit
        local cap = s.unpriced > 0 and p >= 0 and (GREY .. "at most|r ") or ""
        local text = p < 0 and (loss and loss(p) or ("-" .. money(-p))) or (cap .. money(p))
        -- with a reagent unpriced the cost is a floor, so a loss is certain but a gain is not
        local colour = p < 0 and "bad" or (s.unpriced == 0 and "good" or nil)
        out[#out + 1] = { "Profit, after the cut", text, colour }
    else
        out[#out + 1] = { "Sells for", GREY .. "no price seen|r" }
    end
    return out
end

local function vendorStore()
    local d = ns.db and ns.db()
    if not d then
        return {}
    end
    d.vendorBuy = d.vendorBuy or {}
    return d.vendorBuy
end

local function look()
    return {
        now = time(),
        auction = function(link, itemID)
            if not ns.marketPrice then
                return nil
            end
            local unit, _, at = ns.marketPrice(link, itemID)
            return unit, at
        end,
        vendorBuy = function(itemID)
            local hit = vendorStore()[itemID]
            return hit and hit.unitPrice
        end,
        vendorSell = function(itemID)
            local v = select(11, C_Item.GetItemInfo(itemID))
            return type(v) == "number" and v or nil
        end,
    }
end

function Crafting.read(form)
    local info = form.GetRecipeInfo and form:GetRecipeInfo()
    if not (info and info.recipeID and C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic) then
        return nil
    end
    local level = form.GetCurrentRecipeLevel and form:GetCurrentRecipeLevel()
    local schematic = C_TradeSkillUI.GetRecipeSchematic(info.recipeID, false, level)
    if not (schematic and schematic.reagentSlotSchematics) then
        return nil
    end
    local reagents = {}
    for _, slot in ipairs(schematic.reagentSlotSchematics) do
        -- optional and finishing slots change the result, not the cost of the craft itself
        local basic = not (Enum and Enum.CraftingReagentType) or slot.reagentType == Enum.CraftingReagentType.Basic
        local first = slot.reagents and slot.reagents[1]
        if basic and first and first.itemID then
            reagents[#reagents + 1] = { itemID = first.itemID, quantity = slot.quantityRequired or 1 }
        end
    end
    if #reagents == 0 then
        return nil
    end
    local made = math.max(1, schematic.quantityMin or 1)
    local product = { itemID = schematic.outputItemID, count = made }
    if C_TradeSkillUI.GetRecipeOutputItemData then
        local ok, data = pcall(C_TradeSkillUI.GetRecipeOutputItemData, info.recipeID)
        if ok and type(data) == "table" then
            product.link, product.itemID = data.hyperlink, product.itemID or data.itemID
        end
    end
    if not product.itemID then
        return nil
    end
    return reagents, product
end

local ROWS = 4
local panel

local function build(form)
    panel = CreateFrame("Frame", nil, form)
    panel:SetSize(300, ROWS * 16)
    panel.rows = {}
    for i = 1, ROWS do
        local l = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        local r = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l:SetPoint("TOPLEFT", 0, -(i - 1) * 16)
        r:SetPoint("TOPRIGHT", 0, -(i - 1) * 16)
        r:SetJustifyH("RIGHT")
        panel.rows[i] = { l, r }
    end
end

-- The window's own reagent name text, so the lines wear whatever font the window has, skinned or plain.
local function windowFont(form)
    local function font(fs)
        return type(fs) == "table" and fs.GetFont and fs:GetFont() and fs or nil
    end
    if type(form.reagentSlots) == "table" then
        for _, list in pairs(form.reagentSlots) do
            if type(list) == "table" then
                for _, slot in ipairs(list) do
                    local hit = type(slot) == "table" and font(slot.Name)
                    if hit then
                        return hit
                    end
                end
            end
        end
    end
    if form.Reagents and form.Reagents.GetChildren then
        for _, child in ipairs({ form.Reagents:GetChildren() }) do
            local hit = type(child) == "table" and font(child.Name)
            if hit then
                return hit
            end
        end
    end
    return font(form.Description)
end

local function restyle(form)
    local src = windowFont(form)
    local face, size, flags
    if src then
        face, size, flags = src:GetFont()
    end
    Crafting.panelFont = face and { face, size, flags } or nil
    local step = (size or 12) + 4
    local gold = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }
    for i, row in ipairs(panel.rows) do
        if face then
            row[1]:SetFont(face, size, flags)
            row[2]:SetFont(face, size, flags)
        end
        row[1]:ClearAllPoints()
        row[2]:ClearAllPoints()
        row[1]:SetPoint("TOPLEFT", 0, -(i - 1) * step)
        row[2]:SetPoint("TOPRIGHT", 0, -(i - 1) * step)
        row[1]:SetTextColor(gold.r, gold.g, gold.b)
    end
    panel:SetHeight(ROWS * step)
    local T = ns.Tooltip
    local digit = T and T.digitWidthOf and T.digitWidthOf(panel.rows[1][2])
    if not (T and T.column) then
        return Logic.plainMoney
    end
    local function column(n)
        return T.column(n, digit)
    end
    return column, column
end

local function place(form)
    panel:ClearAllPoints()
    local below = form.Reagents
    local extra = type(form.extraSlotFrames) == "table" and form.extraSlotFrames or {}
    for _, f in ipairs({ form.OptionalReagents, unpack(extra) }) do
        if
            type(f) == "table"
            and f.IsShown
            and f:IsShown()
            and f.GetBottom
            and below
            and below.GetBottom
            and f:GetBottom()
            and below:GetBottom()
            and f:GetBottom() < below:GetBottom()
        then
            below = f
        end
    end
    if below then
        panel:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -8)
    else
        panel:SetPoint("BOTTOMLEFT", form, "BOTTOMLEFT", 20, 40)
    end
end

function Crafting.update(form)
    if not panel then
        return
    end
    local opts = ns.db and ns.db() and ns.db().opts
    local reagents, product
    if (not opts or opts.craftCost ~= false) and ns.marketPrice then
        reagents, product = Crafting.read(form)
    end
    if not reagents then
        panel:Hide()
        return
    end
    local rows = Crafting.lines(Crafting.summary(reagents, product, look()), restyle(form))
    for i, row in ipairs(panel.rows) do
        local line = rows[i]
        row[1]:SetText(line and line[1] or "")
        row[2]:SetText(line and line[2] or "")
        local c = line and line[3]
        if c == "good" then
            row[2]:SetTextColor(0.12, 1, 0)
        elseif c == "bad" then
            row[2]:SetTextColor(1, 0.38, 0.38)
        else
            row[2]:SetTextColor(1, 1, 1)
        end
    end
    place(form)
    panel:Show()
    Crafting.shown = #rows
end

function Crafting.attach()
    local form = ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.SchematicForm
    if not form or Crafting.attached then
        return
    end
    Crafting.attached = true
    build(form)
    local function update()
        Crafting.update(form)
    end
    -- Init rather than an event: the event can fire before the form has finished laying out a recipe
    hooksecurefunc(form, "Init", update)
    if form.RegisterCallback and ProfessionsRecipeSchematicFormMixin and ProfessionsRecipeSchematicFormMixin.Event then
        form:RegisterCallback(ProfessionsRecipeSchematicFormMixin.Event.AllocationsModified, update, panel)
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("MERCHANT_SHOW")
f:SetScript("OnEvent", function(_, event, name)
    if event == "MERCHANT_SHOW" then
        Crafting.recordMerchant(vendorStore(), time())
    elseif event == "PLAYER_LOGIN" or name == "Blizzard_Professions" then
        Crafting.attach()
    end
end)
