local B = dofile(arg[1] .. "/blib.lua"); B.init()
local TAB = "\t"
local names = {}
for k, v in pairs(SkillType) do names[v] = k end
local rows = {}
for id, gem in pairs(data.gems) do
  local ge = gem.grantedEffect
  if ge and not ge.support then
    local st = {}
    for k, v in pairs(ge.skillTypes or {}) do if v and names[k] then st[#st+1] = names[k] end end
    table.sort(st)
    local wt = {}; for k in pairs(ge.weaponTypes or {}) do wt[#wt+1] = k end; table.sort(wt)
    local ss = {}; for _, s in ipairs(ge.statSets or {}) do ss[#ss+1] = tostring(s.label) end
    local add = {}; for _, a in ipairs(gem.additionalGrantedEffects or {}) do add[#add+1] = a.name end
    rows[#rows+1] = table.concat({gem.name, id, tostring(gem.variantId), tostring(gem.gemType), tostring(gem.Tier), tostring(gem.naturalMaxLevel), tostring(ge.hidden), tostring(gem.tagString), table.concat(st, ","), table.concat(wt, ","), table.concat(ss, " | "), table.concat(add, ";"), tostring(gem.weaponRequirements)}, TAB)
  end
end
table.sort(rows)
local f = io.open(arg[2], "w"); f:write(table.concat(rows, "\n"), "\n"); f:close()
print("rows", #rows)
