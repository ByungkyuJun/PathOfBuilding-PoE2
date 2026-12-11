package.path = "../runtime/lua/?.lua;../runtime/lua/?/init.lua;" .. package.path
package.cpath = "../runtime/?.dll;" .. package.cpath
local outPath = arg[1]
dofile("HeadlessWrapper.lua")
local out = io.open(outPath, "w")
local function take(id, label, levels)
	if type(levels) ~= "table" then return end
	local t, n = {}, 0
	for i = 1, 40 do
		local v = levels[i] and levels[i].baseMultiplier
		if not v then break end
		t[i] = string.format("%.6g", v) n = i
	end
	if n >= 20 then out:write(id, "\t", label or "", "\t", table.concat(t, " "), "\n") end
end
for id, skill in pairs(data.skills) do
	take(id, skill.name, skill.levels)
	for i, set in ipairs(skill.statSets or {}) do take(id .. "#" .. i, (skill.name or "") .. " / " .. (set.label or ""), set.levels) end
end
out:close()
