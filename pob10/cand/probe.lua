local B = dofile(arg[1] .. "/blib.lua"); B.init()
local n, cnt = 0, {}
local types = {}
for id, gem in pairs(data.gems) do
  local ge = gem.grantedEffect
  if ge and not ge.support then
    n = n + 1
    local st = {}
    for k, v in pairs(ge.skillTypes or {}) do if v then for nm, val in pairs(SkillType) do if val == k then st[#st+1] = nm end end end end
    table.sort(st)
    if n <= 6 then print("GEM", gem.name, id, gem.tagString, table.concat(st, ","), "wt", ge.weaponTypes and table.concat((function() local t={} for k in pairs(ge.weaponTypes) do t[#t+1]=k end return t end)(), ",") or "-", "statSets", #(ge.statSets or {}), "lvlreq", gem.reqLevel or "?") end
    for k in pairs(gem) do cnt[k] = true end
  end
end
print("active gems", n)
local ks = {}; for k in pairs(cnt) do ks[#ks+1]=k end; table.sort(ks); print("gem fields", table.concat(ks, ","))
B.new(90)
local tree = build.spec.tree
for cid, c in pairs(tree.classes) do
  local as = {}
  for aid, a in pairs(c.classes or {}) do as[#as+1] = tostring(a.name) .. "#" .. aid end
  print("CLASS", cid, c.name, table.concat(as, " "))
end
