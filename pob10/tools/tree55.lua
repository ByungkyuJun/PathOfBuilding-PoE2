-- 0.5.5 real-tree greedy allocation + support search: luajit tree55.lua <toolsdir> <outdir> <tag>
local dir, outDir, TAG = arg[1], arg[2], arg[3]
local B = dofile(dir .. "/blib.lua"); B.init()
local out = io.open(outDir .. "/" .. TAG .. ".txt", "w")
local function W(...) out:write(...); out:flush() end
local NL = string.char(10)
local function L(t) return table.concat(t, NL) end
local RING = L{ "Rarity: Rare", "Power Loop", "Prismatic Ring", "Adds 13 to 22 Physical Damage to Attacks", "+30 to Strength", "+30 to Dexterity", "+30 to Intelligence" }
local GLOVE = L{ "Rarity: Rare", "Grip", "Stocky Mitts", "Adds 12 to 20 Physical Damage to Attacks", "+30 to Strength" }
local BODY = L{ "Rarity: Rare", "Ref Body", "Ornate Ringmail", "+180 to maximum Life" }
local LW = L{ "Rarity: Unique", "Loreweave", "Ornate Ringmail", "Attacks have added Physical damage equal to 3% of maximum Life" }
local function w2(base) return L{ "Rarity: Rare", "Ref Weapon", base, "Quality: 20", "150% increased Physical Damage", "Adds 60 to 105 Physical Damage", "15% increased Attack Speed" } end
local FB = B.uniqueRaw("Facebreaker")
local GEARLIFE = "+500 to maximum Life"
local function w1(base) return L{ "Rarity: Rare", "Ref Weapon", base, "Quality: 20", "150% increased Physical Damage", "Adds 40 to 70 Physical Damage", "15% increased Attack Speed" } end
local D = {
	ice_deadeye    = { class = 2, asc = 1, attr = 2, items = { L{ "Rarity: Rare", "Ref Crit Bow", "Fanatic Bow", "Quality: 20", "150% increased Physical Damage", "Adds 60 to 105 Physical Damage", "15% increased Attack Speed", "+4% to Critical Hit Chance" }, GLOVE, BODY }, custom = "+100 to Dexterity\n60% increased Critical Hit Chance\n+50% to Critical Damage Bonus", gem = "Ice Shot", set = 1, sups = { } },
	ice_deadeye_lw = { class = 2, asc = 1, attr = 2, items = { L{ "Rarity: Rare", "Ref Crit Bow", "Fanatic Bow", "Quality: 20", "150% increased Physical Damage", "Adds 60 to 105 Physical Damage", "15% increased Attack Speed", "+4% to Critical Hit Chance" }, GLOVE, LW }, custom = "+100 to Dexterity\n60% increased Critical Hit Chance\n+50% to Critical Damage Bonus", gem = "Ice Shot", set = 1, sups = { } },
	tw_amazon    = { class = 8, asc = 1, attr = 2, items = { w1("Guardian Spear"), GLOVE, BODY }, custom = "+100 to Dexterity", cfg = { whirlwindStages = 3, twisterCold = true }, extra = "Whirling Slash 20/0  1", gem = "Twister", set = 1, sups = { } },
	tw_amazon_lw = { class = 8, asc = 1, attr = 2, items = { w1("Guardian Spear"), GLOVE, LW }, custom = "+100 to Dexterity", cfg = { whirlwindStages = 3, twisterCold = true }, extra = "Whirling Slash 20/0  1", gem = "Twister", set = 1, sups = { } },
	fb_titan    = { class = 6, asc = 1, attr = 1, items = { FB, BODY }, custom = "+200 to Strength", cfg = { configBossFaceBroken = 60 }, gem = "Earthquake", set = 2, sups = { "Fist of War I" } },
	fb_titan_lw = { class = 6, asc = 1, attr = 1, items = { FB, LW }, custom = "+200 to Strength", cfg = { configBossFaceBroken = 60 }, gem = "Earthquake", set = 2, sups = { "Fist of War I" } },
	fb_warb     = { class = 6, asc = 2, attr = 1, items = { FB, BODY }, custom = "+200 to Strength", cfg = { configBossFaceBroken = 60 }, gem = "Earthquake", set = 2, sups = { "Fist of War I" } },
	fb_warb_lw  = { class = 6, asc = 2, attr = 1, items = { FB, LW }, custom = "+200 to Strength", cfg = { configBossFaceBroken = 60 }, gem = "Earthquake", set = 2, sups = { "Fist of War I" } },
	fb_smith    = { class = 6, asc = 3, attr = 1, items = { FB, BODY }, custom = "+200 to Strength", cfg = { configBossFaceBroken = 60 }, gem = "Earthquake", set = 2, sups = { "Fist of War I" } },
	fb_smith_lw = { class = 6, asc = 3, attr = 1, items = { FB, LW }, custom = "+200 to Strength", cfg = { configBossFaceBroken = 60 }, gem = "Earthquake", set = 2, sups = { "Fist of War I" } },
	m2_titan    = { class = 6, asc = 1, attr = 1, items = { w2("Ruination Maul"), GLOVE, BODY }, custom = "+100 to Strength", gem = "Earthquake", set = 2, sups = { "Fist of War I" } },
	m2_titan_lw = { class = 6, asc = 1, attr = 1, items = { w2("Ruination Maul"), GLOVE, LW }, custom = "+100 to Strength", gem = "Earthquake", set = 2, sups = { "Fist of War I" } },
	m2_hotg     = { class = 6, asc = 1, attr = 1, items = { w2("Ruination Maul"), GLOVE, BODY }, custom = "+100 to Strength", gem = "Hammer of the Gods", set = 1, sups = { } },
	la_deadeye  = { class = 2, asc = 1, attr = 2, items = { w2("Fanatic Bow"), GLOVE, BODY }, custom = "+100 to Dexterity", gem = "Lightning Arrow", set = 1, sups = { } },
}
local def = assert(D[TAG], "no def")
B.new(90)
local spec = build.spec
spec:SelectClass(def.class); spec:SelectAscendClass(def.asc)
spec.attributeIndex = def.attr
for _, it in ipairs(def.items) do B.item(it) end
B.item(RING); B.item(RING)
B.custom(GEARLIFE .. NL .. (def.custom:gsub("\\n", NL)))
for line in (GEARLIFE .. NL .. def.custom:gsub("\\n", NL)):gmatch("[^" .. NL .. "]+") do local l, e = modLib.parseMod(line); if not l or e then W("!UNPARSED ", line, NL) end end
for k, v in pairs(def.cfg or {}) do B.cfg(k, v) end
local sups = { unpack(def.sups) }
local function setSkill(s)
	wipeTable(build.skillsTab.socketGroupList)
	local t = { def.gem .. " 20/0  1" }
	for _, n in ipairs(s) do t[#t + 1] = n .. " 1/0  1" end
	build.skillsTab:PasteSocketGroup(L(t)); build.mainSocketGroup = 1
	if def.extra then build.skillsTab:PasteSocketGroup(def.extra); build.mainSocketGroup = 1 end
	local gi = build.skillsTab.socketGroupList[1].gemList[1]
	local id = gi.gemData.grantedEffect.id
	gi.statSet = { [id] = def.set }; gi.statSetCalcs = { [id] = def.set }
end
local function M(o) return o.TotalDPS or 0 end
local function desc(o) return string.format("avg %.0f spd %.3f crit %.1f%% critmult %.2f hitDPS %.0f | str %d dex %d int %d life %d es %d armour %d", o.AverageDamage or 0, o.Speed or 0, o.CritChance or 0, o.CritMultiplier or 0, o.TotalDPS or 0, o.Str or 0, o.Dex or 0, o.Int or 0, o.Life or 0, o.EnergyShield or 0, o.Armour or 0) end
setSkill(sups); B.calc()
W("class ", tostring(spec.curClassName), " / ", tostring(spec.curAscendClassName), "  tree ", tostring(spec.treeVersion), NL)
W("START\t", desc(B.o()), NL)
if def.cfg and def.cfg.whirlwindStages then B.cfg("whirlwindStages", 0); B.cfg("twisterCold", false); B.calc(); W("CHECK stages0/noElement\t", desc(B.o()), NL); B.cfg("whirlwindStages", 3); B.calc(); W("CHECK stages3/noElement\t", desc(B.o()), NL); B.cfg("twisterCold", true); B.calc(); W("CHECK stages3/cold\t", desc(B.o()), NL) end
for slot, s in pairs(build.itemsTab.slots) do if s.selItemId and s.selItemId > 0 then W("slot ", slot, " = ", tostring(build.itemsTab.items[s.selItemId].name), NL) end end

-- attribute-node stand-ins for evaluation
local attrCache = {}
local function evalNode(n)
	if n.isAttribute and not spec.hashOverrides[n.id] then
		local c = attrCache[n.id]
		if not c then
			c = copyTableSafe(spec.tree.nodes[n.id], true, true)
			spec:ReplaceNode(c, c.options[def.attr]); spec.tree:ProcessStats(c)
			attrCache[n.id] = c
		end
		return c
	end
	return n
end
local t0 = os.clock()
local function greedy(budget, isAsc, label)
	local used = 0
	while used < budget do
		B.calc()
		local calcFunc = build.calcsTab:GetMiscCalculator()
		local base = M(B.o())
		local best, bestScore, bestGain
		local nc = 0
		for id, n in pairs(spec.nodes) do
			if not n.alloc and n.path and n.pathDist and n.pathDist >= 1 and n.pathDist <= math.min(8, budget - used)
				and (n.type == "Normal" or n.type == "Notable" or n.type == "Keystone")
				and ((isAsc and n.ascendancyName == spec.curAscendClassName) or (not isAsc and not n.ascendancyName))
				and (n.type ~= "Normal" or n.pathDist <= 2 or isAsc) then
				local okPath = true
				local add = {}
				for _, pn in ipairs(n.path) do
					if isAsc ~= (pn.ascendancyName ~= nil) then okPath = false end
					add[evalNode(pn)] = true
				end
				if okPath then
					nc = nc + 1
					local ok, o = pcall(calcFunc, { addNodes = add })
					if ok and o then
						local gain = M(o) - base
						local score = gain / n.pathDist
						if not bestScore or score > bestScore then best, bestScore, bestGain = n, score, gain end
					end
				end
			end
		end
		if not best or bestScore <= base * 0.0002 then W(label, " stop: no gain left (cands ", nc, ")", NL) break end
		local dist, name, typ = best.pathDist, best.dn or best.name, best.type
		spec:AllocNode(best)
		used = used + dist
		B.calc()
		W(string.format("%s +%d (%d/%d) %s [%s] -> %.0f (x%.3f) t=%.0fs", label, dist, used, budget, tostring(name), typ, M(B.o()), M(B.o()) / math.max(base, 1e-9), os.clock() - t0), NL)
	end
	return used
end
local PTS = 113
local u1 = greedy(PTS, false, "TREE")
local ua = greedy(8, true, "ASC")
if u1 < PTS then u1 = u1 + greedy(PTS - u1, false, "TREE2") end
B.calc(); W("AFTERTREE\t", string.format("%.1f", M(B.o())), "\tpoints ", u1, " asc ", ua, "\t", desc(B.o()), NL)

-- support search with the real tree
local function evalS(s) setSkill(s); B.calc(); return M(B.o()) end
local BAN = { ["Hit and Run"] = true, ["Hourglass"] = true }
local pool = {}
for _, gem in pairs(data.gems) do
	local ge = gem.grantedEffect
	if ge and ge.support and gem.name and not (gem.tagString or ""):match("Lineage") and not BAN[gem.name] then pool[#pool + 1] = { name = gem.name, fam = gem.gemFamily or gem.name } end
end
table.sort(pool, function(a, b) return a.name < b.name end)
local base = evalS({})
local singles = {}
for i, p in ipairs(pool) do
	local ok, v = pcall(evalS, { p.name })
	if ok and v > base * 1.005 then singles[#singles + 1] = { name = p.name, fam = p.fam, v = v } end
end
table.sort(singles, function(a, b) return a.v > b.v end)
for i = 1, math.min(#singles, 12) do W("SINGLE\t", singles[i].name, "\t", string.format("x%.3f", singles[i].v / math.max(base, 1e-9)), NL) end
local chosen, fams, cur = {}, {}, base
for round = 1, 5 do
	local bestV, bestC
	for i = 1, math.min(#singles, 30) do
		local c = singles[i]
		if not fams[c.fam] then
			local s = { unpack(chosen) }; s[#s + 1] = c.name
			local ok, v = pcall(evalS, s)
			if ok and (not bestV or v > bestV) then bestV, bestC = v, c end
		end
	end
	if not bestC or bestV <= cur * 1.003 then break end
	chosen[#chosen + 1] = bestC.name; fams[bestC.fam] = true; cur = bestV
end
local v = evalS(chosen)
W("FINAL\t", string.format("%.1f", v), "\t", table.concat(chosen, ", "), "\t", desc(B.o()), NL)
do
	local gi = build.skillsTab.socketGroupList[1].gemList[1]; local ge = gi.gemData.grantedEffect
	for si = 1, #(ge.statSets or {}) do gi.statSet = { [ge.id] = si }; gi.statSetCalcs = { [ge.id] = si }; B.calc(); W("FINALSET ", si, " ", tostring(ge.statSets[si].label), "\t", desc(B.o()), NL) end
end
evalS(chosen)
-- allocated notables / keystones
local nots = {}
for id, n in pairs(spec.allocNodes) do if n.type == "Notable" or n.type == "Keystone" then nots[#nots + 1] = (n.ascendancyName and "[A] " or "") .. (n.type == "Keystone" and "[K] " or "") .. tostring(n.dn or n.name) end end
table.sort(nots); W("NOTABLES ", #nots, ": ", table.concat(nots, "; "), NL)
local xml = build:SaveDB("code")
local f = io.open(outDir .. "/" .. TAG .. ".xml", "wb"); f:write(xml or ""); f:close()
-- same tree, body armour swapped (isolates the item)
local swap = TAG:match("_lw$") and BODY or LW
B.item(swap); local v2 = evalS(chosen)
W("SWAPBODY\t", string.format("%.1f", v2), "\t(", TAG:match("_lw$") and "rare body on this tree" or "Loreweave 3% on this tree", ")\t", desc(B.o()), NL)
W("DONE t=", string.format("%.0f", os.clock() - t0), "s", NL)
out:close()
