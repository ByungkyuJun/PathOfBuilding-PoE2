-- gem name -> its own granted effect names, cast time, weapon types, description
local dir, outp = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local out = io.open(outp, "w")
for _, gem in pairs(data.gems) do
	local ge = gem.grantedEffect
	if ge and not ge.support and gem.name and ge.id and ge.id:match("Player$") then
		local names = { ge.name }
		for _, e in ipairs(gem.additionalGrantedEffects or {}) do names[#names + 1] = e.name end
		local wt = {}
		for k in pairs(ge.weaponTypes or {}) do wt[#wt + 1] = k end
		table.sort(wt)
		local lv = ge.levels and ge.levels[20] or {}
		out:write(gem.name, "\t", table.concat(names, "|"), "\t", table.concat(wt, ","), "\t", tostring(ge.castTime), "\t", tostring(lv.cooldown), "\t", (tostring(ge.description):gsub("%s+", " ")), "\n")
	end
end
out:close()
