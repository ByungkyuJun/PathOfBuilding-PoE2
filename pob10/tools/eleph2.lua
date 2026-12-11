local dir, xmlp = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlp, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "eleph"); B.calc()
for _, cfg in ipairs({ { "EndgameElephant", 10, 5, 10 }, { "AspirationalElephant", 13, 8, 12 } }) do
	build.skillsTab:SetActiveSkillSet(cfg[2]); build.itemsTab:SetActiveItemSet(cfg[3]); build.treeTab:SetActiveSpec(cfg[4])
	build.mainSocketGroup = 1
	B.calc()
	print("=== " .. cfg[1])
	for gi, grp in ipairs(build.skillsTab.socketGroupList) do
		local names = {}
		for _, g in ipairs(grp.gemList) do names[#names + 1] = g.nameSpec .. (g.enabled and "" or "(off)") end
		print("  grp " .. gi .. (grp.enabled and "" or " (off)") .. (grp.includeInFullDPS and " [FullDPS]" or "") .. ": " .. table.concat(names, " + "))
	end
	local as = build.calcsTab.mainEnv.player.mainSkill
	local src = as.activeEffect.srcInstance
	for i, s in ipairs(as.minion.activeSkillList) do if s.activeEffect.grantedEffect.id == "InfernalLegion" then src.skillMinionSkill = i end end
	B.calc()
	local env = build.calcsTab.mainEnv
	local ms, mo = env.minion.mainSkill, env.minion.output
	print("  skill=" .. ms.activeEffect.grantedEffect.name)
	local sup = {}
	for _, e in ipairs(ms.effectList or {}) do sup[#sup + 1] = e.grantedEffect.name end
	print("  minion skill effects: " .. table.concat(sup, ", "))
	local psup = {}
	for _, e in ipairs(as.effectList or {}) do psup[#psup + 1] = e.grantedEffect.name end
	print("  player skill effects: " .. table.concat(psup, ", "))
	for _, k in ipairs({ "Life", "IgniteDPS", "IgniteDamage", "IgniteDuration", "IgniteMagnitudeEffect", "IgniteEffMult", "IgniteStackPotential", "IgniteStacks", "IgniteChanceOnHit", "IgniteChanceOnCrit", "CritChance", "PreEffectiveCritMultiplier", "CritMultiplier", "Speed", "FireMinBase", "FireMaxBase", "FireHitAverage", "FireStoredCombinedAvg" }) do
		print(string.format("    %-28s %s", k, tostring(mo[k])))
	end
	print("    lifeMult " .. tostring(ms.skillData.selfFireExplosionLifeMultiplier) .. " FireBonusMin " .. tostring(ms.skillData.FireBonusMin))
	local edb = env.enemyDB
	local keys = {}
	for k, v in pairs(mo) do if type(v) == "number" and (k:match("Fire") or k:match("Ignite") or k:match("Crit")) then keys[#keys + 1] = k end end
	table.sort(keys)
	for _, k in ipairs(keys) do print(string.format("    . %-34s %s", k, tostring(mo[k]))) end
	local sml, cfg = ms.skillModList, ms.skillCfg
	print("    INC Damage/Fire/Elemental = " .. sml:Sum("INC", cfg, "Damage", "FireDamage", "ElementalDamage") .. "  MORE = " .. sml:More(cfg, "Damage", "FireDamage", "ElementalDamage"))
	for _, m in ipairs(sml:Tabulate("INC", cfg, "Damage", "FireDamage", "ElementalDamage")) do print("      INC " .. m.value .. "  " .. tostring(m.mod.source)) end
	for _, m in ipairs(sml:Tabulate("MORE", cfg, "Damage", "FireDamage", "ElementalDamage")) do print("      MORE " .. m.value .. "  " .. tostring(m.mod.source)) end
	for _, m in ipairs(sml:Tabulate("INC", ms.skillCfg, "AilmentMagnitude")) do print("      MAG INC " .. m.value .. "  " .. tostring(m.mod.source)) end
	for _, m in ipairs(sml:Tabulate("MORE", ms.skillCfg, "AilmentMagnitude")) do print("      MAG MORE " .. m.value .. "  " .. tostring(m.mod.source)) end
	for _, n in ipairs({ "DamageGainAsFire", "PhysicalDamageGainAsFire", "DamageGainAsChaos", "DamageGainAsCold", "DamageGainAsLightning", "FireMin", "FireMax", "PhysicalMin", "ChaosMin", "ColdMin", "LightningMin" }) do
		local v = sml:Sum("BASE", cfg, n); if v ~= 0 then print("      BASE " .. n .. " = " .. v) end
	end
	print("    enemy exposure " .. tostring(env.enemyDB:Sum("BASE", nil, "FireExposure")) .. " shocked " .. tostring(env.enemyDB:Flag(nil, "Condition:Shocked")) .. " withered " .. tostring(env.enemyDB:Sum("BASE", nil, "Multiplier:WitheredStack")) .. " critweak " .. tostring(env.enemyDB:Sum("BASE", nil, "SelfCritChance")))
	for _, fl in ipairs({ "PhysicalCanIgnite", "ColdCanIgnite", "LightningCanIgnite", "ChaosCanIgnite", "IgniteCanStack" }) do
		io.write("    " .. fl .. "=" .. tostring(sml:Flag(cfg, fl) == true) .. "/" .. tostring(env.minion.modDB:Flag(nil, fl) == true))
	end
	print()
	local full = build.calcsTab.calcs.calcFullDPS(build, "MAIN", {}, {})
	print("    FullDPS combined=" .. tostring(full.combinedDPS) .. " ignite=" .. tostring(full.igniteDPS) .. " TotalDot=" .. tostring(full.TotalDotDPS))
	-- text scan
	for _, slot in pairs(build.itemsTab.activeItemSet) do
		if type(slot) == "table" and slot.selItemId and slot.selItemId > 0 then
			local it = build.itemsTab.items[slot.selItemId]
			if it and it.raw and (it.raw:match("Withered") or it.raw:match("ggravat") or it.raw:match("Magnitude of") or it.raw:match("gnite")) then
				for line in it.raw:gmatch("[^\n]+") do if line:match("Withered") or line:match("ggravat") or line:match("Magnitude of") or line:match("gnite") then print("    item " .. it.name .. ": " .. line) end end
			end
		end
	end
end
