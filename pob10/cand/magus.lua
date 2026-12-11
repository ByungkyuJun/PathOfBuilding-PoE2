-- magus.lua <tools> <out.tsv> [asc=Infernalist] [level=90] [gemLevel=20]
-- Demon Magus (1.0c, coordinator's update 8): every active spell gem socketed with "Demon Magus" in one group.
-- The Magus casts the spell if the spell gets SkillType.SupportedByDemonMagus; main skill = Summon Demon Magus,
-- minion output (env.minion.output) is the metric. Player copy of the spell is ignored (the player does not cast it).
-- No tree, no gear. Columns: spell, minion skill, minion DPS, avg hit, casts/s, area radius, projectiles, chains, unmapped stats.
-- Portable: no absolute paths (tools dir and output path are arguments), runs from <PoB>/src.
local B = dofile(arg[1] .. "/blib.lua"); B.init()
local OUT, ASC = arg[2], arg[3] or "Infernalist"
local LEVEL, GEML = tonumber(arg[4]) or 90, tonumber(arg[5]) or 20
local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;")) end
B.new(LEVEL)
local TV = build.spec.treeVersion
local cl
for cid, c in pairs(build.spec.tree.classes) do for aid, a in pairs(c.classes or {}) do if a.name == ASC then cl = { classId = cid, className = c.name, ascId = aid } end end end
assert(cl, "no ascendancy " .. ASC)
local function xml(spell)
	return string.format([[<?xml version="1.0" encoding="UTF-8"?>
<PathOfBuilding2><Build level="%d" className="%s" ascendClassName="%s" mainSocketGroup="1" targetVersion="0_1"></Build>
<Skills activeSkillSet="1"><SkillSet id="1"><Skill enabled="true" includeInFullDPS="true" mainActiveSkill="1" mainActiveSkillCalcs="1">
<Gem nameSpec="Demon Magus" level="%d" quality="0" enabled="true" count="1"/><Gem nameSpec="%s" level="%d" quality="0" enabled="true" count="1"/>
</Skill></SkillSet></Skills>
<Tree activeSpec="1"><Spec treeVersion="%s" classId="%d" ascendClassId="%d" nodes=""/></Tree>
<Items activeItemSet="1"><ItemSet id="1"/></Items>
<Config activeConfigSet="1"><ConfigSet id="1"><Input name="enemyIsBoss" string="Pinnacle"/></ConfigSet></Config></PathOfBuilding2>]],
		LEVEL, esc(cl.className), esc(ASC), GEML, esc(spell), GEML, TV, cl.classId, cl.ascId)
end
local function unmapped(ge)
	local c = 0
	for _, ss in ipairs(ge and ge.statSets or {}) do
		for _, s in ipairs(ss.stats or {}) do
			if not ((ss.statMap and ss.statMap[s]) or (ge.statMap and ge.statMap[s]) or data.skillStatMap[s]) and not s:match("^display_") and not s:match("^is_") and not s:match("performing_action") then c = c + 1 end
		end
	end
	return c
end
local f = assert(io.open(OUT, "w"))
f:write("spell\tminionSkill\tminionDPS\tavgHit\tcastsPerSec\taoeRadius\tproj\tchain\tunmapped\tnote\n")
local names = {}
for _, gem in pairs(data.gems) do
	local ge = gem.grantedEffect
	if ge and not ge.support and not ge.fromTree and ge.skillTypes and ge.skillTypes[SkillType.Spell] and not ge.skillTypes[SkillType.Minion] then names[gem.name] = true end
end
local list = {}
for n in pairs(names) do list[#list + 1] = n end
table.sort(list)
local nOk, t0 = 0, os.clock()
for _, spell in ipairs(list) do
	local row
	local ok, err = pcall(function()
		loadBuildFromXML(xml(spell), "magus")
		build.configTab.input.enemyIsBoss = "Pinnacle"
		local g = build.skillsTab.socketGroupList[1]
		local mi
		for i, sk in ipairs(g.displaySkillList or {}) do if sk.activeEffect.grantedEffect.id == "DemonMagusPlayer" then mi = i end end
		if not mi then row = { spell, "", 0, 0, 0, "", "", "", "", "no Magus in group" } return end
		g.mainActiveSkill = mi; g.mainActiveSkillCalcs = mi
		build.buildFlag = true; runCallback("OnFrame")
		local env = build.calcsTab.mainEnv
		local mn = env.minion
		local mo = mn and mn.output or {}
		local msk = mn and mn.mainSkill
		local mge = msk and msk.activeEffect.grantedEffect
		local isSpell = mge and mge.name ~= "" and (mge.skillTypes or {})[SkillType.Spell]
		row = { spell, mge and mge.name or "", mo.CombinedDPS or 0, mo.AverageHit or mo.AverageDamage or 0, mo.Speed or 0, mo.AreaOfEffectRadius or "", mo.ProjectileCount or "", mo.ChainMax or "",
			unmapped(mge), isSpell and "" or "minion skill is not the spell" }
	end)
	if not ok then row = { spell, "", 0, 0, 0, "", "", "", "", "ERR " .. tostring(err):gsub("[\t\n]", " ") } end
	if (tonumber(row[3]) or 0) > 0 and row[10] == "" then nOk = nOk + 1 end
	for i, v in ipairs(row) do if type(v) == "number" then row[i] = string.format(i == 5 and "%.2f" or "%.0f", v) else row[i] = tostring(v) end end
	f:write(table.concat(row, "\t"), "\n"); f:flush()
end
f:close()
print(string.format("MAGUS spells tried %d, cast by Magus with DPS>0 %d, t=%.0fs", #list, nOk, os.clock() - t0))
