SignedSealedDelivered = SignedSealedDelivered or { API = {} }
local API = SignedSealedDelivered.API
function API.NameKey(name)
    return (tostring(name or ""):lower():gsub("%-.*$", ""):gsub("[%s\194\160]", ""))
end
function API.SameName(a, b)
    local pa = API.NameKey(a)
    return pa ~= "" and pa == API.NameKey(b)
end
