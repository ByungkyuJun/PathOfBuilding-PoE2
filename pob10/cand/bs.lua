-- bs.lua <tools> <xml> : break down the main skill's damage (more/inc multipliers, hit, speed, crit, bleed) to find what makes it big
local B = dofile(arg[1] .. "/blib.lua"); B.init()
local f = io.open(arg[2]); local x = f:read("*a"); f:close()
loadBuildFromXML(x, "b")
build.configTab.input.enemyIsBoss = "Pinnacle"; build.configTab:BuildModList()
build.buildFlag = true; runCallback("OnFrame")
local o = build.calcsTab.mainOutput
local sk = build.calcsTab.mainEnv.player.mainSkill
print("skill", sk.activeEffect.grantedEffect.name, "part", sk.skillPart, "FullDPS", o.FullDPS, "TotalDPS", o.TotalDPS, "CombinedDPS", o.CombinedDPS)
for _, k in ipairs({ "AverageHit", "Speed", "HitChance", "CritChance", "CritMultiplier", "BleedDPS", "IgniteDPS", "PoisonDPS", "TotalDot", "ImpaleDPS", "WithBleedDPS", "WithPoisonDPS", "CullMultiplier", "ReservationDPS" }) do print(k, o[k]) end
for _, p in ipairs(sk.activeEffect.grantedEffect.parts or {}) do print("part name", p.name) end
local mods = sk.skillModList:Tabulate("MORE", sk.skillCfg, "Damage")
for _, m in ipairs(mods) do print("MORE Damage", m.value, m.mod.source, m.mod.flags, m.mod.keywordFlags) end
for _, s in ipairs({ "PhysicalDamage", "BleedChance", "Multiplier:HeavyStun" }) do end
for k, v in pairs(build.calcsTab.mainEnv.player.modDB.conditions) do if v then io.write("cond:", k, " ") end end print()
for k, v in pairs(build.calcsTab.mainEnv.enemyDB.conditions) do if v then io.write("enemycond:", k, " ") end end print()
local mt = {}
for _, sk2 in ipairs(build.calcsTab.mainEnv.player.activeSkillList) do mt[#mt + 1] = sk2.activeEffect.grantedEffect.name end
print("skills", table.concat(mt, ","))
local ks = {}
for k, v in pairs(o) do if k:match("Bleed") and type(v) ~= "table" then ks[#ks + 1] = k end end
table.sort(ks)
for _, k in ipairs(ks) do print("o." .. k, o[k]) end
local sm = sk.skillModList
for _, nm in ipairs({ "BleedChance", "BleedMagnitude", "Damage", "PhysicalDamage", "EnemyBleedDuration", "BleedFaster", "BleedStacksMax", "DamagingAilmentMagnitude", "AilmentMagnitude" }) do
	for _, t in ipairs({ "INC", "MORE", "BASE", "OVERRIDE" }) do
		local tab = sm:Tabulate(t, { flags = 0, keywordFlags = KeywordFlag.Bleed }, nm)
		for _, m in ipairs(tab) do print(nm, t, m.value, m.mod.source) end
	end
end
for _, nm in ipairs({ "CritMultiplier", "CritChance" }) do for _, t in ipairs({ "BASE", "INC", "MORE" }) do
	for _, m in ipairs(sk.skillModList:Tabulate(t, sk.skillCfg, nm)) do print("CM", nm, t, m.value, m.mod.source) end
end end
print("ailmentCrit%", 100 * (1 - (1 - o.CritChance / 100) ^ o.BleedStackPotential))
