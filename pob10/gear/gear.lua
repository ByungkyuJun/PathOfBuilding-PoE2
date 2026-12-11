-- gear.lua — per-build gear generator for headless PoB (PoE2).
-- Every item is generated for THIS build by PoB calculation; there is no fixed item template.
--   rare items  : base chosen per slot by calculation, prefixes/suffixes picked from the mods that can spawn
--                 on that base (data.itemMods / item.affixes + GetModSpawnWeight), every value at the top of its range
--   runes/cores : data.itemMods.Runes, valid for the item's augment types, socket count from a rule (see SOCKET RULE)
--   quality     : max (tier.quality) on weapons/armour, gems quality tier.gemQuality, gem level optional
--   uniques     : all data.uniques valid for the slot, top roll (range 1), every non-"Pre x.y" variant;
--                 the best few are re-compared after re-optimising the other slots
--   jewels      : rare jewels in allocated tree sockets (data.itemMods.Jewel), unique jewels in the unique pass
-- Gain of every candidate is measured with build.calcsTab:GetMiscCalculator() { repSlotName, repItem }.
-- Constraints (elemental res target, attribute requirements, spirit >= 0, min EHP) are scored first,
-- leftover capacity goes to DPS.
-- Nothing here names a specific item, base or mod: all lists come from PoB data at run time.
local G = {}
local NL = "\n"
local m_max, m_min, m_log, m_floor = math.max, math.min, math.log, math.floor

