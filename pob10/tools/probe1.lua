local dir, outPath = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local out = io.open(outPath, "w")
-- support names
local sup, act1h = {}, {}
for _, gem in pairs(data.gems) do
	local ge = gem.grantedEffect
	if ge and ge.support then sup[#sup + 1] = gem.name
	elseif ge and ge.weaponTypes and ge.weaponTypes["One Hand Mace"] and ge.id:match("Player$") then act1h[#act1h + 1] = gem.name end
end
table.sort(sup); table.sort(act1h)
out:write("SUPPORTS\t", table.concat(sup, " | "), "\n")
out:write("1HMACE\t", table.concat(act1h, " | "), "\n")
out:write("CFGKEYS\t")
local keys = {}
for _, v in ipairs(build.configTab.varList or {}) do if v.var then keys[#keys + 1] = v.var end end
out:write(table.concat(keys, " "), "\n")
-- facebreaker test
local function fb(tag, glove, custom, skill, set)
	B.new(90)
	if glove then B.item(glove) end
	B.custom(custom or "")
	B.skills(skill); B.calc()
	if set then B.statSet(set); B.calc() end
	out:write(B.line(tag), "\n")
	local env = build.calcsTab.mainEnv
	local w = env.player.weaponData1
	out:write("  weapon1: type=", tostring(w and w.type), " physMin=", tostring(w and w.PhysicalMin), " physMax=", tostring(w and w.PhysicalMax), " aps=", tostring(w and w.AttackRate), " fb=", tostring(w and w.FacebreakerItemDamage), " fbMin=", tostring(w and w.FacebreakerPhysicalMin), "\n")
end
local g = B.uniqueRaw("Facebreaker")
out:write(g, "\n")
fb("noglove MaceStrike", nil, "", "Mace Strike 20/0  1")
fb("FB MaceStrike", g, "", "Mace Strike 20/0  1")
fb("FB MaceStrike +400str", g, "+400 to Strength", "Mace Strike 20/0  1")
fb("FB Boneshatter s1", g, "", "Boneshatter 20/0  1", 1)
out:close()
