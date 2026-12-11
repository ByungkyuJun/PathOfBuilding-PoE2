-- greedy support search for one build definition: luajit opt.lua <toolsdir> <outdir> <tag> [quick]
local dir, outDir, TAG, QUICK = arg[1], arg[2], arg[3], arg[4]
local B = dofile(dir .. "/blib.lua"); B.init()
local out = io.open(outDir .. "/" .. TAG .. ".txt", "w")
local function W(...) out:write(...); out:flush() end
local function skillByName(name) for id, s in pairs(data.skills) do if s.name == name and id:match("Player$") then return s, id end end end
-- official 1.0 lv20 values not yet in the branch tables (in-memory only)
skillByName("Shockburst Rounds").levels[20].baseMultiplier = 1.90
skillByName("Snipe").statSets[3].levels[20].baseMultiplier = 23.37
skillByName("Gas Arrow").statSets[2].levels[20].baseMultiplier = 7.79
skillByName("Stormblast Bolts").statSets[2].levels[20].baseMultiplier = 6.32
do local ab = skillByName("Armour Breaker"); for _, t in ipairs({ "Two Hand Sword", "One Hand Sword", "Dagger", "Claw", "Spear", "Staff" }) do ab.weaponTypes[t] = true end; ab.levels[20].baseMultiplier = 1.0 end
local TREE = "200% increased Damage\n20% increased Skill Speed\n+30% to Critical Damage Bonus\nMinions deal 200% increased Damage\nMinions have 20% increased Attack and Cast Speed"
local RING = "Rarity: Rare\nPower Loop\nPrismatic Ring\nAdds 13 to 22 Physical Damage to Attacks\n+30 to Strength\n+30 to Dexterity\n+30 to Intelligence"
local GLOVE = "Rarity: Rare\nGrip\nStocky Mitts\nAdds 12 to 20 Physical Damage to Attacks\n+30 to Strength"
local function w1(base) return "Rarity: Rare\nRef Weapon\n" .. base .. "\nQuality: 20\n150% increased Physical Damage\nAdds 40 to 70 Physical Damage\n15% increased Attack Speed\n" end
local function w2(base) return "Rarity: Rare\nRef Weapon\n" .. base .. "\nQuality: 20\n150% increased Physical Damage\nAdds 60 to 105 Physical Damage\n15% increased Attack Speed\n" end
local FB = B.uniqueRaw("Facebreaker")
local NEB = "Rarity: Unique\nNebuloch\nBrigand Mace\nQuality: 20\nAdds 44 to 74 Physical Damage\n+25% to Critical Damage Bonus\nAdds 30 to 50 Chaos damage\n58% increased Critical Hit Chance\n"
local SEN = "Rarity: Unique\nThe Sentry\nGothic Quarterstaff\nQuality: 20\nNo Physical Damage\nAdds 28 to 45 Fire Damage\n+40 to Accuracy Rating\n+20% to Fire Resistance\n100% increased Flammability Magnitude\n"
local WAND = "Rarity: Rare\nRef Wand\nDueling Wand\n100% increased Spell Damage\n+4 to Level of all Spell Skills\n30% increased Cast Speed\n"
local FOCUS = "Rarity: Rare\nRef Focus\nTasalian Focus\n80% increased Spell Damage\n+2 to Level of all Spell Skills\n"
local SCEPTRE = "Rarity: Rare\nRef Sceptre\nRattling Sceptre\n+4 to Level of all Minion Skills\nAllies in your Presence deal 80% increased Damage\n"
local D = {
	fb_eq20    = { items = { FB }, noGlove = true, custom = "+530 to Strength", cfg = { configBossFaceBroken = 20 }, gem = "Earthquake", set = 2, metric = "hit" },
	fb_eq60    = { items = { FB }, noGlove = true, custom = "+530 to Strength", cfg = { configBossFaceBroken = 60 }, gem = "Earthquake", set = 2, metric = "hit" },
	fb_eq_s400 = { items = { FB }, noGlove = true, custom = "+330 to Strength", cfg = { configBossFaceBroken = 40 }, gem = "Earthquake", set = 2, metric = "hit" },
	fb_eq_s900 = { items = { FB }, noGlove = true, custom = "+830 to Strength", cfg = { configBossFaceBroken = 40 }, gem = "Earthquake", set = 2, metric = "hit" },
	fb_sunder  = { items = { FB }, noGlove = true, custom = "+530 to Strength", cfg = { configBossFaceBroken = 40 }, gem = "Sunder", set = 1, metric = "hit" },
	fb_leap    = { items = { FB }, noGlove = true, custom = "+530 to Strength", cfg = { configBossFaceBroken = 40 }, gem = "Leap Slam", set = 1, metric = "hit" },
	m1_eq      = { items = { w1("Fortified Hammer") }, custom = "+200 to Strength", gem = "Earthquake", set = 2, metric = "hit" },
	m2_hotg    = { items = { w2("Ruination Maul") }, custom = "+200 to Strength", gem = "Hammer of the Gods", set = 1, metric = "hit" },
	fb_eq      = { items = { FB }, noGlove = true, custom = "+530 to Strength", cfg = { configBossFaceBroken = 40 }, gem = "Earthquake", set = 2, metric = "hit" },
	fb_hotg    = { items = { FB }, noGlove = true, custom = "+530 to Strength", cfg = { configBossFaceBroken = 40 }, gem = "Hammer of the Gods", set = 1, metric = "hit" },
	fb_bone    = { items = { FB }, noGlove = true, custom = "+530 to Strength", cfg = { configBossFaceBroken = 40 }, gem = "Boneshatter", set = 2, metric = "hit" },
	m2_eq      = { items = { w2("Ruination Maul") }, custom = "+200 to Strength", gem = "Earthquake", set = 2, metric = "hit" },
	m2_bone    = { items = { w2("Ruination Maul") }, custom = "+200 to Strength", gem = "Boneshatter", set = 2, metric = "hit" },
	neb_bone   = { items = { NEB }, custom = "+200 to Strength\nGain 150% of Physical Damage as Extra Chaos Damage", gem = "Boneshatter", set = 2, metric = "hit" },
	neb_bone0  = { items = { NEB }, custom = "+200 to Strength", gem = "Boneshatter", set = 2, metric = "hit" },
	galv       = { items = { w2("Siege Crossbow") }, custom = "+100 to Dexterity", cfg = { conditionEnemyShocked = true }, gem = "Shockburst Rounds", set = 1, metric = "hit", ban = { ["Close Combat I"] = true, ["Close Combat II"] = true, ["Cold Mastery"] = true, ["Fire Mastery"] = true, ["Lightning Mastery"] = true, ["Physical Mastery"] = true, ["Chaos Mastery"] = true } },
	gas_exp    = { items = { w2("Fanatic Bow") }, custom = "+100 to Dexterity", gem = "Gas Arrow", set = 3, metric = "hit", ban = { ["Close Combat I"] = true, ["Close Combat II"] = true, ["Cold Mastery"] = true, ["Fire Mastery"] = true, ["Lightning Mastery"] = true, ["Physical Mastery"] = true, ["Chaos Mastery"] = true } },
	gas_cloud  = { items = { w2("Fanatic Bow") }, custom = "+100 to Dexterity", cfg = { conditionEnemyPoisoned = true }, gem = "Gas Arrow", set = 2, metric = "combined", ban = { ["Close Combat I"] = true, ["Close Combat II"] = true, ["Cold Mastery"] = true, ["Fire Mastery"] = true, ["Lightning Mastery"] = true, ["Physical Mastery"] = true, ["Chaos Mastery"] = true } },
	snipe      = { items = { w2("Fanatic Bow") }, custom = "+100 to Dexterity", cfg = { conditionEnemyFrozen = true }, gem = "Snipe", set = 3, metric = "avg", ban = { ["Close Combat I"] = true, ["Close Combat II"] = true, ["Cold Mastery"] = true, ["Fire Mastery"] = true, ["Lightning Mastery"] = true, ["Physical Mastery"] = true, ["Chaos Mastery"] = true } },
	snipe_pan  = { items = { w2("Fanatic Bow") }, custom = "+100 to Dexterity", cfg = { conditionEnemyFrozen = true, enemyColdResist = -50 }, gem = "Snipe", set = 3, metric = "avg", ban = { ["Cold Exposure"] = true, ["Close Combat I"] = true, ["Close Combat II"] = true, ["Cold Mastery"] = true, ["Fire Mastery"] = true, ["Lightning Mastery"] = true, ["Physical Mastery"] = true, ["Chaos Mastery"] = true } },
	sentry     = { items = { SEN }, custom = "+100 to Dexterity\nIgnites you inflict deal Damage 200% faster", cfg = { conditionEnemyIgnited = true }, gem = "Armour Breaker", set = 1, metric = "ignite" },
	staff_tf   = { items = { w2("Aegis Quarterstaff") }, custom = "+100 to Dexterity", gem = "Tempest Flurry", set = 1, metric = "hit" },
	ed         = { items = { WAND, FOCUS }, custom = "+100 to Intelligence", gem = "Essence Drain", set = 2, metric = "dot" },
	incin      = { items = { WAND, FOCUS }, custom = "+100 to Intelligence", gem = "Incinerate", set = 1, metric = "bestdot" },
	arc        = { items = { WAND, FOCUS }, custom = "+100 to Intelligence", gem = "Arc", set = 1, metric = "hit" },
	fireball   = { items = { WAND, FOCUS }, custom = "+100 to Intelligence", gem = "Fireball", set = 1, metric = "hit" },
	brute      = { items = { SCEPTRE }, custom = "+100 to Intelligence", gem = "Skeletal Brute", metric = "minion" },
	stormmage  = { items = { SCEPTRE }, custom = "+100 to Intelligence", gem = "Skeletal Storm Mage", metric = "minion" },
	hound      = { items = { SCEPTRE }, custom = "+100 to Intelligence", gem = "Summon Infernal Hound", metric = "minion" },
	bear       = { items = { SCEPTRE }, custom = "+100 to Intelligence", gem = "Wild Protector", metric = "minion" },
	wolf       = { items = { SCEPTRE }, custom = "+100 to Intelligence", gem = "Azmerian Wolf", metric = "minion" },
	firebreather = { items = { SCEPTRE }, custom = "+100 to Intelligence", gem = "Summon Spectre", metric = "minion", spectre = "Metadata/Monsters/LeagueAncestral/StandaloneNgamahu/FirebreatherStandalone" },
	throatgnasher = { items = { SCEPTRE }, custom = "+100 to Intelligence", gem = "Summon Spectre", metric = "minion", spectre = "Metadata/Monsters/LeagueExpeditionNew/Expedition2/ArachnidFaction/TumourSpiderExpedition" },
	quadrilla  = { items = { SCEPTRE }, custom = "+100 to Intelligence", gem = "Tamed Companion", metric = "minion", beast = "Metadata/Monsters/Quadrilla/Quadrilla" },
	silverfist10 = { items = { SCEPTRE }, custom = "+100 to Intelligence", gem = "Tamed Companion", metric = "minion", beast = "Metadata/Monsters/Quadrilla/QuadrillaBossMinion1", nerf10 = true },
	silverfist = { items = { SCEPTRE }, custom = "+100 to Intelligence", gem = "Tamed Companion", metric = "minion", beast = "Metadata/Monsters/Quadrilla/QuadrillaBossMinion1" },
	p_2hsword  = { items = { w2("Ultra Greatsword") }, custom = "+100 to Strength\n+100 to Dexterity", gem = "Armour Breaker", set = 1, metric = "avg", ban = { ["Cold Mastery"] = true, ["Fire Mastery"] = true, ["Lightning Mastery"] = true, ["Physical Mastery"] = true, ["Chaos Mastery"] = true } },
	p_1hsword  = { items = { w1("Dark Blade") }, custom = "+100 to Strength\n+100 to Dexterity", gem = "Armour Breaker", set = 1, metric = "avg", ban = { ["Cold Mastery"] = true, ["Fire Mastery"] = true, ["Lightning Mastery"] = true, ["Physical Mastery"] = true, ["Chaos Mastery"] = true } },
	p_dagger   = { items = { w1("Cinquedea") }, custom = "+100 to Strength\n+100 to Dexterity", gem = "Armour Breaker", set = 1, metric = "avg", ban = { ["Cold Mastery"] = true, ["Fire Mastery"] = true, ["Lightning Mastery"] = true, ["Physical Mastery"] = true, ["Chaos Mastery"] = true } },
}
local def = D[TAG]; assert(def, "no def " .. tostring(TAG))
if def.nerf10 then
	local md = data.minions[def.beast]
	md.critChance = 15
	for i = #md.modList, 1, -1 do if md.modList[i].name == "CritMultiplier" then table.remove(md.modList, i) end end
	W("nerf10 applied: crit ", tostring(md.critChance), " mods left ", #md.modList, [[
]])
end
B.new(90)
for _, it in ipairs(def.items or {}) do B.item(it) end
B.item(RING); B.item(RING)
if not def.noGlove then B.item(GLOVE) end
local custom = TREE .. (def.custom and ("\n" .. def.custom) or "")
for line in custom:gmatch("[^\n]+") do local l, e = modLib.parseMod(line); if not l or e then W("!UNPARSED ", line, "\n") end end
B.custom(custom)
for k, v in pairs(def.cfg or {}) do B.cfg(k, v) end
if def.beast then build.beastList = { def.beast } end
if def.spectre then build.spectreList = { def.spectre } end
local minionSkill
local function eval(sups)
	wipeTable(build.skillsTab.socketGroupList)
	local t = def.gem .. " 20/0  1"
	for _, s in ipairs(sups) do t = t .. "\n" .. s .. " 1/0  1" end
	build.skillsTab:PasteSocketGroup(t); build.mainSocketGroup = 1
	local gi = build.skillsTab.socketGroupList[1].gemList[1]
	if def.beast then gi.skillMinion = def.beast; gi.skillMinionCalcs = def.beast end
	if def.spectre then gi.skillMinion = def.spectre; gi.skillMinionCalcs = def.spectre end
	if def.set then local id = gi.gemData.grantedEffect.id; gi.statSet = { [id] = def.set }; gi.statSetCalcs = { [id] = def.set } end
	if minionSkill then gi.skillMinionSkill = minionSkill; gi.skillMinionSkillCalcs = minionSkill end
	B.calc()
	local o = B.o()
	if def.metric == "minion" then
		local m = build.calcsTab.mainEnv.player.mainSkill.minion
		o = m and m.output or {}
		return (o.TotalDPS or 0) + (o.TotalDot or 0), o, m
	elseif def.metric == "hit" then return o.TotalDPS or 0, o
	elseif def.metric == "avg" then return o.AverageDamage or 0, o
	elseif def.metric == "ignite" then return o.IgniteDPS or 0, o
	elseif def.metric == "dot" then return o.TotalDot or 0, o
	elseif def.metric == "bestdot" then return math.max(o.TotalDot or 0, o.TotalDPS or 0), o
	else return o.CombinedDPS or 0, o end
