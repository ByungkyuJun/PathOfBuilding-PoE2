-- scenario table for the two elephant sets
local dir, xmlp = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlp, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "eleph"); B.calc()
local function sel()
	build.mainSocketGroup = 1; B.calc()
	local as = build.calcsTab.mainEnv.player.mainSkill
	for i, s in ipairs(as.minion.activeSkillList) do if s.activeEffect.grantedEffect.id == "InfernalLegion" then as.activeEffect.srcInstance.skillMinionSkill = i end end
	B.calc()
	local env = build.calcsTab.mainEnv
	return env.minion.output, env
end
for _, cfg in ipairs({ { "EndgameElephant", 10, 5, 10 }, { "AspirationalElephant", 13, 8, 12 } }) do
	build.skillsTab:SetActiveSkillSet(cfg[2]); build.itemsTab:SetActiveItemSet(cfg[3]); build.treeTab:SetActiveSpec(cfg[4])
	local inp = build.configTab.input
	local saved = {}
	for k, v in pairs(inp) do saved[k] = v end
	print("=== " .. cfg[1])
	local keys = {}
	for k, v in pairs(inp) do if type(v) ~= "string" or #v < 40 then keys[#keys + 1] = k .. "=" .. tostring(v) end end
	table.sort(keys); print("  config: " .. table.concat(keys, ", "))
	local function row(label)
		local o, env = sel()
		print(string.format("  %-52s ignite %10.0f | effMult %.3f mag %.3f fireRes %s asLightning %s life %d", label, o.IgniteDPS or 0, o.IgniteEffMult or 0, o.IgniteMagnitudeEffect or 0, tostring(env.enemyDB:Sum("BASE", nil, "FireResist")), tostring(o.IgniteAsExtraLightning), o.Life))
	end
	row("as authored (Pinnacle)")
	inp.multiplierFrostBombExposurePulse = 15; row("+ Frost Bomb 15 pulses (cap)")
	inp.conditionIgniteAggravated = true; row("+ Ignite aggravated")
	inp.multiplierFrostBombExposurePulse = nil; inp.conditionIgniteAggravated = nil
	inp.enemyIsBoss = "Uber"; row("as authored, Uber")
	inp.enemyIsBoss = "None"; row("as authored, normal enemy")
	for k in pairs(inp) do inp[k] = nil end
	for k, v in pairs(saved) do inp[k] = v end
end
