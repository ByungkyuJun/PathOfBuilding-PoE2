local B = dofile(arg[1] .. "/blib.lua"); B.init()
B.new(90)
local TV = build.spec.treeVersion
local x = string.format([[<?xml version="1.0" encoding="UTF-8"?><PathOfBuilding2><Build level="90" className="Witch" ascendClassName="Infernalist" mainSocketGroup="1" targetVersion="0_1"></Build><Skills activeSkillSet="1"><SkillSet id="1"><Skill enabled="true" includeInFullDPS="true" mainActiveSkill="1" mainActiveSkillCalcs="1"><Gem nameSpec="Demon Magus" level="20" quality="0" enabled="true" count="1"/><Gem nameSpec="Fireball" level="20" quality="0" enabled="true" count="1"/><Gem nameSpec="Controlled Destruction" level="20" quality="0" enabled="true" count="1"/></Skill></SkillSet></Skills><Tree activeSpec="1"><Spec treeVersion="%s" classId="3" ascendClassId="1" nodes=""/></Tree><Items activeItemSet="1"><ItemSet id="1"/></Items><Config activeConfigSet="1"><ConfigSet id="1"></ConfigSet></Config></PathOfBuilding2>]], TV)
loadBuildFromXML(x, "m")
local gr = build.skillsTab.socketGroupList[1]
for i, sk in ipairs(gr.displaySkillList) do print("display", i, sk.activeEffect.grantedEffect.name) if sk.activeEffect.grantedEffect.id == "DemonMagusPlayer" then gr.mainActiveSkill = i; gr.mainActiveSkillCalcs = i end end
build.buildFlag = true; runCallback("OnFrame")
local env = build.calcsTab.mainEnv
for _, sk in ipairs(env.player.activeSkillList) do
	local sl = {}
	for _, s in ipairs(sk.supportList or {}) do sl[#sl + 1] = (s.grantedEffect.name or s.grantedEffect.id) end
	local el = {}
	for _, e in ipairs(sk.effectList or {}) do el[#el + 1] = (e.grantedEffect.name or e.grantedEffect.id) end
	print("player skill", sk.activeEffect.grantedEffect.name, "supportList", #(sk.supportList or {}), table.concat(sl, ","), "| effectList", table.concat(el, ","), "dmg", sk.skillModList:Sum("MORE", sk.skillCfg, "Damage"))
end
local mn = env.minion
print("minion skill", mn.mainSkill.activeEffect.grantedEffect.name, "effectList n", #mn.mainSkill.effectList)
local dm = env.player.activeSkillList[1]
local cd = data.gems["Metadata/Items/Gems/SupportGemControlledDestruction"] or nil
local cdge
for _, g in pairs(data.gems) do if g.name == "Controlled Destruction" then cdge = g.grantedEffect end end
local rt = {}
for _, t in ipairs(cdge.requireSkillTypes) do rt[#rt + 1] = tostring(t) end
local inv = {}
for k, v in pairs(SkillType) do inv[v] = k end
local function types(st) local o = {} for k in pairs(st or {}) do o[#o + 1] = inv[k] or tostring(k) end table.sort(o) return table.concat(o, ",") end
print("CD requireSkillTypes", table.concat(rt, ","))
print("Magus skillTypes", types(dm.skillTypes))
print("Magus minionSkillTypes", types(dm.minionSkillTypes))
print("check vs Magus-summon", calcLib.canGrantedEffectSupportActiveSkill(cdge, mn.mainSkill))
local saved = mn.mainSkill.summonSkill; mn.mainSkill.summonSkill = nil
print("check vs spell's own types", calcLib.canGrantedEffectSupportActiveSkill(cdge, mn.mainSkill))
mn.mainSkill.summonSkill = saved
