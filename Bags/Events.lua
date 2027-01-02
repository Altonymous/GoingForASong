local _, ns = ...
local Win = ns.BagWin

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
local GUILD_EVENTS = {
    "GUILDBANKBAGSLOTS_CHANGED",
    "GUILDBANK_UPDATE_TABS",
    "GUILDBANK_UPDATE_MONEY",
    "GUILDBANK_UPDATE_WITHDRAWMONEY",
    "GUILDBANKLOG_UPDATE",
    "GUILDBANK_UPDATE_TEXT",
    "GET_ITEM_INFO_RECEIVED",
}

local function register(bags, events)
    events:RegisterEvent("PLAYER_MONEY")
    events:RegisterEvent("ITEM_LOCK_CHANGED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
    if bags.hasActs then
        events:RegisterEvent("CURSOR_CHANGED")
    end
    if not bags.isGuild then
        events:RegisterEvent("BAG_UPDATE_COOLDOWN")
    end
    if bags.isBank then
        events:RegisterEvent("BAG_UPDATE_DELAYED")
        events:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
        events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    elseif bags.isGuild then
        for _, ev in ipairs(GUILD_EVENTS) do
            events:RegisterEvent(ev)
        end
    end
end

local function paintCooldowns(bags)
    for _, r in ipairs(bags.rows or {}) do
        if r:IsShown() and r.rec and r.rec.kind == "item" then
            Win.paintCooldown(bags, r, r.rec.e)
        end
    end
end

local function cursorChanged(bags)
    local held = Win.filingDrag()
    if held ~= bags.sideDragging then
        bags.sideDragging = held
        bags.drawSide()
    end
end

local function gathered(bags)
    if bags.pending then
        return
    end
    bags.pending = true
    C_Timer.After(0.1, function()
        bags.pending = nil
        bags.update()
    end)
end

local function onEvent(bags, f, event)
    if event == "PLAYER_REGEN_ENABLED" then
        bags.addSlots()
    end
    if not f:IsShown() then
        return
    end
    if event == "BAG_UPDATE_COOLDOWN" then
        return paintCooldowns(bags)
    end
    if event == "CURSOR_CHANGED" then
        return cursorChanged(bags)
    end
    if GATHERED[event] then
        return gathered(bags)
    end
    if event == "PLAYER_MONEY" or event == "CURRENCY_DISPLAY_UPDATE" then
        bags.drawFoot()
    else
        bags.drawList()
    end
end

function Win.frameEvents(bags, f)
    local events = CreateFrame("Frame", nil, f)
    register(bags, events)
    events:SetScript("OnEvent", function(_, event)
        onEvent(bags, f, event)
    end)
end
