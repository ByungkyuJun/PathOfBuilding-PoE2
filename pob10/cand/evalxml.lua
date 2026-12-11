-- luajit evalxml.lua <tools> <out.tsv> [k1 kN buildup] -- xml...
local B = dofile(arg[1] .. "/blib.lua"); B.init()
print("SHIM Hit->Damage", dofile("C:/workspace/PoB10-work/cand/core.lua").shimHit())
local E = dofile("C:/workspace/PoB10-work/cand/cond.lua")
local out = io.open(arg[2], "w")
local opts = { k1 = tonumber(arg[3]), kN = tonumber(arg[4]), buildupUptime = tonumber(arg[5]) }
for i = 6, #arg do
  local f = io.open(arg[i], "rb"); local xml = f:read("*a"); f:close()
  local tag = arg[i]:match("([^/]+)%.xml$")
  local ok, err = pcall(function()
    loadBuildFromXML(xml, tag); build.configTab.input.enemyIsBoss = build.configTab.input.enemyIsBoss or "Pinnacle"; B.calc()
    -- main skill is a meta/trigger with no damage of its own: pick the damaging skill in the same group
    if E.metric() == 0 then
      local g = build.skillsTab.socketGroupList[build.mainSocketGroup]
      local best, bi = 0, nil
      for i = 1, #(g.displaySkillList or {}) do
        g.mainActiveSkill = i; g.mainActiveSkillCalcs = i; E.recalc()
        if E.metric() > best then best, bi = E.metric(), i end
      end
      if bi then g.mainActiveSkill = bi; g.mainActiveSkillCalcs = bi; E.recalc() end
      if best == 0 then
        -- FullDPS builds: take the FullDPS group with the highest damage
        local bg, bv = nil, 0
        for gi, g2 in ipairs(build.skillsTab.socketGroupList) do
          if g2.enabled ~= false and g2.includeInFullDPS then
            build.mainSocketGroup = gi
            for i = 1, #(g2.displaySkillList or {}) do g2.mainActiveSkill = i; E.recalc(); if E.metric() > bv then bv, bg = E.metric(), { gi, i } end end
          end
        end
        if bg then build.mainSocketGroup = bg[1]; local g3 = build.skillsTab.socketGroupList[bg[1]]; g3.mainActiveSkill = bg[2]; g3.mainActiveSkillCalcs = bg[2]; E.recalc() end
      end
    end
    local r = E.evaluate(opts)
    out:write(E.format(tag .. "\t" .. tostring(build.spec.curAscendClassName), r), "\n")
  end)
  if not ok then out:write(tag, "\tERR\t", tostring(err), "\n") end
  out:flush()
end
out:close()
