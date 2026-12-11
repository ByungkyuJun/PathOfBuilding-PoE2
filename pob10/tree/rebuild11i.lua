-- Rebuild the passive tree of a real 0.5.5 full-gear build on the 1.0 tree.
-- luajit rebuild10.lua <toolsdir> <xmlfile> <outdir> <tag> [dpsShare=0.75] [levelCap] [pointCap]
local dir, xmlPath, outDir, TAG = arg[1], arg[2], arg[3], arg[4]
local DPS_SHARE = tonumber(arg[5]) or 0.75
local LEVEL_CAP = tonumber(arg[6])
local POINT_CAP = tonumber(arg[7]) or 123
local TARGET = arg[8] or "1_0"
local B = dofile(dir .. "/blib.lua"); B.init()
local NL = string.char(10)
local out = io.open(outDir .. "/" .. TAG .. ".txt", "w")
local function W(...) out:write(...); out:flush() end
local t0 = os.clock()

local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, TAG)
local inp = build.configTab.input
inp.enemyIsBoss = "Pinnacle"

-- ---- common settings for every build -------------------------------------
do
	local OFF = { "conditionEnemyFrozen", "conditionEnemyImmobilised", "conditionEnemyPinned", "conditionEnemyHeavyStunned", "conditionEnemyStunned", "conditionEnemyElectrocuted", "conditionEnemyFullLife", "conditionEnemyLowLife", "conditionKilledRecently", "conditionKilledShockedLast3Seconds", "conditionFrozenEnemyRecently", "conditionSurrounded", "multiplierNearbyEnemies", "multiplierNearbyCorpse", "conditionEnemyFireResZero", "conditionEnemyColdResZero", "conditionEnemyLightningResZero",
		"enemyLevel", "enemyFireResist", "enemyColdResist", "enemyLightningResist", "enemyChaosResist", "enemyMaxResist", "enemyEvasion", "enemyArmour", "enemyPhysicalDamage", "enemyCritChance", "enemyCritDamage", "enemySpeed", "enemyDamageRollRange", "presetBossSkills" }
	local changed = {}
	for _, k in ipairs(OFF) do local v = inp[k]; if v ~= nil and v ~= false and v ~= 0 then changed[#changed + 1] = k .. "=" .. tostring(v); inp[k] = nil end end
	if inp.customMods and #inp.customMods > 0 then changed[#changed + 1] = "customMods{" .. inp.customMods:gsub("%s+", " ") .. "}"; inp.customMods = "" end
	do
		local set = build.configTab.configSets and build.configTab.configSets[build.configTab.activeConfigSetId]
		for _, b in ipairs(set and set.customModsList or {}) do
			if b.text and #b.text > 0 then changed[#changed + 1] = "customBlock{" .. b.text:gsub("%s+", " ") .. "}"; b.text = ""; b.enabled = false end
		end
	end
	local counts = {}
	for _, g in ipairs(build.skillsTab.socketGroupList) do
		for _, gem in ipairs(g.gemList) do
			if (gem.count or 1) > 1 then
				local ge = gem.gemData and gem.gemData.grantedEffect
				local isMinion = ge and (ge.minionList and #ge.minionList > 0 or (ge.skillTypes and SkillType and ge.skillTypes[SkillType.Minion]))
				if not isMinion then counts[#counts + 1] = tostring(gem.nameSpec) .. " x" .. gem.count; gem.count = 1 end
			end
		end
		build.skillsTab:ProcessSocketGroup(g)
	end
	NORMLOG = "NORM" .. string.char(9) .. "off: " .. table.concat(changed, "; ") .. string.char(9) .. "count->1: " .. table.concat(counts, "; ")
end
B.calc()

-- ---- metric -------------------------------------------------------------
local function minionDPS(o) return o.Minion and (o.Minion.CombinedDPS or 0) or 0 end
local useFull = (B.o().FullDPS or 0) > 0
local function M(o)
	if useFull then return o.FullDPS or 0 end
	return math.max(o.CombinedDPS or 0, minionDPS(o))
end
if not useFull then
	-- pick the socket group with the highest damage as the main skill
	local best, bestV = build.mainSocketGroup, -1
	for gi, g in ipairs(build.skillsTab.socketGroupList) do
		if g.enabled ~= false then
			build.mainSocketGroup = gi
			local ok = pcall(B.calc)
			local o = B.o()
			local mo = build.calcsTab.mainEnv and build.calcsTab.mainEnv.minion and build.calcsTab.mainEnv.minion.output
			local v = ok and math.max(o.CombinedDPS or 0, mo and mo.CombinedDPS or 0) or 0
			if v > bestV then best, bestV = gi, v end
		end
	end
	build.mainSocketGroup = best; B.calc()
end
local function curM()
	local o = B.o()
	if useFull then return o.FullDPS or 0 end
	local mo = build.calcsTab.mainEnv and build.calcsTab.mainEnv.minion and build.calcsTab.mainEnv.minion.output
	return math.max(o.CombinedDPS or 0, mo and mo.CombinedDPS or 0)
end
local function mainName()
	local sk = build.calcsTab.mainEnv and build.calcsTab.mainEnv.player.mainSkill
	return sk and sk.activeEffect and sk.activeEffect.grantedEffect.name or "?"
end
local function desc()
	local o = B.o()
	return string.format("M %.0f | life %d es %d mana %d ehp %.0f | res %d/%d/%d/%d | str %d/%d dex %d/%d int %d/%d | armour %d eva %d",
		curM(), o.Life or 0, o.EnergyShield or 0, o.Mana or 0, o.TotalEHP or 0,
		o.FireResist or 0, o.ColdResist or 0, o.LightningResist or 0, o.ChaosResist or 0,
		o.Str or 0, o.ReqStr or 0, o.Dex or 0, o.ReqDex or 0, o.Int or 0, o.ReqInt or 0, o.Armour or 0, o.Evasion or 0)
end

local spec0 = build.spec
local c0, a0, _sa, _so, ws1o, ws2o, ws3o = spec0:CountAllocNodes()
ws1o, ws2o, ws3o = ws1o or 0, ws2o or 0, ws3o or 0
local origEHP = B.o().TotalEHP or 0
local EHP_TARGET = origEHP * 0.7
local origNot = 0
for id, n in pairs(spec0.allocNodes) do if n.type == "Notable" and not n.ascendancyName then origNot = origNot + 1 end end
W("BUILD\t", TAG, "\t", tostring(spec0.curClassName), "/", tostring(spec0.curAscendClassName), "\tlv ", tostring(build.characterLevel), "\ttree ", tostring(spec0.treeVersion), "\tmain ", mainName(), "\tmetric ", useFull and "FullDPS" or "CombinedDPS(main/minion)", NL)
W(NORMLOG, NL)
W("ORIG\tnodes ", c0, "+", a0, " ws ", ws1o, "/", ws2o, "/", ws3o, " notables ", origNot, "\t", desc(), NL)
local origM = curM()
W("ORIGSPIRIT\t", tostring(B.o().Spirit), " unres ", tostring(B.o().SpiritUnreserved), NL)
-- jewels the build socketed in the old tree
local jewelItems = {}
for nodeId, itemId in pairs(spec0.jewels) do
	if itemId and itemId > 0 and build.itemsTab.items[itemId] and spec0.allocNodes[nodeId] then jewelItems[#jewelItems + 1] = itemId end
end
table.sort(jewelItems)

function FIXSPIRIT(mainG)
	-- spirit: drop groups until the reservation fits
	for round = 1, 8 do
		local o = B.o()
		if (o.SpiritUnreserved or 0) >= 0 then break end
		local bestG, bestV
		for _, g in ipairs(build.skillsTab.socketGroupList) do
			if g.enabled ~= false and g ~= mainG then
				g.enabled = false; B.calc()
				local o2 = B.o()
				if (o2.SpiritUnreserved or 0) > (o.SpiritUnreserved or 0) then local v = curM(); if not bestV or v > bestV then bestG, bestV = g, v end end
				g.enabled = true
			end
		end
		if not bestG then break end
		bestG.enabled = false; B.calc()
		W("SPIRIT: disabled group ", tostring(bestG.gemList[1] and bestG.gemList[1].nameSpec), " M ", string.format("%.0f", curM()), " -> unreserved ", tostring(B.o().SpiritUnreserved), NL)
	end
end
-- ---- move to the 1.0 tree ------------------------------------------------
if LEVEL_CAP and build.characterLevel > LEVEL_CAP then build.characterLevel = LEVEL_CAP; build.characterLevelAutoMode = false end
build.treeTab:ConvertToVersion(TARGET, true, false)
local spec = build.spec
wipeTable(spec.jewels)
for id, node in pairs(spec.allocNodes) do
	if not node.ascendancyName and node.type ~= "ClassStart" and node.type ~= "AscendClassStart" then node.alloc = false; spec.allocNodes[id] = nil end
end
wipeTable(spec.hashOverrides)
spec:BuildAllDependsAndPaths()
for _, slot in pairs(build.itemsTab.sockets) do slot:SetSelItemId(0) end
build.itemsTab:PopulateSlots()
B.calc()
local _, a1 = spec:CountAllocNodes()
W("EMPTY10\tasc kept ", a1, "\t", desc(), "\tspirit ", tostring(B.o().Spirit), " unres ", tostring(B.o().SpiritUnreserved), NL)

local PTS = math.min(c0 - ws1o - ws2o - ws3o, POINT_CAP)
-- attribute preference: class default order by requirement
local function attrPick()
	local o = B.o()
	local d = { (o.ReqStr or 0) - (o.Str or 0), (o.ReqDex or 0) - (o.Dex or 0), (o.ReqInt or 0) - (o.Int or 0) }
	local bi, bv = nil, 0
	for i = 1, 3 do if d[i] > bv then bi, bv = i, d[i] end end
	return bi
end
local reqs = { B.o().ReqStr or 0, B.o().ReqDex or 0, B.o().ReqInt or 0 }
local defAttr = 1
for i = 2, 3 do if reqs[i] > reqs[defAttr] then defAttr = i end end

local attrCache = {}
local function evalNode(n)
	if n.isAttribute and not spec.hashOverrides[n.id] then
		local c = attrCache[n.id]
		if not c then
			c = copyTableSafe(spec.tree.nodes[n.id], true, true)
			spec:ReplaceNode(c, c.options[defAttr]); spec.tree:ProcessStats(c)
			attrCache[n.id] = c
		end
		return c
	end
	return n
end
local function hasUnparsed(n)
	for i, line in ipairs(n.sd or {}) do
		local m = n.mods and n.mods[i]
		if not m or not m.list or m.extra then return true end
	end
	return false
end
local function allocate(node)
	B.calc(); ATTR_M0 = curM(); ATTR_E0 = B.o().TotalEHP or 1
	local before = {}
	for id in pairs(spec.allocNodes) do before[id] = true end
	spec:AllocNode(node)
	for id, n in pairs(spec.allocNodes) do
		if not before[id] and n.isAttribute then
			B.calc()
			local pick = attrPick()
			if not pick then
				local bestS
				for opt = 1, 3 do
					spec:SwitchAttributeNode(id, opt); B.calc()
					local o = B.o()
					local sc = curM() / math.max(ATTR_M0 or 1, 1) + 0.5 * (o.TotalEHP or 0) / math.max(ATTR_E0 or 1, 1)
					if not bestS or sc > bestS * 1.0005 then bestS, pick = sc, opt end
				end
			end
			spec:SwitchAttributeNode(id, pick or defAttr)
		end
	end
	spec:BuildAllDependsAndPaths()
end
local keystones = {}
EVALS = 0
local function CNT(tag)
	local a = { spec:CountAllocNodes() }
	local modes = { [0] = 0, 0, 0, 0 }
	for id, n in pairs(spec.allocNodes) do if not n.ascendancyName and n.type ~= "ClassStart" then modes[n.allocMode or 0] = (modes[n.allocMode or 0] or 0) + 1 end end
	W(string.format("CNT\t%s\tused %d asc %d sasc %d sock %d ws %d/%d/%d\tmode0 %d mode1 %d mode2 %d\tspec.allocMode %d\tevals %d", tag, a[1], a[2], a[3], a[4], a[5] or 0, a[6] or 0, a[7] or 0, modes[0], modes[1], modes[2], spec.allocMode or 0, EVALS), NL)
	return a[1]
end
local function greedy(budget, label, metric, needEHP, isAsc, stopFn)
	local used = 0
	while used < budget do
		B.calc()
		if stopFn and stopFn(B.o()) then W(label, " stop: target reached", NL) break end
		local calcFunc = build.calcsTab:GetMiscCalculator()
		local base = metric(B.o(), true)
		local best, bestScore
		local nc = 0
		for id, n in pairs(spec.nodes) do
			if not n.alloc and n.path and n.pathDist and n.pathDist >= 1 and n.pathDist <= math.min(REACH or 10, budget - used)
				and (n.type == "Normal" or n.type == "Notable" or n.type == "Keystone")
				and ((isAsc and n.ascendancyName == spec.curAscendClassName) or (not isAsc and not n.ascendancyName))
				and (isAsc or n.type ~= "Normal" or n.pathDist <= 2)
				and not (n.type == "Keystone" and hasUnparsed(n)) then
				local okPath, add = true, {}
				for _, pn in ipairs(n.path) do
					if isAsc ~= (pn.ascendancyName ~= nil) then okPath = false break end
					add[evalNode(pn)] = true
				end
				if okPath then
					nc = nc + 1; EVALS = EVALS + 1
					local ok, o = pcall(calcFunc, { addNodes = add }, useFull, nil, not needEHP)
					if ok and o then
						local score = (metric(o) - base) / n.pathDist
						if not bestScore or score > bestScore then best, bestScore = n, score end
					end
				end
			end
		end
		if not best or bestScore <= math.abs(base) * 0.0002 then W(label, " stop: no gain left (cands ", nc, ")", NL) break end
		local dist, name, typ = best.pathDist, best.dn or best.name, best.type
		if typ == "Keystone" then keystones[#keystones + 1] = tostring(name) end
		local cBefore = select(1, spec:CountAllocNodes())
		local predM = base + bestScore * dist
		local pathTypes = {}
		for _, pn in ipairs(best.path) do pathTypes[#pathTypes + 1] = (pn.isAttribute and "A" or pn.type:sub(1,1)) .. tostring(pn.alloc and "*" or "") end
		allocate(best)
		used = used + dist
		B.calc()
		W(string.format("%s +%d (%d/%d) %s [%s] -> M %.0f ehp %.0f t=%.0fs", label, dist, used, budget, tostring(name), typ, curM(), B.o().TotalEHP or 0, os.clock() - t0), NL)
		local cAfter = select(1, spec:CountAllocNodes())
		W(string.format("  STEP\tdist %d cntDelta %d\tpred %.0f act %.0f\tcands %d\tpath %s", dist, cAfter - cBefore, predM, metric(B.o(), true), nc, table.concat(pathTypes, ",")), NL)
	end
	return used
end
local function mDPS(o, isCur) if isCur then return curM() end return M(o) end
local function mEHP(o) return o.TotalEHP or 0 end

-- ascendancy: keep what survived the conversion; fill the rest greedily
if a1 < 8 then greedy(8 - a1, "ASC", mDPS, false, true) end

-- jewel sockets: reserve points, place after the first DPS pass
local dpsPts = math.floor(PTS * DPS_SHARE + 0.5)
local used = greedy(math.floor(dpsPts * 0.6), "DPS1", mDPS, false, false)
local placed = 0
for _, itemId in ipairs(jewelItems) do
	local bestN
	for id, n in pairs(spec.nodes) do
		if n.type == "Socket" and not n.alloc and n.path and n.pathDist and not n.ascendancyName and build.itemsTab.sockets[id] then
			if not bestN or n.pathDist < bestN.pathDist then bestN = n end
		end
	end
	if not bestN or bestN.pathDist > 6 or used + bestN.pathDist > PTS then break end
	local d = bestN.pathDist
	allocate(bestN); used = used + d
	spec.jewels[bestN.id] = itemId
	build.itemsTab.sockets[bestN.id]:SetSelItemId(itemId)
	build.itemsTab:PopulateSlots()
	placed = placed + 1
	B.calc()
	W(string.format("JEWEL +%d (%d) %s -> M %.0f", d, used, tostring(build.itemsTab.items[itemId].name), curM()), NL)
end
used = used + greedy(math.max(dpsPts - used, 0), "DPS2", mDPS, false, false)
-- attribute requirements of gear and gems
while used < PTS do
	B.calc()
	if not attrPick() then break end
	local bestN
	for id, n in pairs(spec.nodes) do
		if n.isAttribute and not n.alloc and n.path and n.pathDist and n.pathDist >= 1 and not n.ascendancyName then
			if not bestN or n.pathDist < bestN.pathDist then bestN = n end
		end
	end
	if not bestN or used + bestN.pathDist > PTS then break end
	local d = bestN.pathDist
	allocate(bestN); used = used + d
end
B.calc(); W("REQ	used ", used, "	", desc(), NL); CNT("afterREQ")
used = used + greedy(PTS - used, "EHP", mEHP, true, false, function(o) return (o.TotalEHP or 0) >= EHP_TARGET end)
if used < PTS then used = used + greedy(PTS - used, "DPS3", mDPS, false, false) end
-- refine: drop the weakest branch, regrow, keep only if the build got better
local function branchList()
	local calcFunc = build.calcsTab:GetMiscCalculator()
	local base, baseE = curM(), B.o().TotalEHP or 0
	local list = {}
	for id, n in pairs(spec.allocNodes) do
		if not n.ascendancyName and n.type ~= "ClassStart" and n.type ~= "Socket" and (n.allocMode or 0) == 0 and n.depends and #n.depends >= 1 and #n.depends <= 8 then
			local okB, rem = true, {}
			for _, d in ipairs(n.depends) do
				if d.type == "Socket" or d.ascendancyName or d.type == "ClassStart" or (d.allocMode or 0) ~= 0 then okB = false break end
				rem[d] = true
			end
			if okB then
				local ok, o = pcall(calcFunc, { removeNodes = rem }, useFull, nil, false)
				if ok and o then
					local lossM = (base - M(o)) / math.max(base, 1)
					local lossE = (baseE - (o.TotalEHP or 0)) / math.max(baseE, 1)
					list[#list + 1] = { node = n, k = #n.depends, loss = (lossM + 0.3 * math.max(lossE, 0)) / #n.depends }
				end
			end
		end
	end
	table.sort(list, function(a, b) return a.loss < b.loss end)
	return list
end
local refineOK, refineTry, fails = 0, 0, 0
local tried = {}
while refineTry < 24 and fails < 6 and os.clock() - t0 < 1500 do
	B.calc()
	local list = branchList()
	local pick
	for _, b in ipairs(list) do if not tried[b.node.id] then pick = b break end end
	if not pick then break end
	refineTry = refineTry + 1
	tried[pick.node.id] = true
	local m0, e0 = curM(), B.o().TotalEHP or 0
	local state = spec:CreateUndoState()
	local name = tostring(pick.node.dn or pick.node.name)
	local cb = select(1, spec:CountAllocNodes())
	spec:DeallocNode(pick.node)
	W(string.format("  DEALLOC %s k %d removed %d", name, pick.k, cb - select(1, spec:CountAllocNodes())), NL)
	B.calc()
	greedy(pick.k, "  regrow", mDPS, false, false)
	B.calc()
	local m1, e1 = curM(), B.o().TotalEHP or 0
	if m1 > m0 * 1.003 and e1 >= math.min(e0, EHP_TARGET) * 0.98 then
		refineOK = refineOK + 1; fails = 0; tried = {}
		W(string.format("REFINE ok: dropped %s (%d) M %.0f -> %.0f ehp %.0f -> %.0f t=%.0fs", name, pick.k, m0, m1, e0, e1, os.clock() - t0), NL)
	else
		spec:RestoreUndoState(state); spec:BuildAllDependsAndPaths(); B.calc()
		fails = fails + 1
		W(string.format("REFINE no: %s (%d) M %.0f vs %.0f", name, pick.k, m1, m0), NL)
	end
end
W("REFINE done ok ", refineOK, " tries ", refineTry, NL); CNT("afterREFINE")
-- weapon set points
for ws, budget in ipairs({ ws1o, ws2o, ws3o }) do
	if budget > 0 then
		spec.allocMode = ws
		spec:BuildAllDependsAndPaths()
		local u = greedy(budget, "WS" .. ws, mDPS, false, false)
		spec.allocMode = 0
		spec:BuildAllDependsAndPaths()
		W("WS", ws, " used ", u, "/", budget, NL); CNT("afterWS" .. ws)
	end
end
B.calc()
do local o = B.o(); W(string.format("PRESPIRIT\tM %.0f Spirit %s unreserved %s mainWS %s", curM(), tostring(o.Spirit), tostring(o.SpiritUnreserved), tostring(build.skillsTab:GetSocketGroupWeaponSet(build.skillsTab.socketGroupList[build.mainSocketGroup]))), NL) end
for gi, g in ipairs(build.skillsTab.socketGroupList) do local names = {} for _, gm in ipairs(g.gemList) do names[#names+1] = tostring(gm.nameSpec) end W("GROUP\t", gi, "\ten ", tostring(g.enabled), "\tset ", tostring(g.usingSkillSet), "\t", table.concat(names, "+"), NL) end
FIXSPIRIT(build.skillsTab.socketGroupList[build.mainSocketGroup])
B.calc()
local o = B.o()
local nots = {}
for id, n in pairs(spec.allocNodes) do if n.type == "Notable" and not n.ascendancyName then nots[#nots + 1] = tostring(n.dn or n.name) end end
table.sort(nots)
local ascs = {}
for id, n in pairs(spec.allocNodes) do if n.ascendancyName and (n.type == "Notable" or n.type == "Keystone") then ascs[#ascs + 1] = tostring(n.dn or n.name) end end
table.sort(ascs)
W("QUALITY\tnotables ", #nots, " vs orig ", origNot, "\tehp target ", string.format("%.0f", EHP_TARGET), NL)
W("NOTABLES\t", #nots, "\t", table.concat(nots, "; "), NL)
W("ASCNODES\t", table.concat(ascs, "; "), NL)
W("KEYSTONES\t", table.concat(keystones, "; "), NL)
CNT("final")
local cu, au = spec:CountAllocNodes()
W(string.format("RESULT\t%s\t%s/%s\t%s\tlv %d\torig05 %.0f\tnew10 %.0f\tratio %.3f\tpoints %d/%d asc %d\tjewels %d/%d\t%s", TAG, tostring(spec.curClassName), tostring(spec.curAscendClassName), mainName(), build.characterLevel, origM, curM(), curM() / math.max(origM, 1), cu, PTS, au, placed, #jewelItems, desc()), NL)
local xmlOut = build:SaveDB("code")
local fo = io.open(outDir .. "/" .. TAG .. ".xml", "wb"); fo:write(xmlOut or ""); fo:close()
W("DONE t=", string.format("%.0f", os.clock() - t0), "s", NL)
out:close()
