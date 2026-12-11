-- mkzoo.lua <tools> <outdir> : zoo skeleton XMLs (Spirit Walker / Infernalist variants) for gear+measure
local B = dofile(arg[1] .. "/blib.lua"); B.init()
local C = dofile("C:/workspace/PoB10-work/cand/core.lua")
B.new(90)
local TV = build.spec.treeVersion
local function cl(asc) for cid, c in pairs(build.spec.tree.classes) do for aid, a in pairs(c.classes or {}) do if a.name == asc then return { classId = cid, className = c.name, ascId = aid } end end end end
local G, S = "Metadata/Items/Gems/SkillGemSummonBeast", "SummonBeastPlayer"
local spear
for _, base in pairs(data.itemBases) do if base.type == "Spear" and not base.hidden and (not spear or (base.req.level or 0) > spear.l) then spear = { name = base.name, l = base.req.level or 0 } end end
local zoo = {
	{ tag = "zoo3_SpiritWalker", asc = "Spirit Walker", beasts = { "Metadata/Monsters/LeagueAncestral/StandaloneNgamahu/FirebreatherStandalone", "Metadata/Monsters/LeagueAncestral/StandaloneTasalio/RiptideStandalone", "Metadata/Monsters/LeagueExpeditionNew/Expedition2/ArachnidFaction/TumourSpiderExpedition" } },
	{ tag = "zoo1_SpiritWalker", asc = "Spirit Walker", beasts = { "Metadata/Monsters/LeagueAncestral/StandaloneNgamahu/FirebreatherStandalone" } },
	{ tag = "zoo2common_SpiritWalker", asc = "Spirit Walker", beasts = { "Metadata/Monsters/GoreCharger/GoreCharger", "Metadata/Monsters/Quadrilla/Quadrilla" } },
	{ tag = "army_Infernalist", asc = "Infernalist", plain = { { "Summon Infernal Hound", "Minion Instability", "Brutality I", "Feeding Frenzy" }, { "Skeletal Arsonist" }, { "Ravenous Swarm" }, { "Raging Spirits" } } },
}
for _, z in ipairs(zoo) do
	local c = cl(z.asc)
	local groups = {}
	for _, pl in ipairs(z.plain or {}) do local gl = {} for _, nm in ipairs(pl) do gl[#gl + 1] = { name = nm, level = 20 } end groups[#groups + 1] = { gems = gl, fullDPS = true } end
	for _, id in ipairs(z.beasts or {}) do groups[#groups + 1] = { gems = { { name = "Companion: " .. data.minions[id].name, gemId = G, skillId = S, minion = id, level = 20 } }, fullDPS = true } end
	local x = C.xml{ className = c.className, ascName = z.asc, classId = c.classId, ascId = c.ascId, treeVersion = TV, level = 90, groups = groups,
		items = z.plain and {} or { { slot = "Weapon 1", raw = "Rarity: NORMAL\n" .. spear.name } }, beasts = z.beasts or {}, config = { enemyIsBoss = "Pinnacle" } }
	loadBuildFromXML(x, "z"); B.calc()
	local o = build.calcsTab.mainOutput
	print(z.tag, "FullDPS", o.FullDPS, "spirit left", o.SpiritUnreserved)
	local f = io.open(arg[2] .. "/" .. z.tag .. ".xml", "wb"); f:write(build:SaveDB("z")); f:close()
end
