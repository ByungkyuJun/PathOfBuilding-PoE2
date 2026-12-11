-- condrules.lua — data-driven classification of skill conditions (PoB 1.0c data)
-- Used by gen.lua (stage 1, skeleton builds) and cond.lua (full builds).
-- Grades: "auto" (meta/passive/aura supplies it, coef 1.0), "semi" (filled while using the main skill, coef = uptime),
--         "manual1" (one extra skill/action, coef K1), "manualN" (several steps or timing, coef KN), "unmet" (no means, coef 0).
local R = {}
R.K = { auto = 1.0, semi = 1.0, manual1 = 0.75, manualN = 0.5, unmet = 0 }
function R.setK(k1, kn) if k1 then R.K.manual1 = k1 end if kn then R.K.manualN = kn end end

local typeName = {}
for k, v in pairs(SkillType) do typeName[v] = k end
R.typeName = typeName
local function hasType(ge, n) return ge.skillTypes and ge.skillTypes[SkillType[n]] end
R.hasType = hasType

-- condition classes: what the condition needs and the default grade when the means is
--   self  (the main skill itself supplies it), other (another skill in the build), passive (tree/item/ascendancy text), none
R.CLASS = {
	charge_frenzy    = { ko = "격분 충전 소모", self = "semi", other = "manual1", passive = "auto" },
	charge_power     = { ko = "권능 충전 소모", self = "semi", other = "manual1", passive = "auto" },
	charge_endurance = { ko = "인내 충전 소모", self = "semi", other = "manual1", passive = "auto" },
	charge_any       = { ko = "충전 소모", self = "semi", other = "manual1", passive = "auto" },
	freeze           = { ko = "적 빙결(소모)", self = "semi", other = "manual1", passive = "auto" },
	shock            = { ko = "적 감전(소모)", self = "semi", other = "manual1", passive = "auto" },
	ignite           = { ko = "적 점화(소모)", self = "semi", other = "manual1", passive = "auto" },
	bleed            = { ko = "적 출혈(소모)", self = "semi", other = "manual1", passive = "auto" },
	immobilise       = { ko = "적 이동불가/기절/현혹", self = "semi", other = "manual1", passive = "auto" },
	armourbreak      = { ko = "방어구 완전 파괴 소모", self = "semi", other = "manual1", passive = "auto" },
	infusion         = { ko = "원소 주입 소모(잔재 줍기)", self = "manual1", other = "manual1", passive = "manual1" },
	glory            = { ko = "영광 소모", self = "semi", other = "manual1", passive = "auto" },
	combo            = { ko = "콤보 스택", self = "semi", other = "manual1", passive = "auto" },
	rage             = { ko = "분노", self = "semi", other = "manual1", passive = "semi" },
	parry            = { ko = "패리 후 소모", self = "manual1", other = "manual1", passive = "manual1" },
	empowered        = { ko = "함성 강화", self = "manual1", other = "manual1", passive = "auto" },
	whirlwind        = { ko = "회오리(선행 스킬 여러 번)", self = "manualN", other = "manualN", passive = "manualN" },
	timing           = { ko = "완벽한 타이밍", self = "manualN", other = "manualN", passive = "manualN" },
	wet              = { ko = "젖음", self = "semi", other = "manual1", passive = "auto" },
	kill             = { ko = "처치 조건(보스 1마리 상대 0)", self = "unmet", other = "unmet", passive = "unmet" },
	lowlife          = { ko = "낮은 생명력", self = "manualN", other = "manualN", passive = "auto" },
	fulllife         = { ko = "최대 생명력", self = "semi", other = "semi", passive = "semi" },
	curse            = { ko = "저주", self = "semi", other = "manual1", passive = "auto" },
	exposure         = { ko = "노출", self = "semi", other = "manual1", passive = "auto" },
	ailment          = { ko = "상태이상 걸린 적", self = "semi", other = "manual1", passive = "auto" },
	stages           = { ko = "채널링/단계 누적", self = "semi", other = "semi", passive = "semi" },
	demon            = { ko = "악마 형상 스택", self = "semi", other = "semi", passive = "semi" },
	seqlabel         = { ko = "연속 타격 마지막(주기 정보 없음)", self = "semi", other = "semi", passive = "semi" },
	unknown          = { ko = "미분류 조건", self = "manual1", other = "manual1", passive = "manual1" },
}

