local dir, xmlp = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlp, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "eleph"); B.calc()
build.skillsTab:SetActiveSkillSet(10); build.itemsTab:SetActiveItemSet(5); build.treeTab:SetActiveSpec(10)
build.mainSocketGroup = 1
for _, p in ipairs({ "nil", 0, 5, 10, 15 }) do
	build.configTab.input.multiplierFrostBombExposurePulse = p ~= "nil" and p or nil
	B.calc()
	local env = build.calcsTab.mainEnv
	print("pulses=" .. tostring(p))
	for _, m in ipairs(env.enemyDB:Tabulate("BASE", nil, "FireResist")) do print("   FireResist " .. m.value .. "  " .. tostring(m.mod.source)) end
	for _, m in ipairs(env.enemyDB:Tabulate("BASE", nil, "FireExposure")) do print("   FireExposure " .. m.value .. "  " .. tostring(m.mod.source)) end
	print("   cap=" .. env.player.modDB:GetMultiplier("FrostBombExposureCap", nil) .. " globalEff=" .. env.player.modDB:Sum("INC", nil, "FireExposureEffect"))
end
