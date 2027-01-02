local _, ns = ...
local Dump = {}
ns.Dump = Dump

local function kindOf(o)
    local t = o.GetObjectType and o:GetObjectType() or "Frame"
    if rawget(o, "iconKey") then
        return "icon"
    end
    if t == "FontString" then
        return "text"
    end
    if t == "EditBox" then
        return "box"
    end
    if t == "Button" or t == "CheckButton" then
        return "button"
    end
    return nil
end

local function textOf(o)
    if rawget(o, "iconKey") then
        return o.tipTitle
    end
    local t = o.GetText and o:GetText()
    return type(t) == "string" and t or ""
end

local function flagsOf(o)
    local flags = {}
    if rawget(o, "main") then
        flags[#flags + 1] = "main"
    end
    if (o.IsEnabled and o:IsEnabled() == false) or (o.GetAlpha and (o:GetAlpha() or 1) < 1) then
        flags[#flags + 1] = "dim"
    end
    if rawget(o, "tipText") then
        flags[#flags + 1] = "tip=" .. o.tipText
    end
    local c = rawget(o, "count")
    if c and c.GetText and (c:GetText() or "") ~= "" then
        flags[#flags + 1] = "count=" .. c:GetText()
    end
    return table.concat(flags, ",")
end

local function row(o)
    local kind = kindOf(o)
    if not kind then
        return nil
    end
    local text = textOf(o)
    if kind == "text" and text == "" then
        return nil
    end
    local w, h = o:GetWidth() or 0, o:GetHeight() or 0
    return table.concat({
        kind,
        rawget(o, "iconKey") or rawget(o, "dumpName") or "",
        (text:gsub("\n", "/")),
        ("%dx%d"):format(math.floor(w + 0.5), math.floor(h + 0.5)),
        flagsOf(o),
    }, "\t")
end

local function walk(f, out)
    if not f:IsVisible() then
        return
    end
    for _, r in ipairs({ f:GetRegions() }) do
        local line = r:IsVisible() and row(r)
        if line then
            out[#out + 1] = line
        end
    end
    for _, c in ipairs({ f:GetChildren() }) do
        local line = c:IsVisible() and row(c)
        if line then
            out[#out + 1] = line
        end
        walk(c, out)
    end
end

function Dump.rows()
    local A = ns.activity
    local f = A and A.frame
    if not (f and f:IsShown()) then
        return nil
    end
    local s = A.state()
    local out = {
        ("view=%s\ttab=%s\tat=%s\twidth=%d"):format(
            tostring(s.view),
            tostring(s.sections[s.view] or ""),
            tostring(ns.where() or "away"),
            math.floor((f:GetWidth() or 0) + 0.5)
        ),
    }
    walk(f, out)
    return out
end

function Dump.run()
    local rows = Dump.rows()
    if not rows then
        print("|cff66ccffGoing for a Song:|r dump: open the Activity panel first.")
        return
    end
    SaibaSelloutDB.screenDump = { at = time(), rows = rows }
    print(("|cff66ccffGoing for a Song:|r dump: %d rows saved; /reload writes them out."):format(#rows - 1))
end
