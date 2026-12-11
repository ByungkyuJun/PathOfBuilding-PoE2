-- audit.lua <toolsdir> <generated.xml> <human.xml> [socketRule] [itemLevel]
-- (A) rule checks on every generated item: affix exists for the base, spawn weight > 0, mod level <= item level,
--     no duplicate group, <= 3 prefixes / 3 suffixes, sockets <= base.socketLimit and <= socket rule, runes valid,
--     unique variant not "Pre x.y", unique mod ranges at the top (range 1)
-- (B) top-10 DPS contributions in the generated build (leave one affix / rune / whole unique out)
-- (C) slot attribution: human build with ONE slot replaced by the generated item -> DPS / EHP ratio
local dir, genPath, humPath = arg[1], arg[2], arg[3]
local ruleS, ilvl = arg[4] or "natural", tonumber(arg[5] or 82)
local AONLY = arg[6] == "A" -- rule checks only
local B = dofile(dir .. "/blib.lua"); B.init()
local here = debug.getinfo(1, "S").source:sub(2):match("^(.*)[/\\]") or "."
local G = dofile(here .. "/gear.lua")
main.defaultItemAffixQuality = 1
local function load(p) local f = io.open(p, "rb"); local x = f:read("*a"); f:close(); loadBuildFromXML(x, "a"); B.calc() end
local function useFullOf() return (build.calcsTab.mainOutput.FullDPS or 0) > 0 end
local function M(o, full) if full and o.FullDPS ~= nil then return o.FullDPS end return math.max(o.CombinedDPS or 0, o.Minion and o.Minion.CombinedDPS or 0) end
local NL = "\n"

