local _, ns = ...
local Readout = {}
ns.Readout = Readout

Readout.COMMIT = "@project-abbreviated-hash@"
Readout.frames = {}
_G.GoingForASongFrames = Readout.frames
Readout.DESIGN = "1798879138-6a8b"
Readout.PLACES = {
    { "AuctionHouse", "built" },
    { "Mailbox", "built" },
    { "Vendor", "built" },
    { "Bank", "built" },
    { "GuildBank", "built" },
    { "History", "built" },
    { "Settings", "built" },
    { "Frame", "built" },
}

local PLACE = { auction = "AuctionHouse", mail = "Mailbox", vendor = "Vendor", bank = "Bank", guild = "GuildBank" }
local TAB = { bank = "Bank", guild = "GuildBank" }
local ACTION = { repairForAuction = "repair", cancelNextUndercut = "cancelNextUndercut" }
local CLICKABLE = { button = true, icon = true, input = true, pick = true, switch = true, itemRow = true, group = true }

function Readout.encode(v)
    return (tostring(v):gsub("%%", "%%25"):gsub(";", "%%3B"):gsub("=", "%%3D"):gsub("\n", " "))
end

function Readout.line(kind, fields)
    local parts = {}
    for _, kv in ipairs(fields) do
        if kv[2] ~= nil then
            parts[#parts + 1] = kv[1] .. "=" .. Readout.encode(kv[2])
        end
    end
    return kind .. ": " .. table.concat(parts, "; ")
end

local function yes(b)
    return b and "yes" or "no"
end

local function hex(r, g, b)
    if type(r) ~= "number" then
        return nil
    end
    return ("%02X%02X%02X"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end
Readout.hex = hex

local function plain(text)
    return (text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
end

local COIN_VALUE = { Gold = 10000, Silver = 100, Copper = 1, g = 10000, s = 100, c = 1 }

function Readout.money(text)
    if type(text) ~= "string" or text == "" then
        return nil
    end
    local t, total, found = plain(text), 0, false
    for n, coin in t:gmatch("(%d+)|T[^|]-UI%-(%a-)Icon[^|]-|t") do
        total, found = total + tonumber(n) * (COIN_VALUE[coin] or 0), true
    end
    if not found then
        for n, coin in t:gmatch("(%d+)([gsc])%f[^%a]") do
            total, found = total + tonumber(n) * COIN_VALUE[coin], true
        end
    end
    if not found then
        return nil
    end
    local sign = t:match("^%s*([%+%-])")
    return sign == "-" and -total or total,
        sign == "-" and "cost" or sign == "+" and "gain" or "none",
        t:find("|T", 1, true) ~= nil
end

local function textColour(o)
    if not o.GetTextColor then
        return nil
    end
    return hex(o:GetTextColor())
end

local function textureOf(o)
    local t = rawget(o, "texture")
    if t == nil and o.GetTexture then
        t = o:GetTexture()
    end
    return t
end

local function tabIndex(o)
    for i, b in ipairs(ns.activity.secTabs or {}) do
        if b == o then
            return i
        end
    end
end

local OBJECT_KIND = { EditBox = "input", CheckButton = "switch", Button = "button" }

local function rowKind(rec)
    return (rec.group or (rec.kind ~= "log" and rec.kind ~= "item")) and "group" or "itemRow"
end

local function kindOf(o)
    local t = o.GetObjectType and o:GetObjectType() or "Frame"
    if tabIndex(o) then
        return "button"
    elseif rawget(o, "menu") and rawget(o, "choices") then
        return "pick"
    elseif rawget(o, "iconKey") then
        return "icon"
    elseif type(rawget(o, "rec")) == "table" then
        return rowKind(o.rec)
    elseif t == "FontString" then
        return rawget(o, "headline") and "headline" or "text"
    end
    return OBJECT_KIND[t]
end

local function actionOf(o, kind)
    local i = tabIndex(o)
    if i then
        return "tab:" .. tostring(o.name)
    elseif kind == "icon" then
        return ACTION[o.iconKey] or o.iconKey
    end
    return rawget(o, "dumpName") or nil
end

local function labelOf(o, kind)
    if kind == "icon" then
        return ""
    end
    if kind == "itemRow" or kind == "group" then
        return plain(o.rec.name or (o.rec.node and o.rec.node.name) or "")
    end
    local t = o.GetText and o:GetText()
    if (t == nil or t == "") and rawget(o, "text") and o.text.GetText then
        t = o.text:GetText()
    end
    return type(t) == "string" and t or ""
end

local function tooltipFields(o, out)
    if not rawget(o, "tipTitle") then
        return
    end
    local a = ns.Skin.style.accent
    out[#out + 1] = { "tooltipTitle", o.tipTitle }
    out[#out + 1] = { "tooltipTitleColour", hex(a[1], a[2], a[3]) }
    out[#out + 1] = { "tooltipBody", o.tipText }
    local key = rawget(o, "bind") and GetBindingKey and GetBindingKey(o.bind)
    out[#out + 1] = { "tooltipKey", key or "" }
end

local function moneyFields(text, out)
    local m, kind, coins = Readout.money(text)
    if m then
        out[#out + 1] = { "money", m }
        out[#out + 1] = { "moneyKind", kind }
        out[#out + 1] = { "coins", yes(coins) }
    end
end

local function cellMoney(rec)
    for _, key in ipairs({ "ah", "vendor", "profit" }) do
        local v = rec.cells and rec.cells[key]
        local text = type(v) == "table" and v[1] or v
        if Readout.money(text) then
            return text
        end
    end
end

local function rowFields(o, out)
    local rec = o.rec
    local e = rec.e or {}
    local q = rec.quality or e.quality
    out[#out + 1] = { "itemID", rec.itemID or e.itemID }
    out[#out + 1] = { "quality", q }
    out[#out + 1] = { "nameColour", (ns.BagWin.qualityHex(q) or ""):match("^|c%x%x(%x%x%x%x%x%x)") }
    out[#out + 1] = { "count", rec.cells and rec.cells.count ~= "" and rec.cells.count or e.count }
    out[#out + 1] = { "itemIcon", rec.icon or e.icon }
    out[#out + 1] = { "itemTooltip", yes(rec.link or e.link) }
    out[#out + 1] = { "level", rec.requiredLevel or nil }
    moneyFields(cellMoney(rec), out)
end

local function baseFields(o, kind, name, parent)
    local label = labelOf(o, kind)
    local out = {
        { "name", name },
        { "kind", kind },
        { "parent", parent },
        { "action", actionOf(o, kind) },
        { "shown", "yes" },
        { "enabled", yes(not (o.IsEnabled and o:IsEnabled() == false) and (o.GetAlpha and o:GetAlpha() or 1) >= 1) },
        { "width", math.floor((o:GetWidth() or 0) + 0.5) },
        { "height", math.floor((o:GetHeight() or 0) + 0.5) },
        { "label", label },
    }
    return out, label
end

local function countField(o, out)
    local c = rawget(o, "count")
    if type(c) == "table" and c.GetText and (c:GetText() or "") ~= "" then
        out[#out + 1] = { "count", c:GetText() }
    end
end

function Readout.fields(o, kind, name, parent)
    local out, label = baseFields(o, kind, name, parent)
    if kind == "icon" then
        out[#out + 1] = { "icon", rawget(o, "glyph") and textureOf(o.glyph) or nil }
    end
    out[#out + 1] = { "main", rawget(o, "main") and "yes" or nil }
    tooltipFields(o, out)
    if kind == "text" or kind == "headline" then
        out[#out + 1] = { "textColour", textColour(o) }
        moneyFields(label, out)
    elseif kind == "itemRow" then
        rowFields(o, out)
    elseif kind == "group" then
        out[#out + 1] = { "folded", yes(rawget(o.rec, "folded")) }
    end
    countField(o, out)
    out[#out + 1] = { "asking", rawget(o, "asking") and "yes" or nil }
    return out
end

local function cap(s)
    return (tostring(s):gsub(":", ""):gsub("^%l", string.upper))
end

local function namer(prefix)
    local used = {}
    return function(o, kind, action)
        local base = prefix .. cap(action or (kind == "itemRow" and "row" or kind))
        used[base] = (used[base] or 0) + 1
        local name = used[base] > 1 and (base .. used[base]) or base
        if CLICKABLE[kind] then
            Readout.frames[name] = o
        end
        return name
    end
end

local function walk(f, ctx, parentName)
    if not f:IsVisible() then
        return
    end
    local skipRegions = type(rawget(f, "rec")) == "table"
    if not skipRegions then
        for _, r in ipairs({ f:GetRegions() }) do
            ctx.visit(r, parentName)
        end
    end
    for _, c in ipairs({ f:GetChildren() }) do
        local name = ctx.visit(c, parentName)
        walk(c, ctx, name or parentName)
    end
end

local function visitor(out, nameFor, extra)
    return function(o, parentName)
        if not o:IsVisible() then
            return nil
        end
        local kind = kindOf(o)
        if not kind or ((kind == "text" or kind == "headline") and labelOf(o, kind) == "") then
            return nil
        end
        local name = o.GetName and o:GetName()
        if name then
            Readout.frames[name] = o
        else
            name = nameFor(o, kind, actionOf(o, kind))
        end
        local fields = Readout.fields(o, kind, name, parentName)
        if extra then
            extra(o, fields)
        end
        out[#out + 1] = Readout.line("element", fields)
        return name
    end
end

local function prefixFor(s)
    local tab = s.sections[s.view] or TAB[s.view] or ""
    return (PLACE[s.view] or "None") .. cap(tab)
end

function Readout.elements(f, prefix, extra)
    local out = {}
    local headerNamer, bodyNamer = namer("Header"), namer(prefix)
    local A = ns.activity
    local ctx = {}
    ctx.visit = visitor(out, function(o, kind, action)
        local inHeader = o.GetParent and (o:GetParent() == A.header or o:GetParent() == A.secRow)
        if tabIndex(o) then
            local name = "Tab" .. tabIndex(o)
            Readout.frames[name] = o
            return name
        end
        return (inHeader and headerNamer or bodyNamer)(o, kind, action)
    end, extra)
    walk(f, ctx, f.GetName and f:GetName() or "GoingForASongActivity")
    return out
end

function Readout.placesLine()
    local fields = {}
    for _, p in ipairs(Readout.PLACES) do
        fields[#fields + 1] = { p[1], p[2] }
    end
    return Readout.line("places", fields)
end

function Readout.buildLine()
    local commit = Readout.COMMIT:find("@", 1, true) and "dev" or Readout.COMMIT
    return Readout.line("build", { { "commit", commit }, { "designVersion", Readout.DESIGN } })
end

Readout.STATES = {}

local function stateOf(s)
    local fn = Readout.STATES[s.view .. ":" .. tostring(s.sections[s.view])]
    return fn and fn() or "shown"
end

local function job()
    local api = GoingRate and GoingRate.API
    local scan = api and api.GetScanState and api.GetScanState()
    if scan and scan.kind == "full" then
        return "fullScan", (scan.doneCount or 0) .. "/" .. (scan.totalCount or 0), "no"
    end
    local b = ns.buy
    if b and b.running and b.progress then
        return "searchAll", b.progress[1] .. "/" .. b.progress[2], yes(b.stopBtn:IsShown())
    end
    return "", "", "no"
end

local function tabsFields(tabs)
    if not tabs then
        return "no", "None", "None", "no", "None"
    end
    return yes(tabs:IsShown()),
        tabs.lit and PLACE[tabs.lit] or "None",
        tabs.side or "None",
        yes(tabs.tucked),
        tabs.on or "None"
end

local function savedSizes(s)
    local out = {}
    for key, v in pairs(s.sizes or {}) do
        out[#out + 1] = key .. ":" .. tostring(v.w or "-") .. "x" .. tostring(v.h or "-")
    end
    table.sort(out)
    return table.concat(out, ",")
end

function Readout.screenLine()
    local A = ns.activity
    local s, f = A.state(), A.frame
    local shown = f and f:IsShown() or false
    local j, progress, stop = job()
    local tab = s.sections[s.view] or TAB[s.view] or ""
    local tabsShown, lit, side, tucked, tabsOn = tabsFields(A.tabs)
    local minW, minH = A.minSize()
    return Readout.line("screen", {
        { "place", shown and (PLACE[s.view] or "None") or "None" },
        { "tab", tab },
        { "state", stateOf(s) },
        { "panelShown", yes(shown) },
        { "width", f and math.floor((f:GetWidth() or 0) + 0.5) or 0 },
        { "height", f and math.floor((f:GetHeight() or 0) + 0.5) or 0 },
        { "minWidth", minW },
        { "minHeight", minH },
        { "placeTabsShown", tabsShown },
        { "placeTabLit", lit },
        { "placeTabsSide", side },
        { "placeTabsTucked", tucked },
        { "placeTabsOn", tabsOn },
        { "sizeKey", (A.sizeKey(s)) },
        { "savedSizes", savedSizes(s) },
        { "job", j },
        { "jobProgress", progress },
        { "jobStop", stop },
    })
end

function Readout.screen()
    local A = ns.activity
    local lines = { Readout.buildLine(), Readout.screenLine() }
    local f = A.frame
    local els = (f and f:IsShown()) and Readout.elements(f, prefixFor(A.state())) or {}
    for _, l in ipairs(els) do
        lines[#lines + 1] = l
    end
    lines[#lines + 1] = Readout.line("end", { { "elements", #els } })
    return lines
end

local function anchorOf(o)
    if not (o.GetNumPoints and (o:GetNumPoints() or 0) > 0) then
        return nil
    end
    local p, rel, rp, x, y = o:GetPoint(1)
    local relName = type(rel) == "table" and rel.GetName and rel:GetName() or (rel and "parent") or ""
    return table.concat({ tostring(p), tostring(relName), tostring(rp), tostring(x or 0), tostring(y or 0) }, ",")
end

local function inventoryExtra(o, fields)
    fields[#fields + 1] = { "anchor", anchorOf(o) }
    if o.GetFont then
        local file, size, flags = o:GetFont()
        fields[#fields + 1] =
            { "font", file and (tostring(file) .. "," .. tostring(size) .. "," .. tostring(flags or "")) }
    end
    local t = rawget(o, "glyph") or rawget(o, "icon")
    if type(t) == "table" then
        fields[#fields + 1] = { "texture", textureOf(t) }
    end
end

function Readout.inventory()
    local f = ns.bags and ns.bags.frame
    local els = (f and f:IsShown()) and Readout.elements(f, "Inventory", inventoryExtra) or {}
    els[#els + 1] = Readout.line("end", { { "elements", #els } })
    return els
end

local function emit(lines)
    for _, l in ipairs(lines) do
        print("|cff66ccffGoing for a Song:|r " .. l)
    end
end

function Readout.run(which)
    if which == "places" then
        return emit({ Readout.placesLine() })
    elseif which == "inventory" then
        return emit(Readout.inventory())
    end
    emit(Readout.screen())
end
