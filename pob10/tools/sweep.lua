package.path = "../runtime/lua/?.lua;../runtime/lua/?/init.lua;" .. package.path
package.cpath = "../runtime/?.dll;" .. package.cpath
local outPath = arg[1]
dofile("HeadlessWrapper.lua")
local out = io.open(outPath, "w")
-- best (highest level requirement) base per weapon type
local best = {}
for name, base in pairs(data.itemBases) do
	if base.weapon and not base.hidden then
		local lv = base.req and base.req.level or 0
		local cur = best[base.type]
		if not cur or lv > cur.lv or (lv == cur.lv and name < cur.name) then best[base.type] = { name = name, lv = lv } end
	end
end
for t, b in pairs(best) do out:write("#BASE\t", t, "\t", b.name, "\t", b.lv, "\n") end
local function recalc()
	build.configTab:BuildModList(); runCallback("OnFrame"); build.buildFlag = true; runCallback("OnFrame")
end
local seen = {}
local list = {}
for _, gem in pairs(data.gems) do
	local ge = gem.grantedEffect
	if ge and not ge.support and ge.id and ge.id:match("Player$") and not seen[ge.id] and gem.name then seen[ge.id] = true; list[#list + 1] = gem end
end
table.sort(list, function(a, b) return a.name < b.name end)
out:write("#N\t", #list, "\n"); out:flush()
for _, gem in ipairs(list) do
	local ge = gem.grantedEffect
	local wtype
	if ge.weaponTypes then
		local pref = { "Bow", "Crossbow", "Spear", "Staff", "Two Hand Mace", "One Hand Mace", "Talisman", "Claw", "Dagger", "Two Hand Sword", "One Hand Sword", "Two Hand Axe", "One Hand Axe", "Flail", "Wand", "Sceptre" }
		for _, p in ipairs(pref) do if ge.weaponTypes[p] and best[p] then wtype = p break end end
		if not wtype then for k in pairs(ge.weaponTypes) do if best[k] then wtype = k break end end end
	end
	local ok, err = pcall(function()
		newBuild()
		build.characterLevel = 90
		build.characterLevelAutoMode = false
		if wtype then
			build.itemsTab:CreateDisplayItemFromRaw("Rarity: Rare\nRef Weapon\n" .. best[wtype].name .. "\nQuality: 20\n150% increased Physical Damage\nAdds 40 to 70 Physical Damage\n")
			build.itemsTab:AddDisplayItem()
		end
		build.skillsTab:PasteSocketGroup(gem.name .. " 20/0  1")
		build.mainSocketGroup = 1
		recalc()
		local group = build.skillsTab.socketGroupList[1]
		local gi = group and group.gemList[1]
		local nsets = #(ge.statSets or {})
		for si = 1, math.max(nsets, 1) do
			if gi then gi.statSet = { [ge.id] = si }; gi.statSetCalcs = { [ge.id] = si } end
			recalc()
			local o = build.calcsTab.mainOutput or {}
			local label = ge.statSets and ge.statSets[si] and ge.statSets[si].label or ""
			out:write(table.concat({ gem.name, ge.id, tostring(si), label, wtype or "-",
				string.format("%.1f", o.AverageDamage or 0), string.format("%.3f", o.Speed or 0), string.format("%.1f", o.TotalDPS or 0),
				string.format("%.1f", o.TotalDot or 0), string.format("%.1f", (o.BleedDPS or 0)), string.format("%.1f", (o.PoisonDPS or 0)), string.format("%.1f", (o.IgniteDPS or 0)),
				string.format("%.1f", o.CombinedDPS or 0), string.format("%.2f", o.CritChance or 0) }, "\t"), "\n")
		end
	end)
	if not ok then out:write("#ERR\t", gem.name, "\t", tostring(err):sub(1, 160), "\n") end
	out:flush()
end
out:close()
