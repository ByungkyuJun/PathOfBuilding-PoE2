local dir, outPath, xmlDir = arg[1], arg[2], arg[3]
local B = dofile(dir .. "/blib.lua"); B.init()
local out = io.open(outPath, "w")
local function W(...) out:write(...); out:flush() end
local LV, GL = 45, 11
local function skillByName(name) for id, s in pairs(data.skills) do if s.name == name and id:match("Player$") then return s, id end end end
do local s = skillByName("Shockburst Rounds"); W("SR lv11 old ", tostring(s.levels[GL].baseMultiplier), " lv1 ", tostring(s.levels[1].baseMultiplier), " lv20 ", tostring(s.levels[20].baseMultiplier), "\n")
   local r1, r20 = 0.30 / s.levels[1].baseMultiplier, 1.90 / s.levels[20].baseMultiplier
   local r = r1 * (r20 / r1) ^ ((GL - 1) / 19); s.levels[GL].baseMultiplier = s.levels[GL].baseMultiplier * r; W("SR lv11 set to ", string.format("%.3f", s.levels[GL].baseMultiplier), " (interpolated ratio ", string.format("%.2f", r), ")\n") end
local best = {}
for name, base in pairs(data.itemBases) do
	if base.weapon and not base.hidden then
		local lv = base.req and base.req.level or 0
		if lv <= LV then local cur = best[base.type]; if not cur or lv > cur.lv or (lv == cur.lv and name < cur.name) then best[base.type] = { name = name, lv = lv } end end
	end
end
local pref = { "Bow", "Crossbow", "Spear", "Staff", "Two Hand Mace", "One Hand Mace", "Talisman", "Claw", "Dagger", "Two Hand Sword", "One Hand Sword", "Two Hand Axe", "One Hand Axe", "Flail" }
local TREE = "60% increased Damage\nMinions deal 60% increased Damage"
local function setup(gem, wtype)
	B.new(LV)
	if wtype then B.item("Rarity: Rare\nStarter Weapon\n" .. best[wtype].name .. "\n70% increased Physical Damage\nAdds 8 to 14 Physical Damage\n")
	else B.item("Rarity: Rare\nStarter Wand\nBone Wand\n40% increased Spell Damage\n+1 to Level of all Spell Skills\n"); B.item("Rarity: Rare\nStarter Sceptre\nRattling Sceptre\n+1 to Level of all Minion Skills\n") end
	B.custom(TREE); B.cfg("enemyLevel", LV)
end
local function eval(gem, ge, si, sups, minionSkill)
	wipeTable(build.skillsTab.socketGroupList)
	local t = gem.name .. " " .. GL .. "/0  1"
	for _, s in ipairs(sups) do t = t .. "\n" .. s .. " 1/0  1" end
	build.skillsTab:PasteSocketGroup(t); build.mainSocketGroup = 1
	local gi = build.skillsTab.socketGroupList[1].gemList[1]
	if si then gi.statSet = { [ge.id] = si }; gi.statSetCalcs = { [ge.id] = si } end
	if minionSkill then gi.skillMinionSkill = minionSkill; gi.skillMinionSkillCalcs = minionSkill end
	B.calc()
	local m = build.calcsTab.mainEnv.player.mainSkill and build.calcsTab.mainEnv.player.mainSkill.minion
	if m then local o = m.output or {}; return (o.TotalDPS or 0) + (o.TotalDot or 0), o, m end
	local o = B.o()
	return math.max(o.TotalDPS or 0, 0) + (o.TotalDot or 0) + (o.BleedDPS or 0) + (o.PoisonDPS or 0) + (o.IgniteDPS or 0), o