load(genPath)
local full = useFullOf()
local calc = build.calcsTab:GetMiscCalculator()
local base0 = calc({}, full)
local M0 = M(base0, full)
print(string.format("GEN M %.0f EHP %.0f", M0, base0.TotalEHP or 0))
local genItems = {}
local viol = 0
local function V(...) viol = viol + 1; print("VIOLATION", ...) end
local contrib = {}
local slotNames = {}
for name, slot in pairs(build.itemsTab.slots) do slotNames[#slotNames + 1] = name end
table.sort(slotNames)
for _, name in ipairs(slotNames) do
	local slot = build.itemsTab.slots[name]
	local it = build.itemsTab.items[slot.selItemId or 0]
	if it and (not slot.nodeId or build.spec.allocNodes[slot.nodeId]) and not name:match("^Flask") and not name:match("^Charm") then
		genItems[name] = it
		local isJewel = name:match("^Jewel ")
		-- sockets
		local lim = it.base.socketLimit or 0
		local nat = G.socketCount(it.base, ruleS)
		if (it.itemSocketCount or 0) > math.max(lim, it.rarity == "UNIQUE" and it.itemSocketCount or 0) then V(name, "sockets", it.itemSocketCount, "> limit", lim) end
		if it.rarity ~= "UNIQUE" and (it.itemSocketCount or 0) > nat then V(name, "sockets", it.itemSocketCount, "> rule", ruleS, nat) end
		for i = 1, it.itemSocketCount or 0 do
			local r = it.runes[i]
			if r and r ~= "None" and not data.itemMods.Runes[r] then V(name, "unknown rune", r) end
		end
		if it.rarity == "RARE" and it.crafted then
			local groups, np, ns = {}, 0, 0
			for _, list in ipairs({ it.prefixes, it.suffixes }) do
				for _, a in ipairs(list) do
					if a.modId and a.modId ~= "None" then
						local mod = it.affixes[a.modId]
						if not mod then V(name, "affix not in pool", a.modId)
						else
							if it:GetModSpawnWeight(mod) <= 0 then V(name, "spawn weight 0 on base", it.baseName, a.modId) end
							if (mod.level or 1) > ilvl then V(name, "mod level", mod.level, ">", ilvl, a.modId) end
							if groups[mod.group] then V(name, "duplicate group", mod.group, a.modId, groups[mod.group]) end
							groups[mod.group] = a.modId
							if mod.type == "Prefix" then np = np + 1 else ns = ns + 1 end
							if (a.range or 1) < 0.999 then V(name, "range not max", a.modId, a.range) end
						end
					end
				end
			end
			-- mutually exclusive mods: a mod's own tags (e.g. no_cold_spell_mods) zero the weight of others
			local ids = {}
			for _, list in ipairs({ it.prefixes, it.suffixes }) do for _, a in ipairs(list) do if a.modId and a.modId ~= "None" and it.affixes[a.modId] then ids[#ids + 1] = a.modId end end end
			for _, id in ipairs(ids) do
				local others = {}
				for _, id2 in ipairs(ids) do if id2 ~= id then for _, tg in ipairs(it.affixes[id2].tags or {}) do others[tg] = id2 end end end
				if next(others) and it:GetModSpawnWeight(it.affixes[id], others) <= 0 then V(name, "excluded by other mod tags", id) end
			end
			local lp, ls = isJewel and 2 or 3, isJewel and 2 or 3
			if np > lp or ns > ls then V(name, "affix count", np, ns) end
		elseif it.rarity == "UNIQUE" then
			if it.variantList and it.variant and tostring(it.variantList[it.variant]):match("^Pre ") then V(name, "old variant", it.variantList[it.variant]) end
			for _, ml in ipairs(it.explicitModLines) do
				if it:CheckModLineVariant(ml) and ml.range and ml.range < 0.999 and ml.line:match("%(%-?[%d%.]+%-") then V(name, "unique range not max", ml.line, ml.range) end
			end
		end
		-- (B) leave-one-out
		if AONLY then goto nextItem end
		local function evalWithout(mut, label)
			local raw = it:BuildRaw()
			local it2 = new("Item"):Item(raw)
			if mut(it2) == false then return end
			local ok, o = pcall(calc, { repSlotName = name, repItem = it2 }, full)
			if ok and o then contrib[#contrib + 1] = { name = name, label = label, ratio = M0 / math.max(M(o, full), 1) } end
		end
		if it.rarity == "RARE" and it.crafted then
			for _, kind in ipairs({ "prefixes", "suffixes" }) do
				for i, a in ipairs(it[kind]) do
					if a.modId ~= "None" then
						local mod = it.affixes[a.modId]
						evalWithout(function(it2) it2[kind][i] = { modId = "None" }; it2:Craft() end, (mod and table.concat(mod, " / ") or a.modId) .. " [" .. a.modId .. "]")
					end
				end
			end
		end
		for i = 1, it.itemSocketCount or 0 do
			local r = it.runes[i]
			if r and r ~= "None" then evalWithout(function(it2) it2.runes[i] = "None"; it2:BuildAndParseRaw() end, "rune " .. r) end
		end
		if it.rarity == "UNIQUE" then
			local ok, o = pcall(calc, { repSlotName = name, repItem = nil }, full)
			if ok and o then contrib[#contrib + 1] = { name = name, label = "WHOLE unique " .. tostring(it.title) .. (it.variantList and it.variant and (" {" .. tostring(it.variantList[it.variant]) .. "}") or ""), ratio = M0 / math.max(M(o, full), 1) } end
		end
		::nextItem::
	end
end
table.sort(contrib, function(a, b) if a.ratio ~= b.ratio then return a.ratio > b.ratio end return a.name .. a.label < b.name .. b.label end)
print("TOP10 DPS contributions (DPS with / DPS without):")
for i = 1, math.min(12, #contrib) do print(string.format("  x%.3f  %-14s %s", contrib[i].ratio, contrib[i].name, contrib[i].label)) end
print("VIOLATIONS", viol)
if AONLY then os.exit(0) end

-- (C) slot attribution in the human build
local raws = {}
for name, it in pairs(genItems) do raws[name] = it:BuildRaw() end
load(humPath)
local hfull = useFullOf()
local hcalc = build.calcsTab:GetMiscCalculator()
local h0 = hcalc({}, hfull)
print(string.format("HUMAN M %.0f EHP %.0f", M(h0, hfull), h0.TotalEHP or 0))
local rows, prod = {}, 1
for _, name in ipairs(slotNames) do
	if raws[name] and build.itemsTab.slots[name] then
		local it2 = new("Item"):Item(raws[name])
		local ok, o = pcall(hcalc, { repSlotName = name, repItem = it2 }, hfull)
		if ok and o then
			local hi = build.itemsTab.items[build.itemsTab.slots[name].selItemId or 0]
			rows[#rows + 1] = string.format("  %-14s DPS x%.3f  EHP x%.3f  res %d/%d/%d  human=%s", name, M(o, hfull) / math.max(M(h0, hfull), 1), (o.TotalEHP or 0) / math.max(h0.TotalEHP or 1, 1), o.FireResist or 0, o.ColdResist or 0, o.LightningResist or 0, hi and ((hi.title or hi.name) .. " [" .. tostring(hi.baseName) .. "] " .. hi.rarity) or "(empty)")
			prod = prod * M(o, hfull) / math.max(M(h0, hfull), 1)
		end
	end
end
print("SLOT attribution (human build, one slot replaced by generated item):")
for _, r in ipairs(rows) do print(r) end
print(string.format("  product of single-slot ratios x%.2f", prod))
