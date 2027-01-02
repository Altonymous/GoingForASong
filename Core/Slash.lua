local _, ns = ...
local Logic = ns.Logic
local db = ns.db

function ns.debugRepair()
    local first, last = ns.bagRange()
    local found = 0
    for bag = first, last do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local damaged, cost, cur, max = ns.repairOf(bag, slot)
            if damaged then
                found = found + 1
                local info = C_Container.GetContainerItemInfo(bag, slot)
                local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
                print(
                    ("|cff66ccffGoing for a Song:|r %s durability %d/%d, repair %s (tooltip data repairCost: %s)"):format(
                        info and info.hyperlink or "?",
                        cur,
                        max,
                        cost and Logic.plainMoney(cost) or "unknown",
                        tostring(ok and type(data) == "table" and data.repairCost)
                    )
                )
            end
        end
    end
    if found == 0 then
        print("|cff66ccffGoing for a Song:|r no damaged gear in your bags.")
    end
end

SLASH_GOINGFORASONG1 = "/gfas"
local function togglePreview()
    local o = db().opts
    o.linkPreview = not o.linkPreview
    print(
        "|cff66ccffGoing for a Song:|r Ctrl+Shift+click "
            .. (
                o.linkPreview and "opens the chat box with the link, to check before sending."
                or "sends the link at once."
            )
    )
end

local SLASH = {
    {
        "^%s*bags",
        function()
            ns.toggleBags()
        end,
    },
    {
        "^%s*takeover",
        function()
            ns.offerTakeover()
        end,
    },
    { "^%s*preview", togglePreview },
    {
        "^%s*debug%s+screen",
        function()
            ns.Readout.run("screen")
        end,
    },
    {
        "^%s*debug%s+inventory",
        function()
            ns.Readout.run("inventory")
        end,
    },
    {
        "^%s*debug%s+places",
        function()
            ns.Readout.run("places")
        end,
    },
    {
        "^%s*debug%s+activity",
        function()
            ns.activity.debug()
        end,
    },
    {
        "^%s*debug%s+gameguild",
        function()
            ns.guildGameOnly()
        end,
    },
    {
        "^%s*debug%s+guild",
        function()
            ns.debugGuild()
        end,
    },
    {
        "^%s*debug%s+repair",
        function()
            ns.debugRepair()
        end,
    },
    {
        "^%s*debug%s+click",
        function()
            ns.bags.debugClicks()
        end,
    },
    {
        "^%s*debug%s+combat",
        function()
            ns.debugCombat()
        end,
    },
    {
        "^%s*debug%s+view",
        function(input)
            ns.debugView(input:match("^%s*debug%s+view%s*(.-)%s*$"))
        end,
    },
    {
        "^%s*debug%s*$",
        function()
            ns.debugStatus()
        end,
    },
}

SlashCmdList.GOINGFORASONG = function(input)
    input = input or ""
    for _, command in ipairs(SLASH) do
        if input:match(command[1]) then
            return command[2](input)
        end
    end
end

local function say(s)
    print("|cff66ccffGoing for a Song:|r " .. s)
end

local API_NAMES = {
    "C_CurrencyInfo.GetCoinTextureString",
    "GetCoinTextureString",
    "GetItemInfo",
    "GetItemCount",
    "GetItemCooldown",
    "PutItemInBackpack",
    "PutInBackpack",
    "C_MerchantFrame.GetItemInfo",
    "GetMerchantItemInfo",
    "C_Container.ShowContainerSellCursor",
    "ShowContainerSellCursor",
}

local function apiExists(path)
    local v = _G
    for part in path:gmatch("[^.]+") do
        v = type(v) == "table" and v[part] or nil
    end
    return v ~= nil
end

function ns.debugStatus()
    say("market " .. ns.ruleKey())
    local found = {}
    for _, name in ipairs(API_NAMES) do
        found[#found + 1] = name .. (apiExists(name) and " yes" or " no")
    end
    say("api: " .. table.concat(found, ", "))
    local read = C_MerchantFrame and C_MerchantFrame.GetItemInfo
    local info = read and MerchantFrame and MerchantFrame:IsShown() and read(1)
    if type(info) == "table" then
        local keys = {}
        for k in pairs(info) do
            keys[#keys + 1] = tostring(k)
        end
        table.sort(keys)
        say("merchant item 1 keys: " .. table.concat(keys, ", "))
    end
end

local function secureChildren(frame)
    local found = 0
    for _, c in ipairs({ frame:GetChildren() }) do
        local _, explicit = c:IsProtected()
        if explicit then
            found = found + 1
            say("secure inside: " .. (c:GetDebugName() or "?"))
        end
        found = found + secureChildren(c)
    end
    return found
end

local function inWindow(f, r)
    while r do
        if r == f then
            return true
        end
        r = r.GetParent and r:GetParent()
    end
end

local function pinnedInside(f, name)
    local found = 0
    local b = _G[name]
    if b and b.GetNumPoints then
        for i = 1, b:GetNumPoints() do
            local _, to = b:GetPoint(i)
            if inWindow(f, to) then
                found = found + 1
                say(name .. " is pinned to " .. (to.GetDebugName and to:GetDebugName() or "?"))
            end
        end
    end
    return found
end

function ns.debugCombat()
    local f = _G.GoingForASongBags
    if not f then
        return say("bag window not built yet; open it once first.")
    end
    local locked = f:IsProtected()
    say(
        "in combat: "
            .. tostring(InCombatLockdown() and true or false)
            .. ", bag window locked: "
            .. tostring(locked and true or false)
    )
    local found = secureChildren(f)
    for _, name in ipairs({ "GoingForASongHearth", "FojjiCoreQuickDisenchant" }) do
        found = found + pinnedInside(f, name)
    end
    if found == 0 then
        say(locked and "locked, but no cause found." or "nothing locking it.")
    end
end
