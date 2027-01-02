local ns, prefix = ...
for line in io.lines("GoingForASong.toc") do
    local f = line:match("^(" .. prefix .. "[%w_/]*%.lua)%s*$")
    if f then
        assert(loadfile(f))("GoingForASong", ns)
    end
end
