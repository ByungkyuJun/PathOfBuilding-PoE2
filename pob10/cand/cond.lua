-- cond.lua — conditional-damage evaluation of the loaded build's main skill (headless PoB)
-- library: local E = dofile(".../cond.lua"); local r = E.evaluate(opts)
-- opts: k1 (manual 1-step coef, default 0.75), kN (manual multi-step/timing, default 0.5),
--       buildupUptime (semi uptime for boss buildup conditions: freeze/immobilise/armour break, default 0.5),
--       fullLifeUptime (0.8), prepActions (actions spent per preparation, default 1)
local R = dofile("C:/workspace/PoB10-work/cand/condrules.lua")
local E = { R = R }

local function recalc() build.configTab:BuildModList(); build.buildFlag = true; runCallback("OnFrame") end
E.recalc = recalc
local function metric()
	local o = build.calcsTab.mainOutput or {}
	local env = build.calcsTab.mainEnv
	local mo = env and env.minion and env.minion.output
	local v = o.CombinedDPS or 0
	if mo and (mo.CombinedDPS or 0) > v then return mo.CombinedDPS, mo end
	return v, o
end
E.metric = metric

-- main skill gem instance in the main socket group whose effects include ge
local function findGem(ge)
	local g = build.skillsTab.socketGroupList[build.mainSocketGroup]
	if not g then return end
	for _, gem in ipairs(g.gemList) do
		local gd = gem.gemData
		if gd and gd.grantedEffect then
			if gd.grantedEffect == ge then return gem, g end
			for _, a in ipairs(gd.additionalGrantedEffects or {}) do if a == ge or a.id == ge.id then return gem, g end end
		end
	end
	return nil, g
end
local function setStatSet(gem, ge, si)
	gem.statSet = gem.statSet or {}; gem.statSetCalcs = gem.statSetCalcs or {}
	gem.statSet[ge.id] = si; gem.statSetCalcs[ge.id] = si
end

