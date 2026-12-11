-- probe_st.lua <tools> <combos.lua> : does PoB 1.0c actually compute these skills? (skeleton: level 90, gems 20, plain best weapon base, no tree/gear)
-- per display skill of the main group: player/minion DPS, minion skill, area/projectiles/speed, and stats with no statMap (= not computed)
local B = dofile(arg[1] .. "/blib.lua"); B.init()
local C = dofile("C:/workspace/PoB10-work/cand/core.lua")
local combos = dofile(arg[2])
B.new(90)
local TREEVER = build.spec.treeVersion
local cls = {}
for cid, c in pairs(build.spec.tree.classes) do for aid, a in pairs(c.classes or {}) do cls[a.name] = { classId = cid, className = c.name, ascId = aid, ascName = a.name } end end
local best = {}
for _, base in pairs(data.itemBases) do
	if base.weapon and base.type and not base.hidden then
		local w = base.weapon
		local avg = ((w.PhysicalMin or 0) + (w.PhysicalMax or 0) + (w.FireMin or 0) + (w.FireMax or 0) + (w.ColdMin or 0) + (w.ColdMax or 0) + (w.LightningMin or 0) + (w.LightningMax or 0)) / 2
		local v = avg * (w.AttackRateBase or 1)
		if not best[base.type] or v > best[base.type].v then best[base.type] = { name = base.name, v = v } end
	elseif base.type == "Shield" or base.type == "Focus" or base.type == "Quiver" then
		local l = base.req and base.req.level or 0
		if not best[base.type] or l > best[base.type].v then best[base.type] = { name = base.name, v = l } end
	end
end
local function unmapped(ge)
	local t = {}
	if not ge then return t end
	for _, ss in ipairs(ge.statSets or {}) do
		local names = {}
		for _, s in ipairs(ss.stats or {}) do names[#names + 1] = s end
		for _, s in ipairs(ss.constantStats or {}) do names[#names + 1] = s[1] end
		for _, s in ipairs(names) do
			if not ((ss.statMap and ss.statMap[s]) or (ge.statMap and ge.statMap[s]) or data.skillStatMap[s]) then t[s] = true end
		end
	end
	local l = {}; for s in pairs(t) do l[#l + 1] = s end; table.sort(l); return l
end
local function F() build.buildFlag = true; runCallback("OnFrame") end
local function n(x) return x and string.format("%.0f", x) or "-" end
for _, cb in ipairs(combos) do
	local cl = cls[cb.asc]
	local items = {}
	for _, w in ipairs(cb.items or {}) do
		local b = best[w[2]]
		if b then items[#items + 1] = { slot = w[1], raw = "Rarity: NORMAL\n" .. b.name } else print("NOBASE", w[2]) end
	end
	local groups = {}
	for gi, gl in ipairs(cb.groups) do
		local gems = {}
		for _, g in ipairs(gl) do if type(g) == "table" then gems[#gems + 1] = { name = g[1], minion = g[2], gemId = g[3], skillId = g[4], level = 20 } else gems[#gems + 1] = { name = g, level = 20 } end end
		groups[#groups + 1] = { gems = gems, fullDPS = cb.allFull or gi == (cb.main or 1) }
	end
	local cfg = { enemyIsBoss = "Pinnacle" }
	for k, v in pairs(cb.config or {}) do cfg[k] = v end
	local ok, err = pcall(function()
		loadBuildFromXML(C.xml{ className = cl.className, ascName = cl.ascName, classId = cl.classId, ascId = cl.ascId, treeVersion = TREEVER, level = 90,
			groups = groups, items = items, mainGroup = cb.main or 1, config = cfg, beasts = cb.beasts }, "probe")
		build.configTab.input.enemyIsBoss = "Pinnacle"
		B.calc()
	end)
	print(string.format("== %s | %s | items %s %s", cb.tag, cb.asc, table.concat((function() local t = {} for _, i in ipairs(items) do t[#t + 1] = i.slot .. "=" .. i.raw:gsub("Rarity: NORMAL\n", "") end return t end)(), ","), ok and "" or ("LOADERR " .. tostring(err))))
	if ok then
		local g = build.skillsTab.socketGroupList[cb.main or 1]
		for i, sk in ipairs(g.displaySkillList or {}) do
			g.mainActiveSkill = i; g.mainActiveSkillCalcs = i; F()
			local env = build.calcsTab.mainEnv
			local o = build.calcsTab.mainOutput
			local ms = env.player.mainSkill
			local ge = ms and ms.activeEffect.grantedEffect
			local line = string.format("  [%d] %s | FullDPS " .. n(o.FullDPS) .. " spiritLeft " .. n(o.SpiritUnreserved) .. " | DPS %s (player %s) avgHit %s speed %s | AoE %s proj %s chain %s | move %s | life %s ES %s EHP %s", i, ge and ge.name or "?",
				n(C.metric()), n(o.CombinedDPS), n(o.AverageHit or o.AverageDamage), o.Speed and string.format("%.2f", o.Speed) or "-",
				n(o.AreaOfEffectRadiusMetres and o.AreaOfEffectRadiusMetres * 10 or o.AreaOfEffectRadius), n(o.ProjectileCount), n(o.ChainMax), o.EffectiveMovementSpeedMod and string.format("%.2f", o.EffectiveMovementSpeedMod) or "-",
				n(o.Life), n(o.EnergyShield), n(o.TotalEHP))
			print(line)
			if ms and ms.disableReason then print("     disabled:", ms.disableReason) end
			local um = unmapped(ge)
			if #um > 0 then print("     unmapped(" .. #um .. "): " .. table.concat(um, ", ")) end
			local mn = env.minion
			if mn then
				local mo = o.Minion or {}
				local msk = mn.mainSkill
				local mge = msk and msk.activeEffect.grantedEffect
				print(string.format("     minion %s | skill %s | DPS %s avgHit %s speed %s | count %s | life %s", tostring(mn.minionData and mn.minionData.name), mge and mge.name or "?",
					n(mo.CombinedDPS), n(mo.AverageHit or mo.AverageDamage), mo.Speed and string.format("%.2f", mo.Speed) or "-", n(o.ActiveMinionLimit or (ms and ms.skillData and ms.skillData.minionLimit)), n(mo.Life)))
				local names = {}
				for _, a in ipairs(mn.activeSkillList or {}) do names[#names + 1] = a.activeEffect.grantedEffect.name .. "(" .. #unmapped(a.activeEffect.grantedEffect) .. " um)" end
				print("     minion skills: " .. table.concat(names, ", "))
				local mum = unmapped(mge)
				if #mum > 0 then print("     minion main unmapped: " .. table.concat(mum, ", ")) end
			end
		end
	end
end
