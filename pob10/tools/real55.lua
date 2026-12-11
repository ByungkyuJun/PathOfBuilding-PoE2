-- Load real public builds (xml) and report per-skill DPS as PoB computes them.
-- luajit real55.lua <toolsdir> <xmldir> <out.txt> <id1> <id2> ...
local dir, xdir, outp = arg[1], arg[2], arg[3]
local B = dofile(dir .. "/blib.lua"); B.init()
local NL = string.char(10)
local out = io.open(outp, "w")
local function W(...) out:write(...); out:flush() end
local LW = table.concat({ "Rarity: Unique", "Loreweave", "Ornate Ringmail", "Attacks have added Physical damage equal to 3% of maximum Life" }, NL)
local function groups()
	local res = {}
	local saved = build.mainSocketGroup
	for gi, g in ipairs(build.skillsTab.socketGroupList) do
		if g.enabled ~= false then
			build.mainSocketGroup = gi
			local ok = pcall(B.calc)
			local o = B.o()
			local sk = build.calcsTab.mainEnv and build.calcsTab.mainEnv.player.mainSkill
			local name = sk and sk.activeEffect and sk.activeEffect.grantedEffect.name or "?"
			local v = (o.TotalDPS or 0)
			if ok and v > 0 then res[#res + 1] = { gi = gi, name = name, dps = v, avg = o.AverageDamage or 0, spd = o.Speed or 0, crit = o.CritChance or 0, dot = o.TotalDot or 0, combined = o.CombinedDPS or 0, label = g.label or "" } end
		end
	end
	build.mainSocketGroup = saved; B.calc()
	table.sort(res, function(a, b) return a.dps > b.dps end)
	return res
end
local function header(tag)
	local o = B.o()
	local sk = build.calcsTab.mainEnv.player.mainSkill
	W(string.format("%s\tmain=%s\tTotalDPS %.0f\tavg %.0f\tspd %.3f\tcrit %.1f\tcritmult %.2f\tcombined %.0f\tfull %.0f\t| life %d es %d str %d dex %d int %d", tag, tostring(sk.activeEffect.grantedEffect.name), o.TotalDPS or 0, o.AverageDamage or 0, o.Speed or 0, o.CritChance or 0, o.CritMultiplier or 0, o.CombinedDPS or 0, o.FullDPS or 0, o.Life or 0, o.EnergyShield or 0, o.Str or 0, o.Dex or 0, o.Int or 0), NL)
end
for i = 4, #arg do
	local id = arg[i]
	local f = io.open(xdir .. "/" .. id .. ".xml", "rb"); local xml = f:read("*a"); f:close()
	local ok, err = pcall(loadBuildFromXML, xml, id)
	W("==== ", id, ok and "" or (" LOADERR " .. tostring(err)), NL)
	if ok then
		B.calc()
		W("class ", tostring(build.spec.curClassName), "/", tostring(build.spec.curAscendClassName), " lv ", tostring(build.characterLevel), " tree ", tostring(build.spec.treeVersion), " nodes ", tostring(build.spec:CountAllocNodes()), NL)
		header("ASIS")
		local inp = build.configTab.input
		local cfg = {}
		for k, v in pairs(inp) do if k ~= "customMods" and v ~= false and v ~= 0 and v ~= "" then cfg[#cfg + 1] = k .. "=" .. tostring(v) end end
		table.sort(cfg); W("CONFIG ", table.concat(cfg, "; "), NL)
		if inp.customMods and #inp.customMods > 0 then W("CUSTOM ", (inp.customMods:gsub(NL, " | ")), NL) end
		for slot, s in pairs(build.itemsTab.slots) do
			if s.selItemId and s.selItemId > 0 and not slot:match("Swap") and not slot:match("Abyssal") then local it = build.itemsTab.items[s.selItemId]; W("ITEM ", slot, " = ", tostring(it.name), " [", tostring(it.rarity), "]", NL) end
		end
		for _, r in ipairs(groups()) do W(string.format("GROUP %d\t%s\tdps %.0f\tavg %.0f\tspd %.3f\tcrit %.1f\tdot %.0f\tcombined %.0f\t%s", r.gi, r.name, r.dps, r.avg, r.spd, r.crit, r.dot, r.combined, r.label), NL) end
		-- stat sets of the main skill
		do
			local g = build.skillsTab.socketGroupList[build.mainSocketGroup]
			local gi = g and g.gemList[1]
			if gi and gi.gemData then
				local ge = gi.gemData.grantedEffect
				local keep, keepc = gi.statSet, gi.statSetCalcs
				for si = 1, #(ge.statSets or {}) do gi.statSet = { [ge.id] = si }; gi.statSetCalcs = { [ge.id] = si }; B.calc(); local o = B.o(); W(string.format("MAINSET %d %s\tdps %.0f\tavg %.0f\tspd %.3f", si, tostring(ge.statSets[si].label), o.TotalDPS or 0, o.AverageDamage or 0, o.Speed or 0), NL) end
				gi.statSet, gi.statSetCalcs = keep, keepc; B.calc()
			end
		end
		-- Facebreaker variants
		local hasFB = false
		for _, s in pairs(build.itemsTab.slots) do if s.selItemId and s.selItemId > 0 and build.itemsTab.items[s.selItemId].name:match("Facebreaker") then hasFB = true end end
		if hasFB then
			W("faces as-is: ", tostring(inp.configBossFaceBroken), NL)
			for _, faces in ipairs({ 0, 20, 40, 60 }) do inp.configBossFaceBroken = faces; B.calc(); header("FACES" .. faces) end
			local body = build.itemsTab.slots["Body Armour"]
			local oldId = body.selItemId
			W("old body: ", tostring(build.itemsTab.items[oldId] and build.itemsTab.items[oldId].raw):gsub(NL, " | "), NL)
			build.itemsTab:CreateDisplayItemFromRaw(LW); local it = build.itemsTab.displayItem; build.itemsTab:AddDisplayItem()
			body:SetSelItemId(it.id); build.itemsTab:PopulateSlots(); B.calc()
			W("new body: ", tostring(build.itemsTab.items[body.selItemId].name), NL)
			header("FACES60+LOREWEAVE3")
			local x = build:SaveDB("code"); local g = io.open(xdir .. "/" .. id .. "_faces60_lw.xml", "wb"); g:write(x or ""); g:close()
			body:SetSelItemId(oldId); build.itemsTab:PopulateSlots(); B.calc()
			header("FACES60 (restored body)")
			x = build:SaveDB("code"); g = io.open(xdir .. "/" .. id .. "_faces60.xml", "wb"); g:write(x or ""); g:close()
		end
	end
end
out:close()
