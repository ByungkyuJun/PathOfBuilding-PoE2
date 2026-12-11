-- Diagnose why re-pasting the same main skill changes DPS.
local dir, xdir, id, skill = arg[1], arg[2], arg[3], arg[4]
local B = dofile(dir .. "/blib.lua"); B.init()
local NL = string.char(10)
local f = io.open(xdir .. "/" .. id .. ".xml", "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, id); B.calc()
local main = build.mainSocketGroup
local function dump(tag)
	local grp = build.skillsTab.socketGroupList[main]
	local o = B.o()
	local ms = build.calcsTab.mainEnv.player.mainSkill
	print(tag, "mainActiveSkill=" .. tostring(grp.mainActiveSkill), "mainSkill=" .. tostring(ms.activeEffect.grantedEffect.name) .. " (" .. tostring(ms.activeEffect.grantedEffect.id) .. ")",
		"statSet=" .. tostring(ms.activeEffect.statSet and ms.activeEffect.statSet.label), string.format("dps %.0f avg %.0f spd %.3f", o.TotalDPS or 0, o.AverageDamage or 0, o.Speed or 0))
	for gi, g in ipairs(grp.gemList) do
		print("   gem", gi, tostring(g.nameSpec), "lvl " .. tostring(g.level) .. "/" .. tostring(g.quality), "skillId=" .. tostring(g.skillId), "count=" .. tostring(g.count), "enabled=" .. tostring(g.enabled))
	end
	for ai, as in ipairs(grp.displaySkillList or {}) do
		print("   active", ai, tostring(as.activeEffect.grantedEffect.name), tostring(as.activeEffect.grantedEffect.id))
	end
	local inp = build.configTab.input
	local extra = {}
	for k, v in pairs(inp) do if type(k) == "string" and (k:lower():find("bolt") or k:lower():find("ammo") or k:lower():find("stage") or k:lower():find("reload")) then extra[#extra + 1] = k .. "=" .. tostring(v) end end
	print("   cfg", table.concat(extra, "; "))
end
dump("ORIG")
local grp = build.skillsTab.socketGroupList[main]
for n = 1, #(grp.displaySkillList or {}) do
	grp.mainActiveSkill = n; B.calc(); dump("ORIG idx" .. n)
end
local sups, lvl, qual = {}, 20, 0
for gi, g in ipairs(grp.gemList) do
	if g.gemData and g.gemData.grantedEffect and g.gemData.grantedEffect.support then sups[#sups + 1] = string.format("%s %d/%d  1", g.nameSpec, g.level or 1, g.quality or 0)
	elseif gi == 1 then lvl, qual = g.level or 20, g.quality or 0 end
end
build.skillsTab:PasteSocketGroup(string.format("%s %d/%d  1", skill, lvl, qual) .. (#sups > 0 and (NL .. table.concat(sups, NL)) or ""))
local list = build.skillsTab.socketGroupList
list[main] = list[#list]; list[#list] = nil
build.mainSocketGroup = main
B.calc(); dump("SWAP")
local g2 = build.skillsTab.socketGroupList[main]
for n = 1, #(g2.displaySkillList or {}) do
	g2.mainActiveSkill = n; B.calc(); dump("SWAP idx" .. n)
end
