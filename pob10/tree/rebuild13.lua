-- tree v3: rebuild the passive tree of a full-gear build on a target tree (default 1_0).
-- luajit rebuild12.lua <toolsdir> <xmlfile> <outdir> <tag> [dpsShare=0.75] [levelCap] [pointCap=123] [target=1_0] [key=value ...]
--   keys: minehp=<abs EHP>  minres=<abs ele res, e.g. 75>  ehprel=<fraction of the original tree's EHP, default 0.7; 0 = off>
--         lazy=1|0  topk=30  rescan=5  maxsec=1500  ws1=<pts> ws2=<pts> (only used when the input tree is empty)
-- Changes from v2 (rebuild11.lua), each tied to a measured defect (see pob10-tree-v2.md):
--   * budgets count the nodes actually allocated (by allocMode), not the candidate's pathDist
--   * weapon-set candidates use the path AllocNode really takes and are evaluated with allocMode = set
--   * survival (EHP / resists / attributes / spirit) is a constraint phase; DPS phases and refine may not break it
--   * lazy re-evaluation of candidates (top-K + changed paths, periodic full rescan)
local dir, xmlPath, outDir, TAG = arg[1], arg[2], arg[3], arg[4]
local DPS_SHARE = tonumber(arg[5]) or 0.75
local LEVEL_CAP = tonumber(arg[6])
local POINT_CAP = tonumber(arg[7]) or 123
local TARGET = arg[8] or "1_0"
local OPT = {}
for i = 9, #arg do local k, v = tostring(arg[i]):match("^([%w_]+)=(.*)$"); if k then OPT[k] = v end end
local MIN_EHP = tonumber(OPT.minehp) or 0
local MIN_RES = tonumber(OPT.minres)
local EHP_REL = tonumber(OPT.ehprel) or 0.7
local LAZY = (OPT.lazy or "1") ~= "0"
local TOPK = tonumber(OPT.topk) or 30
local RESCAN = tonumber(OPT.rescan) or 5
local MAXSEC = tonumber(OPT.maxsec) or 1500
REACH = tonumber(OPT.reach) or 10
REACH_KS = tonumber(OPT.reachks) or 25
-- FIX stage: a keystone can be the whole survival answer (measured: Q-I7 Sacrifice of Flesh, ehp 30k -> 224k), so in kind=fix keystones are reachable up to the points left
FIX_KS_ANY = (OPT.fixksreach or "1") ~= "0"
FIXLAZY = OPT.fixlazy == "1"  -- lazy candidate re-evaluation in the survival phase too (default off)
local B = dofile(dir .. "/blib.lua"); B.init()
local NL = string.char(10)
local out = io.open(outDir .. "/" .. TAG .. ".txt", "w")
local function W(...) out:write(...); out:flush() end
local t0 = os.clock()
local function T() return os.clock() - t0 end

local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, TAG)
local inp = build.configTab.input
inp.enemyIsBoss = "Pinnacle"

-- ---- common settings for every build (same as v2) ------------------------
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
	NORMLOG = "NORM\toff: " .. table.concat(changed, "; ") .. "\tcount->1: " .. table.concat(counts, "; ")
end
B.calc()

-- ---- metric (same as v2) ---------------------------------------------------
local function minionDPS(o) return o.Minion and (o.Minion.CombinedDPS or 0) or 0 end
local useFull = (B.o().FullDPS or 0) > 0
local function M(o)
	if useFull then return o.FullDPS or 0 end
	return math.max(o.CombinedDPS or 0, minionDPS(o))
end
if not useFull then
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
	return string.format("M %.0f | life %d es %d mana %d ehp %.0f | res %d/%d/%d/%d | str %d/%d dex %d/%d int %d/%d | spirit %s/%s | armour %d eva %d",
		curM(), o.Life or 0, o.EnergyShield or 0, o.Mana or 0, o.TotalEHP or 0,
		o.FireResist or 0, o.ColdResist or 0, o.LightningResist or 0, o.ChaosResist or 0,
		o.Str or 0, o.ReqStr or 0, o.Dex or 0, o.ReqDex or 0, o.Int or 0, o.ReqInt or 0,
		tostring(o.SpiritUnreserved), tostring(o.Spirit), o.Armour or 0, o.Evasion or 0)
end

SPIRITTAG = "SPIRIT fallback"
local function FIXSPIRIT(mainG)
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
		W(SPIRITTAG, ": disabled group ", tostring(bestG.gemList[1] and bestG.gemList[1].nameSpec), " -> unreserved ", tostring(B.o().SpiritUnreserved), string.format(" M %.0f", curM()), NL)
	end
end

-- ---- original tree ------------------------------------------------------------
local spec0 = build.spec
-- keystones the human tree took: allowed even when PoB leaves a line unparsed (the player accepted it;
-- measured: r9uo Trusted Kinship "two Companions" unparsed, +52 unreserved spirit)
local ORIG_KS = {}
for _, n in pairs(spec0.allocNodes) do if n.type == "Keystone" then ORIG_KS[n.dn] = true end end
local c0, a0, _sa, _so, ws1o, ws2o, ws3o = spec0:CountAllocNodes()
ws1o, ws2o, ws3o = ws1o or 0, ws2o or 0, ws3o or 0
-- the original must itself be valid: if it over-reserves spirit on this data, drop groups the same way first
if (B.o().SpiritUnreserved or 0) < 0 then
	SPIRITTAG = "ORIG spirit"
	local m0, e0 = curM(), B.o().TotalEHP or 0
	FIXSPIRIT(build.skillsTab.socketGroupList[build.mainSocketGroup])
	B.calc()
	W(string.format("ORIG spirit fixed: M %.0f -> %.0f ehp %.0f -> %.0f unreserved %s", m0, curM(), e0, B.o().TotalEHP or 0, tostring(B.o().SpiritUnreserved)), NL)
	SPIRITTAG = "SPIRIT fallback"
