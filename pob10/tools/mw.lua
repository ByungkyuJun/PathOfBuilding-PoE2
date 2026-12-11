local dir, xmlp = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlp, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "mw"); B.calc()
local function fmt(v) return string.format("%.0f", v or 0) end
for _, boss in ipairs({ "AUTHOR", "None", "Pinnacle" }) do
	if boss ~= "AUTHOR" then build.configTab.input.enemyIsBoss = boss end
	B.calc()
	print("=== enemyIsBoss=" .. tostring(build.configTab.input.enemyIsBoss), "Str=" .. fmt(B.o().Str))
	for gi, grp in ipairs(build.skillsTab.socketGroupList) do
		local g1 = grp.gemList[1]
		if grp.enabled and g1 and (g1.nameSpec == "Manifest Weapon" or g1.nameSpec == "Molten Shower" or g1.nameSpec == "Mace Strike") and #grp.gemList > 1 then
			build.mainSocketGroup = gi; B.calc()
			local env = build.calcsTab.mainEnv
			local as = env.player.mainSkill
			local src = as.activeEffect.srcInstance
			if as.minion then
				for i = 1, #as.minion.activeSkillList do
					src.skillMinionSkill = i; B.calc()
					env = build.calcsTab.mainEnv
					local mo = env.minion.output
					print(string.format("  %s [%d] %-34s DPS=%s avgHit=%s speed=%.2f crit=%.1f%% ignite=%s combined=%s", g1.nameSpec, i, env.minion.mainSkill.activeEffect.grantedEffect.name, fmt(mo.TotalDPS), fmt(mo.AverageDamage), mo.Speed or 0, mo.CritChance or 0, fmt(mo.IgniteDPS), fmt(mo.CombinedDPS)))
				end
			else
				local o = B.o()
				print(string.format("  %s  DPS=%s avgHit=%s speed=%.2f ignite=%s combined=%s", g1.nameSpec, fmt(o.TotalDPS), fmt(o.AverageDamage), o.Speed or 0, fmt(o.IgniteDPS), fmt(o.CombinedDPS)))
			end
		end
	end
end
print("config:"); for k, v in pairs(build.configTab.input) do if type(v) ~= "table" then io.write(k, "=", tostring(v), "; ") end end print()
