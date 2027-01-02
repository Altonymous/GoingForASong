local _, ns = ...
local Win = ns.BagWin
local Skin = ns.Skin

local EDGES = {
    { "TOPLEFT", "TOPRIGHT", nil, 1 },
    { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
    { "TOPLEFT", "BOTTOMLEFT", 1, nil },
    { "TOPRIGHT", "BOTTOMRIGHT", 1, nil },
}

local function searchEdges(search)
    local searchEdge = CreateFrame("Frame", nil, search)
    searchEdge:SetAllPoints()
    for _, side in ipairs(EDGES) do
        local t = searchEdge:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(0.25, 0.25, 0.25, 1)
        t:SetPoint(side[1])
        t:SetPoint(side[2])
        if side[3] then
            t:SetWidth(side[3])
        else
            t:SetHeight(side[4])
        end
    end
end

local function clearButton(search, euiClose)
    local clear = CreateFrame("Button", nil, search)
    if euiClose then
        clear:SetSize(22, 22)
        clear:SetPoint("RIGHT", search, "RIGHT", -2, 0)
        clear.icon = Skin.fs(clear, 14, "text", "CENTER")
        clear.icon:SetPoint("CENTER", 0, 1)
        clear.icon:SetText("x")
        clear.icon:SetTextColor(0.8, 0.8, 0.8)
    else
        clear:SetSize(16, 16)
        clear:SetPoint("RIGHT", search, "RIGHT", -6, 0)
        clear.icon = clear:CreateTexture(nil, "ARTWORK")
        clear.icon:SetAllPoints()
        clear.icon:SetTexture("Interface\\FriendsFrame\\ClearBroadcastIcon")
    end
    clear.icon:SetAlpha(0.6)
    clear:SetScript("OnEnter", function(self)
        self.icon:SetAlpha(1)
    end)
    clear:SetScript("OnLeave", function(self)
        self.icon:SetAlpha(0.6)
    end)
    clear:Hide()
    return clear
end

local function paintClear(self)
    self.clear:SetShown(self:HasFocus() or self:GetText() ~= "")
end

local function searchScripts(bags, search)
    local function reset(self)
        self:SetText("")
        self.hint:Show()
        bags.query = ""
        self:ClearFocus()
        paintClear(self)
        bags.update()
    end
    search.clear:SetScript("OnClick", function()
        reset(search)
    end)
    search:SetScript("OnEditFocusGained", function(self)
        self.hint:Hide()
        paintClear(self)
    end)
    search:SetScript("OnEditFocusLost", function(self)
        self.hint:SetShown(self:GetText() == "")
        paintClear(self)
    end)
    search:SetScript("OnTextChanged", function(self, byUser)
        if self:GetText() ~= "" then
            self.hint:Hide()
        end
        paintClear(self)
        if not byUser then
            return
        end
        bags.query = self:GetText()
        bags.offset = 0
        bags.update()
    end)
    search:SetScript("OnEscapePressed", reset)
    search:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
    end)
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

function Win.searchBox(bags, top, close, euiClose)
    local search = CreateFrame("EditBox", nil, top)
    search:SetSize(200, 32)
    search:SetPoint("RIGHT", close, "LEFT", -14, 0)
    search:SetAutoFocus(false)
    search.bg = search:CreateTexture(nil, "BACKGROUND")
    search.bg:SetAllPoints()
    search.bg:SetColorTexture(0.02, 0.02, 0.02, 1)
    searchEdges(search)
    search.hint = Skin.fs(search, 14, "dim", "LEFT")
    search.hint:SetPoint("LEFT", search, "LEFT", 8, 0)
    search.hint:SetText("Search...")
    search.hint:SetTextColor(0.4, 0.4, 0.4)
    search.clear = clearButton(search, euiClose)
    search:SetTextInsets(8, 26, 0, 0)
    searchScripts(bags, search)
    Skin.font(search, 14, "text")
    bags.search = search
    topBarFor(bags, top, search)
end
