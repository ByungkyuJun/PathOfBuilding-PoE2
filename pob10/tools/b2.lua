local dir, outPath = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local out = io.open(outPath, "w")
local function W(...) out:write(...); out:flush() end
local function skillByName(name)
	for id, s in pairs(data.skills) do if s.name == name and id:match("Player$") then return s, id end end
end
local function parseCheck(text)
	for line in text:gmatch("[^\n]+") do
		local list, extra = modLib.parseMod(line)
		if not list or extra then W("  !UNPARSED: ", line, " extra=", tostring(extra), "\n") end
	end
end
do
	skillByName("Shockburst Rounds").levels[20].baseMultiplier = 1.90
	local sn = skillByName("Snipe"); sn.statSets[3].levels[20].baseMultiplier = 23.37
	local ga = skillByName("Gas Arrow"); ga.statSets[2].levels[20].baseMultiplier = 7.79
	local sb = skillByName("Stormblast Bolts"); sb.statSets[2].levels[20].baseMultiplier = 6.32
	local ab = skillByName("Armour Breaker")
	for _, t in ipairs({ "Two Hand Sword", "One Hand Sword", "Dagger", "Claw", "Spear" }) do ab.weaponTypes[t] = true end
	W("ArmourBreaker bm ", tostring(ab.levels[20].baseMultiplier), " sets ", #ab.statSets, " set1bm ", tostring(ab.statSets[1].levels and ab.statSets[1].levels[20] and ab.statSets[1].levels[20].baseMultiplier), "\n")
	ab.levels[20].baseMultiplier = 1.0
end
local TREE = "200% increased Damage\n20% increased Skill Speed\n+30% to Critical Damage Bonus"
local RING = "Rarity: Rare\nPower Loop\nPrismatic Ring\nAdds 13 to 22 Physical Damage to Attacks\n+30 to Strength\n+30 to Dexterity"
local GLOVE = "Rarity: Rare\nGrip\nStocky Mitts\nAdds 12 to 20 Physical Damage to Attacks\n+30 to Strength"
local function weapon(base) return "Rarity: Rare\nRef Weapon\n" .. base .. "\nQuality: 20\n150% increased Physical Damage\nAdds 40 to 70 Physical Damage\n15% increased Attack Speed\n" end
parseCheck(TREE); parseCheck("Adds 13 to 22 Physical Damage to Attacks\n+400 to Strength")
local function run(tag, def)
	local ok, err = pcall(function()
		B.new(90)
		for _, it in ipairs(def.items or {}) do B.item(it) end
		B.item(RING); B.item(RING)
		if not def.noGlove then B.item(GLOVE) end
		local c = TREE .. (def.custom and ("\n" .. def.custom) or "")
		if def.custom then parseCheck(def.custom) end
		B.custom(c)
		for k, v in pairs(def.cfg or {}) do B.cfg(k, v) end
		B.skills(def.skills); B.calc()
		local g = build.skillsTab.socketGroupList[build.mainSocketGroup]
		local ge = g.gemList[1].gemData.grantedEffect
		local sups = {}
		for i = 2, #g.gemList do sups[#sups + 1] = (g.gemList[i].gemData and g.gemList[i].gemData.name or ("?" .. tostring(g.gemList[i].nameSpec))) end
		for si = 1, math.max(#(ge.statSets or {}), 1) do
			if not def.sets or def.sets[si] then
				B.statSet(si); B.calc()
				W(B.line(tag .. " [" .. tostring(ge.statSets[si] and ge.statSets[si].label or si) .. "]"), "\n")
			end
		end
		if def.verbose then
			local w = build.calcsTab.mainEnv.player.weaponData1
			W("  weapon1 type=", tostring(w.type), " phys ", tostring(w.PhysicalMin), "-", tostring(w.PhysicalMax), " aps ", tostring(w.AttackRate), " | supports: ", table.concat(sups, ", "), "\n")
		end
	end)
	if not ok then W("#ERR ", tag, " ", tostring(err):sub(1, 300), "\n") end
end

local FB = B.uniqueRaw("Facebreaker")
local SLAM = "\nHeavy Swing 1/0  1\nBrutality III 1/0  1\nFist of War III 1/0  1\nAftershock II 1/0  1\nConcentrated Area 1/0  1"
W("== A Facebreaker grid (Earthquake aftershock / HotG / Boneshatter shockwave), supports: Heavy Swing, Brutality III, Fist of War III, Aftershock II, Concentrated Area\n")
for _, sk in ipairs({ "Earthquake", "Hammer of the Gods", "Boneshatter", "Perfect Strike", "Sunder" }) do
	for _, faces in ipairs({ 20, 40, 60 }) do
		for _, str in ipairs({ 400, 700, 1000 }) do
			if (faces == 40) or (str == 700) then
				run("FB f" .. faces .. " +str" .. str .. " " .. sk, { items = { FB }, noGlove = true, custom = "+" .. str .. " to Strength", cfg = { configBossFaceBroken = faces }, skills = sk .. " 20/0  1" .. SLAM, verbose = (sk == "Earthquake" and faces == 40 and str == 700) })
			end
		end
	end
	run("1HM rare +str700 " .. sk, { items = { weapon("Fortified Hammer") }, custom = "+700 to Strength", skills = sk .. " 20/0  1" .. SLAM })
	run("2HM rare +str400 " .. sk, { items = { weapon("Ruination Maul") }, custom = "+400 to Strength", skills = sk .. " 20/0  1" .. SLAM, verbose = (sk == "Earthquake") })
end
W("== E Boneshatter Nebuloch\n")
local NEB = "Rarity: Unique\nNebuloch\nBrigand Mace\nQuality: 20\nAdds 44 to 74 Physical Damage\n+25% to Critical Damage Bonus\nAdds 30 to 50 Chaos damage\n58% increased Critical Hit Chance\n"
run("Nebuloch noCharge Boneshatter", { items = { NEB }, custom = "+400 to Strength", skills = "Boneshatter 20/0  1" .. SLAM, verbose = true })
run("Nebuloch +150%chaos Boneshatter", { items = { NEB }, custom = "+400 to Strength\nGain 150% of Damage as Extra Chaos Damage", skills = "Boneshatter 20/0  1" .. SLAM })
W("== B Galvanic Rounds (PoB name Shockburst Rounds, lv20 mult set to 190%)\n")
local XS = "\nLightning Penetration 1/0  1\nInnervate 1/0  1\nRapid Attacks III 1/0  1\nElemental Armament III 1/0  1\nDouble Barrel III 1/0  1"
run("GalvRounds bare", { items = { weapon("Siege Crossbow") }, custom = "+100 to Dexterity", skills = "Shockburst Rounds 20/0  1", cfg = { conditionEnemyShocked = true }, verbose = true })
run("GalvRounds 5sup", { items = { weapon("Siege Crossbow") }, custom = "+100 to Dexterity", skills = "Shockburst Rounds 20/0  1" .. XS, cfg = { conditionEnemyShocked = true }, verbose = true })
run("Stormblast 5sup", { items = { weapon("Siege Crossbow") }, custom = "+100 to Dexterity", skills = "Stormblast Bolts 20/0  1" .. XS, cfg = { conditionEnemyShocked = true } })
W("== C Gas Arrow (cloud 779%, explosion 876%)\n")
local GS = "\nConcentrated Area 1/0  1\nElemental Armament III 1/0  1\nFire Penetration II 1/0  1\nImmolate 1/0  1\nRapid Attacks III 1/0  1"
run("GasArrow bare", { items = { weapon("Fanatic Bow") }, custom = "+100 to Dexterity", skills = "Gas Arrow 20/0  1", verbose = true })
run("GasArrow 5sup", { items = { weapon("Fanatic Bow") }, custom = "+100 to Dexterity", skills = "Gas Arrow 20/0  1" .. GS, cfg = { conditionEnemyIgnited = true }, verbose = true })
W("== I Snipe (Icy Blast 2337%)\n")
local SS = "\nConcentrated Area 1/0  1\nElemental Armament III 1/0  1\nCold Penetration 1/0  1\nHeft 1/0  1\nSupercritical 1/0  1"
W("enemy res default: cold ", tostring(build.configTab.input.enemyColdResist), " placeholder ", tostring(build.configTab.placeholder and build.configTab.placeholder.enemyColdResist), "\n")
run("Snipe bare", { items = { weapon("Fanatic Bow") }, custom = "+100 to Dexterity", skills = "Snipe 20/0  1", cfg = { conditionEnemyFrozen = true }, verbose = true })
run("Snipe 5sup", { items = { weapon("Fanatic Bow") }, custom = "+100 to Dexterity", skills = "Snipe 20/0  1" .. SS, cfg = { conditionEnemyFrozen = true }, verbose = true })
run("Snipe 5sup res-50 (Pandemonius on +50 res boss)", { items = { weapon("Fanatic Bow") }, custom = "+100 to Dexterity", skills = "Snipe 20/0  1" .. SS:gsub("Cold Penetration", "Rapid Attacks III"), cfg = { conditionEnemyFrozen = true, enemyColdResist = -50 } })
run("Snipe 5sup res+50 noPen", { items = { weapon("Fanatic Bow") }, custom = "+100 to Dexterity", skills = "Snipe 20/0  1" .. SS:gsub("Cold Penetration", "Rapid Attacks III"), cfg = { conditionEnemyFrozen = true, enemyColdResist = 50 } })
W("== D Tempest Flurry ignite, The Sentry 1.0\n")
local SEN = "Rarity: Unique\nThe Sentry\nGothic Quarterstaff\nQuality: 20\nNo Physical Damage\nAdds 28 to 45 Fire Damage\n+40 to Accuracy Rating\n+20% to Fire Resistance\n100% increased Flammability Magnitude\n"
local IS = "\nIgnite III 1/0  1\nSwift Affliction III 1/0  1\nElemental Armament III 1/0  1\nRapid Attacks III 1/0  1\nSearing Flame II 1/0  1"
run("TF Sentry no-faster", { items = { SEN }, custom = "+100 to Dexterity", skills = "Tempest Flurry 20/0  1" .. IS, cfg = { conditionEnemyIgnited = true }, verbose = true })
run("TF Sentry 200% faster", { items = { SEN }, custom = "+100 to Dexterity\nIgnites you inflict deal Damage 200% faster", skills = "Tempest Flurry 20/0  1" .. IS, cfg = { conditionEnemyIgnited = true } })
run("TF rare staff", { items = { weapon("Aegis Quarterstaff") }, custom = "+100 to Dexterity", skills = "Tempest Flurry 20/0  1" .. IS, cfg = { conditionEnemyIgnited = true }, verbose = true })
W("== K proxy: 100% weapon attack (Armour Breaker set to 100%) per weapon type\n")
local MS = "\nHeavy Swing 1/0  1\nBrutality III 1/0  1\nClose Combat II 1/0  1\nRapid Attacks III 1/0  1\nConcentrated Area 1/0  1"
for _, b in ipairs({ "Ultra Greatsword", "Dark Blade", "Cinquedea", "Ruination Maul", "Fortified Hammer", "Grand Spear" }) do
	run("proxy100 bare " .. b, { items = { weapon(b) }, custom = "+100 to Strength\n+100 to Dexterity", skills = "Armour Breaker 20/0  1", verbose = true })
	run("proxy100 5sup " .. b, { items = { weapon(b) }, custom = "+100 to Strength\n+100 to Dexterity", skills = "Armour Breaker 20/0  1" .. MS, verbose = true })
end
out:close()