end
local function desc(o) return string.format("avg %.0f spd %.3f crit %.1f hitDPS %.0f dot %.0f bleed %.0f poison %.0f ignite %.0f combined %.0f", o.AverageDamage or 0, o.Speed or 0, o.CritChance or 0, o.TotalDPS or 0, o.TotalDot or 0, o.BleedDPS or 0, o.PoisonDPS or 0, o.IgniteDPS or 0, o.CombinedDPS or 0) end
-- minion: pick the best minion skill first
if def.metric == "minion" then
	local _, _, m = eval({})
	local n = m and #(m.activeSkillList or {}) or 0
	local bestV, bestI = -1, 1
	for i = 1, n do minionSkill = i; local v, o, mm = eval({}); W("minionSkill ", i, " ", tostring(mm.mainSkill and mm.mainSkill.activeEffect.grantedEffect.name), " ", string.format("%.0f", v), " life ", tostring(o.Life), "\n"); if v > bestV then bestV, bestI = v, i end end
	minionSkill = bestI
	W("minion ", tostring(m and m.minionData and m.minionData.name), " using skill ", bestI, "\n")
end
local t0 = os.clock()
local base, o0 = eval({})
W("BASE\t", string.format("%.1f", base), "\t", desc(o0), "\n")
do local o = B.o(); W("player: str ", tostring(o.Str), " dex ", tostring(o.Dex), " int ", tostring(o.Int), " life ", tostring(o.Life), " spirit ", tostring(o.Spirit), " spiritUnres ", tostring(o.SpiritUnreserved), "\n")
   local w = build.calcsTab.mainEnv.player.weaponData1; if w then W("weapon: ", tostring(w.type), " phys ", tostring(w.PhysicalMin), "-", tostring(w.PhysicalMax), " aps ", tostring(w.AttackRate), "\n") end end
