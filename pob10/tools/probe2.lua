local dir, outPath = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local out = io.open(outPath, "w")
local function W(...) out:write(...); out:flush() end
local cands = { "Gain 150% of Damage as Extra Chaos Damage", "Attacks Gain 150% of Damage as Extra Chaos Damage", "Gain 150% of Physical Damage as Extra Chaos Damage", "Gain 150% of Damage as Extra Chaos Damage with Attacks",
 "Ignites you inflict deal Damage 200% faster", "Ignites you inflict deal Damage 20% faster", "200% faster Ignite", "All Damage from Hits Contributes to Flammability and Ignite Magnitudes", "All Damage from Hits Contributes to Ignite Chance and Magnitude",
 "Lightning Damage from Hits also Contributes to Flammability and Ignite Magnitudes", "Cold Damage from Hits also Contributes to Flammability and Ignite Magnitudes", "Your Cold Damage also contributes to Flammability and Ignite magnitudes",
 "Minions deal 150% increased Damage", "+2 to Level of all Minion Skills", "Damage Penetrates 30% Elemental Resistances", "100% increased Flammability Magnitude", "50% more Elemental Damage", "Minions deal 50% more Damage", "30% increased Minion Attack and Cast Speed", "Minions have 20% increased Attack and Cast Speed", "100% chance to Ignite", "50% increased Ignite Magnitude", "100% increased Chance to Ignite", "Enemies you Withered take 50% increased Damage over Time" }
for _, c in ipairs(cands) do
	local list, extra = modLib.parseMod(c)
	local names = {}
	for _, m in ipairs(list or {}) do names[#names + 1] = m.name .. ":" .. m.type .. ":" .. tostring(m.value) end
	W(c, " => ", list and table.concat(names, ",") or "NIL", " extra=", tostring(extra), "\n")
end
local function dumpGem(n)
	for id, gem in pairs(data.gems) do if gem.name == n then
		W("GEM ", n, " id=", id, " : ")
		for k, v in pairs(gem) do if type(v) ~= "table" then W(k, "=", tostring(v), " ") end end
		W(" tags: "); for k in pairs(gem.tags or {}) do W(k, " ") end
		W(" ge: "); for k, v in pairs(gem.grantedEffect) do if type(v) ~= "table" then W(k, "=", tostring(v):sub(1, 40), " ") end end
		W("\n")
	end end
end
dumpGem("Kaom's Madness"); dumpGem("Heavy Swing"); dumpGem("Brutality III")
for id, gem in pairs(data.gems) do local n = gem.name or "" if n:match("Spectre") or n:match("Tame") or n:match("Companion") or n:match("Skeletal Brute") or n:match("Infernal Hound") then W("G ", n, " | ", id, " | ", tostring(gem.grantedEffect and gem.grantedEffect.id), "\n") end end
local nb, ns = 0, 0
for id in pairs(data.spectres) do
	local m = data.minions[id]
	ns = ns + 1
	if m.extraFlags and (m.extraFlags.recommendedBeast or m.extraFlags.recommendedSpectre) then W("REC ", id, " | ", m.name, " | ", tostring(m.monsterCategory), " | beast=", tostring(m.extraFlags.recommendedBeast), " spectre=", tostring(m.extraFlags.recommendedSpectre), " spirit=", tostring(m.spawnLocation and "" or ""), tostring(m.companionReservation), " ", tostring(m.spectreReservation), "\n") end
	local n = m.name or ""
	if n:match("Silverfist") or n:match("Quadrilla") or n:match("Vermin") or n:match("Siro") then W("NAMED ", id, " | ", n, " | ", tostring(m.monsterCategory), " comp=", tostring(m.companionReservation), " spec=", tostring(m.spectreReservation), "\n") end
end
W("spectres total ", ns, "\n")
out:close()
