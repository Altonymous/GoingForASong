local _, ns = ...
local guild = ns.guild
local Guild = ns.Guild
local numTabs, moneyTab, tabInfo, say = Guild.numTabs, Guild.moneyTab, Guild.tabInfo, Guild.say

local gameOnly = false
local hooked = false
local function conceal()
    local gb = _G.GuildBankFrame
    if not gb or gameOnly then
        return
    end
    gb:SetAlpha(0)
    gb:SetScale(0.01)
    gb:EnableMouse(false)
    if not hooked then
        hooked = true
        gb:HookScript("OnShow", conceal)
    end
end
function ns.guildGameOnly()
    gameOnly = true
    local gb = _G.GuildBankFrame
    if gb then
        gb:SetAlpha(1)
        gb:SetScale(1)
        gb:EnableMouse(true)
    end
    if guild.frame then
        guild.frame:Hide()
    end
    ns.alert("Going for a Song: the game's own guild bank is back until you reload.")
end

local closing, closed
local GUILD_BANKER = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.GuildBanker
local openedAs

function ns.guildClosedByWindow()
    if closing or not ns.guildOpen then
        return
    end
    local kind = openedAs or GUILD_BANKER
    if C_PlayerInteractionManager and C_PlayerInteractionManager.ClearInteraction and kind then
        C_PlayerInteractionManager.ClearInteraction(kind)
    end
    if _G.CloseGuildBankFrame then
        _G.CloseGuildBankFrame()
    end
    guild.openedBags = nil
    closed()
end

local function queryAll()
    for t = 1, numTabs() do
        if tabInfo(t).viewable then
            QueryGuildBankTab(t)
            if QueryGuildBankLog then
                QueryGuildBankLog(t)
            end
            if QueryGuildBankText then
                QueryGuildBankText(t)
            end
        end
    end
    if QueryGuildBankLog then
        QueryGuildBankLog(moneyTab())
    end
end

local trace = {}
local function note(event, arg)
    local talk = C_PlayerInteractionManager and C_PlayerInteractionManager.IsInteractingWithNpcOfType
    local gb = _G.GuildBankFrame
    trace[#trace + 1] = date("%H:%M:%S")
        .. " "
        .. event:gsub("PLAYER_INTERACTION_MANAGER_FRAME_", "PIM_")
        .. (arg ~= nil and (" " .. tostring(arg)) or "")
        .. " |cff8898a8talk "
        .. tostring(talk and GUILD_BANKER and talk(GUILD_BANKER))
        .. " frame "
        .. tostring(gb and gb:IsShown())
        .. " open "
        .. tostring(ns.guildOpen)
        .. "|r"
    if #trace > 20 then
        table.remove(trace, 1)
    end
end

local function opened()
    note(gameOnly and "game's open" or "our open")
    if gameOnly then
        return
    end
    ns.guildOpen = true
    guild.tab, guild.viewing = nil, nil
    conceal()
    local bagsFrame = ns.bags.frame
    guild.openedBags = not (bagsFrame and bagsFrame:IsShown())
    if guild.openedBags then
        ns.setBagsShown(true)
    end
    guild.setShown(true)
    queryAll()
    ns.noteVisit("guild")
end

function closed()
    note("our close")
    if ns.guildOpen then
        ns.noteVisit("guild")
    end
    ns.guildOpen = false
    openedAs = nil
    closing = true
    if guild.frame then
        guild.frame:Hide()
    end
    closing = false
    if guild.openedBags then
        ns.setBagsShown(false)
    end
    guild.openedBags = nil
end

function ns.debugGuild()
    say(
        "guild bank: open "
            .. tostring(ns.guildOpen)
            .. ", opened as "
            .. tostring(openedAs)
            .. ", GuildBanker "
            .. tostring(GUILD_BANKER)
            .. ", frame "
            .. tostring(_G.GuildBankFrame ~= nil)
            .. (_G.GuildBankFrame and (" shown " .. tostring(_G.GuildBankFrame:IsShown())) or "")
    )
    local talk = C_PlayerInteractionManager and C_PlayerInteractionManager.IsInteractingWithNpcOfType
    if talk and GUILD_BANKER then
        say("talking to the guild banker: " .. tostring(talk(GUILD_BANKER)))
    end
    for _, line in ipairs(trace) do
        print("  " .. line)
    end
end

local lastShown
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW")
f:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE")
f:RegisterEvent("GUILDBANKFRAME_OPENED")
f:RegisterEvent("GUILDBANKFRAME_CLOSED")
local function onShown(arg)
    lastShown = arg
    if arg == GUILD_BANKER then
        openedAs = arg
        if not ns.guildOpen then
            opened()
        end
    elseif ns.guildOpen and not openedAs then
        openedAs = arg
    end
end

local ON = {
    PLAYER_INTERACTION_MANAGER_FRAME_SHOW = onShown,
    GUILDBANKFRAME_OPENED = function()
        if not ns.guildOpen then
            openedAs = openedAs or lastShown
            opened()
        end
    end,
    PLAYER_INTERACTION_MANAGER_FRAME_HIDE = function(arg)
        if ns.guildOpen and (arg == GUILD_BANKER or arg == openedAs) then
            closed()
        end
    end,
    GUILDBANKFRAME_CLOSED = function()
        if ns.guildOpen then
            closed()
        end
    end,
}

f:SetScript("OnEvent", function(_, event, arg)
    if event == "ADDON_LOADED" then
        if arg == "Blizzard_GuildBankUI" then
            conceal()
        end
        return
    end
    note(event, arg)
    local handler = ON[event]
    if handler then
        handler(arg)
    end
end)
