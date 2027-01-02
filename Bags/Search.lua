local _, ns = ...
local Win = ns.BagWin
local Skin = ns.Skin

local HINTS = { bank = "Search the bank", guild = "Search the guild bank" }

local function searchScripts(bags, search)
    function search.onChange(self, byUser)
        if not byUser then
            return
        end
        bags.query = self:GetText()
        bags.offset = 0
        bags.update()
    end
end

local function topBarFor(bags, top, search)
    if bags.isGuild then
        if ns.buildGuildBar then
            ns.buildGuildBar(top, search, bags)
        end
    elseif bags.isBank then
        if ns.buildBankBar then
            ns.buildBankBar(top, search, bags)
        end
    elseif ns.buildTopBar then
        ns.buildTopBar(top, search)
    end
end

function Win.searchBox(bags, top, close)
    local search = Skin.searchBox(top, 200, HINTS[bags.kind] or "Search your bags", Skin.HEADER.BOX)
    search:SetPoint("RIGHT", close, "LEFT", -14, 0)
    search.escapeClears = true
    searchScripts(bags, search)
    bags.search = search
    topBarFor(bags, top, search)
end
