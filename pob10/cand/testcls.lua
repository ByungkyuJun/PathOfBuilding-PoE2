local B = dofile(arg[1] .. "/blib.lua"); B.init()
local R = dofile("C:/workspace/PoB10-work/cand/condrules.lua")
local want = {}
for i = 2, #arg do want[arg[i]] = true end
local n, ncond, nseq = 0, 0, 0
for id, gem in pairs(data.gems) do
  local ge = gem.grantedEffect
  if ge and not ge.support then
    local r = R.classify(ge)
    n = n + 1
    local hasc = #r.skillCls > 0; for _, e in ipairs(r.sets) do if e.kind == "cond" then hasc = true end end
    if hasc then ncond = ncond + 1 end
    if r.seq then nseq = nseq + 1 end
    if want[gem.name] or want["*"] then
      local t = {}
      for i, e in ipairs(r.sets) do t[#t+1] = i .. ":" .. e.label .. "=" .. e.kind .. (#e.cls > 0 and ("(" .. table.concat(e.cls, "+") .. ")") or "") end
      local sq = ""
      if r.seq then local c = {} for k, v in pairs(r.seq.counts) do c[#c+1] = k .. "x" .. v end sq = " seq cycle " .. r.seq.cycle .. " [" .. table.concat(c, ",") .. "]" end
      print(gem.name, "skill[" .. table.concat(r.skillCls, ",") .. "]", table.concat(t, " | ") .. sq)
    end
  end
end
print("skills", n, "with conditions", ncond, "with sequence", nseq)