end
local list, seen = {}, {}
for _, gem in pairs(data.gems) do
	local ge = gem.grantedEffect
	if ge and not ge.support and ge.id and ge.id:match("Player$") and not seen[ge.id] and gem.name and (gem.reqStr or 0) + (gem.reqDex or 0) + (gem.reqInt or 0) > 0 then seen[ge.id] = true; list[#list + 1] = gem end
end
table.sort(list, function(a, b) return a.name < b.name end)
local rows = {}
for _, gem in ipairs(list) do
	local ge = gem.grantedEffect
	local wtype
	if ge.weaponTypes then for _, p in ipairs(pref) do if ge.weaponTypes[p] and best[p] then wtype = p break end end end
	local lvReq = ge.levels and ge.levels[GL] and ge.levels[GL].levelRequirement or 0
	if lvReq <= LV and (wtype or not ge.weaponTypes) then
		local ok, err = pcall(function()
			setup(gem, wtype)
			local v0, o0, m0 = eval(gem, ge, nil, {})
			local bv, bs, bms, bo = -1, 1, nil, nil
			if m0 then
				for i = 1, math.max(#(m0.activeSkillList or {}), 1) do local v, o = eval(gem, ge, nil, {}, i); if v > bv then bv, bms, bo = v, i, o end end
			else
				for si = 1, math.max(#(ge.statSets or {}), 1) do local v, o = eval(gem, ge, si, {}); if v > bv then bv, bs, bo = v, si, o end end
			end
			rows[#rows + 1] = { gem = gem, ge = ge, wtype = wtype, v = bv, set = bs, ms = bms, minion = m0 and true, avg = bo.AverageDamage or 0, spd = bo.Speed or 0, tier = gem.Tier }
		end)
		if not ok then W("#ERR ", gem.name, " ", tostring(err):sub(1, 140), "\n") end
	end
end
local CUR = {}
for _, n in ipairs({ "Earthquake", "Boneshatter", "Rolling Slam", "Perfect Strike", "Leap Slam", "Explosive Spear", "Rake", "Lightning Spear", "Whirling Slash", "Twister", "Snipe", "Gas Arrow", "Poisonburst Arrow", "Lightning Arrow", "Lightning Rod", "Shockburst Rounds", "Rapid Shot", "Explosive Grenade", "Essence Drain", "Contagion", "Incinerate", "Arc", "Spark", "Fireball", "Ice Nova", "Frostbolt", "Living Bomb", "Chaos Bolt", "Bone Blast", "Tempest Flurry", "Ice Strike", "Killing Palm", "Falling Thunder", "Glacial Cascade", "Skeletal Warrior", "Skeletal Sniper", "Skeletal Arsonist", "Skeletal Brute", "Skeletal Storm Mage", "Skeletal Frost Mage", "Unearth", "Raging Spirits", "Wolf Pack", "Raise Zombie", "Armour Breaker", "Volcanic Fissure", "Molten Blast", "Oil Barrage", "Wing Blast", "Rampage", "Maul", "Pounce", "Furious Slam" }) do CUR[n] = true end
do local r2 = {}; for _, r in ipairs(rows) do if CUR[r.gem.name] then r2[#r2 + 1] = r end end; rows = r2 end
table.sort(rows, function(a, b) return a.v > b.v end)
W("rows ", #rows, "\n")
for i, r in ipairs(rows) do if i <= 70 then W(string.format("BARE\t%s\t%s\t%s\ttier %s\tdps %.0f\tavg %.0f\tspd %.2f\t%s\n", r.gem.name, r.wtype or (r.minion and "minion" or "spell"), tostring(r.ge.statSets and r.ge.statSets[r.set] and r.ge.statSets[r.set].label or ""), tostring(r.tier), r.v, r.avg, r.spd, r.minion and "MINION(per minion)" or "")) end end
local BAN = {}
for _, n in ipairs({ "Hit and Run", "Hourglass", "Window of Opportunity I", "Window of Opportunity II", "Brutality I", "Brutality II", "Bleed I", "Bleed II", "Poison I", "Poison II", "Armour Break I", "Armour Break II", "Fire Penetration I", "Cold Penetration", "Lightning Penetration", "Alignment I", "Alignment II", "Inexorable Critical I", "Admixture", "Blindside", "Excise", "Execrate", "Incision", "Commiserate" }) do BAN[n] = true end
local pool = {}
for _, gem in pairs(data.gems) do
	local ge = gem.grantedEffect
	if ge and ge.support and gem.name and not (gem.tagString or ""):match("Lineage") and (gem.Tier or 9) <= 3 and not BAN[gem.name] and not gem.name:match("Mastery") then pool[#pool + 1] = { name = gem.name, fam = gem.gemFamily or gem.name } end
end
W("support pool (tier<=3) ", #pool, "\n")
for i = 1, #rows do
	local r = rows[i]
	local ok, err = pcall(function()
		setup(r.gem, r.wtype)
		local base = eval(r.gem, r.ge, r.set, {}, r.ms)
		local singles = {}
		for _, c in ipairs(pool) do local ok2, v = pcall(eval, r.gem, r.ge, r.set, { c.name }, r.ms); if ok2 and v > base * 1.005 then singles[#singles + 1] = { name = c.name, fam = c.fam, v = v } end end
		table.sort(singles, function(x, y) return x.v > y.v end)
		local cand = {}; for k = 1, math.min(#singles, 14) do cand[k] = singles[k] end
		local chosen, fams, cur = {}, {}, base
		for round = 1, 3 do
			local bv, bc
			for _, c in ipairs(cand) do if not fams[c.fam] then local sx = { unpack(chosen) }; sx[#sx + 1] = c.name; local ok2, v = pcall(eval, r.gem, r.ge, r.set, sx, r.ms); if ok2 and (not bv or v > bv) then bv, bc = v, c end end end
			if not bc or bv <= cur * 1.003 then break end
			chosen[#chosen + 1] = bc.name; fams[bc.fam] = true; cur = bv
		end
		eval(r.gem, r.ge, r.set, chosen, r.ms)
		local xml = build:SaveDB("code"); local f = io.open(xmlDir .. "/" .. (r.gem.name:gsub("[^%w]", "_")) .. ".xml", "wb"); f:write(xml or ""); f:close()
		W(string.format("SUP3\t%s\t%s\t%s\tbare %.0f\twith3 %.0f\t%s\n", r.gem.name, r.wtype or (r.minion and "minion" or "spell"), tostring(r.ge.statSets and r.ge.statSets[r.set] and r.ge.statSets[r.set].label or ""), base, cur, table.concat(chosen, ", ")))
	end)
	if not ok then W("#ERR2 ", r.gem.name, " ", tostring(err):sub(1, 140), "\n") end
end
for t, b in pairs(best) do W("#BASE\t", t, "\t", b.name, "\t", b.lv, "\n") end
W("DONE\n"); out:close()
