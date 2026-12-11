-- shared helpers for build calculations (headless PoB)
package.path = "../runtime/lua/?.lua;../runtime/lua/?/init.lua;" .. package.path
package.cpath = "../runtime/?.dll;" .. package.cpath
local B = {}
function B.init() dofile("HeadlessWrapper.lua") end
function B.new(level)
	newBuild(); build.characterLevel = level or 90; build.characterLevelAutoMode = false
	build.configTab.input.customMods = ""
end
function B.calc() build.configTab:BuildModList(); runCallback("OnFrame"); build.buildFlag = true; runCallback("OnFrame") end
function B.item(raw) build.itemsTab:CreateDisplayItemFromRaw(raw); build.itemsTab:AddDisplayItem() end
function B.uniqueRaw(name)
	for _, list in pairs(data.uniques) do
		if type(list) == "table" then
			for _, raw in ipairs(list) do
				if type(raw) == "string" and raw:match("^%s*([^\n]+)") == name then return "Rarity: Unique\n" .. raw:gsub("^%s+", "") end
			end
		end
	end
	error("unique not found: " .. name)
end
function B.unique(name) B.item(B.uniqueRaw(name)) end
function B.skills(text) build.skillsTab:PasteSocketGroup(text); build.mainSocketGroup = #build.skillsTab.socketGroupList end
function B.custom(text) build.configTab.input.customMods = text end
function B.cfg(k, v) build.configTab.input[k] = v end
function B.statSet(si, gemIndex)
	local g = build.skillsTab.socketGroupList[build.mainSocketGroup]
	local gi = g.gemList[gemIndex or 1]
	local id = gi.gemData.grantedEffect.id
	gi.statSet = { [id] = si }; gi.statSetCalcs = { [id] = si }
end
function B.o() return build.calcsTab.mainOutput or {} end
function B.line(tag)
	local o = B.o()
	return string.format("%s\tavg %.0f\tspd %.3f\tcrit %.1f\thitDPS %.0f\tdot %.0f\tbleed %.0f\tpoison %.0f\tignite %.0f\tcombined %.0f\tstr %d dex %d int %d\tlife %d",
		tag, o.AverageDamage or 0, o.Speed or 0, o.CritChance or 0, o.TotalDPS or 0, o.TotalDot or 0, o.BleedDPS or 0, o.PoisonDPS or 0, o.IgniteDPS or 0, o.CombinedDPS or 0, o.Str or 0, o.Dex or 0, o.Int or 0, o.Life or 0)
end
return B
