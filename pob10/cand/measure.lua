-- measure.lua <tools> <out.tsv> <areaLevel> xml... : starter mapping metrics per build (headless PoB 1.0c)
-- per main skill: boss DPS (Pinnacle config), damage per use, uses/s, hits to kill a normal monster of <areaLevel>
-- (data.monsterLifeTable, no map mods), area radius, projectiles, chains, pierce, minion count, movement speed,
-- life/ES/EHP/resists, buttons pressed while mapping (non-persistent active skills in enabled groups), condition grade (cond.lua).
local B = dofile(arg[1] .. "/blib.lua"); B.init()
local C = dofile("C:/workspace/PoB10-work/cand/core.lua")
local E = dofile("C:/workspace/PoB10-work/cand/cond.lua")
local OUT, AL = arg[2], tonumber(arg[3]) or 79
local monLife = data.monsterLifeTable[AL]
local f = io.open(OUT, "w")
local H = { "file", "class", "asc", "skill", "bossDPS", "fullDPS", "perUse", "usesPerSec", "monLife", "hitsToKill", "aoeRadius", "proj", "chain", "pierce", "minions", "moveSpeed",
	"life", "es", "ehp", "fire", "cold", "light", "chaos", "buttons", "pressed", "grade", "condScore", "unmapped", "weaponBack", "why", "hitDPS", "ailDPS", "ailCritPct", "lifeMult", "minionLimit", "minionDPSAll", "moveUse" }
f:write(table.concat(H, "\t"), "\n")
local function n(x, d) if x == nil then return "" end return string.format("%." .. (d or 0) .. "f", x) end
local function unmapped(ge)
	local t, c = {}, 0
	for _, ss in ipairs(ge and ge.statSets or {}) do
		for _, s in ipairs(ss.stats or {}) do if not ((ss.statMap and ss.statMap[s]) or (ge.statMap and ge.statMap[s]) or data.skillStatMap[s]) then t[s] = true end end
	end
	for s in pairs(t) do if not s:match("^display_") and not s:match("^is_") and not s:match("movement_speed_.*performing_action") then c = c + 1 end end
	return c