W("eval time ", string.format("%.2f", os.clock() - t0), "s\n")
local BAN10 = {}
for _, n in ipairs({ "Admixture", "Alignment I", "Alignment II", "Alignment III", "Ambush", "Armour Break I", "Armour Break II", "Armour Break III", "Barbs III", "Bleed I", "Bleed II", "Bleed III", "Bleed IV", "Blindside", "Bounty II", "Branching Fissures I", "Branching Fissures II", "Brutality I", "Brutality II", "Brutality III", "Commiserate", "Crackling Barrier", "Excise", "Execrate", "Fire Penetration I", "Fire Penetration II", "Cold Penetration", "Lightning Penetration", "Incision", "Inexorable Critical I", "Inexorable Critical II", "Overreach", "Persistent Ground III", "Pin II", "Pin III", "Pinpoint Critical", "Poison I", "Poison II", "Poison III", "Practical Magic II", "Projectile Acceleration III", "Rapid Attacks III", "Reinforced Totems I", "Reinforced Totems II", "Remnant Potency III", "Rending Apex", "Syzygy", "Upwelling I", "Upwelling II", "Urgent Totems III", "Volatility", "Elemental Armament III", "Catharsis", "Hit and Run", "Hourglass" }) do BAN10[n] = true end
local pool = {}
for _, gem in pairs(data.gems) do
	local ge = gem.grantedEffect
	if ge and ge.support and gem.name and not (gem.tagString or ""):match("Lineage") and not BAN10[gem.name] and not (def.ban and def.ban[gem.name]) then pool[#pool + 1] = { name = gem.name, fam = gem.gemFamily or gem.name } end
end
table.sort(pool, function(a, b) return a.name < b.name end)
if QUICK then local p = {}; for i = 1, #pool, 12 do p[#p + 1] = pool[i] end; pool = p end
W("pool ", #pool, "\n")
local singles = {}
local nerr = 0
for i, p in ipairs(pool) do
	local ok, v = pcall(eval, { p.name })
	if ok and v > base * 1.005 then singles[#singles + 1] = { name = p.name, fam = p.fam, v = v } end
	if not ok then nerr = nerr + 1; if nerr <= 3 then W("EVALERR ", p.name, " ", tostring(v):sub(1, 200), "\n") end end
	if i % 60 == 0 then W("progress ", i, "/", #pool, " t=", string.format("%.0f", os.clock() - t0), "s\n") end
end
W("singles errors ", nerr, " gains ", #singles, "\n")
table.sort(singles, function(a, b) return a.v > b.v end)
for i = 1, math.min(#singles, 30) do W("SINGLE\t", singles[i].name, "\t", string.format("%.1f\tx%.3f", singles[i].v, singles[i].v / math.max(base, 1e-9)), "\n") end
local cand = {}; for i = 1, math.min(#singles, 30) do cand[i] = singles[i] end
local chosen, fams, cur = {}, {}, base
for round = 1, 5 do
	local bestV, bestC
	for _, c in ipairs(cand) do
		if not fams[c.fam] then
			local s = { unpack(chosen) }; s[#s + 1] = c.name
			local ok, v = pcall(eval, s)
			if ok and (not bestV or v > bestV) then bestV, bestC = v, c end
		end
	end
	if not bestC or bestV <= cur * 1.003 then break end
	chosen[#chosen + 1] = bestC.name; fams[bestC.fam] = true; cur = bestV
	W("ROUND ", round, "\t", bestC.name, "\t", string.format("%.1f\tx%.3f total", bestV, bestV / math.max(base, 1e-9)), "\n")
end
for _, n in ipairs(chosen) do
	for _, gem in pairs(data.gems) do if gem.name == n and gem.grantedEffect.support then W("DESC ", n, ": ", (tostring(gem.grantedEffect.description):gsub("\n", " ")):sub(1, 260), "\n") break end end
end
local v, o = eval(chosen)
W("FINAL\t", string.format("%.1f", v), "\t", table.concat(chosen, ", "), "\t", desc(o), "\n")
if def.set and def.metric ~= "minion" then
	local gi = build.skillsTab.socketGroupList[1].gemList[1]; local ge = gi.gemData.grantedEffect
	for si = 1, #(ge.statSets or {}) do gi.statSet = { [ge.id] = si }; gi.statSetCalcs = { [ge.id] = si }; B.calc(); W("FINALSET ", si, " ", tostring(ge.statSets[si].label), "\t", desc(B.o()), "\n") end
end
do
	eval(chosen)
	local xml = build:SaveDB("code")
	local f = io.open(outDir .. "/" .. TAG .. ".xml", "wb"); f:write(xml or ""); f:close()
	W("XML bytes ", tostring(xml and #xml), "\n")
end
W("DONE t=", string.format("%.0f", os.clock() - t0), "s\n")
out:close()
