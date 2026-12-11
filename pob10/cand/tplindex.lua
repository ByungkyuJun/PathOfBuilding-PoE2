local B = dofile(arg[1] .. "/blib.lua"); B.init()
local C = dofile("C:/workspace/PoB10-work/cand/core.lua")
local out = io.open(arg[2], "w")
for i = 3, #arg do
  local f = io.open(arg[i], "rb"); local xml = f:read("*a"); f:close()
  local ok, err = pcall(function()
    loadBuildFromXML(xml, "x"); B.calc()
    local o = B.o()
    local sk = build.calcsTab.mainEnv.player.mainSkill
    local nm = sk and sk.activeEffect and sk.activeEffect.grantedEffect.name or "?"
    local ss = sk and sk.activeEffect and sk.activeEffect.statSet and sk.activeEffect.statSet.label or "?"
    local m = C.metric()
    local cfg = {}
    for k, v in pairs(build.configTab.input) do if (v == true or (type(v) == "number" and v ~= 0)) and not k:match("^enemy") and not k:match("^quest") then cfg[#cfg+1] = k .. "=" .. tostring(v) end end
    table.sort(cfg)
    out:write(table.concat({ arg[i]:match("([^/]+)%.xml$"), build.spec.curClassName, build.spec.curAscendClassName or "None", nm, ss, string.format("%.0f", m), string.format("%.0f", o.FullDPS or 0), build.characterLevel, table.concat(cfg, ",") }, "\t"), "\n")
  end)
  if not ok then out:write(arg[i], "\tERR\t", tostring(err):sub(1, 200), "\n") end
  out:flush()
end
out:close()
