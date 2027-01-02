local ns = ...
for line in io.lines("GoingForASong.toc") do
    local f = line:match("^(Logic[%w_/]*%.lua)%s*$")
    if f then
        assert(loadfile(f))("GoingForASong", ns)
    end
end