end
local o0 = B.o()
local origEHP = o0.TotalEHP or 0
local origRes = { o0.FireResist or 0, o0.ColdResist or 0, o0.LightningResist or 0 }
-- attribute shortfall the human build itself accepted (PoB shows unmet requirements, e.g. r9uo str 84/771): not demanded
local origAttrShort = { math.max(0, (o0.ReqStr or 0) - (o0.Str or 0)), math.max(0, (o0.ReqDex or 0) - (o0.Dex or 0)), math.max(0, (o0.ReqInt or 0) - (o0.Int or 0)) }
local origSpiritFree = o0.SpiritUnreserved or 0
local origNot = 0
for id, n in pairs(spec0.allocNodes) do if n.type == "Notable" and not n.ascendancyName then origNot = origNot + 1 end end
local origM = curM()
local origEmpty = (c0 or 0) == 0 or OPT.fromempty == "1"  -- fromempty=1: plan as if no human tree existed (1.0 use)
W("BUILD\t", TAG, "\t", tostring(spec0.curClassName), "/", tostring(spec0.curAscendClassName), "\tlv ", tostring(build.characterLevel), "\ttree ", tostring(spec0.treeVersion), " -> ", TARGET, "\tmain ", mainName(), "\tmetric ", useFull and "FullDPS" or "CombinedDPS(main/minion)", NL)
W(NORMLOG, NL)
W("ORIG\tnodes ", c0, "+", a0, " ws ", ws1o, "/", ws2o, "/", ws3o, " (main = nodes - ws = ", c0 - ws1o - ws2o - ws3o, ") notables ", origNot, "\t", desc(), NL)
local jewelItems = {}
for nodeId, itemId in pairs(spec0.jewels) do
	if itemId and itemId > 0 and build.itemsTab.items[itemId] and spec0.allocNodes[nodeId] then jewelItems[#jewelItems + 1] = itemId end
end
table.sort(jewelItems)

-- ---- survival targets ----------------------------------------------------------
-- from an empty tree the floor is the empty tree's own EHP (measured: 0051 Spark took Chaos Inoculation with no ES gear -> life 1, EHP 872 -> 1)
local EHP_T = math.max(MIN_EHP, origEmpty and origEHP or EHP_REL * origEHP)
local RES_T = {}
for i = 1, 3 do
	if MIN_RES then RES_T[i] = origEmpty and MIN_RES or math.min(MIN_RES, origRes[i]) else RES_T[i] = nil end
end
W(string.format("TARGETS\tehp %.0f (minehp %.0f, ehprel %.2f x orig %.0f)\tres %s/%s/%s (minres %s, capped at orig)\tspirit free >= 0", EHP_T, MIN_EHP, EHP_REL, origEHP,
	tostring(RES_T[1]), tostring(RES_T[2]), tostring(RES_T[3]), tostring(MIN_RES)), NL)

-- ---- move to the target tree ---------------------------------------------------
if LEVEL_CAP and build.characterLevel > LEVEL_CAP then build.characterLevel = LEVEL_CAP; build.characterLevelAutoMode = false end
-- weapons: emptying the tree can drop an off-hand that a tree/jewel flag allowed (PoB ValidateWeaponSlots);
-- PoB never re-equips it, so remember and re-equip when valid again (measured: r9uo Greatclub + Sceptre, GiantsBlood)
local MAIN_SKILL = mainName()
local function fixMainGroup(tag)
	if mainName() == MAIN_SKILL then return end
	local cur = build.mainSocketGroup
	for gi, g in ipairs(build.skillsTab.socketGroupList) do
		for _, gem in ipairs(g.gemList) do
			local ge = gem.gemData and gem.gemData.grantedEffect or gem.grantedEffect
			if (ge and ge.name == MAIN_SKILL) or gem.nameSpec == MAIN_SKILL then
				build.mainSocketGroup = gi; B.calc()
				if mainName() == MAIN_SKILL then W(string.format("MAINGROUP %s: %d -> %d (%s) M %.0f", tag, cur, gi, MAIN_SKILL, curM()), NL) return end
			end
		end
	end
	build.mainSocketGroup = cur; B.calc()
	W("MAINGROUP ", tag, ": main skill ", MAIN_SKILL, " not found, now ", mainName(), NL)
end
local weaponBefore = {}
for name, slot in pairs(build.itemsTab.slots) do if name:match("^Weapon") and (slot.selItemId or 0) > 0 then weaponBefore[name] = slot.selItemId end end
build.treeTab:ConvertToVersion(TARGET, true, false)
local spec = build.spec
wipeTable(spec.jewels)
for id, node in pairs(spec.allocNodes) do
	if not node.ascendancyName and node.type ~= "ClassStart" and node.type ~= "AscendClassStart" then node.alloc = false; node.allocMode = 0; spec.allocNodes[id] = nil end
end
wipeTable(spec.hashOverrides)
spec.allocMode = 0
spec:BuildAllDependsAndPaths()
for _, slot in pairs(build.itemsTab.sockets) do slot:SetSelItemId(0) end
build.itemsTab:PopulateSlots()
B.calc()
local lostWeapons = {}
for name, id in pairs(weaponBefore) do
	local sl = build.itemsTab.slots[name]
	if sl and (sl.selItemId or 0) ~= id then
		lostWeapons[#lostWeapons + 1] = { slot = name, id = id }
		W("LOST weapon ", name, " ", tostring(build.itemsTab.items[id] and build.itemsTab.items[id].name), " (unequipped when the tree was emptied)", NL)
	end
end
function REEQUIP()
	for i = #lostWeapons, 1, -1 do
		local lw = lostWeapons[i]
		local it = build.itemsTab.items[lw.id]
		local sl = build.itemsTab.slots[lw.slot]
		if it and sl and (sl.selItemId or 0) == 0 and build.itemsTab:IsItemValidForSlot(it, lw.slot) then
			sl:SetSelItemId(lw.id); build.itemsTab:PopulateSlots(); B.calc()
			table.remove(lostWeapons, i)
			fixMainGroup("reequip")
			W("REEQUIP ", lw.slot, " ", tostring(it.name), string.format(" -> M %.0f spirit free %s", curM(), tostring(B.o().SpiritUnreserved)), NL)
		end
	end
end

-- PoB unequips a weapon when a trial removes its tree flag (Giant's Blood) and never puts it back, even after the
-- trial is undone (measured: r9uo REFINE tried Giant's Blood -> sceptre gone -> main skill Mace Strike, 85,836 -> 10,712).
-- After every undo, put back any original weapon that is valid again.
function ENSURE_WEAPONS()
	for name, id in pairs(weaponBefore) do
		local sl = build.itemsTab.slots[name]
		local it = build.itemsTab.items[id]
		if sl and it and (sl.selItemId or 0) == 0 and build.itemsTab:IsItemValidForSlot(it, name) then
			sl:SetSelItemId(id); build.itemsTab:PopulateSlots(); B.calc()
			fixMainGroup("ensure")
			W("REEQUIP after undo ", name, " ", tostring(it.name), string.format(" -> M %.0f", curM()), NL)
		end
	end
end

-- actual node counts by kind: main (allocMode 0, non-ascendancy), ws1..3, asc
local function counts()
	local c = { main = 0, asc = 0, [1] = 0, [2] = 0, [3] = 0 }
	for id, n in pairs(spec.allocNodes) do
		if n.type ~= "ClassStart" and n.type ~= "AscendClassStart" and n.isFreeAllocate == nil then
			if n.ascendancyName then
				if not n.isMultipleChoiceOption then c.asc = c.asc + 1 end
			elseif (n.allocMode or 0) == 0 then c.main = c.main + 1
			else c[n.allocMode] = (c[n.allocMode] or 0) + 1 end
		end
	end
	return c
end
local function cntOf(c, mode, isAsc) if isAsc then return c.asc end if mode == 0 then return c.main end return c[mode] end
local cE = counts()
W("EMPTY\tasc kept ", cE.asc, "\tmain ", cE.main, "\t", desc(), NL)

local PTS = math.min(c0 - ws1o - ws2o - ws3o, POINT_CAP)
local WSB = { ws1o, ws2o, ws3o }
if origEmpty then PTS = POINT_CAP; WSB = { tonumber(OPT.ws1) or 0, tonumber(OPT.ws2) or 0, 0 } end
W("BUDGET\tmain ", PTS, "\tws ", WSB[1], "/", WSB[2], "/", WSB[3], NL)
-- joint plan: the main skill's weapon set points are searched together with the main points, then the leaf
-- branches are moved into that set (measured: kid8 human ws1 x2.16 DPS vs separate ws search x1.45)
local MS = build.skillsTab:GetSocketGroupWeaponSet(build.skillsTab.socketGroupList[build.mainSocketGroup]) or 1
local JOINT = (OPT.joint or "1") ~= "0" and (WSB[MS] or 0) > 0
CAP = PTS + (JOINT and WSB[MS] or 0)
W("PLAN\tmain skill weapon set ", MS, "\tjoint ", tostring(JOINT), "\tsearch cap ", CAP, NL)

-- ---- survival deficit ------------------------------------------------------------
local function deficit(o)
	local d, parts = 0, {}
	local A = { { "Str", "ReqStr" }, { "Dex", "ReqDex" }, { "Int", "ReqInt" } }
	for ai, a in ipairs(A) do
		local s = math.max(0, (o[a[2]] or 0) - (o[a[1]] or 0) - (origEmpty and 0 or origAttrShort[ai]))
		if s > 0 then d = d + s / 20; parts[#parts + 1] = a[1] .. "-" .. s end
	end
	local sp = math.max(0, -(o.SpiritUnreserved or 0))
	-- only demand spirit the original build could afford
	if sp > 0 and origSpiritFree >= 0 then d = d + sp / 20; parts[#parts + 1] = "spirit-" .. sp end
	if EHP_T > 0 then
		local e = o.TotalEHP or 0
		if e < EHP_T * 0.995 then d = d + (EHP_T - e) / EHP_T * 10; parts[#parts + 1] = string.format("ehp-%.0f%%", (EHP_T - e) / EHP_T * 100) end
	end
	local R = { o.FireResist or 0, o.ColdResist or 0, o.LightningResist or 0 }
	local RN = { "fire", "cold", "light" }
	for i = 1, 3 do
		if RES_T[i] and R[i] < RES_T[i] then d = d + (RES_T[i] - R[i]) / 10; parts[#parts + 1] = RN[i] .. "-" .. (RES_T[i] - R[i]) end
	end
	return d, table.concat(parts, ",")
end

-- ---- attribute handling -------------------------------------------------------------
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
local PREF_ATTR = defAttr
local attrCache = {}
local wsProxy = {}
local function evalNode(n, ws)
	local e = n
	if n.isAttribute and not spec.hashOverrides[n.id] then
		local key = n.id * 4 + PREF_ATTR
		local c = attrCache[key]
		if not c then
			c = copyTableSafe(spec.tree.nodes[n.id], true, true)
			spec:ReplaceNode(c, c.options[PREF_ATTR]); spec.tree:ProcessStats(c)
			attrCache[key] = c
		end
		e = c
	end
	if ws and ws > 0 then
		-- the calc reads allocMode to add the WeaponSet<n> condition; unallocated nodes carry 0
		wsProxy[ws] = wsProxy[ws] or setmetatable({}, { __mode = "k" })
		local p = wsProxy[ws][e]
		if not p then p = setmetatable({ allocMode = ws }, { __index = e }); wsProxy[ws][e] = p end
		e = p
	end
	return e
end
local function hasUnparsed(n)
	if ORIG_KS[n.dn] then return false end
	for i, line in ipairs(n.sd or {}) do
		local m = n.mods and n.mods[i]
		if not m or not m.list or m.extra then return true end
	end
	return false
end
local function allocate(node, path)
	B.calc(); local m0 = curM(); local e0 = B.o().TotalEHP or 1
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
					local sc = curM() / math.max(m0, 1) + 0.5 * (o.TotalEHP or 0) / math.max(e0, 1)
					if not bestS or sc > bestS * 1.0005 then bestS, pick = sc, opt end
				end
			end
			spec:SwitchAttributeNode(id, pick or defAttr)
		end
	end
	spec:BuildAllDependsAndPaths()
	if #lostWeapons > 0 then B.calc(); REEQUIP() end
end

-- ---- greedy ------------------------------------------------------------------------------
EVALS, STEPS = 0, 0
local keystones = {}
local function nodeWouldBeGlobal(pn, target)
	return target.ascendancyName or pn.type == "Keystone" or pn.type == "Socket" or pn.containJewelSocket
end
-- opts: budget, label, kind ("dps" | "fix"), isAsc, ws, check (reject steps that raise the deficit), ban (shared table)
local function greedy(opts)
	local budget, label, kind, isAsc, ws = opts.budget, opts.label, opts.kind, opts.isAsc and true or false, opts.ws or 0
	local ban = opts.ban or {}
	local used = 0
	local cache = {}      -- node -> { score, dist }
	local step = 0
	local evals0 = EVALS
	local wide = false
	while used < budget do
		if T() > MAXSEC then W(label, " stop: time cap", NL) break end
		B.calc()
		local o = B.o()
		local base = curM()
		local baseD = deficit(o)
		local baseE = o.TotalEHP or 0
		if kind == "fix" and baseD <= 1e-9 then W(label, " stop: constraints met", NL) break end
		local calcFunc = build.calcsTab:GetMiscCalculator()
		local left = budget - used
		-- candidate list
		local all = {}
		for id, n in pairs(spec.nodes) do
			if not n.alloc and not ban[id] and n.path and n.pathDist and n.pathDist >= 1 and n.pathDist <= math.min(wide and left or (n.type == "Keystone" and ((kind == "fix" and FIX_KS_ANY) and left or REACH_KS) or REACH), left)
				and (n.type == "Normal" or n.type == "Notable" or n.type == "Keystone")
				and ((isAsc and n.ascendancyName == spec.curAscendClassName) or (not isAsc and not n.ascendancyName))
				and (isAsc or wide or n.type ~= "Normal" or n.pathDist <= 2)
				and not (n.type == "Keystone" and hasUnparsed(n))
				and not (ws > 0 and n.type == "Keystone") then
				all[#all + 1] = n
			end
		end
		local full = (not LAZY) or step % RESCAN == 0 or (kind == "fix" and not FIXLAZY)
		local evalSet = {}
		if full then
			evalSet = all
		else
			local ranked = {}
			for _, n in ipairs(all) do
				local c = cache[n]
				if not c or c.dist ~= n.pathDist then evalSet[#evalSet + 1] = n else ranked[#ranked + 1] = n end
			end
			table.sort(ranked, function(a, b) return cache[a].score > cache[b].score end)
			for i = 1, math.min(TOPK, #ranked) do evalSet[#evalSet + 1] = ranked[i] end
		end
		local best, bestScore, bestPath, bestCost
		local nc = 0
		for _, n in ipairs(evalSet) do
			local path = (ws > 0) and spec:GetEffectiveAllocationPath(n) or n.path
			local okPath = path ~= nil and #path >= 1 and #path <= left
			local add = {}
			if okPath then
				for _, pn in ipairs(path) do
					if isAsc ~= (pn.ascendancyName ~= nil) then okPath = false break end
					if ws > 0 and nodeWouldBeGlobal(pn, n) then okPath = false break end
					if not pn.alloc then add[evalNode(pn, ws)] = true end
				end
			end
			if okPath then
				local cost = 0
				for _ in pairs(add) do cost = cost + 1 end
				if cost >= 1 then
					nc = nc + 1; EVALS = EVALS + 1
					local ok, r
					if kind == "fix" then
						ok, r = pcall(calcFunc, { addNodes = add }, useFull, nil, false)
					elseif useFull and not opts.check then
						ok, r = pcall(calcFunc, { addNodes = add }, useFull, { fullDPSOnly = true }, true)
					else
						ok, r = pcall(calcFunc, { addNodes = add }, useFull, nil, not opts.check)
					end
					if ok and r then
						local score
						if kind == "fix" then
							local dg = baseD - deficit(r)
							local rel = math.max(-0.5, math.min(0.5, (M(r) - base) / math.max(base, 1)))
							score = (dg > 1e-9) and dg / cost * (1 + 0.2 * rel) or 0
						elseif kind == "ehp" then
							-- leftover points (ascendancy left empty by the DPS pass): EHP per point, DPS as a small tie-break
							local rel = math.max(-0.5, math.min(0.5, (M(r) - base) / math.max(base, 1)))
							score = ((r.TotalEHP or 0) - baseE) / math.max(baseE, 1) / cost * (1 + 0.2 * rel)
							if opts.check and deficit(r) > baseD + 1e-9 then score = -1 end
						else
							score = (M(r) - base) / cost
							if opts.check and deficit(r) > baseD + 1e-9 then score = -1 end
						end
						cache[n] = { score = score, dist = n.pathDist }
						if not bestScore or score > bestScore then best, bestScore, bestPath, bestCost = n, score, path, cost end
					end
				end
			end
		end
		step = step + 1
		local minGain = (kind == "fix" or kind == "ehp") and 1e-9 or math.abs(base) * 0.0002
		if not best or bestScore <= minGain then
			if not full and LAZY then
				-- lazy pass found nothing: force a full scan before giving up
				step = 0
				local any = false
				for _ in pairs(cache) do any = true break end
				cache = {}
				if any then goto continue end
			end
			-- FIX: before giving up, widen once to every node within the points left (measured: r9uo stopped at
			-- Int-6 with 6 points left, no Int node within the normal-node radius 2)
			if not wide and left > 2 and not isAsc and ws == 0 then wide = true; cache = {}; step = 0; W(label, " widen: no gain within reach "..REACH.." (normal nodes 2), scanning all nodes within ", left, " pts", NL) goto continue end
			W(label, " stop: no gain left (cands ", nc, ")", NL) break
		end
		do
			local name, typ = best.dn or best.name, best.type
			local c1 = counts()
			local state = spec:CreateUndoState()
			local sp0 = math.max(0, -(o.SpiritUnreserved or 0))
			allocate(best)
			B.calc()
			local c2 = counts()
			local delta = cntOf(c2, ws, isAsc) - cntOf(c1, ws, isAsc)
			local leak = (ws > 0 or isAsc) and (c2.main - c1.main) or 0
			local dNow = deficit(B.o())
			local spNow = math.max(0, -(B.o().SpiritUnreserved or 0))
			-- spirit is a hard limit (FIX only adds nodes, it cannot undo a reservation increase): measured w0q1
			-- a DPS pick must not collapse EHP below the target (CI with no ES gear: life 1); FIX could not buy it back
			local eNow = B.o().TotalEHP or 0
			local collapse = kind == "dps" and EHP_T > 0 and eNow < EHP_T * 0.995 and eNow < (o.TotalEHP or 0) * 0.5
			if collapse then W(string.format("%s reject %s: EHP %.0f -> %.0f (target %.0f)", label, tostring(name), o.TotalEHP or 0, eNow, EHP_T), NL) end
			if collapse or (opts.check and dNow > baseD + 1e-9) or (kind == "dps" and spNow > sp0) then
				spec:RestoreUndoState(state); spec:BuildAllDependsAndPaths(); B.calc(); ENSURE_WEAPONS()
				ban[best.id] = true
				W(string.format("%s reject %s: deficit %.3f -> %.3f spirit short %d -> %d", label, tostring(name), baseD, dNow, sp0, spNow), NL)
			else
				if typ == "Keystone" then keystones[#keystones + 1] = tostring(name) end
				used = used + delta + leak
				STEPS = STEPS + 1
				W(string.format("%s +%d (%d/%d) %s [%s] -> M %.0f ehp %.0f D %.3f t=%.0fs | cost %d delta %d leak %d cands %d/%d%s", label, delta, used, budget, tostring(name), typ, curM(), B.o().TotalEHP or 0, dNow, T(), bestCost, delta, leak, nc, #all, full and " full" or ""), NL)
			end
		end
		::continue::
	end
	W(string.format("%s done used %d/%d evals %d t=%.0fs", label, used, budget, EVALS - evals0, T()), NL)
	return used
end

local function mainLeft() return CAP - counts().main end

-- 1) ascendancy: keep what survived; fill the rest
if cE.asc < 8 then greedy({ budget = 8 - cE.asc, label = "ASC", kind = "dps", isAsc = true }) end

-- 1a) a lost weapon whose flag no jewel restores: take the nearest node granting that flag
if #lostWeapons > 0 then
	local FLAGS = { GiantsBlood = true, InstrumentsOfPower = true, LordOfTheWilds = true, ArcaneArchery = true }
	local best
	for id, n in pairs(spec.nodes) do
		if not n.alloc and n.path and n.pathDist and not n.ascendancyName then
			for _, m in ipairs(n.modList or {}) do if FLAGS[m.name] and (not best or n.pathDist < best.pathDist) then best = n end end
		end
	end
	W("WEAPONFLAG nearest flag node ", best and tostring(best.dn) or "none", " dist ", best and best.pathDist or -1, " (decided after jewels)", NL)
	WEAPONFLAG_NODE = best
end
-- 1b) optional seeds: seed=<name>|<name> allocates those nodes first (keystone-first, like a human plan)
if OPT.seed and #OPT.seed > 0 then
	for nm in OPT.seed:gmatch("[^|]+") do
		local tgt
		for id, n in pairs(spec.nodes) do if (n.dn or n.name) == nm and not n.ascendancyName and not n.alloc and n.path then tgt = n break end end
		if tgt and tgt.pathDist <= mainLeft() then
			local c1 = counts().main
			allocate(tgt); B.calc()
			W(string.format("SEED +%d %s -> M %.0f ehp %.0f", counts().main - c1, nm, curM(), B.o().TotalEHP or 0), NL)
		else
			W("SEED not found / unreachable: ", nm, NL)
		end
	end
end

-- 3) jewel sockets (nearest free socket). Placed after DPS1 so the sockets sit near the damage clusters,
--    but first when the empty tree has no damage at all (measured: Spirit Walker r9uo, spirit from a unique jewel)
local JEWEL_REACH = tonumber(OPT.jewelreach) or 10
local JEWEL_CANDS = tonumber(OPT.jewelcands) or 8
local placed = 0
local jewelPlaced = {}   -- itemId -> socket node id
-- try a jewel in a socket (with the socket's path), measure, undo
local function jewelTry(sock, itemId)
	B.calc()
	local m0, d0 = curM(), deficit(B.o())
	local state = spec:CreateUndoState()
	local c1 = counts().main
	allocate(sock); B.calc()
	local mp, dp = curM(), deficit(B.o())   -- path only: its value is not the jewel's
	local ksBefore = {}   -- keystones already conquered without this jewel are not its value
	for id, n in pairs(spec.nodes) do if n.conqueredBy and n.type == "Keystone" then ksBefore[id] = true end end
	spec.jewels[sock.id] = itemId; build.itemsTab.sockets[sock.id]:SetSelItemId(itemId); build.itemsTab:PopulateSlots(); B.calc()
	local cost = counts().main - c1
	local mj, dj = curM(), deficit(B.o())
	local g = (mj - m0) / math.max(m0, 1) + 0.5 * (d0 - dj)
	local jm = (mj - mp) / math.max(mp, 1) + 0.5 * (dp - dj)
	-- a Timeless jewel adds nothing by itself: its value is the keystone it conquers (measured: Q-I7 Undying Hate ->
	-- Sacrifice of Flesh, ehp 30k -> 224k). Measure the best conquered keystone in range, per point of its path.
	local ksBest, ksName, ksCost = 0, nil, 0
	for id, n in pairs(spec.nodes) do
		if n.conqueredBy and n.type == "Keystone" and not ksBefore[id] and not n.alloc and n.path and n.pathDist and n.pathDist >= 1 and n.pathDist <= mainLeft() and not hasUnparsed(n) then
			local st2 = spec:CreateUndoState()
			local c2 = counts().main
			allocate(n); B.calc()
			local kc = counts().main - c2
			local kg = ((curM() - mj) / math.max(mj, 1) + 0.5 * (dj - deficit(B.o()))) / math.max(kc, 1)
			EVALS = EVALS + 1
			spec:RestoreUndoState(st2); spec:BuildAllDependsAndPaths(); B.calc()
			if kg > ksBest then ksBest, ksName, ksCost = kg, n.dn, kc end
		end
	end
	if ksName then
		W(string.format("JEWELKS %s at socket %d: conquered keystone %s +%d pts gain/pt %.3f", tostring(build.itemsTab.items[itemId].name), sock.id, ksName, ksCost, ksBest), NL)
		jm = jm + ksBest * math.max(ksCost, 1); g = g + ksBest * math.max(ksCost, 1); cost = cost + ksCost
	end
	build.itemsTab.sockets[sock.id]:SetSelItemId(0); spec.jewels[sock.id] = nil
	spec:RestoreUndoState(state); spec:BuildAllDependsAndPaths(); build.itemsTab:PopulateSlots(); B.calc()
	return g, cost, jm
end
-- each jewel goes to the socket with the best gain per point among the nearest JEWEL_CANDS; no gain -> not placed
-- (measured: cpyg radius jewels at the nearest socket cost 22 pts for 0 DPS)
local function placeJewels(tag)
	for _, itemId in ipairs(jewelItems) do
		if not jewelPlaced[itemId] then
			B.calc()
			local socks = {}
			for id, n in pairs(spec.nodes) do
				if n.type == "Socket" and not n.alloc and n.path and n.pathDist and n.pathDist <= math.min(JEWEL_REACH, mainLeft()) and not n.ascendancyName and build.itemsTab.sockets[id] then socks[#socks + 1] = n end
			end
			table.sort(socks, function(a, b) return a.pathDist < b.pathDist end)
			local nTry = math.min(#socks, JEWEL_CANDS)
			local best, bestS, bestG, bestJ
			for i = 1, nTry do
				local g, c, jm = jewelTry(socks[i], itemId)
				EVALS = EVALS + 1
				if jm > 0.002 and (not bestS or g / math.max(c, 1) > bestS) then best, bestS, bestG, bestJ = socks[i], g / math.max(c, 1), g, jm end
			end
			local nm = tostring(build.itemsTab.items[itemId].name)
			if best then
				local c1 = counts().main
				allocate(best); spec.jewels[best.id] = itemId; build.itemsTab.sockets[best.id]:SetSelItemId(itemId); build.itemsTab:PopulateSlots(); B.calc()
				jewelPlaced[itemId] = best.id; placed = placed + 1
				W(string.format("JEWEL%s +%d (main %d) %s jewel %.1f%% with path %.1f%% (best of %d sockets) -> M %.0f", tag, counts().main - c1, counts().main, nm, bestJ * 100, bestG * 100, nTry, curM()), NL)
			else
				W(string.format("JEWEL%s skip %s: the jewel itself adds nothing at the %d nearest sockets", tag, nm, nTry), NL)
			end
		end
	end
end

B.calc()
if curM() <= 0 and #jewelItems > 0 then W("JEWEL first: empty-tree damage is 0", NL); placeJewels(" first") end
if #lostWeapons > 0 then B.calc(); REEQUIP() end
if #lostWeapons > 0 and WEAPONFLAG_NODE and WEAPONFLAG_NODE.pathDist <= mainLeft() then
	local c1 = counts().main
	allocate(WEAPONFLAG_NODE); B.calc()
	W(string.format("WEAPONFLAG +%d %s -> M %.0f", counts().main - c1, tostring(WEAPONFLAG_NODE.dn), curM()), NL)
end

-- 2) first DPS pass, 3) jewels, 4) survival constraints (attributes, spirit, resists, EHP).
-- DPS1 gets a share of the points still free; if FIX then runs out of points, retry with a smaller DPS1
-- (measured: r9uo spent 40 pts on jewels + Giant's Blood first, DPS1 took 53, FIX was left 26 -> EHP 32%)
local function snapshot()
	local sj = {}
	for k, v in pairs(spec.jewels) do sj[k] = v end
	local jp = {}
	for k, v in pairs(jewelPlaced) do jp[k] = v end
	return { state = spec:CreateUndoState(), jewels = sj, placed = placed, jp = jp }
end
local function restore(snap)
	for nodeId in pairs(spec.jewels) do if build.itemsTab.sockets[nodeId] then build.itemsTab.sockets[nodeId]:SetSelItemId(0) end end
	wipeTable(spec.jewels)
	spec:RestoreUndoState(snap.state); spec:BuildAllDependsAndPaths()
	for k, v in pairs(snap.jewels) do spec.jewels[k] = v; if build.itemsTab.sockets[k] then build.itemsTab.sockets[k]:SetSelItemId(v) end end
	placed = snap.placed
	wipeTable(jewelPlaced); for k, v in pairs(snap.jp) do jewelPlaced[k] = v end
	build.itemsTab:PopulateSlots(); B.calc()	ENSURE_WEAPONS()
end
local pre = snapshot()
local survOK
for _, frac in ipairs({ 0.6, 0.3, 0 }) do
	local free0 = mainLeft()
	local b1 = math.floor(math.floor(free0 * DPS_SHARE + 0.5) * frac)  -- same as v3 when nothing was spent before DPS1
	if b1 > 0 then greedy({ budget = b1, label = "DPS1", kind = "dps" }) end
	placeJewels("")
	B.calc()
	PREF_ATTR = attrPick() or defAttr
	local d0, why0 = deficit(B.o())
	do -- log where the keystones are at FIX start (reach check)
		local ks = {}
		for id, n in pairs(spec.nodes) do
			if n.type == "Keystone" and not n.alloc and not n.ascendancyName and n.pathDist and n.pathDist < 1000 then ks[#ks + 1] = string.format("%s %d", n.dn, n.pathDist) end
		end
		table.sort(ks); W("FIXKS\t", table.concat(ks, "; "), NL)
	end
	W(string.format("FIX start D %.3f (%s) main left %d (DPS1 share %.1f of %d free)", d0, why0, mainLeft(), frac, free0), NL)
	local banFix = {}
	for round = 1, 3 do
		B.calc(); PREF_ATTR = attrPick() or defAttr
		if deficit(B.o()) <= 1e-9 or mainLeft() <= 0 then break end
		greedy({ budget = mainLeft(), label = "FIX" .. round, kind = "fix", ban = banFix })
	end
	B.calc()
	local dF, whyF = deficit(B.o())
	survOK = dF <= 1e-9
	W(string.format("FIX end D %.3f (%s) ok %s main %d/%d\t%s", dF, whyF, tostring(survOK), counts().main, CAP, desc()), NL)
	if survOK or mainLeft() > 0 or frac == 0 then break end
	W("FIX ran out of points: retry with a smaller DPS1", NL)
	restore(pre)
end

-- 5) rest of DPS, under the constraint
local ban = {}
PREF_ATTR = defAttr
if survOK then
	greedy({ budget = mainLeft(), label = "DPS3", kind = "dps", check = true, ban = ban })
else
	W("DPS3 skipped: survival constraint not met", NL)
end

-- 6) refine: drop the weakest branch, regrow under the constraint, keep only if better
local function branchList()
	local calcFunc = build.calcsTab:GetMiscCalculator()
	local base = curM()
	local list = {}
	for id, n in pairs(spec.allocNodes) do
		if not n.ascendancyName and n.type ~= "ClassStart" and n.type ~= "Socket" and (n.allocMode or 0) == 0 and n.depends and #n.depends >= 1 and #n.depends <= 8 then
			local okB, rem = true, {}
			for _, d in ipairs(n.depends) do
				if d.type == "Socket" or d.ascendancyName or d.type == "ClassStart" or (d.allocMode or 0) ~= 0 then okB = false break end
				rem[d] = true
			end
			if okB then
				EVALS = EVALS + 1
				local ok, o = pcall(calcFunc, { removeNodes = rem }, useFull, nil, false)
				if ok and o then
					local lossM = (base - M(o)) / math.max(base, 1)
					local dd = deficit(o)
					list[#list + 1] = { node = n, k = #n.depends, loss = lossM / #n.depends, dd = dd }
				end
			end
		end
	end
	table.sort(list, function(a, b) return a.loss < b.loss end)
	return list
end
local refineOK, refineTry, fails = 0, 0, 0
local tried = {}
if survOK then
	while refineTry < 24 and fails < 6 and T() < MAXSEC do
		B.calc()
		local D0 = deficit(B.o())
		local list = branchList()
		local pick
		-- a branch whose removal breaks survival would only be re-bought by the refix: skip it
		for _, b in ipairs(list) do if not tried[b.node.id] and b.dd <= D0 + 1e-9 then pick = b break end end
		if not pick then break end
		refineTry = refineTry + 1
		tried[pick.node.id] = true
		local m0 = curM()
		local state = spec:CreateUndoState()
		local name = tostring(pick.node.dn or pick.node.name)
		local cb = counts().main
		spec:DeallocNode(pick.node)
		B.calc()
		local removed = cb - counts().main
		-- the freed points first restore survival if the removal broke it, then go to DPS
		local dMid = deficit(B.o())
		if dMid > D0 + 1e-9 then greedy({ budget = mainLeft(), label = "  refix", kind = "fix" }) end
		greedy({ budget = mainLeft(), label = "  regrow", kind = "dps", check = true, ban = ban })
		B.calc()
		local m1, D1 = curM(), deficit(B.o())
		if m1 > m0 * 1.003 and D1 <= D0 + 1e-9 and counts().main <= CAP then
			refineOK = refineOK + 1; fails = 0; tried = {}
			W(string.format("REFINE ok: dropped %s (removed %d) M %.0f -> %.0f D %.3f -> %.3f t=%.0fs", name, removed, m0, m1, D0, D1, T()), NL)
		else
			spec:RestoreUndoState(state); spec:BuildAllDependsAndPaths(); B.calc(); ENSURE_WEAPONS()
			fails = fails + 1
			W(string.format("REFINE no: %s (removed %d) M %.0f vs %.0f D %.3f vs %.3f", name, removed, m1, m0, D1, D0), NL)
		end
	end
end
W("REFINE done ok ", refineOK, " tries ", refineTry, string.format(" t=%.0fs", T()), NL)

-- 6b) big swap: free several weak branches at once to reach a far notable/keystone that the per-point greedy
--     and the single-branch refine cannot afford (measured: kid8 Pain Attunement, 17 pts for +24%)
local swapOK, swapTry = 0, 0
local swapTried = {}
local BIGSWAP = tonumber(OPT.bigswap) or 6
if survOK then
	while swapTry < BIGSWAP and T() < MAXSEC do
		B.calc()
		local m0, D0 = curM(), deficit(B.o())
		local list = branchList()
		-- cumulative loss of freeing p points, weakest branches first (branches that break survival excluded)
		local freeable = {}
		local acc, pts = 0, 0
		for _, b in ipairs(list) do
			if b.dd <= D0 + 1e-9 then acc = acc + b.loss * b.k; pts = pts + b.k; freeable[#freeable + 1] = { b = b, pts = pts, loss = acc } end
		end
		local calcFunc = build.calcsTab:GetMiscCalculator()
		local bestT, bestV, bestG, bestL
		for id, n in pairs(spec.nodes) do
			if not n.alloc and not swapTried[id] and n.path and n.pathDist and n.pathDist >= 4 and n.pathDist <= REACH_KS and not n.ascendancyName
				and (n.type == "Notable" or n.type == "Keystone") and not (n.type == "Keystone" and hasUnparsed(n)) then
				local add = {}
				for _, pn in ipairs(n.path) do add[evalNode(pn)] = true end
				EVALS = EVALS + 1
				local ok, r = pcall(calcFunc, { addNodes = add }, useFull, nil, false)
				if ok and r and deficit(r) > D0 + 1e-9 and (M(r) - m0) / math.max(m0, 1) > 0.05 then W(string.format("  swapcand %s breaks survival (D %.3f)", tostring(n.dn), deficit(r)), NL) end
				if ok and r and deficit(r) <= D0 + 1e-9 then
					local gain = (M(r) - m0) / math.max(m0, 1)
					-- estimated loss of the weakest branches that free pathDist points
					local need = n.pathDist - mainLeft()
					local loss = 0
					if need > 0 then
						loss = nil
						for _, fr in ipairs(freeable) do if fr.pts >= need then loss = fr.loss break end end
					end
					if gain > 0.05 then W(string.format("  swapcand %s [%s] dist %d need %d gain %.1f%% loss %s freeable %d", tostring(n.dn), n.type, n.pathDist, need, gain * 100, loss and string.format("%.1f%%", loss * 100) or "n/a", pts), NL) end
					if loss and gain - loss > 0.01 and (not bestV or gain - loss > bestV) then bestT, bestV, bestG, bestL = n, gain - loss, gain, loss end
				end
			end
		end
		if not bestT then W("BIGSWAP stop: no target beats its cost", NL) break end
		swapTry = swapTry + 1
		swapTried[bestT.id] = true
		local tname = tostring(bestT.dn or bestT.name)
		local state = spec:CreateUndoState()
		local dropped = {}
		for _, fr in ipairs(freeable) do
			if mainLeft() >= (bestT.pathDist or 999) then break end
			local bn = fr.b.node
			if bn.alloc and bn.depends then spec:DeallocNode(bn); dropped[#dropped + 1] = tostring(bn.dn or bn.name) end
		end
		B.calc()
		local okAlloc = bestT.path and mainLeft() >= (bestT.pathDist or 999)
		if okAlloc then
			allocate(bestT)
			B.calc()
			if deficit(B.o()) > D0 + 1e-9 then greedy({ budget = math.max(mainLeft(), 0), label = "  swapfix", kind = "fix" }) end
			greedy({ budget = math.max(mainLeft(), 0), label = "  swapgrow", kind = "dps", check = true, ban = ban })
			B.calc()
		end
		local m1, D1 = curM(), deficit(B.o())
		if okAlloc and bestT.alloc and m1 > m0 * 1.003 and D1 <= D0 + 1e-9 and counts().main <= CAP then
			swapOK = swapOK + 1
			W(string.format("BIGSWAP ok: +%s (est gain %.1f%% loss %.1f%%) dropped %s M %.0f -> %.0f t=%.0fs", tname, bestG * 100, bestL * 100, table.concat(dropped, ","), m0, m1, T()), NL)
		else
			spec:RestoreUndoState(state); spec:BuildAllDependsAndPaths(); B.calc(); ENSURE_WEAPONS()
			W(string.format("BIGSWAP no: +%s (est gain %.1f%% loss %.1f%%) M %.0f vs %.0f D %.3f", tname, bestG * 100, bestL * 100, m1, m0, D1), NL)
		end
	end
end
W("BIGSWAP done ok ", swapOK, " tries ", swapTry, string.format(" t=%.0fs", T()), NL)
-- a successful swap can open new single-branch improvements: one more short refine pass
if swapOK > 0 then
	local tries2, fails2 = 0, 0
	tried = {}
	while tries2 < 8 and fails2 < 3 and T() < MAXSEC do
		B.calc()
		local D0 = deficit(B.o())
		local list = branchList()
		local pick
		for _, b in ipairs(list) do if not tried[b.node.id] and b.dd <= D0 + 1e-9 then pick = b break end end
		if not pick then break end
		tries2 = tries2 + 1
		tried[pick.node.id] = true
		local m0 = curM()
		local state = spec:CreateUndoState()
		spec:DeallocNode(pick.node)
		greedy({ budget = mainLeft(), label = "  regrow2", kind = "dps", check = true, ban = ban })
		B.calc()
		if curM() > m0 * 1.003 and deficit(B.o()) <= D0 + 1e-9 and counts().main <= CAP then
			fails2 = 0; tried = {}
			W(string.format("REFINE2 ok: dropped %s M %.0f -> %.0f", tostring(pick.node.dn or pick.node.name), m0, curM()), NL)
		else
			spec:RestoreUndoState(state); spec:BuildAllDependsAndPaths(); B.calc(); ENSURE_WEAPONS(); fails2 = fails2 + 1
		end
	end
end

-- 6c) joint plan: move leaf branches (no keystone / socket / jewel-socket inside) into the main skill's set
local converted = 0
if JOINT then
	B.calc()
	local m0, D0 = curM(), deficit(B.o())
	local need = counts().main - PTS
	local banConv = {}
	local function isGlobal(d) return d.ascendancyName or d.type == "Keystone" or d.type == "Socket" or d.containJewelSocket or d.type == "ClassStart" or d.type == "AscendClassStart" end
	while need > 0 and converted < WSB[MS] do
		local best, bestCost
		for id, n in pairs(spec.allocNodes) do
			if (n.allocMode or 0) == 0 and not banConv[id] and not isGlobal(n) and n.depends then
				local ok, cost = true, 0
				for _, d in ipairs(n.depends) do
					if isGlobal(d) then ok = false break end
					if (d.allocMode or 0) == 0 then cost = cost + 1 elseif d.allocMode ~= MS then ok = false break end
				end
				if ok and cost >= 1 and cost <= math.min(need, WSB[MS] - converted) and (not bestCost or cost > bestCost) then best, bestCost = n, cost end
			end
		end
		if not best then break end
		local changedNodes = {}
		for _, d in ipairs(best.depends) do if (d.allocMode or 0) == 0 then d.allocMode = MS; changedNodes[#changedNodes + 1] = d end end
		spec:BuildAllDependsAndPaths(); B.calc()
		local m1, D1 = curM(), deficit(B.o())
		if m1 < m0 * 0.999 or D1 > D0 + 1e-9 then
			for _, d in ipairs(changedNodes) do d.allocMode = 0 end
			spec:BuildAllDependsAndPaths(); B.calc()
			banConv[best.id] = true
			W(string.format("CONVERT reject %s (%d): M %.0f -> %.0f D %.3f", tostring(best.dn or best.name), bestCost, m0, m1, D1), NL)
		else
			converted = converted + bestCost; need = need - bestCost
			W(string.format("CONVERT %s (+%d to ws%d, total %d) M %.0f -> %.0f", tostring(best.dn or best.name), bestCost, MS, converted, m0, m1), NL)
		end
	end
	-- whatever could not be moved must be cut: drop the weakest branches until the main budget holds
	local cut = 0
	while counts().main > PTS do
		local list = branchList()
		local pick
		for _, b in ipairs(list) do if b.k <= counts().main - PTS then pick = b break end end
		pick = pick or list[1]
		if not pick then break end
		spec:DeallocNode(pick.node); B.calc(); cut = cut + 1
		W(string.format("CONVERT cut %s -> main %d M %.0f D %.3f", tostring(pick.node.dn or pick.node.name), counts().main, curM(), deficit(B.o())), NL)
	end
	local cc = counts()
	W(string.format("CONVERT done main %d/%d ws%d %d/%d cuts %d M %.0f D %.3f t=%.0fs", cc.main, PTS, MS, cc[MS], WSB[MS], cut, curM(), deficit(B.o()), T()), NL)
end

-- 7) weapon-set points: evaluated with allocMode = set; a set with no gain stays empty
local wsUsed = { 0, 0, 0 }
for ws, budget in ipairs(WSB) do
	if budget > 0 then
		spec.allocMode = ws
		spec:BuildAllDependsAndPaths()
		local left = budget - counts()[ws]
		if left > 0 then wsUsed[ws] = greedy({ budget = left, label = "WS" .. ws, kind = "dps", ws = ws, check = true, ban = {} }) end
		spec.allocMode = 0
		spec:BuildAllDependsAndPaths()
	end
end

-- 8) final: spirit fallback only if still over-reserved
B.calc()
-- ascendancy points the first ASC pass left empty (measured: minion seeds asc 0/8 - every asc node was 0 DPS on the
-- empty tree): try DPS again on the finished tree, then spend the rest on EHP
do
	local ca = counts().asc
	if ca < 8 then greedy({ budget = 8 - ca, label = "ASC2", kind = "dps", isAsc = true, check = true }) end
	ca = counts().asc
	if ca < 8 then greedy({ budget = 8 - ca, label = "ASC3", kind = "ehp", isAsc = true, check = true }) end
end
local preM = curM()
FIXSPIRIT(build.skillsTab.socketGroupList[build.mainSocketGroup])
B.calc()
local o = B.o()
local dEnd, whyEnd = deficit(o)
local nots = {}
for id, n in pairs(spec.allocNodes) do if n.type == "Notable" and not n.ascendancyName then nots[#nots + 1] = tostring(n.dn or n.name) end end
table.sort(nots)
local ascs = {}
for id, n in pairs(spec.allocNodes) do if n.ascendancyName and (n.type == "Notable" or n.type == "Keystone") then ascs[#ascs + 1] = tostring(n.dn or n.name) end end
table.sort(ascs)
local cF = counts()
local cu, au, _, _, w1, w2, w3 = spec:CountAllocNodes()
local pointsOK = cF.main <= PTS and cF[1] <= WSB[1] and cF[2] <= WSB[2] and cF[3] <= WSB[3] and cF.asc <= 8
local attrExcess = math.max(0, (o.Str or 0) - (o.ReqStr or 0)) + math.max(0, (o.Dex or 0) - (o.ReqDex or 0)) + math.max(0, (o.Int or 0) - (o.ReqInt or 0))
W(string.format("POINTS\tmain %d/%d ws1 %d/%d ws2 %d/%d ws3 %d/%d asc %d/8\tCountAllocNodes used %d (incl. ws %d/%d/%d)\t%s", cF.main, PTS, cF[1], WSB[1], cF[2], WSB[2], cF[3], WSB[3], cF.asc, cu, w1 or 0, w2 or 0, w3 or 0, pointsOK and "OK" or "OVER"), NL)
W(string.format("SPIRITCHK\tM before fallback %.0f after %.0f", preM, curM()), NL)
W("NOTABLES\t", #nots, "\t", table.concat(nots, "; "), NL)
W("ASCNODES\t", table.concat(ascs, "; "), NL)
local kss = {}
for id, n in pairs(spec.allocNodes) do if n.type == "Keystone" and not n.ascendancyName then kss[#kss + 1] = tostring(n.dn or n.name) end end
table.sort(kss)
W("KEYSTONES\t", table.concat(kss, "; "), NL)
W(string.format("RESULT\t%s\t%s/%s\t%s\tlv %d\torig %.0f\tnew %.0f\tdps%% %.1f\tehp%% %.1f\tehpT %.0f\tsurv %s%s\tpoints %s main %d/%d ws %d/%d %d/%d\tnotables %d/%d\tattrExcess %d\tjewels %d/%d\tevals %d steps %d\tt %.0fs\t%s",
	TAG, tostring(spec.curClassName), tostring(spec.curAscendClassName), mainName(), build.characterLevel, origM, curM(), 100 * curM() / math.max(origM, 1),
	100 * (o.TotalEHP or 0) / math.max(origEHP, 1), EHP_T, dEnd <= 1e-9 and "OK" or "FAIL", dEnd <= 1e-9 and "" or ("(" .. whyEnd .. ")"),
	pointsOK and "OK" or "OVER", cF.main, PTS, cF[1], WSB[1], cF[2], WSB[2], #nots, origNot, attrExcess, placed, #jewelItems, EVALS, STEPS, T(), desc()), NL)
local xmlOut = build:SaveDB("code")
local fo = io.open(outDir .. "/" .. TAG .. ".xml", "wb"); fo:write(xmlOut or ""); fo:close()
W("DONE t=", string.format("%.0f", T()), "s", NL)
out:close()