-- stat-set label keywords -> class (checked case-insensitively, first match wins)
R.LABEL = {
	{ "frenzy%-charged", "charge_frenzy" }, { "power%-charged", "charge_power" }, { "endurance%-charged", "charge_endurance" },
	{ "lightning%-charged", "charge_any" },
	{ "vs frozen", "freeze" }, { "icy blast", "freeze" }, { "vs dazed", "immobilise" }, { "vs immobil", "immobilise" },
	{ "%-infused", "infusion" }, { "perfect", "timing" }, { "enraged", "rage" }, { "empowered", "empowered" },
	{ "tempest shockwave", "timing" },
	{ "final strike", "seqlabel" }, { "third strike", "seqlabel" }, { "fourth strike", "seqlabel" }, { "final burst", "seqlabel" },
}
-- stats in a stat set -> class
R.STAT = {
	{ "^perfectly_timed$", "timing" },
	{ "^active_skill_consumes_a_%a+_infusion$", "infusion" },
	{ "^zero_projectiles_if_no_power_charges$", "charge_power" },
	{ "_when_charged$", "charge_power" },
	{ "twister_consumes_wind_storm", "whirlwind" },
	{ "^active_skill_requires_x_glory$", "glory" },
	{ "^active_skill_required_number_of_combo_stacks$", "combo" },
	{ "_when_wet$", "wet" },
	{ "_vs_immobilised_enemies$", "immobilise" },
	{ "^base_consume_enemy_freeze_on_hit$", "freeze" },
	{ "^base_consume_enemy_shock_on_hit$", "shock" },
	{ "^consume_parried_on_hit$", "parry" },
	{ "_if_consumed_fire_infusion$", "infusion" },
	{ "damage_%+%%_final_per_stage$", "stages" },
	{ "_per_whirling_slash_stage$", "whirlwind" },
}
-- skill types (whole skill) -> class
R.TYPE = {
	{ "SkillConsumesFreeze", "freeze" }, { "SkillConsumesShock", "shock" }, { "SkillConsumesIgnite", "ignite" },
	{ "SkillConsumesBleeding", "bleed" }, { "SkillConsumesFrenzyChargesOnUse", "charge_frenzy" },
	{ "SkillConsumesPowerChargesOnUse", "charge_power" }, { "SkillConsumesEnduranceChargesOnUse", "charge_endurance" },
	{ "ConsumesRage", "rage" }, { "ConsumesFullyBrokenArmour", "armourbreak" }, { "SkillConsumesParried", "parry" },
	{ "ComboStacking", "combo" },
	-- 1.0 types (absent in 0.5 data: hasType just returns false there)
	{ "ConsumesInfusion", "infusion" }, { "SkillConsumesPoison", "ailment" }, { "SkillConsumesDazed", "immobilise" },
}
-- stats that mark a stat set as part of an in-skill strike sequence
R.SEQ_STATS = { "is_final_strike", "statset_index_for_second_animation_combo_index", "statset_index_for_third_animation_combo_index",
	"statset_index_for_fourth_animation_combo_index", "statset_index_for_fifth_animation_combo_index", "statset_index_for_final_animation_combo_index" }

local function allStats(ss)
	local t = {}
	for _, s in ipairs(ss.stats or {}) do t[s:lower()] = true end
	for _, s in ipairs(ss.constantStats or {}) do t[s[1]:lower()] = s[2] or true end
	return t
end
R.allStats = allStats

