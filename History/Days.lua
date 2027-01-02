local _, ns = ...

local D = {}
ns.HistoryDays = D

D.DAY = 86400
D.PERIODS = { { 1, "Today" }, { 7, "This Week" }, { 30, "30 Days" }, { 0, "All Time" } }

function D.since(days, now)
    if days == 0 then
        return 0
    end
    local t = date("*t", now)
    t.hour, t.min, t.sec = 0, 0, 0
    return time(t) - (days - 1) * D.DAY
end

function D.dayKey(at)
    return date("%Y-%m-%d", at)
end

function D.dayName(at, now)
    local key = D.dayKey(at)
    if key == D.dayKey(now) then
        return "Today"
    elseif key == D.dayKey(now - D.DAY) then
        return "Yesterday"
    end
    return date("%b %d", at)
end

function D.group(entries, now, netOf)
    local out, byKey = {}, {}
    for _, e in ipairs(entries) do
        local key = D.dayKey(e.at)
        local d = byKey[key]
        if not d then
            d = { key = key, name = D.dayName(e.at, now), entries = {}, net = 0 }
            byKey[key] = d
            out[#out + 1] = d
        end
        d.entries[#d.entries + 1] = e
        d.net = d.net + netOf(e)
    end
    return out
end
