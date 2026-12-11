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
-- ---- in-memory 1.0 patches for tables not yet in the branch (official lv20 values) ----
do
	local s = skillByName("Shockburst Rounds"); W("SR lv20 old mult ", tostring(s.levels[20].baseMultiplier), "\n"); s.levels[20].baseMultiplier = 1.90
	local sn = skillByName("Snipe"); W("Snipe statSets: "); for i, ss in ipairs(sn.statSets) do W(i, "=", ss.label or "?", " ") end; W(" lv20 mult ", tostring(sn.levels[20].baseMultiplier), "\n")
	local sb = skillByName("Stormblast Bolts"); W("Stormblast sets: "); for i, ss in ipairs(sb.statSets) do W(i, "=", ss.label or "?", " ", tostring(ss.levels and ss.levels[20] and ss.levels[20].baseMultiplier), " ") end; W(" lv20 mult ", tostring(sb.levels[20].baseMultiplier), "\n")
	for _, n in ipairs({ "Snipe", "Gas Arrow", "Boneshatter", "Tempest Flurry", "Shockburst Rounds" }) do
		local k = skillByName(n); W(n, " sets: ")
		for i, ss in ipairs(k.statSets) do W(i, "=", ss.label or "?", " bm=", tostring(ss.levels and ss.levels[20] and ss.levels[20].baseMultiplier), " | ") end
		W(" skill bm=", tostring(k.levels[20].baseMultiplier), "\n")
	end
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
-- A. Facebreaker: every one-hand-mace attack, bare (no supports)
local maceSkills = { "Mace Strike", "Boneshatter", "Earthquake", "Earthshatter", "Hammer of the Gods", "Leap Slam", "Molten Blast", "Perfect Strike", "Rolling Slam", "Stampede", "Sunder", "Supercharged Slam", "Volcanic Fissure", "Armour Breaker", "Forge Hammer" }
for _, faces in ipairs({ 0, 20, 40 }) do
	run("FB faces" .. faces .. " str450 MaceStrike", { items = { FB }, noGlove = true, custom = "+400 to Strength", cfg = { configBossFaceBroken = faces }, skills = "Mace Strike 20/0  1", verbose = true })
end
for _, sk in ipairs(maceSkills) do
	run("FB f20 " .. sk, { items = { FB }, noGlove = true, custom = "+400 to Strength", cfg = { configBossFaceBroken = 20 }, skills = sk .. " 20/0  1" })
	run("1HM rare " .. sk, { items = { weapon("Fortified Hammer") }, custom = "+400 to Strength", skills = sk .. " 20/0  1" })
	run("2HM rare " .. sk, { items = { weapon("Ruination Maul") }, custom = "+400 to Strength", skills = sk .. " 20/0  1" })
end
out:close()
