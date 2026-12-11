local dir, xdir, outd = arg[1], arg[2], arg[3]
local B = dofile(dir .. "/blib.lua"); B.init()
local NL, TAB = string.char(10), string.char(9)
for i = 4, #arg do
	local id = arg[i]
	local out = io.open(outd .. "/" .. id .. ".txt", "w")
	local ok, err = pcall(function()
		local f = io.open(xdir .. "/" .. id .. ".xml", "rb"); local xml = f:read("*a"); f:close()
		loadBuildFromXML(xml, id); B.calc()
		local o = B.o()
		local sk = build.calcsTab.mainEnv.player.mainSkill
		local names = {}
		for _, sn in ipairs({ "Weapon 1", "Weapon 2", "Weapon 1 Swap", "Weapon 2 Swap", "Gloves", "Body Armour", "Helmet", "Boots", "Belt", "Amulet", "Ring 1", "Ring 2", "Ring 3" }) do
			local s = build.itemsTab.slots[sn]
			local it = s and build.itemsTab.items[s.selItemId]
			if it then names[#names + 1] = sn .. "=" .. (it.rarity == "UNIQUE" and it.title or ("(" .. tostring(it.baseName) .. ")")) end
		end
		out:write(table.concat({ id, tostring(build.spec.curAscendClassName), tostring(build.characterLevel),
			tostring(sk and sk.activeEffect.grantedEffect.name),
			string.format("Str=%d", o.Str or 0), string.format("Dex=%d", o.Dex or 0), string.format("Int=%d", o.Int or 0),
			string.format("Life=%d", o.Life or 0), string.format("Armour=%d", o.Armour or 0), string.format("ES=%d", o.EnergyShield or 0),
			string.format("DPS=%.0f", o.TotalDPS or 0), string.format("Full=%.0f", o.FullDPS or 0), table.concat(names, "; ") }, TAB), NL)
	end)
	if not ok then out:write(id, TAB, "ERR", TAB, tostring(err):sub(1, 200), NL) end
	out:close()
end
