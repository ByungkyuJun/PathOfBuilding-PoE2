-- Evaluate every template xml: class, level, weapons, main skill, PoB DPS (pinnacle boss).
local dir, xdir, outp = arg[1], arg[2], arg[3]
local B = dofile(dir .. "/blib.lua"); B.init()
local NL, TAB = string.char(10), string.char(9)
local out = io.open(outp, "w")
for i = 4, #arg do
	local id = arg[i]
	local ok, err = pcall(function()
		local f = io.open(xdir .. "/" .. id .. ".xml", "rb"); local xml = f:read("*a"); f:close()
		loadBuildFromXML(xml, id); B.calc()
		build.configTab.input.enemyIsBoss = "Pinnacle"; B.calc()
		local o = B.o()
		local env = build.calcsTab.mainEnv
		local sk = env.player.mainSkill
		local w1 = build.itemsTab.items[build.itemsTab.slots["Weapon 1"].selItemId]
		local w2 = build.itemsTab.items[build.itemsTab.slots["Weapon 2"].selItemId]
		local nItems = 0
		for _, s in pairs(build.itemsTab.slots) do if s.selItemId and s.selItemId > 0 and not s.nodeId then nItems = nItems + 1 end end
		local nNodes = 0
		for _ in pairs(build.spec.allocNodes) do nNodes = nNodes + 1 end
		out:write(table.concat({ id, tostring(build.spec.curClassName), tostring(build.spec.curAscendClassName), tostring(build.characterLevel),
			tostring(sk and sk.activeEffect.grantedEffect.name), string.format("%.0f", o.TotalDPS or 0), string.format("%.0f", o.FullDPS or 0),
			string.format("%.0f", o.TotalDot or 0), string.format("%.0f", o.CombinedDPS or 0),
			tostring(w1 and w1.type or "None"), tostring(w2 and w2.type or "None"), tostring(nItems), tostring(nNodes),
			string.format("%d", o.Life or 0), string.format("%d", o.EnergyShield or 0), tostring(sk and sk.minion and "minion" or "") }, TAB), NL)
	end)
	if not ok then out:write(id, TAB, "ERR", TAB, tostring(err):sub(1, 150), NL) end
	out:flush()
end
out:write("DONE", NL); out:close()
