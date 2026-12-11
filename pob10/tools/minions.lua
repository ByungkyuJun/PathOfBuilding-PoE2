package.path = "../runtime/lua/?.lua;../runtime/lua/?/init.lua;" .. package.path
package.cpath = "../runtime/?.dll;" .. package.cpath
local outPath = arg[1]
dofile("HeadlessWrapper.lua")
local out = io.open(outPath, "w")
local function recalc() build.configTab:BuildModList(); runCallback("OnFrame"); build.buildFlag = true; runCallback("OnFrame") end
local names = {}
for _, gem in pairs(data.gems) do
	local ge = gem.grantedEffect
	if ge and not ge.support and ge.minionList and #ge.minionList > 0 and gem.name then names[#names + 1] = gem end
end
table.sort(names, function(a, b) return a.name < b.name end)
for _, gem in ipairs(names) do
	local ok, err = pcall(function()
		newBuild(); build.characterLevel = 90; build.characterLevelAutoMode = false
		build.skillsTab:PasteSocketGroup(gem.name .. " 20/0  1"); build.mainSocketGroup = 1; recalc()
		local gi = build.skillsTab.socketGroupList[1].gemList[1]
		local env = build.calcsTab.mainEnv
		local ms = env.player.mainSkill
		local minion = ms and ms.minion
		if not minion then out:write(gem.name, "\tno minion\n") return end
		local n = #(minion.activeSkillList or {})
		for i = 1, math.max(n, 1) do
			gi.skillMinionSkill = i; gi.skillMinionSkillCalcs = i; recalc()
			local e2 = build.calcsTab.mainEnv
			local m = e2.player.mainSkill.minion
			local o = m and m.output or {}
			local sk = m and m.mainSkill and m.mainSkill.activeEffect.grantedEffect.name or "?"
			out:write(string.format("%s\t%s\t%s\tlife %d\tavg %.1f\tspd %.2f\tdps %.1f\tcomb %.1f\tcount %s\n", gem.name, tostring(m and m.minionData and m.minionData.name), sk, o.Life or 0, o.AverageDamage or 0, o.Speed or 0, o.TotalDPS or 0, o.CombinedDPS or 0, tostring(build.calcsTab.mainOutput.ActiveMinionLimit or "")))
		end
	end)
	if not ok then out:write("#ERR\t", gem.name, "\t", tostring(err):sub(1, 200), "\n") end
	out:flush()
end
out:close()
