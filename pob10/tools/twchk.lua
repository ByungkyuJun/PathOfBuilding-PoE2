local dir = arg[1]
local B = dofile(dir .. "/blib.lua"); B.init()
local NL = string.char(10)
B.new(90)
build.spec:SelectClass(8)
B.item(table.concat({ "Rarity: Rare", "Ref Weapon", "Guardian Spear", "Quality: 20", "Adds 40 to 70 Physical Damage" }, NL))
local function set(withSlash)
	wipeTable(build.skillsTab.socketGroupList)
	build.skillsTab:PasteSocketGroup("Twister 20/0  1")
	if withSlash then build.skillsTab:PasteSocketGroup("Whirling Slash 20/0  1") end
	build.mainSocketGroup = 1
end
for _, ws in ipairs({ false, true }) do
	set(ws)
	for st = 0, 4 do
		B.cfg("whirlwindStages", st); B.calc()
		print("slash", ws, "stages", st, "avg", string.format("%.1f", B.o().AverageDamage or 0))
	end
end
local sk = build.calcsTab.mainEnv.player.mainSkill
for _, m in ipairs(sk.skillModList:Tabulate("MORE", sk.skillCfg, "Damage")) do print("MORE", m.value, m.mod.source, m.mod.value, m.mod[1] and m.mod[1].var) end
print("mult", sk.skillModList:Sum("BASE", sk.skillCfg, "Multiplier:WhirlwindStages"))
for _, ge in ipairs({ "Twister" }) do for id, s in pairs(data.skills) do if s.name == ge then local l = s.statSets[1].levels[20]; print("lv20 stats", l and table.concat(l, ","), "const 80; stats order:", table.concat(s.statSets[1].stats, ",")) end end end
