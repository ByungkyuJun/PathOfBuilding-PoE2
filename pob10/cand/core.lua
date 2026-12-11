-- cand core: skeleton XML builder + metric helpers (headless PoB 1.0c)
local C = {}
local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;")) end
C.esc = esc
-- groups: { {gems={ {name=, level=, quality=, statSet=} ...}, fullDPS=bool, enabled=bool}, ... }
-- opts: className, ascName, level, mainGroup, items={ {slot=, raw=} }, config={k=v}, nodes="..."
function C.xml(o)
  local t = {}
  local function A(s) t[#t+1] = s end
  A('<?xml version="1.0" encoding="UTF-8"?>\n<PathOfBuilding2>\n')
  A(string.format('<Build level="%d" characterLevelAutoMode="false" className="%s" ascendClassName="%s" mainSocketGroup="%d" viewMode="CALCS" targetVersion="0_1">\n',
    o.level or 90, esc(o.className), esc(o.ascName or "None"), o.mainGroup or 1))
  -- beast companions (Tame Beast "Companion: X" gems) and spectres are listed inside <Build>
  for _, id in ipairs(o.beasts or {}) do A(string.format('<BeastCompanion id="%s"/>\n', esc(id))) end
  for _, id in ipairs(o.spectres or {}) do A(string.format('<Spectre id="%s"/>\n', esc(id))) end
  A('</Build>\n')
  A('<Skills activeSkillSet="1" defaultGemLevel="normalMaximum" defaultGemQuality="0"><SkillSet id="1">\n')
  for _, g in ipairs(o.groups) do
    A(string.format('<Skill enabled="%s" includeInFullDPS="%s" mainActiveSkill="%d" mainActiveSkillCalcs="%d">\n', g.enabled == false and "false" or "true", g.fullDPS and "true" or "false", g.mainActive or 1, g.mainActive or 1))
    for _, gm in ipairs(g.gems) do
      local inner = ""
      if gm.statSet then inner = string.format('<StatSetIndex grantedEffect="%s" index="%d"/>', esc(gm.statSetId), gm.statSet) end
      local extra = (gm.minion and string.format(' skillMinion="%s" skillMinionCalcs="%s" skillMinionSkill="1" skillMinionSkillCalcs="1"', esc(gm.minion), esc(gm.minion)) or "") .. (gm.gemId and string.format(' gemId="%s" skillId="%s"', esc(gm.gemId), esc(gm.skillId or "")) or "")
      A(string.format('<Gem nameSpec="%s" level="%d" quality="%d" enabled="true" enableGlobal1="true" enableGlobal2="true" count="1"%s>%s</Gem>\n', esc(gm.name), gm.level or 20, gm.quality or 0, extra, inner))
    end
    A('</Skill>\n')
  end
  A('</SkillSet></Skills>\n')
  A(string.format('<Tree activeSpec="1"><Spec treeVersion="%s" classId="%d" ascendClassId="%d" nodes="%s" masteryEffects=""/></Tree>\n', o.treeVersion, o.classId, o.ascId or 0, o.nodes or ""))
  A('<Items activeItemSet="1">\n')
  for i, it in ipairs(o.items or {}) do A(string.format('<Item id="%d">\n%s\n</Item>\n', i, esc(it.raw))) end
  A('<ItemSet id="1">')
  for i, it in ipairs(o.items or {}) do A(string.format('<Slot name="%s" itemId="%d"/>', esc(it.slot), i)) end
  A('</ItemSet></Items>\n')
  A('<Config activeConfigSet="1"><ConfigSet id="1" title="Default">\n')
  for k, v in pairs(o.config or {}) do
    if type(v) == "boolean" then A(string.format('<Input name="%s" boolean="%s"/>\n', esc(k), tostring(v)))
    elseif type(v) == "number" then A(string.format('<Input name="%s" number="%s"/>\n', esc(k), tostring(v)))
    else A(string.format('<Input name="%s" string="%s"/>\n', esc(k), esc(v))) end
  end
  A('</ConfigSet></Config>\n</PathOfBuilding2>\n')
  return table.concat(t)
end
-- main metric: player CombinedDPS, or minion CombinedDPS when the main skill is a minion skill
function C.metric()
  local o = build.calcsTab.mainOutput or {}
  local env = build.calcsTab.mainEnv
  local mo = env and env.minion and env.minion.output
  -- showAverage skills (Rolling Slam, Rampage, Worldcutter...): CombinedDPS is one use's average damage (CalcOffence:6629);
  -- use per-second TotalDPS + DoT instead. FullDPS is not used: it is nil when the calculator was built without Full DPS skills.
  local p = o.CombinedDPS or 0
  local ms = env and env.player and env.player.mainSkill
  if ms and ms.skillData and ms.skillData.showAverage then p = (o.TotalDPS or 0) + (o.TotalDotDPS or 0) + (o.BleedDPS or 0) + (o.PoisonDPS or 0) + (o.IgniteDPS or 0) end
  return math.max(p, mo and mo.CombinedDPS or 0), o, mo
end
function C.recalc() build.configTab:BuildModList(); build.buildFlag = true; runCallback("OnFrame") end
-- 1.0c data renamed SkillType.Damage -> SkillType.Hit, but PoB calc code still tests SkillType.Damage
-- (CalcActiveSkill:179, CalcPerform:2663, CalcTriggers:105). In-memory shim: mark Hit skills as Damage too.
-- Does nothing on 1.0b (no SkillType.Hit). Returns number of skills patched.
function C.shimHit()
	if not SkillType.Hit or not SkillType.Damage or SkillType.Hit == SkillType.Damage then return 0 end
	local n = 0
	for _, sk in pairs(data.skills) do
		if sk.skillTypes and sk.skillTypes[SkillType.Hit] and not sk.skillTypes[SkillType.Damage] then sk.skillTypes[SkillType.Damage] = true; n = n + 1 end
	end
	return n
end
return C
