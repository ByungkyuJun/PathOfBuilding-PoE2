-- emit.lua — write PoB XML for selected stage-1 rows (top_*.tsv from rank.py), verify by reloading and recomputing
--   luajit emit.lua <tools> <top.tsv> <outdir> [maxRows]
local B = dofile(arg[1] .. "/blib.lua"); B.init()
local C = dofile("C:/workspace/PoB10-work/cand/core.lua")
print("SHIM Hit->Damage", C.shimHit())
local TOP, OUT, MAXR = arg[2], arg[3], tonumber(arg[4]) or 1e9
local GEMLEVEL, LEVEL = 20, 90
B.new(LEVEL)
local TREEVER = build.spec.treeVersion
local cls = {}
for cid, c in pairs(build.spec.tree.classes) do for aid, a in pairs(c.classes or {}) do cls[a.name] = { classId = cid, className = c.name, ascId = aid } end end
local WT = {}
for name, base in pairs(data.itemBases) do
	if base.weapon and base.type and not base.hidden then
		local w = base.weapon
		local avg = ((w.PhysicalMin or 0) + (w.PhysicalMax or 0) + (w.FireMin or 0) + (w.FireMax or 0) + (w.ColdMin or 0) + (w.ColdMax or 0) + (w.LightningMin or 0) + (w.LightningMax or 0) + (w.ChaosMin or 0) + (w.ChaosMax or 0)) / 2
		local v = avg * (w.AttackRateBase or 1) * (1 + (w.CritChanceBase or 5) / 100)
		if not WT[base.type] or v > WT[base.type].v then WT[base.type] = { name = base.name, v = v } end
	end
end
local idxf = io.open(OUT .. "/index.tsv", "w")
local n = 0
for line in io.lines(TOP) do
	n = n + 1
	if n > MAXR then break end
	local p = {}
	for x in (line .. "\t"):gmatch("([^\t]*)\t") do p[#p + 1] = x end
	local kind, label, skill, className, asc, w, dps = p[1], p[2], p[3], p[4], p[5], p[6], tonumber(p[7])
	local sups, spirit, nodes, statset = p[12], p[13], p[15], p[16]
	local cl = cls[asc]
	local gems = {}
	if kind == "meta" then gems[#gems + 1] = { name = label:match("^(.-) %+ "), level = GEMLEVEL }; gems[#gems + 1] = { name = label:match(" %+ (.+)$"), level = GEMLEVEL }
	else gems[#gems + 1] = { name = label, level = GEMLEVEL } end
	for s in sups:gmatch("[^,]+") do gems[#gems + 1] = { name = s, level = GEMLEVEL } end
	local groups = { { gems = gems, fullDPS = true } }
	for s in spirit:gmatch("[^,]+") do groups[#groups + 1] = { gems = { { name = s, level = GEMLEVEL } } } end
	local items = {}
	if w ~= "" and WT[w == "Thrusting One Hand Sword" and "One Hand Sword" or w] then items[#items + 1] = { slot = "Weapon 1", raw = "Rarity: NORMAL\n" .. WT[w == "Thrusting One Hand Sword" and "One Hand Sword" or w].name } end
	if label:find("Shield") then
		local sb
		for _, base in pairs(data.itemBases) do if base.type == "Shield" and not base.hidden and (not sb or (base.req and base.req.level or 0) > sb.l) then sb = { name = base.name, l = base.req and base.req.level or 0 } end end
		if sb then items[#items + 1] = { slot = "Weapon 2", raw = "Rarity: NORMAL\n" .. sb.name } end
	end
	local x = C.xml{ className = cl.className, ascName = asc, classId = cl.classId, ascId = cl.ascId, treeVersion = TREEVER, level = LEVEL, groups = groups, items = items, config = { enemyIsBoss = "Pinnacle" }, nodes = nodes }
	loadBuildFromXML(x, "emit"); build.configTab.input.enemyIsBoss = "Pinnacle"; B.calc()
	-- main active skill and stat set as in stage 1
	local g = build.skillsTab.socketGroupList[1]
	local best, bi = -1, 1
	for i in ipairs(g.displaySkillList or {}) do g.mainActiveSkill = i; g.mainActiveSkillCalcs = i; B.calc(); if C.metric() > best then best, bi = C.metric(), i end end
	g.mainActiveSkill = bi; g.mainActiveSkillCalcs = bi
	local sk = g.displaySkillList[bi]
	if statset ~= "" and sk then
		local ge = sk.activeEffect.grantedEffect
		for _, gm in ipairs(g.gemList) do
			if gm.gemData and (gm.gemData.grantedEffect == ge or (function() for _, a in ipairs(gm.gemData.additionalGrantedEffects or {}) do if a == ge then return true end end end)()) then
				gm.statSet = { [ge.id] = tonumber(statset) }; gm.statSetCalcs = { [ge.id] = tonumber(statset) }
			end
		end
	end
	B.calc()
	local v = C.metric()
	local fn = string.format("%04d_%s_%s.xml", n, label:gsub("[^%w]+", ""), asc:gsub("[^%w]+", ""))
	local f = io.open(OUT .. "/" .. fn, "wb"); f:write(build:SaveDB("cand")); f:close()
	idxf:write(table.concat({ n, fn, label, asc, string.format("%.0f", dps or 0), string.format("%.0f", v), string.format("%.3f", (dps and dps > 0) and v / dps or 0) }, "\t"), "\n")
	idxf:flush()
end
idxf:close()
print("emitted", n)
