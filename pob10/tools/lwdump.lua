local dir = arg[1]
local B = dofile(dir .. "/blib.lua"); B.init()
for _, raw in ipairs(data.uniques.generated) do
	if raw:match("^Loreweave") then print(raw) end
end
