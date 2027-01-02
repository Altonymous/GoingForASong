local _, ns = ...
local Logic = ns.Logic
local db = ns.db

local lastWhisper

function ns.noteWhisper(who)
    lastWhisper = { name = who, t = time() }
end

local function tradeChannel()
    for i = 1, 20 do
        local id, name = GetChannelName(i)
        if id and id > 0 and type(name) == "string" and name:find("^Trade") then
            return id
        end
    end
end

function ns.sendLink(link)
    if not link then
        return
    end
    local home = LE_PARTY_CATEGORY_HOME and IsInGroup(LE_PARTY_CATEGORY_HOME)
    local instance = LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and not home
    local chatType, target = Logic.linkTarget({
        raid = IsInRaid() and not instance,
        instance = instance,
        party = IsInGroup() and not instance,
        whisper = lastWhisper,
        now = time(),
        trade = tradeChannel(),
    })
    if not db().opts.linkPreview then
        return SendChatMessage(link, chatType, nil, target)
    end
    local box = ChatEdit_ChooseBoxForSend()
    ChatEdit_ActivateChat(box)
    box:SetAttribute("chatType", chatType)
    if chatType == "WHISPER" then
        box:SetAttribute("tellTarget", target)
    end
    if chatType == "CHANNEL" then
        box:SetAttribute("channelTarget", target)
    end
    ChatEdit_UpdateHeader(box)
    box:Insert(link)
end