-- ---------------------------------------------------------------------------------------------
-- tiers. Every rule is a field so callers can override it (opts.<field>).
G.TIERS = {
	final = {
		itemLevel = 82,           -- max item level: every mod tier whose level <= 82 can roll
		charLevel = nil,          -- nil = build's level; bases/uniques/runes with higher requirement are skipped
		maxPrefix = 3, maxSuffix = 3,
		quality = 20,             -- weapons/armour quality
		socketRule = "natural",   -- see SOCKET RULE below
		runeMaxLevel = nil,       -- nil = no limit
		uniques = true, uniqueMaxReqLevel = nil, uniqueExcludeSourced = false, uniqueExcludeLeague = false,
		gemQuality = 20, gemLevel = nil,
		jewels = true, jewelMaxPrefix = 2, jewelMaxSuffix = 2,
		why = "endgame: ilvl 82 tops every mod tier, 3+3 affixes, max quality, all uniques",
	},
	starter = {
		itemLevel = 68,           -- area level when a character is level 65-70 (early maps) -> drop ilvl ~68
		charLevel = 68,           -- requirements must be met at character level 68
		maxPrefix = 2, maxSuffix = 2, -- a found/cheap rare carries ~4 useful mods; the rest are junk
		quality = 20,             -- quality currency is common
		socketRule = "natural",
		runeMaxLevel = 68,        -- rune/soul core level requirement <= 68
		uniques = true, uniqueMaxReqLevel = 68,
		uniqueExcludeSourced = true, -- uniques with a "Source:" line drop only from specific bosses/content
		uniqueExcludeLeague = true,  -- league-specific uniques are not reliably found while levelling
		gemQuality = 20, gemLevel = nil,
		jewels = true, jewelMaxPrefix = 1, jewelMaxSuffix = 1,
		why = "char level 65-70: ilvl 68, 2+2 useful affixes, req <= 68, no boss-only/league uniques",
	},
}
-- SOCKET RULE (augment sockets per item)
--   base.socketLimit (Export/Bases/*.txt) includes the extra socket that corruption can add (0.3 patch,
--   commit 7d0e29f43 "Add additional rune limit for all bases": body 3->4, others +1).
--   Measured on 154 real 0.5 builds (gear/probe_sockets.lua, uncorrupted rares): body armour/2H mode 2,
--   helmet/gloves/boots/1H/shield/focus mode 1 -> natural (Artificer's) maximum = 2 for body/2H, 1 otherwise.
--   "natural"  : 2 for body armour & two-handed, 1 for other socketable bases
--   "corrupt"  : natural + 1 (capped by base.socketLimit)
--   "limit"    : base.socketLimit
--   number     : that many (capped by base.socketLimit)
-- true when at least one line of the mod parses completely (same test as tools/modparse_check.lua)
function G.lineParses(line)
	local l = line:gsub("%((%-?[%d%.]+)%-(%-?[%d%.]+)%)", "%2")
	local list, extra = modLib.parseMod(l)
	return list ~= nil and not extra
end
function G.modParses(mod)
	for _, line in ipairs(mod) do
		if type(line) == "string" and G.lineParses(line) then return true end
	end
	return false
end

function G.socketCount(base, rule)
	local lim = base and base.socketLimit or 0
	if lim <= 0 then return 0 end
	local nat = (base.type == "Body Armour" or (base.tags and base.tags.twohand)) and 2 or 1
	if rule == "limit" then return lim end
	if rule == "corrupt" then return m_min(nat + 1, lim) end
	if type(rule) == "number" then return m_min(rule, lim) end
	return m_min(nat, lim)
end

-- ---------------------------------------------------------------------------------------------
local Ctx = {}
Ctx.__index = Ctx

local function fmt(...) return string.format(...) end

function Ctx:log(...)
	local s = table.concat({ ... })
	if self.logf then self.logf:write(s, NL); self.logf:flush() end
	if self.echo then io.write(s, NL) end
end

function Ctx:now() return os.clock() - self.t0 end
-- budget check: evaluation count (deterministic); a wall-clock timeBudget is applied only when passed explicitly
function Ctx:over(frac)
	if self.opt.evalBudget and self.nEval > self.opt.evalBudget * frac then return true end
	if self.opt.timeBudget and self:now() > self.opt.timeBudget * frac then return true end
	return false
end

-- recalc the real build and refresh the misc calculator
function Ctx:recalc()
	build.buildFlag = true
	runCallback("OnFrame")
	self.calcFunc = build.calcsTab:GetMiscCalculator()
	-- the baseline comes from the same calculator as the candidates (CALCULATOR mode), not mainOutput
	local ok, o = pcall(self.calcFunc, {}, self.useFull)
	self.mainOut = build.calcsTab.mainOutput
	self.out = ok and o or self.mainOut
	self.cur = self:score(self.out)
	self.curDps = self:scoreDps(self.out)
	if self.debugBase then
		self:log(fmt("DBG baseline calc %.4f M %.0f ehp %.0f | mainOutput %.4f M %.0f ehp %.0f",
			self.cur, self:metric(self.out), self.out.TotalEHP or 0, self:score(self.mainOut), self:metric(self.mainOut), self.mainOut.TotalEHP or 0))
	end
end

function Ctx:metric(o)
	if not o then return 0 end
	-- Calcs.lua decides once per calculator whether Full DPS is computed (usedFullDPS = any Full DPS skill
	-- active when the calculator is built). With the weapon stripped an attack skill is disabled, so that
	-- calculator returns no FullDPS (nil) even for weapon overrides: fall back to the main skill then.
	-- All candidates of one comparison share a calculator, so they are measured on the same scale.
	if self.useFull and o.FullDPS ~= nil then return o.FullDPS end
	if self.useFull and not self.fullFallbackLogged then
		self.fullFallbackLogged = true
		self:log("METRIC note: calculator has no Full DPS skill (e.g. attack skill with no weapon): main skill DPS used until one is active")
	end
	local mo = o.Minion
	return m_max(o.CombinedDPS or 0, mo and mo.CombinedDPS or 0)
end

function Ctx:penalty(o)
	local opt = self.opt
	local p = 0
	local rt = opt.resTarget or 75
	for _, e in ipairs({ "Fire", "Cold", "Lightning" }) do
		local r = o[e .. "Resist"] or 0
		p = p + m_max(0, rt - r) / 100
		-- a max resistance below the target cannot be fixed by more resistance: weigh it heavily
		-- (max = Resist + MissingResist, CalcDefence)
		local maxR = r + (o["Missing" .. e .. "Resist"] or 0)
		p = p + self.opt.maxResWeight * m_max(0, rt - maxR) / 100
	end
	if opt.chaosResTarget then p = p + m_max(0, opt.chaosResTarget - (o.ChaosResist or 0)) / 100 end
	for _, a in ipairs({ "Str", "Dex", "Int" }) do
		p = p + m_max(0, (o["Req" .. a] or 0) - (o[a] or 0)) / 100
	end
	local sf = opt.spiritFloor or 0
	if (o.SpiritUnreserved or 0) < sf then p = p + (sf - (o.SpiritUnreserved or 0)) / 100 end
	if opt.minEHP and opt.minEHP > 0 then p = p + m_max(0, opt.minEHP - (o.TotalEHP or 0)) / opt.minEHP end
	if opt.minLife and opt.minLife > 0 then p = p + m_max(0, opt.minLife - (o.Life or 0)) / opt.minLife end
	return p
end

-- score: constraint penalty dominates, then log DPS, small log EHP tie-break
function Ctx:score(o)
	if not o then return -1e9 end
	local M = self:metric(o)
	local pen = self.dpsOnly and 0 or self.opt.penaltyWeight * self:penalty(o)
	return m_log(M + 1) + self.opt.ehpWeight * m_log((o.TotalEHP or 0) + 1) - pen
end

-- score without constraint penalty (DPS + EHP tie-break)
function Ctx:scoreDps(o)
	return m_log(self:metric(o) + 1) + self.opt.ehpWeight * m_log((o.TotalEHP or 0) + 1)
end

function Ctx:desc(o)
	o = o or self.out
	return fmt("M %.0f | life %d es %d ehp %.0f | res %d/%d/%d/%d | str %d/%d dex %d/%d int %d/%d | spirit %d | pen %.3f",
		self:metric(o), o.Life or 0, o.EnergyShield or 0, o.TotalEHP or 0,
		o.FireResist or 0, o.ColdResist or 0, o.LightningResist or 0, o.ChaosResist or 0,
		o.Str or 0, o.ReqStr or 0, o.Dex or 0, o.ReqDex or 0, o.Int or 0, o.ReqInt or 0, o.SpiritUnreserved or 0, self:penalty(o))
end

-- ---------------------------------------------------------------------------------------------
-- item construction
-- spec = { kind = "rare"|"unique", base = <base>, pre = { modId.. }, suf = { modId.. }, runes = { name.. },
--          nSock = n, quality = q, uraw = raw, variant = v, uname = title }
local function copySpec(s)
	local t = {}
	for k, v in pairs(s) do t[k] = v end
	t.pre = { unpack(s.pre or {}) }; t.suf = { unpack(s.suf or {}) }; t.runes = { unpack(s.runes or {}) }
	return t
end
G.copySpec = copySpec

function Ctx:makeItem(spec)
	local item
	if spec.kind == "rare" then
		local base = spec.base
		local L = { "Rarity: RARE", "Gear Gen", base.name }
		if #(data.itemBasesByName[base.name] or {}) > 1 then L[#L + 1] = "Base Type Id: " .. base.id end
		L[#L + 1] = "Item Level: " .. self.tier.itemLevel
		if spec.quality and spec.quality > 0 and base.quality then L[#L + 1] = "Quality: " .. spec.quality end
		if (spec.nSock or 0) > 0 then
			L[#L + 1] = "Sockets: " .. string.rep("S ", spec.nSock):sub(1, -2)
			for i = 1, spec.nSock do L[#L + 1] = "Rune: " .. (spec.runes[i] or "None") end
		end
		L[#L + 1] = "Crafted: true"
		for _, id in ipairs(spec.pre) do L[#L + 1] = "Prefix: {range:1}" .. id end
		for _, id in ipairs(spec.suf) do L[#L + 1] = "Suffix: {range:1}" .. id end
		item = new("Item"):Item(table.concat(L, NL))
		if #spec.pre + #spec.suf > 0 then item:Craft() end
	else
		item = new("Item"):Item(spec.uraw)
		if spec.variant and item.variantList then item.variant = spec.variant end
		if spec.quality and spec.quality > 0 and item.base and item.base.quality then item.quality = spec.quality end
		if (spec.nSock or 0) > 0 then
			item.sockets = {}
			for i = 1, spec.nSock do item.sockets[i] = { group = 0 } end
			item.itemSocketCount = spec.nSock
			item.runes = {}
			for i = 1, spec.nSock do item.runes[i] = spec.runes[i] or "None" end
		end
		item:BuildAndParseRaw()
	end
	return item
end

-- ---------------------------------------------------------------------------------------------
-- candidate lists
-- affix candidates for a base: top level mod per (group, stat set) that can spawn and fits item level
function Ctx:affixCands(base, isJewel)
	local key = base.id
	self.affixCache = self.affixCache or {}
	if self.affixCache[key] then return self.affixCache[key] end
	local probe = self:makeItem({ kind = "rare", base = base, pre = {}, suf = {}, runes = {}, nSock = 0 })
	self.affixProbe = self.affixProbe or {}
	self.affixProbe[key] = probe
	local best = {}
	for modId, mod in pairs(probe.affixes or {}) do
		if (mod.type == "Prefix" or mod.type == "Suffix") and (mod.level or 1) <= self.tier.itemLevel and probe:GetModSpawnWeight(mod) > 0 then
			local k = mod.type .. "|" .. tostring(mod.group) .. "|" .. table.concat(mod.statOrder or {}, ",")
			local b = best[k]
			local lv, blv = mod.level or 1, b and (b.mod.level or 1)
			if not b or lv > blv or (lv == blv and modId < b.id) then best[k] = { id = modId, mod = mod } end
		end
	end
	-- PoB cannot use a mod none of whose lines parse: it would only cost evaluations (and never gain)
	for k, c in pairs(best) do
		if not G.modParses(c.mod) then
			best[k] = nil
			self.unparsed = self.unparsed or {}
			self.unparsed["affix\t" .. c.id .. "\t" .. table.concat(c.mod, " / ")] = true
		end
	end
	local list = { pre = {}, suf = {} }
	for _, c in pairs(best) do
		local t = c.mod.type == "Prefix" and list.pre or list.suf
		t[#t + 1] = { id = c.id, group = c.mod.group, text = table.concat(c.mod, " / "), level = c.mod.level, mod = c.mod }
	end
	table.sort(list.pre, function(a, b) return a.id < b.id end)
	table.sort(list.suf, function(a, b) return a.id < b.id end)
	self.affixCache[key] = list
	return list
end

-- runes valid in a socket of this item (rarity matters for canSocketInUniqueItems)
function Ctx:runeCands(spec)
	local key = (spec.kind == "rare" and spec.base.id or ("U:" .. spec.uname .. ":" .. tostring(spec.variant)))
	self.runeCache = self.runeCache or {}
	if self.runeCache[key] then return self.runeCache[key] end
	local list = {}
	local probeSpec = copySpec(spec); probeSpec.pre = {}; probeSpec.suf = {}; probeSpec.nSock = 1
	for name, entries in pairs(data.itemMods.Runes) do
		local ok, lvl = true, 0
		for _, e in pairs(entries) do lvl = m_max(lvl, e.levelReq or 0) end
		if self.tier.runeMaxLevel and lvl > self.tier.runeMaxLevel then ok = false end
		if ok then
			probeSpec.runes = { name }
			local ok2, item = pcall(self.makeItem, self, probeSpec)
			if ok2 and item and item.runeModLines and #item.runeModLines > 0 then
				local any = false
				local parsed = false
				for _, ml in ipairs(item.runeModLines) do
					if not ml.disabled then any = true; if G.lineParses(ml.line) then parsed = true end end
				end
				if any and not parsed then
					local txt = {}
					for _, ml in ipairs(item.runeModLines) do txt[#txt + 1] = ml.line end
					self.unparsed = self.unparsed or {}
					self.unparsed["rune\t" .. name .. "\t" .. table.concat(txt, " / ")] = true
				end
				if any and parsed then
					local limit
					for _, e in pairs(entries) do if e.limit then limit = e.limit end end
					local txt = {}
					for _, ml in ipairs(item.runeModLines) do txt[#txt + 1] = ml.line end
					list[#list + 1] = { id = name, limit = limit, text = table.concat(txt, " / ") }
				end
			end
		end
	end
	table.sort(list, function(a, b) return a.id < b.id end)
	self.runeCache[key] = list
	return list
end

-- bases valid for a slot, deduplicated: per (type, subType, implicit, crit, speed) keep the highest level
function Ctx:baseCands(slotName)
	local isJewel = slotName:match("^Jewel ")
	local capLvl = self.charLevel
	local bs = slotName:match("^Weapon") and baseWeaponSlotName(slotName) or slotName
	local groups = {}
	for id, base in pairs(data.itemBases) do
		local typeOk
		if isJewel then typeOk = base.type == "Jewel"
		elseif bs == "Weapon 1" then typeOk = base.tags and (base.tags.onehand or base.tags.twohand)
		elseif bs == "Weapon 2" then typeOk = base.tags and (base.tags.onehand or base.tags.twohand) or base.type == "Shield" or base.type == "Focus" or base.type == "Quiver"
		else typeOk = base.type == slotName:gsub(" %d+$", "") end
		if typeOk and not base.hidden and (base.req.level or 1) <= capLvl and not (base.flask or base.type == "Flask" or base.type == "Charm") then
			local w = base.weapon or {}
			-- jewels: Ruby/Emerald/Sapphire share type/subType/implicit but have different mod pools (base tags) -> key by name
			local k = table.concat({ base.type, base.subType or "", base.implicit or "", tostring(w.CritChanceBase), tostring(w.AttackRateBase), isJewel and id or "" }, "|")
			local g = groups[k]
			local lv, glv = base.req.level or 1, g and (g.req.level or 1)
			if not g or lv > glv or (lv == glv and id < g.id) then groups[k] = base end
		end
	end
	local list = {}
	for _, base in pairs(groups) do
		local ok, item = pcall(self.makeItem, self, { kind = "rare", base = base, pre = {}, suf = {}, runes = {}, nSock = 0 })
		if ok and item and item.base and build.itemsTab:IsItemValidForSlot(item, slotName) and self:offhandAllowed(slotName, base) then
			if not isJewel or (item.affixes and #self:affixCands(base).pre + #self:affixCands(base).suf > 0) then
				list[#list + 1] = base
			end
		end
	end
	table.sort(list, function(a, b) return a.id < b.id end)
	return list
end

-- skills with SkillType.RequiresBothHands (Cyclone, Arctic Cyclone, Duplicity) cannot be used with a
-- shield or focus in the off hand. PoB 1.0c does not check this (CalcActiveSkill.lua checks only
-- RequiresShield), so the generator excludes those off-hands itself.
function Ctx:offhandAllowed(slotName, base)
	if not self.bothHands or not slotName:match("^Weapon 2") then return true end
	return not (base.type == "Shield" or base.type == "Focus")
end

function Ctx:emptySpec(slotName, base)
	local isJewel = slotName:match("^Jewel ")
	return { kind = "rare", base = base, pre = {}, suf = {}, runes = {},
		nSock = isJewel and 0 or G.socketCount(base, self.tier.socketRule),
		quality = (base.quality and not isJewel) and self.tier.quality or 0 }
end

-- ---------------------------------------------------------------------------------------------
-- slot state
function Ctx:limits(slotName, spec)
	if spec.kind ~= "rare" then return 0, 0 end
	if slotName:match("^Jewel ") then return self.tier.jewelMaxPrefix, self.tier.jewelMaxSuffix end
	return self.tier.maxPrefix, self.tier.maxSuffix
end

-- evaluate a trial spec in a slot; returns score, output
function Ctx:evalSpec(slotName, spec)
	self.nEval = self.nEval + 1
	local ok, item = pcall(self.makeItem, self, spec)
	if not ok or not item then return -1e9 end
	local ok2, o = pcall(self.calcFunc, { repSlotName = slotName, repItem = item }, self.useFull)
	if not ok2 or not o then return -1e9 end
	return self:score(o), o
end

-- evaluate "slot empty"
function Ctx:evalEmpty(slotName)
	self.nEval = self.nEval + 1
	local ok2, o = pcall(self.calcFunc, { repSlotName = slotName, repItem = nil }, self.useFull)
	if not ok2 or not o then return -1e9 end
	return self:score(o), o
end

-- equip a spec for real
function Ctx:equip(slotName, spec)
	local slot = self.slots[slotName]
	local old = self.genItems[slotName]
	if spec then
		local item = self:makeItem(spec)
		build.itemsTab:AddItem(item, true)
		slot:SetSelItemId(item.id)
		self.state[slotName] = spec
		self.genItems[slotName] = item
	else
		slot:SetSelItemId(0)
		self.state[slotName] = nil
		self.genItems[slotName] = nil
	end
	if old then build.itemsTab:DeleteItem(old, true) end
	build.itemsTab:PopulateSlots()
	self:recalc()
end

function Ctx:runeCount(name, exceptSlot)
	local n = 0
	for s, spec in pairs(self.state) do
		if s ~= exceptSlot then for _, r in ipairs(spec.runes or {}) do if r == name then n = n + 1 end end end
	end
	return n
end

-- apply action to a copy of a spec; returns nil if invalid
function Ctx:applyAction(slotName, spec, a)
	local np, ns = self:limits(slotName, spec)
	if a.kind == "pre" or a.kind == "suf" then
		if spec.kind ~= "rare" then return nil end
		local list = a.kind == "pre" and spec.pre or spec.suf
		if #list >= (a.kind == "pre" and np or ns) then return nil end
		local aff = spec.base and self:affixCands(spec.base)
		local groupOf = {}
		for _, c in ipairs(aff.pre) do groupOf[c.id] = c.group end
		for _, c in ipairs(aff.suf) do groupOf[c.id] = c.group end
		for _, id in ipairs(spec.pre) do if id == a.id or groupOf[id] == a.group then return nil end end
		for _, id in ipairs(spec.suf) do if id == a.id or groupOf[id] == a.group then return nil end end
		if not self:tagsCompatible(spec, a.id) then return nil end
		local t = copySpec(spec)
		local l2 = a.kind == "pre" and t.pre or t.suf
		l2[#l2 + 1] = a.id
		return t
	elseif a.kind == "rune" then
		local n = 0
		for i = 1, spec.nSock or 0 do if spec.runes[i] and spec.runes[i] ~= "None" then n = n + 1 end end
		if n >= (spec.nSock or 0) then return nil end
		if a.limit then
			local used = self:runeCount(a.id, slotName)
			for _, r in ipairs(spec.runes) do if r == a.id then used = used + 1 end end
			if used >= a.limit then return nil end
		end
		local t = copySpec(spec)
		t.runes[n + 1] = a.id
		return t
	end
end

-- mods add tags to the item (e.g. +fire spell levels adds no_cold_spell_mods ...); a mod whose weight
-- becomes 0 under the other mods' tags cannot coexist with them. Checked in both directions.
function Ctx:tagsCompatible(spec, newId)
	local probe = self.affixProbe and self.affixProbe[spec.base.id]
	local mods = probe and probe.affixes
	if not mods or not mods[newId] then return true end
	local newMod = mods[newId]
	local have, ids = {}, {}
	for _, l in ipairs({ spec.pre, spec.suf }) do for _, id in ipairs(l) do if mods[id] then ids[#ids + 1] = id end end end
	if #ids == 0 then return true end
	for _, id in ipairs(ids) do for _, tg in ipairs(mods[id].tags or {}) do have[tg] = true end end
	if next(have) and probe:GetModSpawnWeight(newMod, have) <= 0 then return false end
	if newMod.tags and #newMod.tags > 0 then
		local nt = {}
		for _, tg in ipairs(newMod.tags) do nt[tg] = true end
		for _, id in ipairs(ids) do if probe:GetModSpawnWeight(mods[id], nt) <= 0 then return false end end
	end
	return true
end

function Ctx:actionsFor(slotName, spec)
	local acts = {}
	if spec.kind == "rare" then
		local aff = self:affixCands(spec.base)
		for _, c in ipairs(aff.pre) do acts[#acts + 1] = { slot = slotName, kind = "pre", id = c.id, group = c.group, text = c.text } end
		for _, c in ipairs(aff.suf) do acts[#acts + 1] = { slot = slotName, kind = "suf", id = c.id, group = c.group, text = c.text } end
	end
	if (spec.nSock or 0) > 0 then
		for _, r in ipairs(self:runeCands(spec)) do acts[#acts + 1] = { slot = slotName, kind = "rune", id = r.id, limit = r.limit, text = r.text } end
	end
	return acts
end

-- lazy greedy over a set of slots. Gains are re-evaluated only for the head of the list.
function Ctx:greedy(slotList, label, maxSteps, maxEvalsPerStep)
	maxEvalsPerStep = maxEvalsPerStep or self.opt.lazyEvals
	local acts = {}
	for _, s in ipairs(slotList) do
		local spec = self.state[s]
		if spec then for _, a in ipairs(self:actionsFor(s, spec)) do acts[#acts + 1] = a end end
	end
	-- initial screening
	local e0 = self.nEval
	for _, a in ipairs(acts) do
		local t = self:applyAction(a.slot, self.state[a.slot], a)
		if t then a.gain = self:evalSpec(a.slot, t) - self.cur else a.gain = -1e9; a.dead = true end
	end
	self:log(fmt("GREEDY %s: %d actions screened (%d evals) t=%.0fs", label, #acts, self.nEval - e0, self:now()))
	local steps = 0
	while steps < (maxSteps or 999) do
		if self:over(self.opt.greedyShare) then
			self:log("GREEDY ", label, ": budget reached"); break
		end
		local live = {}
		for _, a in ipairs(acts) do if not a.dead then live[#live + 1] = a end end
		acts = live
		table.sort(acts, function(x, y)
			if x.gain ~= y.gain then return x.gain > y.gain end
			return (x.slot .. "|" .. x.kind .. "|" .. x.id) < (y.slot .. "|" .. y.kind .. "|" .. y.id)
		end)
		local best, evals = nil, 0
		for i, a in ipairs(acts) do
			if best and best.gain >= a.gain then break end
			if a.gain <= 1e-6 and not best then break end
			local t = self:applyAction(a.slot, self.state[a.slot], a)
			if not t then a.dead = true
			else
				a.gain = self:evalSpec(a.slot, t) - self.cur
				evals = evals + 1
				if not best or a.gain > best.gain then best = a end
				-- the cap applies only once a positive candidate is in hand: stale gains of satisfied
				-- constraints (resists already capped) must not end the search
				if evals >= maxEvalsPerStep and best.gain > 1e-6 then break end
			end
		end
		if not best or best.gain <= 1e-6 then
			local t = {}
			for i = 1, m_min(6, #acts) do t[#t + 1] = fmt("%s/%s/%s %.4f%s", acts[i].slot, acts[i].kind, acts[i].id, acts[i].gain, acts[i].dead and "(dead)" or "") end
			self:log(fmt("GREEDY %s stop: cur %.4f, evals this step %d, live %d, head: %s", label, self.cur, evals, #acts, table.concat(t, " | ")))
			break
		end
		local before = self.out
		local bM, bE, bP = self:metric(before), before.TotalEHP or 0, self:penalty(before)
		local t = self:applyAction(best.slot, self.state[best.slot], best)
		self:equip(best.slot, t)
		steps = steps + 1
		self:log(fmt("  + %-11s %-4s %-28s  %s  | dM x%.3f  dEHP %+.0f  pen %.3f->%.3f  (%d evals)",
			best.slot, best.kind, best.id, best.text or "", self:metric(self.out) / m_max(bM, 1), (self.out.TotalEHP or 0) - bE, bP, self:penalty(self.out), evals))
		if best.kind ~= "rune" then best.dead = true end
	end
	return steps
end

-- choose best base for a slot by empty-base score (constraint + DPS + EHP), returns sorted list
function Ctx:rankBases(slotName)
	local res = {}
	for _, base in ipairs(self:baseCands(slotName)) do
		local spec = self:emptySpec(slotName, base)
		local sc, o = self:evalSpec(slotName, spec)
		res[#res + 1] = { base = base, score = sc, M = self:metric(o) }
	end
	table.sort(res, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.base.id < b.base.id end)
	return res
end

-- fill one slot from scratch (given base), slot-only greedy; leaves it equipped
function Ctx:fillSlot(slotName, base, keep)
	local spec = self:emptySpec(slotName, base)
	if keep then
		local aff = self:affixCands(base)
		local ok = {}
		for _, c in ipairs(aff.pre) do ok[c.id] = "pre" end
		for _, c in ipairs(aff.suf) do ok[c.id] = "suf" end
		for _, id in ipairs(keep.pre or {}) do if ok[id] == "pre" then spec.pre[#spec.pre + 1] = id end end
		for _, id in ipairs(keep.suf or {}) do if ok[id] == "suf" then spec.suf[#spec.suf + 1] = id end end
	end
	self:equip(slotName, spec)
	self:greedy({ slotName }, slotName .. " fill", nil, self.opt.lazyEvalsSlot)
	return self.cur
end

-- ---------------------------------------------------------------------------------------------
-- weapons: try weapon types for Weapon 1 (top base per type), fill, then best Weapon 2 for it
function Ctx:weaponPhase(W1, W2)
	-- weapons are compared on DPS (+EHP tie-break) only: the other slots are still empty, so constraint
	-- penalties would make the weapon fill attributes/resists that armour and jewellery carry more cheaply.
	-- The constraint-aware improvement pass can still swap weapon affixes later.
	self.dpsOnly = true
	self:recalc()
	local r1 = self:rankBases(W1)
	local byType, types = {}, {}
	for _, r in ipairs(r1) do
		local k = r.base.type .. "|" .. (r.base.subType or "")
		if r.M > 0 and not byType[k] then byType[k] = r; types[#types + 1] = r end
	end
	self:log(fmt("WEAPON %s/%s", W1, W2))
	self:log(fmt("WEAPON1 candidates: %d bases, %d usable types", #r1, #types))
	-- no weapon 1 makes the skill deal damage on its own (e.g. shield skills need a shield in weapon 2):
	-- pick the off-hand type that does, keep it equipped while weapon 1 is chosen and offer it as the
	-- starting weapon 2 of every configuration.
	local anchor
	if #types == 0 then
		local r2 = self:rankBases(W2)
		for _, c in ipairs(r2) do if c.M > 0 then anchor = c.base; break end end
		if anchor then
			self:log(fmt("WEAPON anchor: weapon 1 alone deals no damage; off-hand %s (%s) does", anchor.name, anchor.type))
			self:equip(W2, self:emptySpec(W2, anchor))
			r1 = self:rankBases(W1)
			for _, r in ipairs(r1) do
				local k = r.base.type .. "|" .. (r.base.subType or "")
				if r.M > 0 and not byType[k] then byType[k] = r; types[#types + 1] = r end
			end
			self:log(fmt("WEAPON1 candidates with anchor: %d usable types", #types))
		else
			self:log("WEAPON anchor: no off-hand makes the skill deal damage either")
		end
	end
	for i, r in ipairs(types) do self:log(fmt("  type %-28s %-28s empty M %.0f score %.3f", r.base.type .. (r.base.subType and ("/" .. r.base.subType) or ""), r.base.name, r.M, r.score)) end
	-- rank types by fill potential when there are more usable types than we fill completely:
	-- empty score + top 3 prefix + top 3 suffix single gains + best rune gain per socket.
	-- (With spells the empty weapons tie, so the empty score alone cannot tell a wand from a claw.)
	if #types > self.opt.weaponTypes then
		self:potentialRank(W1, types)
	end
	local nTry = m_min(#types, self.opt.weaponTypes)
	local bestCfg
	for i = 1, nTry do
		local r = types[i]
		local w1, startW2
		if anchor then
			-- weapon 1 must allow the anchor off-hand (IsItemValidForSlot reads the equipped weapon 1)
			self:equip(W2, nil)
			self:equip(W1, self:emptySpec(W1, r.base))
			local aSpec = self:emptySpec(W2, anchor)
			if not build.itemsTab:IsItemValidForSlot(self:makeItem(aSpec), W2) then
				self:log(fmt("WEAPON cfg %d: %s does not allow %s in %s: skipped", i, r.base.name, anchor.name, W2))
				goto nextCfg
			end
			self:equip(W2, aSpec)
			self:fillSlot(W1, r.base)
			startW2 = copySpec(self.state[W2])
		else
			self:equip(W2, nil)
			self:fillSlot(W1, r.base)
		end
		w1 = copySpec(self.state[W1])
		-- weapon 2
		local r2 = self:rankBases(W2)
		local emptyScore = self:evalEmpty(W2)
		local seen, w2best, w2score = {}, startW2, self.cur
		local nW2 = 0
		local t2 = {}
		for _, c in ipairs(r2) do
			local k = c.base.type .. "|" .. (c.base.subType or "")
			if not seen[k] then seen[k] = true; t2[#t2 + 1] = c end
		end
		seen = {}
		if #t2 > self.opt.weapon2Types then self:potentialRank(W2, t2) end
		r2 = t2
		for _, c in ipairs(r2) do
			local k = c.base.type
			if not seen[k] and nW2 < self.opt.weapon2Types then
				seen[k] = true; nW2 = nW2 + 1
				self:fillSlot(W2, c.base)
				if self.cur > w2score then w2score = self.cur; w2best = copySpec(self.state[W2]) end
			end
		end
		self:equip(W2, w2best)
		self:log(fmt("WEAPON cfg %d: %s + %s  score %.3f  %s  t=%.0fs", i, r.base.name, w2best and w2best.base.name or "(none)", self.cur, self:desc(), self:now()))
		if not bestCfg or self.cur > bestCfg.score then bestCfg = { score = self.cur, w1 = w1, w2 = w2best } end
		::nextCfg::
	end
	if bestCfg then
		self:equip(W2, nil)
		self:equip(W1, bestCfg.w1)
		self:equip(W2, bestCfg.w2)
		self:log(fmt("WEAPON chosen: %s + %s  %s", bestCfg.w1.base.name, bestCfg.w2 and bestCfg.w2.base.name or "(none)", self:desc()))
	end
	self.dpsOnly = false
	self:recalc()
end

function Ctx:potential(slotName, base)
	local spec = self:emptySpec(slotName, base)
	local s0 = self:evalSpec(slotName, spec)
	local g = { pre = {}, suf = {}, rune = {} }
	for _, a in ipairs(self:actionsFor(slotName, spec)) do
		local t = self:applyAction(slotName, spec, a)
		if t then
			local v = self:evalSpec(slotName, t) - s0
			if v > 0 then table.insert(g[a.kind], v) end
		end
	end
	local np, ns = self:limits(slotName, spec)
	local pot = s0
	for _, kn in ipairs({ { "pre", np }, { "suf", ns }, { "rune", spec.nSock or 0 } }) do
		local k, n = kn[1], kn[2]
		table.sort(g[k], function(x, y) return x > y end)
		for i = 1, m_min(n, #g[k]) do pot = pot + (k == "rune" and g[k][1] or g[k][i]) end
	end
	return pot, s0
end

function Ctx:potentialRank(slotName, list)
	local e0 = self.nEval
	for _, r in ipairs(list) do r.pot = self:potential(slotName, r.base) end
	table.sort(list, function(a, b) if a.pot ~= b.pot then return a.pot > b.pot end return a.base.id < b.base.id end)
	local t = {}
	for _, r in ipairs(list) do t[#t + 1] = fmt("%s%s %.3f", r.base.type, r.base.subType and ("/" .. r.base.subType) or "", r.pot) end
	self:log(fmt("POTENTIAL %s (%d evals): %s", slotName, self.nEval - e0, table.concat(t, " | ")))
end

-- improvement: replace the weakest element (affix or rune) of a slot with the best candidate,
-- then try other bases (keep valid affixes, refill)
function Ctx:removeElem(spec, e)
	local t = copySpec(spec)
	if e[1] == "rune" then
		table.remove(t.runes, e[2])
	else
		table.remove(t[e[1]], e[2])
	end
	return t
end

function Ctx:replaceWeakest(slotName, kindFilter)
	local spec = self.state[slotName]
	local elems = {}
	if spec.kind == "rare" and kindFilter ~= "rune" then
		for i = 1, #spec.pre do elems[#elems + 1] = { "pre", i, spec.pre[i] } end
		for i = 1, #spec.suf do elems[#elems + 1] = { "suf", i, spec.suf[i] } end
	end
	if kindFilter ~= "affix" then
		for i = 1, #spec.runes do if spec.runes[i] ~= "None" then elems[#elems + 1] = { "rune", i, spec.runes[i] } end end
	end
	if #elems == 0 then return false end
	-- leave-one-out value
	local worst, worstS
	for _, e in ipairs(elems) do
		local v = self:evalSpec(slotName, self:removeElem(spec, e))
		if not worstS or v > worstS then worstS, worst = v, e end
	end
	local base = self:removeElem(spec, worst)
	local bestS, bestT, bestA = -1e18, nil, nil
	for _, a in ipairs(self:actionsFor(slotName, base)) do
		if not (a.kind == worst[1] and a.id == worst[3]) and (kindFilter ~= "rune" or a.kind == "rune") and (kindFilter ~= "affix" or a.kind ~= "rune") then
			local t = self:applyAction(slotName, base, a)
			if t then
				local v = self:evalSpec(slotName, t)
				if v > bestS then bestS, bestT, bestA = v, t, a end
			end
		end
	end
	if bestT and bestS > self.cur + 1e-4 then
		local before = self.cur
		self:equip(slotName, bestT)
		self:log(fmt("SWAP %-12s %s %s -> %s %s  score %.4f -> %.4f  %s", slotName, worst[1], worst[3], bestA.kind, bestA.id, before, self.cur, self:desc()))
		return true
	end
	return false
end

function Ctx:improveSlot(slotName)
	local spec = self.state[slotName]
	if not spec then return false end
	local improved = false
	-- 1. replace weakest affix / weakest rune, repeat while it helps
	for _, kf in ipairs({ "affix", "rune" }) do
		for _ = 1, self.opt.swapRounds do
			if self:replaceWeakest(slotName, kf) then improved = true else break end
		end
	end
	spec = self.state[slotName]
	if spec.kind ~= "rare" then return improved end
	-- 2. other bases. Empty jewel bases all score the same (no implicit), so jewels are ranked by
	-- potential (best affixes per base), computed once per run and reused for every jewel slot.
	local ranked
	if slotName:match("^Jewel ") then
		if not self.jewelRankCache then
			self.jewelRankCache = self:rankBases(slotName)
			self:potentialRank(slotName, self.jewelRankCache)
		end
		ranked = self.jewelRankCache
	else
		ranked = self:rankBases(slotName)
	end
	local tried = 0
	for _, r in ipairs(ranked) do
		if tried >= self.opt.rebaseTries then break end
		if r.base ~= spec.base then
			tried = tried + 1
			local before, saved = self.cur, copySpec(self.state[slotName])
			self:fillSlot(slotName, r.base, saved)
			if self.cur > before + 1e-4 then
				self:log(fmt("REBASE %s: %s -> %s  score %.3f -> %.3f", slotName, saved.base.name, r.base.name, before, self.cur))
				improved = true; spec = self.state[slotName]
			else
				self:equip(slotName, saved)
			end
		end
	end
	return improved
end

-- ---------------------------------------------------------------------------------------------
-- uniques
function Ctx:uniqueList()
	if self.uList then return self.uList end
	local list = {}
	for _, l in pairs(data.uniques) do
		if type(l) == "table" then
			for _, raw in ipairs(l) do
				if type(raw) == "string" then
					local r = "Rarity: Unique" .. NL .. raw:gsub("^%s+", "")
					local ok, item = pcall(function() return new("Item"):Item(r) end)
					if ok and item and item.base and item.title then
						local variants = {}
						if item.variantList and #item.variantList > 0 then
							for v, name in ipairs(item.variantList) do
								if not tostring(name):match("^Pre ") then variants[#variants + 1] = v end
							end
						else variants[1] = false end
						local skip = false
						if self.tier.uniqueExcludeSourced and item.source then skip = true end
						if self.tier.uniqueExcludeLeague and item.league then skip = true end
						if self.excludeUniques and self.excludeUniques[item.title] then skip = true end
						for _, v in ipairs(variants) do
							list[#list + 1] = { raw = r, title = item.title, variant = v or nil, base = item.base, skip = skip,
								sockets = item.itemSocketCount or 0, vname = v and item.variantList[v] or "" }
						end
					end
				end
			end
		end
	end
	table.sort(list, function(a, b)
		if a.title ~= b.title then return a.title < b.title end
		if (a.variant or 0) ~= (b.variant or 0) then return (a.variant or 0) < (b.variant or 0) end
		return a.raw < b.raw
	end)
	if self.excludeUniques then
		local seen, n = {}, 0
		for _, u in ipairs(list) do if self.excludeUniques[u.title] then seen[u.title] = true; n = n + 1 end end
		for name in pairs(self.excludeUniques) do
			if not seen[name] then self:log("WARN excludeUniques: no unique titled '", name, "'") end
		end
		self:log(fmt("UNIQ excluded by name: %d entries (variants)", n))
	end
	self.uList = list
	return list
end

function Ctx:uniqueSpec(slotName, u)
	local nSock = m_max(u.sockets or 0, G.socketCount(u.base, self.tier.socketRule))
	local spec = { kind = "unique", uraw = u.raw, uname = u.title, variant = u.variant, base = u.base,
		pre = {}, suf = {}, runes = {}, nSock = nSock, quality = (u.base.quality and not slotName:match("^Jewel ")) and self.tier.quality or 0 }
	-- screening is done with empty sockets (building the rune list per unique costs ~0.6 s);
	-- the deep comparison fills the sockets by the same greedy as rare items
	return spec
end

function Ctx:uniquePhase()
	local list = self:uniqueList()
	local cands = {}
	local jewelScreened = false
	for _, slotName in ipairs(self.slotOrder) do
		local curSpec = self.state[slotName]
		local nValid, best2 = 0, {}
		if slotName:match("^Jewel ") then
			if jewelScreened then goto nextSlot end
			jewelScreened = true
		end
		for _, u in ipairs(list) do
			if not u.skip then
				local okType = true
				if slotName:match("^Jewel ") then okType = u.base.type == "Jewel"
				elseif slotName:match("^Weapon") then
					local cw = curSpec and curSpec.base
					okType = cw ~= nil and u.base.type == cw.type
				else okType = u.base.type == slotName:gsub(" %d+$", "") end
				if okType then
					local spec = self:uniqueSpec(slotName, u)
					local ok, item = pcall(self.makeItem, self, spec)
					local reqOk = ok and item and (not self.tier.uniqueMaxReqLevel or (item.requirements.level or 0) <= self.tier.uniqueMaxReqLevel)
					if reqOk and build.itemsTab:IsItemValidForSlot(item, slotName) and self:offhandAllowed(slotName, item.base) then
						nValid = nValid + 1
						local sc, o = self:evalSpec(slotName, spec)
						-- two views of the same calculation: with constraints, and DPS only. A unique that
						-- needs other slots to follow it (e.g. damage conversion) loses resists/attributes
						-- when swapped in alone; the DPS-only view keeps it in the race for the deep compare.
						best2[#best2 + 1] = { slot = slotName, u = u, spec = spec, quick = sc - self.cur,
							quickDps = o and (self:scoreDps(o) - self.curDps) or -1e9 }
					end
				end
			end
		end
		local function uname(c) return c.u.title .. (c.u.vname ~= "" and ("[" .. c.u.vname .. "]") or "") end
		local picked = {}
		table.sort(best2, function(a, b) if a.quick ~= b.quick then return a.quick > b.quick end return uname(a) < uname(b) end)
		local t = {}
		for i = 1, m_min(4, #best2) do t[#t + 1] = fmt("%s %+.3f", uname(best2[i]), best2[i].quick) end
		for i = 1, m_min(self.opt.uniquePerSlot, #best2) do
			if best2[i].quick > -self.opt.uniqueMargin then picked[best2[i]] = true; cands[#cands + 1] = best2[i] end
		end
		table.sort(best2, function(a, b) if a.quickDps ~= b.quickDps then return a.quickDps > b.quickDps end return uname(a) < uname(b) end)
		local t2 = {}
		for i = 1, m_min(4, #best2) do t2[#t2 + 1] = fmt("%s %+.3f", uname(best2[i]), best2[i].quickDps) end
		for i = 1, m_min(self.opt.uniquePerSlot, #best2) do
			if best2[i].quickDps > self.opt.uniqueDpsMin and not picked[best2[i]] then picked[best2[i]] = true; cands[#cands + 1] = best2[i] end
		end
		self:log(fmt("UNIQ screen %-12s valid %3d  top: %s", slotName, nValid, table.concat(t, ", ")))
		self:log(fmt("UNIQ screen %-12s dps-only top: %s", slotName, table.concat(t2, ", ")))
		::nextSlot::
	end
	table.sort(cands, function(a, b)
		local qa, qb = m_max(a.quick, a.quickDps), m_max(b.quick, b.quickDps)
		if qa ~= qb then return qa > qb end
		return (a.slot .. a.u.title .. a.u.vname) < (b.slot .. b.u.title .. b.u.vname)
	end)
	while #cands > self.opt.uniqueDeep do table.remove(cands) end
	-- deep compare: equip, refill runes, re-optimise the other rare slots, compare to baseline
	-- jewels are screened and deep-compared in the first allocated socket only (non-radius jewels are
	-- socket-independent; radius jewels would need per-socket evaluation: not done)
	local accepted = 0
	local usedTitle = {}
	for _, c in ipairs(cands) do
		if self:over(0.85) then self:log("UNIQ deep: budget reached"); break end
		if usedTitle[c.u.title] then goto continue end
		local snap = self:snapshot()
		local before = self.cur
		local spec = copySpec(c.spec)
		spec.runes = {}
		self:equip(c.slot, spec)
		self:greedy({ c.slot }, c.slot .. " unique runes", nil, self.opt.lazyEvalsSlot)
		local others = {}
		for _, s in ipairs(self.slotOrder) do if s ~= c.slot and self.state[s] and self.state[s].kind == "rare" then others[#others + 1] = s end end
		self:repair(others)
		self:log(fmt("UNIQ deep %-12s %s%s: score %.3f -> %.3f (quick %+.3f)  %s", c.slot, c.u.title, c.u.vname ~= "" and ("[" .. c.u.vname .. "]") or "", before, self.cur, c.quick, self:desc()))
		if self.cur > before + 1e-4 then
			accepted = accepted + 1
			usedTitle[c.u.title] = true
		else
			self:restore(snap)
			-- a jewel that lost in one socket is not retried in the others
		end
		::continue::
	end
	return accepted
end

-- quick re-optimisation of rare slots: drop the weakest affix of each slot and refill globally
function Ctx:repair(slots)
	for _, s in ipairs(slots) do
		local spec = self.state[s]
		if spec and spec.kind == "rare" then
			-- leave-one-out value of each affix
			local worst, worstV
			for _, kind in ipairs({ "pre", "suf" }) do
				for i = 1, #spec[kind] do
					local t = copySpec(spec); table.remove(t[kind], i)
					local v = self:evalSpec(s, t)
					if not worstV or v > worstV then worstV, worst = v, { kind, i } end
				end
			end
			if worst and worstV > self.cur - self.opt.repairTol then
				local t = copySpec(spec); table.remove(t[worst[1]], worst[2])
				self:equip(s, t)
			end
		end
	end
	self:greedy(slots, "repair", nil, self.opt.lazyEvals)
end

function Ctx:snapshot()
	local s = {}
	for k, v in pairs(self.state) do s[k] = copySpec(v) end
	return s
end

function Ctx:restore(snap)
	-- weapons first so that Weapon 2 validity follows Weapon 1
	for _, s in ipairs(self.slotOrder) do
		local a, b = self.state[s], snap[s]
		local same = (a == nil and b == nil)
		if a and b then same = (a.kind == b.kind and a.base == b.base and a.uname == b.uname and a.variant == b.variant
			and table.concat(a.pre, ",") == table.concat(b.pre, ",") and table.concat(a.suf, ",") == table.concat(b.suf, ",")
			and table.concat(a.runes, ",") == table.concat(b.runes, ",")) end
		if not same then self:equip(s, b) end
	end
end

-- ---------------------------------------------------------------------------------------------
function Ctx:applyGems()
	local q, lvl = self.tier.gemQuality, self.tier.gemLevel
	local n = 0
	for _, g in ipairs(build.skillsTab.socketGroupList) do
		for _, gem in ipairs(g.gemList) do
			local ge = gem.gemData and gem.gemData.grantedEffect
			if ge and not ge.support then
				if q and (gem.quality or 0) ~= q then gem.quality = q; n = n + 1 end
				if lvl then
					local maxL = ge.levels and #ge.levels or lvl
					gem.level = m_min(lvl, maxL)
				end
			end
		end
		build.skillsTab:ProcessSocketGroup(g)
	end
	self:log(fmt("GEMS quality %s level %s (changed quality on %d gems)", tostring(q), tostring(lvl), n))
end

function Ctx:itemText(spec, slotName)
	local item = self.genItems[slotName]
	if not item then return "(empty)" end
	local t = { (item.title or item.name or "?") .. " [" .. (item.baseName or "?") .. "]" }
	if item.title and item.variantList and item.variant then t[1] = t[1] .. " {variant " .. tostring(item.variantList[item.variant]) .. "}" end
	local function act(ml) return item:CheckModLineVariant(ml) and not ml.disabled end
	for _, ml in ipairs(item.implicitModLines or {}) do if act(ml) then t[#t + 1] = "   imp " .. itemLib.applyRange(ml.line, ml.range or 1, ml.valueScalar) end end
	for _, ml in ipairs(item.explicitModLines or {}) do if act(ml) then t[#t + 1] = "   " .. itemLib.applyRange(ml.line, ml.range or 1, ml.valueScalar) end end
	for _, ml in ipairs(item.runeModLines or {}) do t[#t + 1] = "   rune " .. ml.line end
	if spec and spec.runes and #spec.runes > 0 then t[#t + 1] = "   runes: " .. table.concat(spec.runes, ", ") end
	return table.concat(t, NL)
end

-- ---------------------------------------------------------------------------------------------
-- public entry: fit gear to the loaded global `build`
-- opts: tier ("final"/"starter"), resTarget, chaosResTarget, minEHP, minLife, mainSocketGroup,
--       any G.TIERS field to override, timeBudget (s), logf (file handle), echo
function G.fit(b, opts)
	assert(b == build, "gear.fit works on the global build loaded in headless PoB")
	opts = opts or {}
	local self = setmetatable({}, Ctx)
	self.t0 = os.clock()
	self.nEval = 0
	self.logf, self.echo = opts.logf, opts.echo
	self.debugBase = opts.debugBase
	local tierName = opts.tier or "final"
	local tier = {}
	for k, v in pairs(assert(G.TIERS[tierName], "unknown tier " .. tostring(tierName))) do tier[k] = v end
	for k, v in pairs(opts) do if G.TIERS.final[k] ~= nil or k == "charLevel" or k == "gemLevel" or k == "runeMaxLevel" or k == "uniqueMaxReqLevel" then tier[k] = v end end
	self.tier = tier
	self.opt = {
		resTarget = opts.resTarget or 75, spiritFloor = opts.spiritFloor or 0, chaosResTarget = opts.chaosResTarget, minEHP = opts.minEHP, minLife = opts.minLife,
		ehpWeight = opts.ehpWeight or 0.1, maxResWeight = opts.maxResWeight or 5, penaltyWeight = opts.penaltyWeight or 60,
		lazyEvals = opts.lazyEvals or 25, lazyEvalsSlot = opts.lazyEvalsSlot or 12,
		weaponTypes = opts.weaponTypes or 5, weapon2Types = opts.weapon2Types or 3,
		rebaseTries = opts.rebaseTries or 2, swapRounds = opts.swapRounds or 3, improveRounds = opts.improveRounds or 1,
		uniquePerSlot = opts.uniquePerSlot or 2, uniqueDeep = opts.uniqueDeep or 12, uniqueDpsMin = opts.uniqueDpsMin or 0.05, uniqueMargin = opts.uniqueMargin or 0.05,
		repairTol = opts.repairTol or 0.02,
		timeBudget = opts.timeBudget, evalBudget = opts.evalBudget, greedyShare = 0.95, startShare = 0.45,
		starts = opts.starts, jewelCount = opts.jewelCount, treelessJewels = opts.treelessJewels,
	}
	-- excludeUniques: "Mageblood|Kalandra's Touch" (or a list) -> these unique titles are never candidates
	do
		local ex = opts.excludeUniques
		if type(ex) == "string" then local t = {} for n in ex:gmatch("[^|]+") do t[#t + 1] = n:gsub("^%s+", ""):gsub("%s+$", "") end ex = t end
		if type(ex) == "table" and #ex > 0 then
			self.excludeUniques = {}
			for _, n in ipairs(ex) do self.excludeUniques[n] = true end
			self:log("OPTS excludeUniques ", table.concat(ex, " | "))
		end
	end
	main.defaultItemAffixQuality = 1 -- unique and parsed ranges at the top of the range
	if opts.mainSocketGroup then build.mainSocketGroup = opts.mainSocketGroup end
	self.charLevel = tier.charLevel or build.characterLevel or 100
	self:log(fmt("TIER %s: %s", tierName, tier.why or ""))
	local keys = {}
	for k in pairs(tier) do if k ~= "why" then keys[#keys + 1] = k end end
	table.sort(keys)
	local kv = {}
	for _, k in ipairs(keys) do kv[#kv + 1] = k .. "=" .. tostring(tier[k]) end
	self:log("TIER rules: ", table.concat(kv, " "))
	self:log(fmt("OPTS spiritFloor %s", tostring(self.opt.spiritFloor)))
	self:log(fmt("OPTS resTarget %s chaos %s minEHP %s minLife %s ehpWeight %.2f penaltyWeight %.0f timeBudget %s",
		tostring(self.opt.resTarget), tostring(self.opt.chaosResTarget), tostring(self.opt.minEHP), tostring(self.opt.minLife), self.opt.ehpWeight, self.opt.penaltyWeight, tostring(self.opt.timeBudget)))
	self.opt.evalBudget = self.opt.evalBudget or nil -- set after the metric is known

	self:applyGems()
	build.buildFlag = true; runCallback("OnFrame")
	self.useFull = (opts.mainSocketGroup == nil) and ((build.calcsTab.mainOutput.FullDPS or 0) > 0)
	self:log("METRIC ", self.useFull and "FullDPS" or "main skill CombinedDPS (or minion)")
	do
		local env = build.calcsTab.mainEnv
		local names = {}
		for _, sk in ipairs(env and env.player.activeSkillList or {}) do
			local g = sk.socketGroup
			local counted = (sk == env.player.mainSkill) or (self.useFull and g and g.includeInFullDPS)
			if counted and sk.skillTypes and sk.skillTypes[SkillType.RequiresBothHands] then
				self.bothHands = true
				names[#names + 1] = sk.activeEffect.grantedEffect.name
			end
		end
		if self.bothHands then self:log("WEAPON rule: RequiresBothHands (", table.concat(names, ", "), "): no shield/focus in weapon 2") end
	end
	-- a Full DPS evaluation costs ~2.5x a single-skill one: same wall time, fewer evaluations
	self.opt.evalBudget = self.opt.evalBudget or (self.useFull and 20000 or 50000)
	self:log(fmt("OPTS evalBudget %d", self.opt.evalBudget))

	-- slots
	self.slots = build.itemsTab.slots
	self.state, self.genItems = {}, {}
	-- weapon sets used by the main group (and Full DPS groups when the metric is Full DPS)
	local sets, setList = {}, {}
	local function addSet(g)
		local ws = g and build.skillsTab:GetSocketGroupWeaponSet(g) or 1
		if not sets[ws] then sets[ws] = true; setList[#setList + 1] = ws end
	end
	addSet(build.skillsTab.socketGroupList[build.mainSocketGroup])
	if self.useFull then
		for _, g in ipairs(build.skillsTab.socketGroupList) do if g.enabled ~= false and g.includeInFullDPS then addSet(g) end end
	end
	table.sort(setList)
	self.weaponSets = {}
	local order = {}
	for _, ws in ipairs(setList) do
		local w1, w2 = weaponSetSlotName("Weapon 1", ws), weaponSetSlotName("Weapon 2", ws)
		self.weaponSets[#self.weaponSets + 1] = { w1, w2 }
		order[#order + 1] = w1; order[#order + 1] = w2
	end
	self:log("WEAPON SETS used: ", table.concat(setList, ","))
	for _, s in ipairs({ "Body Armour", "Helmet", "Gloves", "Boots", "Amulet", "Ring 1", "Ring 2", "Belt" }) do order[#order + 1] = s end
	local env = build.calcsTab.mainEnv
	if env and env.modDB and env.modDB:Flag(nil, "AdditionalRingSlot") and self.slots["Ring 3"] then order[#order + 1] = "Ring 3" end
	-- jewel sockets that are allocated
	local jew = {}
	if tier.jewels then
		for nodeId, slot in pairs(build.itemsTab.sockets) do
			local node = build.spec.nodes[nodeId]
			if build.spec.allocNodes[nodeId] and node and not node.charmSocket then
				jew[#jew + 1] = nodeId
				self.slots[slot.slotName] = slot
			end
		end
		table.sort(jew)
		-- treeless jewels: no allocated socket (gear runs before the tree is built) -> allocate the N sockets
		-- nearest to the class start for the calculation only (socket nodes carry no stats themselves).
		-- The jewels are chosen jointly (each one at its marginal gain with the others in place) and are
		-- left in the item list unequipped at the end; the temporary allocations are removed.
		local nTmp = self.opt.jewelCount or 4
		if #jew == 0 and nTmp > 0 and self.opt.treelessJewels ~= false then
			local start = build.spec.curClass and build.spec.nodes[build.spec.curClass.startNodeId]
			local cand = {}
			for nodeId, slot in pairs(build.itemsTab.sockets) do
				local node = build.spec.nodes[nodeId]
				if node and not node.charmSocket and node.nodesInRadius and not node.containJewelSocket and node.x and start then
					local dx, dy = node.x - start.x, node.y - start.y
					cand[#cand + 1] = { id = nodeId, d = dx * dx + dy * dy }
				end
			end
			table.sort(cand, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.id < b.id end)
			self.tmpSockets = {}
			for i = 1, m_min(nTmp, #cand) do
				local nodeId = cand[i].id
				local node = build.spec.nodes[nodeId]
				build.spec.allocNodes[nodeId] = node
				self.tmpSockets[#self.tmpSockets + 1] = nodeId
				jew[#jew + 1] = nodeId
				self.slots[build.itemsTab.sockets[nodeId].slotName] = build.itemsTab.sockets[nodeId]
				self:log(fmt("JEWEL treeless: temp socket %d (%s) dist %.0f", nodeId, build.itemsTab.sockets[nodeId].slotName, math.sqrt(cand[i].d)))
			end
		end
	end
	-- strip: every equipped item in these slots and allocated jewel sockets
	local stripped = {}
	local stripSlots = { unpack(order) }
	for ws = 1, 3 do
		for _, b in ipairs({ "Weapon 1", "Weapon 2" }) do
			local n = weaponSetSlotName(b, ws)
			local dup = false
			for _, x in ipairs(stripSlots) do if x == n then dup = true end end
			if not dup then stripSlots[#stripSlots + 1] = n end
		end
	end
	for _, s in ipairs(stripSlots) do
		local slot = self.slots[s]
		local it = slot and build.itemsTab.items[slot.selItemId or 0]
		if it then stripped[#stripped + 1] = s .. "=" .. tostring(it.name); slot:SetSelItemId(0) end
	end
	for _, nodeId in ipairs(jew) do
		local slot = build.itemsTab.sockets[nodeId]
		local it = build.itemsTab.items[slot.selItemId or 0]
		if it then stripped[#stripped + 1] = slot.slotName .. "=" .. tostring(it.name); slot:SetSelItemId(0) end
	end
	-- jewel slots add search work (potential ranking, unique jewel deep compares): extra evaluation budget
	-- unless the caller fixed the budget
	if #jew > 0 and not opts.evalBudget then
		self.opt.evalBudget = self.opt.evalBudget + 1000 * #jew
		self:log(fmt("OPTS evalBudget %d (+1000 x %d jewel sockets)", self.opt.evalBudget, #jew))
	end
	self.slotOrder = {}
	for _, s in ipairs(order) do if self.slots[s] then self.slotOrder[#self.slotOrder + 1] = s end end
	for _, nodeId in ipairs(jew) do self.slotOrder[#self.slotOrder + 1] = build.itemsTab.sockets[nodeId].slotName end
	build.itemsTab:PopulateSlots()
	self:recalc()
	self:log(fmt("STRIP %d items: %s", #stripped, table.concat(stripped, "; ")))
	self:log("NAKED ", self:desc())
	self:log("SLOTS ", table.concat(self.slotOrder, ", "))

	-- 1. weapons
	for _, ws in ipairs(self.weaponSets) do self:weaponPhase(ws[1], ws[2]) end
	-- 2-4. bases, global greedy, improvement: run from several starts and keep the best final score.
	-- A start is a schedule of constraint-penalty weights ending at the configured weight: a low weight
	-- first lets damage options take the affix slots, the later full weight then restores the constraints
	-- by swaps (replace weakest / rebase) instead of having filled the slots with constraint options first.
	local pwFull = self.opt.penaltyWeight
	local starts = self.opt.starts or { { pwFull }, { 5, pwFull }, { 1, 10, pwFull } }
	local weaponSnap = self:snapshot()
	local bestStart
	for si, sched in ipairs(starts) do
		self:restore(weaponSnap)
		for stage, pw in ipairs(sched) do
			self.opt.penaltyWeight = pw
			self:recalc()
			if stage == 1 then
				for _, s in ipairs(self.slotOrder) do
					if not s:match("^Weapon") then
						local r = (s:match("^Jewel ") and self.jewelRankCache) or self:rankBases(s)
						if r[1] then
							self:equip(s, self:emptySpec(s, r[1].base))
							local t = {}
							for i = 1, m_min(3, #r) do t[#t + 1] = fmt("%s %.3f", r[i].base.name, r[i].score) end
							self:log(fmt("BASE %-12s %d cands -> %s", s, #r, table.concat(t, " | ")))
						else
							self:log("BASE ", s, ": no candidate")
						end
					end
				end
				self:log(fmt("START %d BASES done %s t=%.0fs evals %d", si, self:desc(), self:now(), self.nEval))
			end
			self:greedy(self.slotOrder, fmt("start%d pw%g", si, pw), nil, self.opt.lazyEvals)
			for round = 1, self.opt.improveRounds do
				local any = false
				for _, s in ipairs(self.slotOrder) do
					if self:over(0.75) then break end
					if self:improveSlot(s) then any = true end
				end
				self:greedy(self.slotOrder, "post-improve", nil, self.opt.lazyEvals)
				if not any then break end
			end
			self:log(fmt("START %d stage %d pw %g: %s score %.4f t=%.0fs evals %d", si, stage, pw, self:desc(), self.cur, self:now(), self.nEval))
		end
		self.opt.penaltyWeight = pwFull
		self:recalc()
		self:log(fmt("START %d result score %.4f  %s", si, self.cur, self:desc()))
		if not bestStart or self.cur > bestStart.score + 1e-9 then bestStart = { score = self.cur, snap = self:snapshot(), si = si } end
		if self:over(self.opt.startShare) then self:log("START: budget reached after start ", si); break end
	end
	self:restore(bestStart.snap)
	self:recalc()
	self:log(fmt("START best %d score %.4f  %s t=%.0fs evals %d", bestStart.si, self.cur, self:desc(), self:now(), self.nEval))
	-- 5. uniques
	if tier.uniques then
		local n = self:uniquePhase()
		self:log(fmt("UNIQ accepted %d  %s t=%.0fs evals %d", n, self:desc(), self:now(), self.nEval))
		-- the rare slots around accepted uniques get one more improvement round
		if n > 0 then
			for _, s in ipairs(self.slotOrder) do
				if self:over(0.97) then break end
				self:improveSlot(s)
			end
			self:greedy(self.slotOrder, "post-unique", nil, self.opt.lazyEvals)
			self:log(fmt("IMPROVE post-unique %s t=%.0fs evals %d", self:desc(), self:now(), self.nEval))
		end
	end
	-- final report
	do
		local u = {}
		for k in pairs(self.unparsed or {}) do u[#u + 1] = k end
		table.sort(u)
		for _, k in ipairs(u) do self:log("UNPARSED\t" .. k) end
	end
	self:log("RESULT ", self:desc(), fmt(" t=%.0fs evals %d", self:now(), self.nEval))
	for _, s in ipairs(self.slotOrder) do
		self:log("ITEM ", s, ": ", self:itemText(self.state[s], s))
	end
	-- treeless jewels: keep the items in the list, unequip them and remove the temporary sockets
	if self.tmpSockets then
		local withJ = self:desc()
		local names = {}
		for _, nodeId in ipairs(self.tmpSockets) do
			local slot = build.itemsTab.sockets[nodeId]
			local item = self.genItems[slot.slotName]
			if item then
				names[#names + 1] = fmt("#%d %s", item.id, tostring(item.name))
				slot:SetSelItemId(0)
				self.genItems[slot.slotName] = nil
			end
			build.spec.allocNodes[nodeId] = nil
		end
		build.itemsTab:PopulateSlots()
		self:recalc()
		self:log(fmt("JEWELS treeless: %d in item list, unequipped: %s", #names, table.concat(names, "; ")))
		self:log("JEWELS with temp sockets: ", withJ)
		self:log("JEWELS without (saved):   ", self:desc())
	end
	return { score = self.cur, out = self.out, state = self.state, metric = self:metric(self.out), time = self:now(), evals = self.nEval, ctx = self }
end

return G
