-- comp.lua <tools> <out.tsv> [asc] : every tameable beast (Spectres.lua entry with companionReservation) as one "Companion: X" gem
-- skeleton: level 90, gem 20, spear, no tree/gear. Output: id, name, reservation, minion DPS, minion skill, minion life.
local B = dofile(arg[1] .. "/blib.lua"); B.init()
local C = dofile("C:/workspace/PoB10-work/cand/core.lua")
local OUT, ASC = arg[2], arg[3] or "Spirit Walker"
B.new(90)
local TREEVER = build.spec.treeVersion
local cl
for cid, c in pairs(build.spec.tree.classes) do for aid, a in pairs(c.classes or {}) do if a.name == ASC then cl = { classId = cid, className = c.name, ascId = aid } end end end
local spear
for _, base in pairs(data.itemBases) do if base.type == "Spear" and not base.hidden and (not spear or (base.req.level or 0) > spear.l) then spear = { name = base.name, l = base.req.level or 0 } end end
local f = io.open(OUT, "w")
f:write("id\tname\treservation\tdps\tskill\tlife\n")
local n = 0
for id, m in pairs(data.minions) do
	if m.companionReservation then
		local x = C.xml{ className = cl.className, ascName = ASC, classId = cl.classId, ascId = cl.ascId, treeVersion = TREEVER, level = 90,
			groups = { { gems = { { name = "Companion: " .. m.name, gemId = "Metadata/Items/Gems/SkillGemSummonBeast", skillId = "SummonBeastPlayer", minion = id, level = 20 } }, fullDPS = true } },
			items = { { slot = "Weapon 1", raw = "Rarity: NORMAL\n" .. spear.name } }, beasts = { id }, config = { enemyIsBoss = "Pinnacle" } }
		local ok = pcall(function() loadBuildFromXML(x, "c"); build.configTab.input.enemyIsBoss = "Pinnacle"; B.calc() end)
		local d, o, mo = 0, {}, nil
		if ok then d, o, mo = C.metric() end
		local env = build.calcsTab.mainEnv
		local mn = env and env.minion
		local sk = mn and mn.mainSkill and mn.mainSkill.activeEffect.grantedEffect.name or "?"
		f:write(table.concat({ id, m.name, tostring(m.companionReservation), string.format("%.0f", d), sk, string.format("%.0f", mo and mo.Life or 0) }, "\t"), "\n")
		n = n + 1
	end
end
f:close()
print("companions", n)