end
for i = 4, #arg do
	local path = arg[i]
	local fh = io.open(path, "rb"); local x = fh:read("*a"); fh:close()
	local ok, err = pcall(function() loadBuildFromXML(x, "m"); build.configTab.input.enemyIsBoss = "Pinnacle"; B.calc() end)
	-- WEAPONFROM=<dir>: if the build has no Weapon 1 item (gear-gen 1.0c found no usable weapon), put back the plain weapon
	-- (and shield/off-hand) of the same-named skeleton XML from <dir>. Logged as weaponBack=1.
	local weaponBack = 0
	local wdir = os.getenv("WEAPONFROM")
	local w1 = build.itemsTab.slots["Weapon 1"]; local w1id = w1 and w1.selItemId
	if ok and wdir and not (w1id and w1id ~= 0 and build.itemsTab.items[w1id]) then
		local fn = path:match("[^/\\]+$")
		local of = io.open(wdir .. "/" .. fn, "rb")
		if of then
			local ox = of:read("*a"); of:close()
			local items = {}
			for id, raw in ox:gmatch('<Item id="(%d+)"[^>]*>(.-)</Item>') do items[id] = raw end
			for id, slot in ox:gmatch('<Slot itemId="(%d+)"[^>]-name="(Weapon [12])"') do
				if items[id] then
					local raw = items[id]:gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", '"'):gsub("&amp;", "&"):gsub("^%s+", "")
					raw = raw:gsub("<ModRange[^>]*/>", ""):gsub("\n%s*\n", "\n")
					local item = new("Item"):Item(raw)
					item:NormaliseQuality()
					build.itemsTab:AddItem(item, true)
					build.itemsTab.slots[slot]:SetSelItemId(item.id)
					weaponBack = weaponBack + 1
				end
			end
			build.itemsTab:PopulateSlots(); build.itemsTab:AddUndoState(); build.buildFlag = true; B.calc()
		end
	end
	if not ok then f:write(path, "\tLOADERR ", tostring(err):gsub("[\t\n]", " "), "\n") else
		local d, o, mo = C.metric()
		local env = build.calcsTab.mainEnv
		local ms = env.player.mainSkill
		-- Demon Magus: the socketed spell also shows up as a player skill the player never casts -> always use the minion side
		local isMagus = ms and ms.activeEffect.grantedEffect.id == "DemonMagusPlayer"
		local isMinion = mo and (isMagus or (mo.CombinedDPS or 0) > (o.CombinedDPS or 0))
		if isMagus then d = mo and mo.CombinedDPS or 0 end
		local src = isMinion and mo or o
		local perUse = src.AverageHit or src.AverageDamage or 0
		local speed = src.Speed or 0
		if isMinion then perUse = (src.AverageHit or src.AverageDamage or 0) end
		local htk = perUse > 0 and math.ceil(monLife / perUse) or 0
		-- buttons: enabled groups whose main active skill is not persistent/reserved (auras, buffs, minion summons stay up)
		local pressed = {}
		for _, sg in ipairs(build.skillsTab.socketGroupList) do
			if sg.enabled ~= false then
				for _, sk in ipairs(sg.displaySkillList or {}) do
					local t = sk.skillTypes or sk.activeEffect.grantedEffect.skillTypes or {}
					if not (t[SkillType.Persistent] or t[SkillType.HasReservation] or t[SkillType.Meta] and not t[SkillType.Triggerable]) and not sk.triggeredBy then
						pressed[#pressed + 1] = sk.activeEffect.grantedEffect.name
						break
					end
				end
			end
		end
		local ev = E.evaluate({})
		local res = function(k) return o[k .. "Resist"] end
		local row = { path:match("[^/\\]+$"), build.spec.curClassName, build.spec.curAscendClassName, ms and ms.activeEffect.grantedEffect.name or "?",
			n(d), n(o.FullDPS), n(perUse), n(speed, 2), n(monLife), n(htk), n(isMinion and mo.AreaOfEffectRadius or o.AreaOfEffectRadius), n(src.ProjectileCount), n(src.ChainMax), n(src.PierceCount),
			n(o.ActiveMinionLimit), n(o.EffectiveMovementSpeedMod, 2), n(o.Life), n(o.EnergyShield), n(o.TotalEHP), n(res("Fire")), n(res("Cold")), n(res("Lightning")), n(res("Chaos")),
			tostring(#pressed), table.concat(pressed, ","), tostring(ev.grade), n(ev.score), tostring(unmapped(ms and ms.activeEffect.grantedEffect)), tostring(weaponBack),
			(table.concat(ev.why or {}, " ;; "):gsub("[\t\n]", " ")),
			n(src.TotalDPS), n((src.BleedDPS or 0) + (src.PoisonDPS or 0) + (src.IgniteDPS or 0)),
			n(src.BleedStackPotential and src.CritChance and 100 * (1 - (1 - src.CritChance / 100) ^ math.max(src.BleedStackPotential, 1)) or nil),
			-- lifeMult: one use kills a monster with this many times a normal area-level monster's life (no rarity data found for magic/rare)
			n(perUse / monLife, 2),
			-- PoB minion DPS is ONE minion (FullDPS count = gem count field, CalcDefence.lua:149); limit x one = upper bound
			n(isMinion and o.ActiveMinionLimit or nil), n(isMinion and (mo.CombinedDPS or 0) * (o.ActiveMinionLimit or 1) or nil),
			tostring(ms and (ms.skillTypes[SkillType.UsableWhileMoving] and "yes" or "no") or "") }
		f:write(table.concat(row, "\t"), "\n"); f:flush()
		print(string.format("%s | %s | %s | boss %s perUse %s htk %s aoe %s buttons %d %s", row[1], row[3], row[4], row[5], row[7], row[10], row[11], #pressed, tostring(ev.grade)))
	end
end
f:close()
