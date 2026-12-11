local dir, xmlp = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlp, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "eleph"); B.calc()
local function fmt(v) return string.format("%.0f", v or 0) end
for _, cfg in ipairs({ { "EndgameElephant", 10, 5, 10 }, { "AspirationalElephant", 13, 8, 12 } }) do
	build.skillsTab:SetActiveSkillSet(cfg[2]); build.itemsTab:SetActiveItemSet(cfg[3]); build.treeTab:SetActiveSpec(cfg[4])
	B.calc()
	print("=== " .. cfg[1], "spec=" .. tostring(build.spec.title), "enemyIsBoss=" .. tostring(build.configTab.input.enemyIsBoss), "lvl=" .. build.characterLevel)
	for gi, grp in ipairs(build.skillsTab.socketGroupList) do
		local has = false
		local names = {}
		for _, g in ipairs(grp.gemList) do names[#names + 1] = g.nameSpec; if g.nameSpec:match("Infernal Legion") or g.nameSpec:match("Catha") then has = true end end
		if has and grp.enabled then
			print("group " .. gi .. ": " .. table.concat(names, " + "))
			build.mainSocketGroup = gi; B.calc()
			local as = build.calcsTab.mainEnv.player.mainSkill
			local src = as.activeEffect.srcInstance
			print("  minion=" .. tostring(as.minion and as.minion.minionData.name), "skillMinion=" .. tostring(src.skillMinion))
			if as.minion then
				local n = #as.minion.activeSkillList
				for i = 1, n do
					src.skillMinionSkill = i; B.calc()
					local env = build.calcsTab.mainEnv
					local ms = env.minion.mainSkill
					local mo = env.minion.output
					print(string.format("  [%d] %-28s hitDPS=%s dot=%s ignite=%s combined=%s | minionLife=%s", i, ms.activeEffect.grantedEffect.name, fmt(mo.TotalDPS), fmt(mo.TotalDot), fmt(mo.IgniteDPS), fmt(mo.CombinedDPS), fmt(mo.Life)))
				end
			end
		end
	end
end
