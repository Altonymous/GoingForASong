local _, ns = ...
local db = ns.db

local RADIUS_PAD = 5

local function place(button)
    local angle = math.rad(db().minimapAngle or 200)
    local w = Minimap:GetWidth() / 2 + RADIUS_PAD
    local h = Minimap:GetHeight() / 2 + RADIUS_PAD
    local x, y = math.cos(angle), math.sin(angle)
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    if shape == "SQUARE" then
        local m = math.max(math.abs(x), math.abs(y))
        x, y = x / m, y / m
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * w, y * h)
end

function ns.buildMinimap()
    if ns.minimapButton or not Minimap then
        return
    end
    local b = CreateFrame("Button", "GoingForASongMinimapButton", Minimap)
    ns.minimapButton = b
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp")
    b:RegisterForDrag("LeftButton")

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(28, 28)
    icon:SetPoint("CENTER")
    icon:SetTexture("Interface\\AddOns\\GoingForASong\\Media\\icon.png")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    b:SetScript("OnClick", function()
        ns.toggleBags()
    end)
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            local cx, cy = GetCursorPosition()
            local atan = math.atan2 or math.atan
            db().minimapAngle = math.deg(atan(cy / scale - my, cx / scale - mx)) % 360
            place(self)
        end)
    end)
    b:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Going for a Song")
        GameTooltip:AddLine("Click to open or close the bag window.", 1, 1, 1)
        GameTooltip:AddLine("Drag to move this icon.", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    place(b)
    b:SetShown(not db().minimapHide)
end

function ns.applyMinimap()
    if ns.minimapButton then
        ns.minimapButton:SetShown(not db().minimapHide)
    end
end