-- text of allocated passives (tree + ascendancy) and equipped items, lower-cased
local function buildText()
	local t = {}
	for _, node in pairs(build.spec.allocNodes or {}) do for _, s in ipairs(node.sd or {}) do t[#t + 1] = s end end
	for _, slot in pairs(build.itemsTab.slots or {}) do
		local id = slot.selItemId
		local it = id and id > 0 and build.itemsTab.items[id]
		if it and not slot.nodeId then
			for _, list in ipairs({ it.implicitModLines or {}, it.explicitModLines or {}, it.enchantModLines or {}, it.runeModLines or {} }) do
				for _, ml in ipairs(list) do t[#t + 1] = ml.line end
			end
		end
	end
	return table.concat(t, "\n"):lower()
end

-- every enabled active skill in the build except the main one: { name, ge, group }
local function otherSkills(mainGe)
	local list = {}
	for gi, g in ipairs(build.skillsTab.socketGroupList) do
		if g.enabled ~= false then
			for _, gem in ipairs(g.gemList) do
				local gd = gem.enabled ~= false and gem.gemData
				if gd and gd.grantedEffect and not gd.grantedEffect.support then
					local effs = { gd.grantedEffect }
					for _, a in ipairs(gd.additionalGrantedEffects or {}) do effs[#effs + 1] = a end
					for _, ge in ipairs(effs) do
						if ge ~= mainGe and ge.id ~= mainGe.id then list[#list + 1] = { name = ge.name or gd.name, ge = ge, group = gi, groupObj = g } end
					end
				end
			end
		end
	end
	return list
end
local function geStatText(ge)
	local t = { (ge.description or ""):lower() }
	for _, ss in ipairs(ge.statSets or {}) do
		for _, s in ipairs(ss.stats or {}) do t[#t + 1] = s:lower() end
		for _, s in ipairs(ss.constantStats or {}) do t[#t + 1] = s[1]:lower() end
	end
	return table.concat(t, " ")
end
E.geStatText = geStatText

-- charges a generator gives against a unique (boss) enemy, from its stats; nil if it is not a generator of that charge
local function chargesVsUnique(ge, kind)
	local best
	for _, ss in ipairs(ge.statSets or {}) do
		for _, s in ipairs(ss.constantStats or {}) do
			local n = s[1]:lower()
			if n:find(kind .. "_charge", 1, true) and (n:find("grant") or n:find("gain") or n:find("generate")) and not n:find("normal_and_magic") then
				local v = tonumber(s[2]) or 1
				if n:find("unique") or not best then best = math.max(best or 0, v) end
			end
		end
		for _, n in ipairs(ss.stats or {}) do
			n = n:lower()
			if n:find(kind .. "_charge", 1, true) and (n:find("grant") or n:find("gain") or n:find("generate")) then best = best or 1 end
		end
	end
	return best
end
E.chargesVsUnique = chargesVsUnique

-- means for a condition class. returns where ("self"|"other"|"passive"|"none"), evidence text, info (n per prep, prep skill)
function E.means(cls, mainGe, out, others, btext, opts)
	local st = geStatText(mainGe)
	local function otherWith(pred) for _, s in ipairs(others) do if pred(s.ge, geStatText(s.ge)) then return s end end end
	local charge = cls:match("^charge_(%a+)$")
	if charge then
		local kinds = charge == "any" and { "frenzy", "power", "endurance" } or { charge }
		-- generator: stats (skill_grant_X_..._charges) or description ("grants you a Power Charge", "gain a Frenzy Charge");
		-- generators that need a kill/cull give nothing against a single boss
		local function gen(ge, k)
			local n = chargesVsUnique(ge, k)
			local d = (ge.description or ""):lower()
			local hit = n or d:find("grants? you an? " .. k .. " charge") or d:find("gain an? " .. k .. " charge") or d:find("gain " .. k .. " charges")
				or d:find("granting an? " .. k .. " charge") or d:find("grant you an? " .. k .. " charge")
			if not hit then return nil end
			local killOnly = d:find("kill") or d:find("cull")
			if killOnly and not n then return nil, "처치/컬링 조건" end
			if killOnly and n then return n, "처치 시(보스 상대 " .. n .. "개)" end
			return n or 1
		end
		for _, k in ipairs(kinds) do
			local n = gen(mainGe, k)
			if n then return "self", "주 스킬이 " .. k .. " 충전 생성", { n = n } end
		end
		local killNote
		for _, k in ipairs(kinds) do
			for _, s in ipairs(others) do
				local n, note = gen(s.ge, k)
				if n then return "other", s.name .. " 로 " .. k .. " 충전 생성(" .. (note or ("1회당 " .. n .. "개")) .. ")", { n = n, prep = s } end
				if note then killNote = s.name .. ": " .. note end
			end
		end
		-- supports in the main group (e.g. combo -> power charge)
		local g = build.skillsTab.socketGroupList[build.mainSocketGroup]
		for _, k in ipairs(kinds) do
			for _, gem in ipairs(g and g.gemList or {}) do
				local gd = gem.enabled ~= false and gem.gemData
				local d = gd and gd.grantedEffect and gd.grantedEffect.support and (gd.grantedEffect.description or ""):lower() or ""
				if d:find("gain " .. k .. " charge") or d:find("gain an? " .. k .. " charge") or d:find(k .. " charges based on") then return "self", "주 그룹 보조 " .. gd.name .. " 가 " .. k .. " 충전 생성", { n = 1 } end
			end
		end
		for _, k in ipairs(kinds) do
			for line in btext:gmatch("[^\n]+") do
				-- a real generator line: "gain a Power Charge ...", "gain Power Charges ...", "grants a Frenzy Charge ..."
				-- not a condition ("if you've gained ... recently"), not a conversion ("instead of"), not kill-based
				local gen = line:find("gain an? " .. k .. " charge") or line:find("gain " .. k .. " charges") or line:find("grants? you an? " .. k .. " charge") or line:find("grants? an? " .. k .. " charge")
				if gen and not line:find("kill") and not line:find("if you") and not line:find("recently") and not line:find("instead") and not line:find("additional") then return "passive", "패시브/장비: " .. line, {} end
			end
		end
		return "none", "충전 생성 수단 없음" .. (killNote and (" (" .. killNote .. ")") or ""), {}
	end
	if cls == "freeze" or cls == "shock" or cls == "ignite" or cls == "bleed" or cls == "ailment" then
		local key = ({ freeze = "Freeze", shock = "Shock", ignite = "Ignite", bleed = "Bleed", ailment = "Poison" })[cls]
		local elem = ({ freeze = "cold", shock = "lightning", ignite = "fire", bleed = "physical", ailment = "chaos" })[cls]
		local selfChance = (out[key .. "ChanceOnHit"] or 0) + (out[key .. "ChanceOnCrit"] or 0) + (cls == "bleed" and (out.BleedChanceOnHit or out.BleedChance or 0) or 0)
		local never = st:find("never_" .. (cls == "freeze" and "freeze" or cls), 1, true) or (cls == "freeze" and st:find("never_freeze", 1, true))
		if not never and selfChance > 0 then
			-- per-hit chance -> uptime on one target: 1 - (1-p)^(hits during one ailment duration)
			local dur = out[key .. "Duration"] or ((cls == "ailment") and 2 or 4)
			local hits = math.max(1, (out.Speed or 1) * dur)
			local up = 1 - (1 - math.min(1, selfChance / 100)) ^ hits
			return "self", string.format("주 스킬 %s 확률 %.0f%% × 지속 %.1f초 동안 %.1f회 적중 → 가동률 %.2f", key, selfChance, dur, hits, up), { uptime = up }
		end
		local s = otherWith(function(ge, txt)
			local ty = cls == "freeze" and "Cold" or cls == "shock" and "Lightning" or cls == "ignite" and "Fire" or cls == "bleed" and "Physical" or "Chaos"
			return R.hasType(ge, ty) and (R.hasType(ge, "Damage") or R.hasType(ge, "Attack")) and not txt:find("never_" .. (cls == "freeze" and "freeze" or cls), 1, true)
		end)
		if s then return "other", s.name .. " 로 " .. key .. " 부여", { n = 1, prep = s } end
		if btext:find(key:lower(), 1, true) then return "passive", "패시브/장비에 " .. key .. " 언급", {} end
		return "none", key .. " 부여 수단 없음", {}
	end
	if cls == "immobilise" or cls == "armourbreak" then
		local s = otherWith(function(ge, txt) return txt:find("daze") or txt:find("pin") or txt:find("freeze") or txt:find("armour_break") or txt:find("break armour") end)
		if R.hasType(mainGe, "Attack") or R.hasType(mainGe, "Damage") then return "self", "주 스킬 적중의 누적(보스 상대 가동률 " .. opts.buildupUptime .. ")", { uptime = opts.buildupUptime } end
		if s then return "other", s.name, { n = 1, prep = s } end
		return "none", "수단 없음", {}
	end
	if cls == "infusion" then
		local el = opts.infElem
		local s = otherWith(function(ge, txt)
			local d = (ge.description or ""):lower()
			if el and (d:find("behind an? " .. el .. " infusion") or d:find(el .. " infusion remnant")) then return true end
			if d:find("an infusion remnant") or d:find("create an infusion") then return true end
			if not el and (R.hasType(ge, "GeneratesInfusion") or d:find("infusion remnant", 1, true)) then return true end
		end)
		if s then return "other", s.name .. " 가 주입 잔재 생성(줍기 필요)", { n = 1, prep = s } end
		if btext:find("infusion", 1, true) or btext:find("remnant", 1, true) then return "passive", "패시브/장비가 잔재/주입 생성(줍기 필요)", {} end
		return "none", "주입 생성 수단 없음", {}
	end
	if cls == "whirlwind" then
		local s = otherWith(function(ge, txt) return (ge.name or ""):find("Whirling") or txt:find("whirlwind") end)
		if s then return "other", s.name .. " 여러 번 후 사용", { n = 1, prep = s, prepActions = 3 } end
		return "none", "회오리 생성 스킬 없음", {}
	end
	if cls == "timing" then return "self", "사람이 타이밍을 맞춰야 함", {} end
	if cls == "glory" or cls == "combo" then
		if st:find("generates", 1, true) and st:find(cls, 1, true) then return "self", "주 스킬이 " .. cls .. " 생성", {} end
		local s = otherWith(function(ge, txt) return txt:find(cls, 1, true) or (cls == "combo" and R.hasType(ge, "Attack")) end)
		if s then return "other", s.name .. " 로 " .. cls .. " 누적", { n = 1, prep = s } end
		return "none", cls .. " 누적 수단 없음", {}
	end
	if cls == "rage" then
		if btext:find("rage", 1, true) then return "passive", "패시브/장비로 분노 획득", { uptime = 1 } end
		local s = otherWith(function(ge) return R.hasType(ge, "Warcry") end)
		if s then return "other", s.name, { n = 1, prep = s } end
		return "none", "분노 획득 수단 없음", {}
	end
	if cls == "empowered" then
		local s = otherWith(function(ge) return R.hasType(ge, "Warcry") end)
		if s then return "other", s.name .. " (함성) 사용 후", { n = 1, prep = s } end
		return "none", "함성 없음", {}
	end
	if cls == "parry" then
		local s = otherWith(function(ge) return (ge.name or ""):find("Parry") or (ge.name or ""):find("Shield") end)
		if s then return "other", s.name, { n = 1, prep = s } end
		return "none", "패리 스킬 없음", {}
	end
	if cls == "curse" or cls == "exposure" then
		local g = build.skillsTab.socketGroupList[build.mainSocketGroup]
		for _, gem in ipairs(g and g.gemList or {}) do
			local n = (gem.gemData and gem.gemData.name or ""):lower()
			if gem.enabled ~= false and n:find(cls, 1, true) then return "self", "주 스킬 그룹의 " .. n, { uptime = 1 } end
		end
		local s = otherWith(function(ge, txt) return (cls == "curse" and R.hasType(ge, "AppliesCurse")) or txt:find(cls, 1, true) end)
		if s then
			-- curse/exposure applied by an aura or a meta trigger needs no action
			local gname = {}
			for _, gem in ipairs(s.groupObj and s.groupObj.gemList or {}) do gname[#gname + 1] = gem.gemData and gem.gemData.name or "" end
			local joined = table.concat(gname, ","):lower()
			if joined:find("blasphemy") or joined:find("on block") or joined:find("cast on") or R.hasType(s.ge, "Aura") or R.hasType(s.ge, "Persistent") then return "passive", s.name .. " (자동 적용: " .. joined .. ")", {} end
			return "other", s.name .. " 직접 시전", { n = 1, prep = s }
		end
		if btext:find(cls, 1, true) then return "passive", "패시브/장비가 " .. cls .. " 적용", {} end
		return "none", cls .. " 수단 없음", {}
	end
	if cls == "kill" then return "none", "보스 1마리 상대 처치 조건 불가", {} end
	if cls == "lowlife" then
		if (out.LifeUnreservedPercent or 100) <= 50 then return "passive", string.format("생명력 예약으로 상시 낮은 생명력(%.0f%%)", out.LifeUnreservedPercent or 0), {} end
		return "self", "낮은 생명력 유지가 수동", {}
	end
	if cls == "fulllife" then return "self", "최대 생명력 유지", { uptime = opts.fullLifeUptime } end
	if cls == "stages" or cls == "demon" or cls == "seqlabel" then return "self", "주 스킬 사용 중 누적", {} end
	return "self", "미분류", {}
end

local function gradeOf(cls, where, info, opts)
	local c = R.CLASS[cls] or R.CLASS.unknown
	if where == "none" then return "unmet", 0 end
	local g = c[where] or "manual1"
	if g == "semi" then return "semi", info.uptime or 1 end
	return g, R.K[g]
end
local GRADE_RANK = { auto = 0, semi = 1, manual1 = 2, manualN = 3, unmet = 4 }
E.GRADE_RANK = GRADE_RANK

-- main entry. Build must be loaded and calculated.
function E.evaluate(opts)
	opts = opts or {}
	R.setK(opts.k1 or 0.75, opts.kN or 0.5)
	opts.buildupUptime = opts.buildupUptime or 0.5
	opts.fullLifeUptime = opts.fullLifeUptime or 0.8
	opts.prepActions = opts.prepActions or 1
	recalc()
	local env = build.calcsTab.mainEnv
	local sk = env and env.player.mainSkill
	if not sk or not sk.activeEffect then return { err = "no main skill" } end
	local ge = sk.activeEffect.grantedEffect
	local gem = findGem(ge)
	local res = { skill = ge.name, sets = {}, conds = {}, why = {} }
	local authorDPS = metric()
	res.authorDPS = authorDPS
	local inp = build.configTab.input
	local cls = R.classify(ge)
	res.cls = cls
	local others = otherSkills(ge)
	-- stage 1 (skeleton): any skill in the game can be added as the set-up skill
	if opts.pool then for _, x in ipairs(opts.pool) do if x.ge ~= ge and x.ge.id ~= ge.id then others[#others + 1] = x end end end
	local btext = buildText()

	-- active condition configs, grouped by class
	local cfgByClass, saved = {}, {}
	for k, spec in pairs(R.CONFIG) do
		local v = inp[k]
		if v ~= nil and v ~= spec[2] and v ~= false and v ~= 0 then
			cfgByClass[spec[1]] = cfgByClass[spec[1]] or {}
			cfgByClass[spec[1]][k] = v; saved[k] = v
		end
	end
	local function setClasses(on)
		for k, v in pairs(saved) do
			local c = R.CONFIG[k][1]
			if on[c] then inp[k] = v else inp[k] = R.CONFIG[k][2] end
		end
		recalc()
	end
	local skillOn = {}
	for _, c in ipairs(cls.skillCls) do skillOn[c] = true end

	-- 1. stat sets, each evaluated with only its own (and skill-wide) condition configs on
	local origSet = gem and gem.statSet and gem.statSet[ge.id]
	local nsets = #(ge.statSets or {})
	for si = 1, math.max(nsets, 1) do
		local e = cls.sets[si] or { label = "?", kind = "base", cls = {} }
		local on = {}
		if e.kind == "cond" then for _, c in ipairs(e.cls) do on[c] = true end end
		if gem and nsets > 1 then setStatSet(gem, ge, si) end
		setClasses(on)
		local d, o = metric()
		res.sets[si] = { label = e.label, kind = e.kind, cls = e.cls, dps = d, speed = (o.Speed or 0) > 0 and o.Speed or 1 }
		if si == 1 then res.out = {}; for k, v in pairs(build.calcsTab.mainOutput or {}) do if type(v) == "number" then res.out[k] = v end end end
	end
	if gem and nsets > 1 then setStatSet(gem, ge, origSet or 1) end

	-- 2. clean (no condition configs) for the chosen set, then each class alone
	setClasses({})
	local clean = metric()
	res.cleanDPS = clean
	local classes = {}
	for c in pairs(cfgByClass) do classes[c] = true end
	for c in pairs(skillOn) do classes[c] = true end
	for _, e in ipairs(cls.sets) do if e.kind == "cond" then for _, c in ipairs(e.cls) do classes[c] = true end end end
	-- 3. means and grades per class
	local out = res.out or {}
	for _, e in ipairs(cls.sets) do if e.infElem then opts.infElem = e.infElem end end
	opts.infElem = opts.infElem or cls.infElem
	for c in pairs(classes) do
		local where, ev, info = E.means(c, ge, out, others, btext, opts)
		local g, coef = gradeOf(c, where, info, opts)
		res.conds[c] = { where = where, why = ev, grade = g, coef = coef, info = info }
	end
	-- configured conditions, measured on the author's stat set: all met classes on (D_met), then leave one out.
	-- classes that a conditional stat set already accounts for are left to step 4.
	local onCondSet = {}
	for _, e in ipairs(cls.sets) do if e.kind == "cond" then for _, x in ipairs(e.cls) do onCondSet[x] = true end end end
	local met = {}
	for c in pairs(cfgByClass) do if not onCondSet[c] and res.conds[c].grade ~= "unmet" then met[c] = true end end
	setClasses(met)
	local dMet = metric()
	local cfgGain = {}
	for c in pairs(cfgByClass) do
		if not onCondSet[c] then
			local on = {}; for x in pairs(met) do on[x] = true end
			if met[c] then on[c] = nil; setClasses(on); local d = metric(); cfgGain[c] = d > 0 and dMet / d or (dMet > 0 and math.huge or 1)
			else on[c] = true; setClasses(on); cfgGain[c] = dMet > 0 and metric() / dMet or 1 end
			res.conds[c].gain = cfgGain[c]
		end
	end
	for k, v in pairs(saved) do inp[k] = v end
	recalc()
	res.metDPS = dMet

	-- 4. stat-set score: base (best unconditional), sequence rotation, conditional sets with preparation
	local base, baseLabel = 0, "-"
	for i, s in ipairs(res.sets) do
		if s.kind == "base" and s.dps > base then base, baseLabel = s.dps, s.label end
	end
	local rot, score, why = base, base, { string.format("기본 세트 '%s' %.0f", baseLabel, base) }
	if cls.seq then
		local num, den, parts = 0, 0, {}
		for idx, cnt in pairs(cls.seq.counts) do
			local s = res.sets[idx]
			if s then num = num + cnt * s.dps / s.speed; den = den + cnt / s.speed; parts[#parts + 1] = cnt .. "x" .. s.label end
		end
		if den > 0 then
			base = num / den; rot = base; score = base
			why = { string.format("연속 타격 주기 %d타(%s) 순환 %.0f", cls.seq.cycle, table.concat(parts, "+"), base) }
		end
	end
	local worst = "auto"
	for i, s in ipairs(res.sets) do
		if s.kind == "cond" and s.dps > base then
			-- the set needs all its classes; the weakest means decides, coefficients multiply
			local coef, g, n, prepActs, ev = 1, "auto", 1, 0, {}
			for _, c in ipairs(s.cls) do
				local cd = res.conds[c]
				if cd then
					coef = coef * cd.coef
					if GRADE_RANK[cd.grade] > GRADE_RANK[g] then g = cd.grade end
					if cd.where == "other" then
						n = math.max(n, cd.info.n or 1)
						prepActs = math.max(prepActs, (cd.info.prepActions or opts.prepActions))
					end
					ev[#ev + 1] = c .. ":" .. cd.grade .. "(" .. cd.why .. ")"
				end
			end
			-- rotation: (prep damage + n empowered uses) / (prep time + n use time); prep damage counted as 0
			local tUse = 1 / s.speed
			local tPrep = prepActs * (1 / (res.sets[1] and res.sets[1].speed or s.speed))
			local r = s.dps * (n * tUse) / (tPrep + n * tUse)
			local sc = base + math.max(0, r - base) * coef
			if r > rot then rot = r end
			if sc > score then score = sc; worst = g end
			why[#why + 1] = string.format("조건 세트 '%s' %.0f → 순환 %.0f (준비 %d회/사용 %d회) × 계수 %.2f [%s]", s.label, s.dps, r, prepActs, n, coef, table.concat(ev, "; "))
		end
	end
	-- 5. configured conditions (author's config) on top of the stat-set score
	-- met classes count fully in D_met; scale back each by its coefficient (score) or uptime (rotation)
	local factorRot, factorScore = (clean > 0 and dMet / clean or 1), (clean > 0 and dMet / clean or 1)
	if clean <= 0 and dMet > 0 then
		-- the skill deals nothing without its conditions: the met-condition DPS is the starting point
		score, rot, base = dMet, dMet, 0
		why[#why + 1] = string.format("조건 없이는 피해 0 → 조건 충족 시 %.0f 에서 시작", dMet)
	end
	for c, gain in pairs(cfgGain) do
		local cd = res.conds[c]
		if gain == math.huge then
			local up = (cd.grade == "semi") and cd.coef or 1
			factorRot = factorRot * up; factorScore = factorScore * cd.coef
			if GRADE_RANK[cd.grade] > GRADE_RANK[worst] then worst = cd.grade end
			why[#why + 1] = string.format("필수 조건 %s (없으면 피해 0) → %s 계수 %.2f (%s)", c, cd.grade, cd.coef, cd.why)
		elseif gain > 1.005 then
			if met[c] then
				local up = (cd.grade == "semi") and cd.coef or 1
				factorRot = factorRot * (1 + (gain - 1) * up) / gain
				factorScore = factorScore * (1 + (gain - 1) * cd.coef) / gain
				if GRADE_RANK[cd.grade] > GRADE_RANK[worst] and gain > 1.05 then worst = cd.grade end
				why[#why + 1] = string.format("설정 조건 %s x%.2f → %s 계수 %.2f (%s)", c, gain, cd.grade, cd.coef, cd.why)
			else
				why[#why + 1] = string.format("설정 조건 %s x%.2f → 수단 없음, 제외 (%s)", c, gain, cd.why)
			end
		end
	end
	for c in pairs(onCondSet) do if cfgByClass[c] then why[#why + 1] = "설정 조건 " .. c .. " 는 조건 세트에서 반영" end end
	-- skill-wide conditions with no config switch and no stat set of their own (e.g. Twister's whirlwind): grade only
	for c in pairs(skillOn) do
		if not cfgGain[c] then
			local onSet = false
			for _, e in ipairs(cls.sets) do for _, x in ipairs(e.cls) do if x == c then onSet = true end end end
			local cd = res.conds[c]
			if not onSet and cd then why[#why + 1] = string.format("스킬 조건 %s: %s (%s) — PoB 설정 스위치 없음, 피해 영향 미측정", c, cd.grade, cd.why) end
		end
	end
	-- the stat-set part was measured in a config with only that set's classes on; rescale to clean
	local setRef = 0
	for _, s in ipairs(res.sets) do if s.kind ~= "cond" then setRef = math.max(setRef, s.dps) end end
	res.baseDPS = base
	-- the player can always ignore a condition: never below the unconditional base
	res.rotDPS = math.max(rot * factorRot, base)
	res.score = math.max(score * factorScore, base)
	res.grade = worst
	res.why = why
	return res
end

function E.format(tag, r)
	if r.err then return tag .. "\tERR\t" .. r.err end
	local sets = {}
	for i, s in ipairs(r.sets) do sets[#sets + 1] = string.format("%d:%s[%s%s]=%.0f", i, s.label, s.kind, #s.cls > 0 and ("/" .. table.concat(s.cls, "+")) or "", s.dps) end
	local conds = {}
	for c, cd in pairs(r.conds) do conds[#conds + 1] = string.format("%s=%s/%s%s", c, cd.grade, cd.where, cd.gain and string.format("/x%.2f", cd.gain) or "") end
	table.sort(conds)
	return table.concat({ tag, r.skill, string.format("%.0f", r.authorDPS), string.format("%.0f", r.baseDPS), string.format("%.0f", r.rotDPS), r.grade, string.format("%.0f", r.score),
		table.concat(sets, " "), table.concat(conds, " "), table.concat(r.why, " || ") }, "\t")
end
return E
