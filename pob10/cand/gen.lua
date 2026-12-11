-- gen.lua — stage-1 candidate generator (skill x ascendancy) from PoB data. No real builds are used as candidates.
--   luajit gen.lua <tools> list <outdir>                        enumerate candidates -> <outdir>/cands.tsv, exclusions -> <outdir>/excluded.tsv
--   luajit gen.lua <tools> run <outdir> <from> <to> <tag>       evaluate candidate rows [from,to] -> <outdir>/s1_<tag>.tsv
-- Options via env-free trailing args are not used; constants below are logged at start.
local B = dofile(arg[1] .. "/blib.lua"); B.init()
local C = dofile("C:/workspace/PoB10-work/cand/core.lua")
print("SHIM Hit->Damage", C.shimHit())
local E = dofile("C:/workspace/PoB10-work/cand/cond.lua")
local R = E.R
local MODE, OUTDIR = arg[2], arg[3]
local LEVEL, GEMLEVEL, ASC_POINTS, SPIRIT_MAX_SKILLS, NSUP = 90, 20, 8, 3, 5
local TAB, NL = "\t", "\n"
local t0 = os.clock()

local tn = R.typeName
local function types(ge) local t = {} for k, v in pairs(ge.skillTypes or {}) do if v and tn[k] then t[tn[k]] = true end end return t end
local function effects(gem)
	local t = { gem.grantedEffect }
	for _, a in ipairs(gem.additionalGrantedEffects or {}) do t[#t + 1] = a end
	return t
end
local function famOf(gem) return gem.gemFamily or (gem.name or ""):gsub("%s+[IVX]+$", "") end

-- ---------------------------------------------------------------- weapons
-- best plain base per weapon type: highest (phys+ele) average * attack rate * (1 + crit/100)
local weaponBase = {}
for name, base in pairs(data.itemBases) do
	if base.weapon and base.type and not (base.flags and base.flags.unique) and not base.hidden then
		local w = base.weapon
		local avg = ((w.PhysicalMin or 0) + (w.PhysicalMax or 0) + (w.FireMin or 0) + (w.FireMax or 0) + (w.ColdMin or 0) + (w.ColdMax or 0) + (w.LightningMin or 0) + (w.LightningMax or 0) + (w.ChaosMin or 0) + (w.ChaosMax or 0)) / 2
		local v = avg * (w.AttackRateBase or 1) * (1 + (w.CritChanceBase or 5) / 100)
		local ty = base.type
		if not weaponBase[ty] or v > weaponBase[ty].v then weaponBase[ty] = { name = base.name, v = v } end
	end
end
local shieldBase
for name, base in pairs(data.itemBases) do
	if base.type == "Shield" and (not shieldBase or (base.req and base.req.level or 0) > shieldBase.lvl) then shieldBase = { name = base.name, lvl = base.req and base.req.level or 0 } end
end
-- weaponTypes key -> itemBases type
local WT2BASE = { ["Thrusting One Hand Sword"] = "One Hand Sword" }
local function weaponRaw(wt)
	local bt = WT2BASE[wt] or wt
	local wb = weaponBase[bt]
	if not wb then return nil end
	return "Rarity: NORMAL\n" .. wb.name
end

-- ---------------------------------------------------------------- classes
local classList = {}
do
	B.new(LEVEL)
	for cid, c in pairs(build.spec.tree.classes) do
		for aid, a in pairs(c.classes or {}) do
			if aid ~= 0 then classList[#classList + 1] = { classId = cid, className = c.name, ascId = aid, ascName = a.name } end
		end
	end
	table.sort(classList, function(a, b) return a.className .. a.ascName < b.className .. b.ascName end)
end
local TREEVER = build.spec.treeVersion

-- ---------------------------------------------------------------- pools
local supportPool, spiritPool, metaList = {}, {}, {}
local BAN_SUP = { ["Hit and Run"] = true, ["Hourglass"] = true, ["Window of Opportunity I"] = true, ["Window of Opportunity II"] = true }
for id, gem in pairs(data.gems) do
	local ge = gem.grantedEffect
	if ge and ge.support then
		-- NOLINEAGE=1 (starter): drop lineage supports (Data/Gems.lua tags.lineage / tagString "Lineage" - endgame drops)
		local isLin = (gem.tags and gem.tags.lineage) or (gem.tagString or ""):find("Lineage")
		if not BAN_SUP[gem.name] and not (isLin and os.getenv("NOLINEAGE")) then supportPool[#supportPool + 1] = { name = gem.name, id = id, fam = famOf(gem), lineage = (gem.tagString or ""):find("Lineage") ~= nil } end
	elseif ge then
		local t = types(ge)
		if t.Persistent and t.HasReservation and not t.Minion and not t.Meta and not t.CreatesMinion and not ge.fromTree then spiritPool[#spiritPool + 1] = { name = gem.name } end
		if t.Meta and (t.Triggers or t.TriggersOtherSkill or t.SummonsTotem) and not ge.fromTree then metaList[#metaList + 1] = { name = gem.name, id = id } end
		if gem.name == "Mirage Archer" or gem.name == "Mirage Deadeye" then metaList[#metaList + 1] = { name = gem.name, id = id } end
	end
end
table.sort(supportPool, function(a, b) return a.name < b.name end)
table.sort(spiritPool, function(a, b) return a.name < b.name end)
table.sort(metaList, function(a, b) return a.name < b.name end)
-- skills that can serve as "the other skill" that sets up a condition (whole game, used for stage-1 means)
local virtualOthers = {}
for id, gem in pairs(data.gems) do
	if gem.grantedEffect and not gem.grantedEffect.support and not gem.uniqueTriggered then
		for _, ge in ipairs(effects(gem)) do virtualOthers[#virtualOthers + 1] = { name = ge.name or gem.name, ge = ge } end
	end
end

-- ---------------------------------------------------------------- skeleton
-- "all conditions on" config (kill-based conditions stay off: one boss), used only for skills that deal 0 otherwise
local NUMCOND = { multiplierRage = 30, multiplierCombo = 10, whirlwindStages = 3, sigilOfPowerStages = 4, demonFormStacks = 10, windDancerStacks = 3,
	multiplierFrozenByYouSeconds = 1, multiplierIgniteOnEnemy = 1, multiplierBleedsOnEnemy = 1, multiplierPoisonOnEnemy = 5, multiplierArmourBreak = 100,
	multiplierWarcryUsedRecently = 1, enemyCriticalWeaknessStacks = 5 }
local ALLCOND = {}
for k, spec in pairs(R.CONFIG) do
	if spec[1] ~= "kill" then
		if spec[2] == false then ALLCOND[k] = true elseif NUMCOND[k] then ALLCOND[k] = NUMCOND[k] end
	end
end
local function loadSkel(cl, groups, items, mainGroup, allcond)
	local cfg = { enemyIsBoss = "Pinnacle" }
	if allcond then for k, v in pairs(ALLCOND) do cfg[k] = v end end
	local x = C.xml{ className = cl.className, ascName = cl.ascName, classId = cl.classId, ascId = cl.ascId, treeVersion = TREEVER, level = LEVEL,
		groups = groups, items = items, mainGroup = mainGroup or 1, config = cfg }
	loadBuildFromXML(x, "cand")
	build.configTab.input.enemyIsBoss = "Pinnacle"
	B.calc()
end
local function F() build.buildFlag = true; runCallback("OnFrame") end
local metric = function() return (C.metric()) end
local function mainGroup() return build.skillsTab.socketGroupList[build.mainSocketGroup] end
local function setGem(g, i, name)
	local gem = g.gemList[i]
	gem.nameSpec = name; gem.gemId = nil; gem.skillId = nil; gem.gemData = nil
	gem.level = name:find("^$") and 1 or GEMLEVEL; gem.quality = 0; gem.enabled = true
	build.skillsTab:ProcessSocketGroup(g)
end
-- stage 0: best metric over the main skill's stat sets (some skills deal damage only in a later set, e.g. Galvanic Field "Orb")
local function bestOverSets()
	local g = mainGroup()
	local best = metric()
	local sk = g and g.displaySkillList and g.displaySkillList[g.mainActiveSkill or 1]
	local ge = sk and sk.activeEffect and sk.activeEffect.grantedEffect
	if ge and #(ge.statSets or {}) > 1 then
		for _, gm in ipairs(g.gemList) do
			if gm.gemData then
				for _, e in ipairs(effects(gm.gemData)) do
					if e == ge then
						gm.statSet = gm.statSet or {}; gm.statSetCalcs = gm.statSetCalcs or {}
						for si in ipairs(ge.statSets) do gm.statSet[ge.id] = si; gm.statSetCalcs[ge.id] = si; F(); best = math.max(best, metric()) end
						gm.statSet[ge.id] = 1; gm.statSetCalcs[ge.id] = 1; F()
					end
				end
			end
		end
	end
	return best
end
-- choose the main active skill inside the group (meta groups: the triggered skill) by damage
local function pickMainActive(g, wantName)
	local best, bi = -1, 1
	for i, s in ipairs(g.displaySkillList or {}) do
		g.mainActiveSkill = i; g.mainActiveSkillCalcs = i; F()
		local v = metric()
		local nm = s.activeEffect and s.activeEffect.grantedEffect.name
		if wantName and nm == wantName then v = v + 1e15 end
		if v > best then best, bi = v, i end
	end
	g.mainActiveSkill = bi; g.mainActiveSkillCalcs = bi; F()
	return bi
end

-- ---------------------------------------------------------------- list mode
if MODE == "list" or MODE == "metas" then
	local MF, MT = tonumber(arg[4]) or 1, tonumber(arg[5]) or 1e9
	local out = io.open(MODE == "metas" and (OUTDIR .. "/meta_" .. MF .. ".tsv") or (OUTDIR .. "/cands.tsv"), "w")
	local exl = io.open(MODE == "metas" and (OUTDIR .. "/metaexcl_" .. MF .. ".tsv") or (OUTDIR .. "/excluded.tsv"), "w")
	local nIn, nEx, why = 0, 0, {}
	local function EX(name, r) exl:write(name, TAB, r, NL); nEx = nEx + 1; why[r] = (why[r] or 0) + 1 end
	local cl0 = classList[1]
	local direct = {}
	local ids = {}
	for id in pairs(data.gems) do ids[#ids + 1] = id end
	table.sort(ids)
	for _, id in ipairs(MODE == "list" and ids or {}) do
		local gem = data.gems[id]
		local ge = gem.grantedEffect
		if ge and not ge.support then
			local t = {}
			for _, e in ipairs(effects(gem)) do for k in pairs(types(e)) do t[k] = true end end
			local wts = {}
			for _, e in ipairs(effects(gem)) do for w in pairs(e.weaponTypes or {}) do wts[w] = true end end
			if gem.uniqueTriggered then EX(gem.name, "unique-triggered (아이템 전용)")
			elseif t.Meta and (t.Triggers or t.SummonsTotem) or gem.name == "Mirage Archer" or gem.name == "Mirage Deadeye" then EX(gem.name, "meta (조합 후보로 따로 생성)")
			else
				-- stage 0: does the skill produce damage at all on a skeleton (with its best weapon type)?
				local cats = t.Minion and "minion" or t.Attack and "attack" or t.Spell and "spell" or "other"
				local wlist = {}
				for w in pairs(wts) do if w ~= "None" then wlist[#wlist + 1] = w end end
				table.sort(wlist)
				local bestV, bestW = 0, nil
				local tryList = #wlist > 0 and wlist or { "" }
				if wts["None"] then tryList[#tryList + 1] = "" end
				for _, w in ipairs(tryList) do
					local items = {}
					if w ~= "" then local raw = weaponRaw(w); if raw then items[#items + 1] = { slot = "Weapon 1", raw = raw } end end
					if t.RequiresShield or (ge.name or ""):find("Shield") then items[#items + 1] = { slot = "Weapon 2", raw = "Rarity: NORMAL\n" .. shieldBase.name } end
					local ok = pcall(function()
						loadSkel(cl0, { { gems = { { name = gem.name, level = GEMLEVEL } }, fullDPS = true } }, items)
						pickMainActive(mainGroup())
					end)
					local ok2, v = false, 0
					if ok then ok2, v = pcall(bestOverSets) end
					v = ok2 and v or 0
					if v > bestV then bestV, bestW = v, w end
				end
				local allcond = ""
				if bestV <= 0 then
					for _, w in ipairs(tryList) do
						local items = {}
						if w ~= "" then local raw = weaponRaw(w); if raw then items[#items + 1] = { slot = "Weapon 1", raw = raw } end end
						local ok = pcall(function()
							loadSkel(cl0, { { gems = { { name = gem.name, level = GEMLEVEL } }, fullDPS = true } }, items, 1, true)
							pickMainActive(mainGroup())
						end)
						local ok2, v = false, 0
						if ok then ok2, v = pcall(bestOverSets) end
						v = ok2 and v or 0
						if v > bestV then bestV, bestW, allcond = v, w, "allcond" end
					end
				end
				if bestV <= 0 then EX(gem.name, "스켈레톤 피해 0, 조건 전부 켜도 0 (" .. cats .. ", 버프/유틸)")
				else
					local key = gem.name .. "|" .. tostring(bestW)
					if direct[key] then EX(gem.name, "중복 변형") else
						direct[key] = true
						nIn = nIn + 1
						out:write(table.concat({ "direct", gem.name, id, cats, bestW or "", string.format("%.0f", bestV), "", allcond }, TAB), NL)
					end
				end
			end
		end
	end
	-- meta combinations: meta gem + each damaging skill that it accepts (PoB must make the skill triggered/totem/mirage and give damage)
	local spells = {}
	for line in io.lines(OUTDIR .. "/cands.tsv") do
		local f = {}; for x in (line .. "\t"):gmatch("([^\t]*)\t") do f[#f + 1] = x end
		spells[#spells + 1] = { name = f[2], id = f[3], cat = f[4], w = f[5] }
	end
	local nMeta = 0
	for mi, m in ipairs(MODE == "metas" and metaList or {}) do if mi >= MF and mi <= MT then
		local mgem = data.gems[m.id]
		local nOk = 0
		for _, s in ipairs(spells) do
			if s.cat ~= "minion" then
				local items = {}
				if s.w ~= "" then local raw = weaponRaw(s.w); if raw then items[#items + 1] = { slot = "Weapon 1", raw = raw } end end
				local okv = 0
				local ok, perr = pcall(function()
					loadSkel(cl0, { { gems = { { name = m.name, level = GEMLEVEL }, { name = s.name, level = GEMLEVEL } }, fullDPS = true } }, items)
					local g = mainGroup()
					if os.getenv("METADBG") then print("DBGG", m.name, s.name, g and #(g.displaySkillList or {}), g and #(g.gemList or {})) end
					for i in ipairs(g.displaySkillList or {}) do
						g.mainActiveSkill = i; g.mainActiveSkillCalcs = i; F()
						local sk = build.calcsTab.mainEnv.player.mainSkill
						local ae = sk and sk.activeEffect
						if ae and ae.grantedEffect.name ~= m.name and ae.grantedEffect ~= mgem.grantedEffect then
							-- the meta must actually act on the skill: one of the calculated skill's effects comes from the meta gem
							local applied = sk.triggeredBy ~= nil
							for _, e in ipairs(sk.effectList or {}) do
								if e ~= ae and e.srcInstance and e.srcInstance.gemData and e.srcInstance.gemData.name == m.name then applied = true end
							end
							if os.getenv("METADBG") then print("DBG", m.name, s.name, i, ae.grantedEffect.name, applied, metric()) end
							if applied then okv = math.max(okv, metric()) end
						end
					end
				end)
				if not ok and os.getenv("METADBG") then print("ERR", m.name, s.name, perr) end
				if ok and okv > 0 then
					nOk = nOk + 1; nMeta = nMeta + 1
					out:write(table.concat({ "meta", m.name .. " + " .. s.name, s.id, "meta-" .. s.cat, s.w, string.format("%.0f", okv), m.name }, TAB), NL)
				end
			end
		end
		io.write(string.format("META %s: %d combos  t=%.0fs\n", m.name, nOk, os.clock() - t0)); io.flush()
		if nOk == 0 then EX(m.name, "meta: PoB가 지원하는 피해 조합 없음") end
	end end
	out:close(); exl:close()
	local t = {}; for k, v in pairs(why) do t[#t + 1] = k .. "=" .. v end
	print(string.format("LIST direct %d meta %d excluded %d classes %d (%s) t=%.0fs", nIn, nMeta, nEx, #classList, table.concat(t, "; "), os.clock() - t0))
	print("supports", #supportPool, "spiritPool", #spiritPool, "metas", #metaList)
	return
end

-- ---------------------------------------------------------------- run mode
local FROM, TO, TAG = tonumber(arg[4]), tonumber(arg[5]), arg[6]
local rows = {}
for line in io.lines(OUTDIR .. "/cands.tsv") do
	local f = {}; for x in (line .. "\t"):gmatch("([^\t]*)\t") do f[#f + 1] = x end
	rows[#rows + 1] = { kind = f[1], label = f[2], id = f[3], cat = f[4], w = f[5], meta = f[7] or "", allcond = (f[8] == "allcond") }
end
local out = io.open(OUTDIR .. "/s1_" .. TAG .. ".tsv", "w")
local log = io.open(OUTDIR .. "/s1_" .. TAG .. ".log", "w")
local function L(...) log:write(...); log:write(NL); log:flush() end
L(string.format("START %s rows %d-%d level %d gem %d ascPoints %d supports %d spiritPool %d", TAG, FROM, TO, LEVEL, GEMLEVEL, ASC_POINTS, #supportPool, #spiritPool))

for ri = FROM, math.min(TO, #rows) do
	local row = rows[ri]
	local ts = os.clock()
	local ok, err = pcall(function()
		local gem = data.gems[row.id]
		local items = {}
		if row.w ~= "" then local raw = weaponRaw(row.w); if raw then items[#items + 1] = { slot = "Weapon 1", raw = raw } end end
		if (gem.grantedEffect.name or ""):find("Shield") then items[#items + 1] = { slot = "Weapon 2", raw = "Rarity: NORMAL\n" .. shieldBase.name } end
		local mainGems = {}
		if row.meta ~= "" then mainGems[#mainGems + 1] = { name = row.meta, level = GEMLEVEL } end
		mainGems[#mainGems + 1] = { name = gem.name, level = GEMLEVEL }
		local cl0 = classList[1]
		loadSkel(cl0, { { gems = mainGems, fullDPS = true } }, items, 1, row.allcond)
		local g = mainGroup()
		local wantName = nil
		for _, e in ipairs(effects(gem)) do if e.statSets and #e.statSets > 0 then wantName = wantName or nil end end
		local mi = pickMainActive(g, row.meta == "Demon Magus" and "Summon Demon Magus" or nil)
		local mainSk = g.displaySkillList[mi]
		local mainGe = mainSk and mainSk.activeEffect.grantedEffect
		-- best unconditional stat set becomes the one supports are optimised for
		local cls = R.classify(mainGe)
		local gi
		for i, gm in ipairs(g.gemList) do
			if gm.gemData then for _, e in ipairs(effects(gm.gemData)) do if e == mainGe then gi = i end end end
		end
		local bestSet, bestV = nil, -1
		if gi and #(mainGe.statSets or {}) > 1 then
			for si, e in ipairs(cls.sets) do
				if e.kind ~= "cond" then
					local gm = g.gemList[gi]; gm.statSet = gm.statSet or {}; gm.statSetCalcs = gm.statSetCalcs or {}
					gm.statSet[mainGe.id] = si; gm.statSetCalcs[mainGe.id] = si; F()
					if metric() > bestV then bestV, bestSet = metric(), si end
				end
			end
			if bestSet then local gm = g.gemList[gi]; gm.statSet[mainGe.id] = bestSet; gm.statSetCalcs[mainGe.id] = bestSet; F() end
		end
		local v0 = metric()
		-- supports: screen every support as an extra gem, keep the top 25, then greedy NSUP with no family twice
		local fams = {}
		for _, gm in ipairs(g.gemList) do if gm.gemData then fams[famOf(gm.gemData)] = true end end
		g.gemList[#g.gemList + 1] = { nameSpec = "", level = 1, quality = 0, enabled = true, enableGlobal1 = true, enableGlobal2 = true, count = 1 }
		local idx = #g.gemList
		local cands = {}
		local nCompat = 0
		for _, p in ipairs(supportPool) do
			-- PoB's own compatibility rule first (no calculation for supports that cannot apply)
			local sge = data.gems[p.id] and data.gems[p.id].grantedEffect
			local compat = true
			if sge and mainSk then
				local okc, r = pcall(calcLib.canGrantedEffectSupportActiveSkill, sge, mainSk)
				compat = (not okc) or r
				-- Demon Magus: supports act on the socketed spell the Magus casts, not on the summon skill
				if not compat and row.meta == "Demon Magus" then
					for _, dsk in ipairs(g.displaySkillList or {}) do
						if dsk ~= mainSk then local ok3, r3 = pcall(calcLib.canGrantedEffectSupportActiveSkill, sge, dsk); if (not ok3) or r3 then compat = true end end
					end
				end
			end
			if compat then nCompat = nCompat + 1 end
			if compat and not fams[p.fam] then
				local okp = pcall(function() setGem(g, idx, p.name); F() end)
				if okp and metric() > v0 * 1.003 then cands[#cands + 1] = { name = p.name, fam = p.fam, v = metric(), lineage = p.lineage } end
			end
		end
		table.remove(g.gemList, idx); build.skillsTab:ProcessSocketGroup(g); F()
		table.sort(cands, function(a, b) return a.v > b.v end)
		while #cands > 25 do table.remove(cands) end
		local sups = {}
		while #sups < NSUP do
			local cur = metric()
			g.gemList[#g.gemList + 1] = { nameSpec = "", level = 1, quality = 0, enabled = true, enableGlobal1 = true, enableGlobal2 = true, count = 1 }
			local id2 = #g.gemList
			local bv, bn, bf = cur * 1.003, nil, nil
			for _, p in ipairs(cands) do
				if not fams[p.fam] then
					local okp = pcall(function() setGem(g, id2, p.name); F() end)
					if okp and metric() > bv then bv, bn, bf = metric(), p.name, p.fam end
				end
			end
			if not bn then table.remove(g.gemList, id2); build.skillsTab:ProcessSocketGroup(g); F(); break end
			setGem(g, id2, bn); F(); fams[bf] = true; sups[#sups + 1] = bn
		end
		local v1 = metric()
		-- spirit skills: each in its own group, greedy by gain while unreserved spirit stays >= 0
		local spirit = {}
		for _ = 1, SPIRIT_MAX_SKILLS do
			local cur = metric()
			local list = build.skillsTab.socketGroupList
			list[#list + 1] = { label = "", enabled = true, includeInFullDPS = false, gemList = { { nameSpec = "", level = GEMLEVEL, quality = 0, enabled = true, enableGlobal1 = true, enableGlobal2 = true, count = 1 } }, mainActiveSkill = 1, mainActiveSkillCalcs = 1 }
			local sg = list[#list]
			local bv, bn = cur * 1.003, nil
			for _, p in ipairs(spiritPool) do
				local used = false; for _, s in ipairs(spirit) do if s == p.name then used = true end end
				if not used then
					local okp = pcall(function() setGem(sg, 1, p.name); F() end)
					if okp and metric() > bv and (B.o().SpiritUnreserved or 0) >= 0 then bv, bn = metric(), p.name end
				end
			end
			if not bn then table.remove(list); F(); break end
			setGem(sg, 1, bn); F(); spirit[#spirit + 1] = bn
		end
		local v2 = metric()
		-- conditional evaluation on the skeleton; "other skill" means are looked up in the whole game data
		local ev = E.evaluate({ pool = virtualOthers })
		local condF = (ev.score and ev.baseDPS and ev.baseDPS > 0) and ev.score / math.max(ev.baseDPS, 1) or 1
		if ev.score and v2 > 0 then condF = ev.score / v2 end
		if row.meta ~= "" then
			local mf, mg, mnote = R.metaFactor(row.meta, 0.5)
			condF = condF * mf
			if (R.GRADE_ORDER[mg] or 0) > (R.GRADE_ORDER[tostring(ev.grade)] or 0) then ev.grade = mg end
			ev.why = ev.why or {}; table.insert(ev.why, 1, string.format("meta %s: %s x%.2f (%s)", row.meta, mg, mf, mnote))
		end
		-- snapshot of the groups to rebuild per ascendancy
		local groups = {}
		for _, sg in ipairs(build.skillsTab.socketGroupList) do
			local gl = {}
			for _, gm in ipairs(sg.gemList) do
				if gm.nameSpec ~= "" then
					local e = { name = gm.nameSpec, level = gm.level }
					if gm.statSet and gm.gemData then for k, v in pairs(gm.statSet) do e.statSetId = k; e.statSet = v end end
					gl[#gl + 1] = e
				end
			end
			groups[#groups + 1] = { gems = gl, fullDPS = sg == g, mainActive = sg.mainActiveSkill }
		end
		L(string.format("ROW %d %s | main %s set %s | v0 %.0f sup %.0f spirit %.0f | sups %s | spirit %s | cond %s %.2f | compat %d screen %d t=%.1fs",
			ri, row.label, mainGe.name, tostring(bestSet), v0, v1, v2, table.concat(sups, ","), table.concat(spirit, ","), tostring(ev.grade), condF, nCompat, #cands, os.clock() - ts))
		-- per ascendancy: greedy ascendancy nodes (misc calculator with addNodes), budget ASC_POINTS
		for _, cl in ipairs(classList) do
			loadSkel(cl, groups, items, 1, row.allcond)
			local g1 = mainGroup()
			g1.mainActiveSkill = groups[1].mainActive; g1.mainActiveSkillCalcs = groups[1].mainActive; B.calc()
			local spec = build.spec
			local used, picked = 0, {}
			while used < ASC_POINTS do
				local calcFunc = build.calcsTab:GetMiscCalculator()
				local cur = metric()
				local bestR, bestNode, bestCost = 1.002, nil, 0
				for id, node in pairs(spec.nodes) do
					if node.ascendancyName == cl.ascName and not node.alloc and not node.isAscendancyStart and node.path and not node.isMultipleChoiceOption then
						local cost = 0
						local add = {}
						for _, pn in ipairs(node.path) do if not pn.alloc then cost = cost + 1; add[pn] = true end end
						if cost > 0 and used + cost <= ASC_POINTS then
							local okc, o = pcall(calcFunc, { addNodes = add })
							if okc and o then
								local v = math.max(o.CombinedDPS or 0, o.Minion and o.Minion.CombinedDPS or 0)
								local r = (cur > 0 and v / cur or 1) ^ (1 / cost)
								if r > bestR then bestR, bestNode, bestCost = r, node, cost end
							end
						end
					end
				end
				if not bestNode then break end
				spec:AllocNode(bestNode); used = used + bestCost; picked[#picked + 1] = bestNode.dn
				B.calc()
			end
			local v3 = metric()
			local nodes = {}
			for id, node in pairs(spec.allocNodes) do if node.ascendancyName and not node.isAscendancyStart then nodes[#nodes + 1] = id end end
			table.sort(nodes)
			out:write(table.concat({ row.kind, row.label, row.cat, row.w, mainGe.name, cl.className, cl.ascName, string.format("%.0f", v3), string.format("%.0f", v3 * condF) .. (row.allcond and "" or ""),
				tostring(ev.grade), string.format("%.3f", condF), table.concat(sups, ","), table.concat(spirit, ","), table.concat(picked, ","), table.concat(nodes, ","),
				tostring(bestSet or ""), (table.concat(ev.why or {}, " ;; "):gsub("[\t\n]", " ")) }, TAB), NL)
			out:flush()
		end
		L(string.format("ROWDONE %d t=%.1fs", ri, os.clock() - ts))
	end)
	if not ok then L("ERR row ", ri, " ", row.label, " ", tostring(err)) end
end
L(string.format("END t=%.0fs", os.clock() - t0))
out:close(); log:close()