-- classify each stat set of a granted effect.
-- returns { sets = { [i] = { label, kind = "base"|"seq"|"cond", cls = {class...}, why = {...} } }, skillCls = {class...}, seq = {...} }
function R.classify(ge)
	local res = { sets = {}, skillCls = {}, seq = nil }
	for _, rule in ipairs(R.TYPE) do if hasType(ge, rule[1]) then res.skillCls[#res.skillCls + 1] = rule[2] end end
	local sets = ge.statSets or {}
	local st1 = sets[1] and allStats(sets[1]) or {}
	local seqPos = {}
	for i, ss in ipairs(sets) do
		local st = allStats(ss)
		local label = tostring(ss.label or "")
		local e = { label = label, kind = "base", cls = {}, why = {} }
		local ll = label:lower()
		e.labelCls = {}
		for _, rule in ipairs(R.LABEL) do
			if ll:find(rule[1]) then e.cls[#e.cls + 1] = rule[2]; e.labelCls[rule[2]] = true; e.why[#e.why + 1] = "label '" .. label .. "'"; break end
		end
		for name in pairs(st) do
			for _, rule in ipairs(R.STAT) do
				if name:find(rule[1]) then
					-- a stat present in every set of the skill is a skill-wide condition, not specific to this set
					e.cls[#e.cls + 1] = rule[2]; e.why[#e.why + 1] = "stat " .. name
				end
			end
		end
		-- in-skill sequence (Normal / Third / Fourth / Final strike)
		for _, s in ipairs(R.SEQ_STATS) do
			if st[s] ~= nil then
				local pos = s:match("for_(%a+)_animation")
				if pos and type(st[s]) == "number" then seqPos[pos] = st[s] + 1 end
				if s == "is_final_strike" then e.final = true end
			end
		end
		if #e.cls > 0 then e.kind = "cond" end
		res.sets[i] = e
	end
	-- dedupe classes
	for _, e in ipairs(res.sets) do
		local seen, t = {}, {}
		for _, c in ipairs(e.cls) do if not seen[c] then seen[c] = true; t[#t + 1] = c end end
		e.cls = t
		if #t == 0 then e.kind = "base" end
	end
	-- a class that every stat set has is skill-wide
	if #sets > 1 then
		local common = {}
		for _, c in ipairs(res.sets[1].cls) do common[c] = true end
		for i = 2, #sets do
			local has = {}; for _, c in ipairs(res.sets[i].cls) do has[c] = true end
			for c in pairs(common) do if not has[c] then common[c] = nil end end
		end
		for c in pairs(common) do
			res.skillCls[#res.skillCls + 1] = c
			for _, e in ipairs(res.sets) do
				local t = {}; for _, x in ipairs(e.cls) do if x ~= c or e.labelCls[x] then t[#t + 1] = x end end
				e.cls = t; if #t == 0 then e.kind = "base" end
			end
		end
	elseif #sets == 1 and #res.sets[1].cls > 0 then
		for _, c in ipairs(res.sets[1].cls) do res.skillCls[#res.skillCls + 1] = c end
		res.sets[1].cls = {}; res.sets[1].kind = "base"
	end
	-- sequence: positions -> which set fires at which strike of the cycle
	if next(seqPos) then
		local order = { second = 2, third = 3, fourth = 4, fifth = 5 }
		local cycle, finalIdx = 1, seqPos.final
		local map = {}
		for k, idx in pairs(seqPos) do if order[k] then map[order[k]] = idx; cycle = math.max(cycle, order[k]) end end
		if finalIdx then
			local lab = (res.sets[finalIdx] and res.sets[finalIdx].label or ""):lower()
			local fpos = lab:find("third") and 3 or lab:find("fourth") and 4 or lab:find("fifth") and 5 or (cycle + 1)
			map[fpos] = finalIdx; cycle = math.max(cycle, fpos)
		end
		local counts = {}
		for p = 1, cycle do local idx = map[p] or 1; counts[idx] = (counts[idx] or 0) + 1 end
		res.seq = { cycle = cycle, counts = counts }
		for idx in pairs(counts) do if res.sets[idx] then res.sets[idx].kind = "seq" end end
	end
	-- refine generic classes with the description: which charge is consumed, which infusion
	local desc = (ge.description or ""):lower()
	local ck = desc:match("consumes? an? (%a+) charge") or desc:match("consumes? (%a+) charges") or desc:match("consume your (%a+) charges")
	local function refine(c)
		if c == "charge_any" and ck and (ck == "power" or ck == "frenzy" or ck == "endurance") then return "charge_" .. ck end
		return c
	end
	for _, e in ipairs(res.sets) do
		for i, c in ipairs(e.cls) do e.cls[i] = refine(c) end
		if e.label:lower():find("infused") then e.infElem = e.label:lower():match("(%a+)%-infused") end
	end
	for i, c in ipairs(res.skillCls) do res.skillCls[i] = refine(c) end
	res.infElem = desc:match("consumes? an? (%a+) infusion")
	-- dedupe skill classes
	local seen, t = {}, {}
	for _, c in ipairs(res.skillCls) do if not seen[c] then seen[c] = true; t[#t + 1] = c end end
	res.skillCls = t
	return res
end

-- config inputs that encode conditions -> class (used on full builds: toggle off and measure)
R.CONFIG = {
	usePowerCharges = { "charge_power", false }, useFrenzyCharges = { "charge_frenzy", false }, useEnduranceCharges = { "charge_endurance", false },
	overridePowerCharges = { "charge_power", 0 }, overrideFrenzyCharges = { "charge_frenzy", 0 }, overrideEnduranceCharges = { "charge_endurance", 0 },
	conditionEnemyFrozen = { "freeze", false }, conditionFreezeConsumed = { "freeze", false }, multiplierFrozenByYouSeconds = { "freeze", 0 },
	conditionEnemyShocked = { "shock", false }, conditionShockConsumed = { "shock", false }, conditionEnemyElectrocuted = { "immobilise", false },
	conditionEnemyIgnited = { "ignite", false }, conditionIgniteConsumed = { "ignite", false }, multiplierIgniteOnEnemy = { "ignite", 0 },
	conditionEnemyBleeding = { "bleed", false }, multiplierBleedsOnEnemy = { "bleed", 0 },
	conditionEnemyPoisoned = { "ailment", false }, multiplierPoisonOnEnemy = { "ailment", 0 }, conditionEnemyChilled = { "ailment", false },
	conditionAilmentConsumed = { "ailment", false },
	conditionEnemyImmobilised = { "immobilise", false }, conditionEnemyPinned = { "immobilise", false }, conditionEnemyDazed = { "immobilise", false },
	conditionEnemyStunned = { "immobilise", false }, conditionEnemyHeavyStunned = { "immobilise", false },
	conditionEnemyArmourBroken = { "armourbreak", false }, ArmourFullyBroken = { "armourbreak", false }, multiplierArmourBreak = { "armourbreak", 0 },
	conditionInfusionConsumedRecently = { "infusion", false }, infusedChannellingInfusion = { "infusion", false },
	multiplierRage = { "rage", 0 }, multiplierCombo = { "combo", 0 }, conditionEmpowered = { "empowered", false },
	conditionUsedWarcryRecently = { "empowered", false }, multiplierWarcryUsedRecently = { "empowered", 0 },
	twisterCold = { "whirlwind", false }, twisterFire = { "whirlwind", false }, twisterLightning = { "whirlwind", false },
	whirlwindStages = { "whirlwind", 0 }, whirlwindBuffCold = { "whirlwind", false }, whirlwindBuffFire = { "whirlwind", false }, whirlwindBuffLightning = { "whirlwind", false },
	conditionKilledRecently = { "kill", false }, multiplierKilledRecently = { "kill", 0 }, conditionKilledUniqueEnemy = { "kill", false },
	conditionLowLife = { "lowlife", false }, conditionFullLife = { "fulllife", false },
	conditionEnemyCursed = { "curse", false },
	conditionEnemyFireExposure = { "exposure", false }, conditionEnemyColdExposure = { "exposure", false }, conditionEnemyLightningExposure = { "exposure", false },
	sigilOfPowerStages = { "stages", 0 }, demonFormStacks = { "demon", 0 }, windDancerStacks = { "stages", 0 },
	conditionEnemyCriticalWeakness = { "curse", false }, enemyCriticalWeaknessStacks = { "curse", 0 },
}
-- meta gems: how the trigger condition is met against a single pinnacle boss.
-- grade + factor applied on top of the triggered skill's own evaluation (factor = K of the grade, semi = uptime).
-- semi uptime "buildup" = opts.buildupUptime (default 0.5): needs the boss to hit/attack you or a stun build-up.
R.META = {
	["Cast on Critical"] = { "auto", "치명타 시 자동" }, ["Cast on Elemental Ailment"] = { "auto", "원소 이상 부여 시 자동" },
	["Cast on Freeze"] = { "auto", "빙결 시 자동" }, ["Cast on Ignite"] = { "auto", "점화 시 자동" }, ["Cast on Shock"] = { "auto", "감전 시 자동" },
	["Spellslinger"] = { "auto", "주문 시전 시 자동" }, ["Fire Spell on Hit"] = { "manual1", "근접 적중 필요(근접 공격 버튼 추가). PoB가 발동 속도 없이 피해만 약 5배 — 의심값" }, ["Feral Invocation"] = { "auto", "에너지 자동 축적" },
	["Barrier Invocation"] = { "auto", "에너지 자동 축적" }, ["Elemental Invocation"] = { "auto", "에너지 자동 축적" }, ["Reaper's Invocation"] = { "auto", "에너지 자동 축적" },
	["Thundergod's Wrath"] = { "auto", "자동 발동(1.0 신규, 발동 조건 미검증)" },
	["Demon Magus"] = { "auto", "소환수가 소켓 주문을 스스로 시전(마나 미계산)" },
	["Spell Totem"] = { "semi", "토템 설치 유지(1회 배치)", 1 }, ["Ancestral Warrior Totem"] = { "semi", "토템 설치 유지(1회 배치)", 1 },
	["Mirage Deadeye"] = { "semi", "신기루 유지", 1 }, ["Mortar Cannon"] = { "semi", "박격포 설치 유지", 1 }, ["Weaver's Trap"] = { "semi", "덫 설치", 1 },
	["Cast on Charm Use"] = { "manual1", "부적 사용(충전 필요)" }, ["Cast on Dodge"] = { "manual1", "회피 구르기마다 수동" },
	["Cast on Melee Stun"] = { "semi", "보스 기절 축적 필요", "buildup" }, ["Cast on Block"] = { "semi", "보스가 때려야 함(막기)", "buildup" },
	["Cast when Damage Taken"] = { "semi", "보스에게 맞아야 함", "buildup" },
	["Cast on Minion Death"] = { "manualN", "소환수를 죽여야 함(희생 반복)" },
	["Cast on Melee Kill"] = { "unmet", "처치 시 — 단일 보스 상대 0" }, ["Cast on Death"] = { "unmet", "사망 시 — 실전 불가" },
}
R.GRADE_ORDER = { auto = 1, semi = 2, manual1 = 3, manualN = 4, unmet = 5 }
-- returns factor, grade, note for a meta gem name (unknown metas: semi 0.5, flagged)
function R.metaFactor(name, buildup)
	local m = R.META[name]
	if not m then return buildup or 0.5, "semi", "메타 규칙 없음(미검증)" end
	local f
	if m[1] == "semi" then f = (m[3] == "buildup") and (buildup or 0.5) or (m[3] or 1) else f = R.K[m[1]] end
	return f, m[1], m[2]
end

return R
