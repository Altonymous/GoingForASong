-- Signed, Sealed, Delivered's name rule, as its Logic.plain has it: lower case, no "-suffix", no spaces of either kind.
SignedSealedDelivered = SignedSealedDelivered or { API = {} }
local API = SignedSealedDelivered.API
function API.NameKey(name)
    return (tostring(name or ""):lower():gsub("%-.*$", ""):gsub("[%s\194\160]", ""))
end
function API.SameName(a, b)
    local pa = API.NameKey(a)
    return pa ~= "" and pa == API.NameKey(b)
end
