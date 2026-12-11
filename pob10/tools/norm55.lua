-- Same enemy for all real builds: Pinnacle boss; list each author's conditions.
local dir, xdir, outp = arg[1], arg[2], arg[3]
local B = dofile(dir .. "/blib.lua"); B.init()
local NL = string.char(10)
local out = io.open(outp, "w")
local function W(...) out:write(...); out:flush() end
local LW = table.concat({ "Rarity: Unique", "Loreweave", "Ornate Ringmail", "Attacks have added Physical damage equal to 3% of maximum Life" }, NL)
local function line(tag)
	local o = B.o()
	W(string.format("%s\tdps %.0f\tavg %.0f\tspd %.3f\tcrit %.1f\tcritmult %.2f\tlife %d\tes %d\tstr %d", tag, o.TotalDPS or 0, o.AverageDamage or 0, o.Speed or 0, o.CritChance or 0, o.CritMultiplier or 0, o.Life or 0, o.EnergyShield or 0, o.Str or 0), NL)
end
for i = 4, #arg do
	local id = arg[i]
	local f = io.open(xdir .. "/" .. id .. ".xml", "rb"); local xml = f:read("*a"); f:close()
	loadBuildFromXML(xml, id); B.calc()
	local inp = build.configTab.input
	local sk = build.calcsTab.mainEnv.player.mainSkill
	W("==== ", id, " ", tostring(build.spec.curClassName), "/", tostring(build.spec.curAscendClassName), " lv ", tostring(build.characterLevel), " main ", tostring(sk.activeEffect.grantedEffect.name), NL)
	local cfg = {}
	for k, v in pairs(inp) do
		if k ~= "customMods" and v ~= false and v ~= 0 and v ~= "" and not k:match("^quest") and not k:match("BypassCD") and k ~= "GamblesprintMovementSpeed" and k ~= "SecondsSinceInevitableCrit" and k ~= "ChanceToIgnoreEnemyPhysicalDamageReductionMode" and k ~= "doomBlastSource" and k ~= "elementalConfluxElement" then cfg[#cfg + 1] = k .. "=" .. tostring(v) end
	end
	table.sort(cfg); W("CFG ", table.concat(cfg, "; "), NL)
	if inp.customMods and #inp.customMods > 0 then W("CUSTOM ", (inp.customMods:gsub(NL, " | ")), NL) end
	local sups = {}
	for _, g in ipairs(build.skillsTab.socketGroupList[build.mainSocketGroup].gemList) do sups[#sups + 1] = tostring(g.nameSpec) .. " " .. tostring(g.level) .. "/" .. tostring(g.quality) end
	W("GEMS ", table.concat(sups, ", "), NL)
	line("ASIS(enemy=" .. tostring(inp.enemyIsBoss) .. ")")
	inp.enemyIsBoss = "Pinnacle"; B.calc(); line("PINNACLE")
	inp.enemyIsBoss = "None"; B.calc(); line("NOBOSS")
	inp.enemyIsBoss = "Pinnacle"
	if id:match("^eQSw") then
		local body = build.itemsTab.slots["Body Armour"]
		build.itemsTab:CreateDisplayItemFromRaw(LW); local it = build.itemsTab.displayItem; build.itemsTab:AddDisplayItem()
		body:SetSelItemId(it.id); build.itemsTab:PopulateSlots(); B.calc(); line("PINNACLE+LOREWEAVE3")
	end
end
out:close()
