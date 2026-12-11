-- make a gearless 1.0 skeleton build: luajit skel.lua <toolsdir> <out.xml> <class> <level> <skill gem text>
local dir, outp, cls, lvl, gems = arg[1], arg[2], arg[3], tonumber(arg[4]), arg[5]
local B = dofile(dir .. "/blib.lua"); B.init()
B.new(lvl)
local tree = build.spec.tree
local cid
for id, c in pairs(tree.classes) do if c.name == cls then cid = id end end
assert(cid, "class not found " .. cls)
build.spec:SelectClass(cid)
B.skills(gems:gsub("|", "\n"))
B.calc()
local o = build.calcsTab.mainOutput
local sk = build.calcsTab.mainEnv.player.mainSkill
print("SKEL", cls, lvl, sk and sk.activeEffect.grantedEffect.name, "tree", build.spec.treeVersion, "CombinedDPS", o.CombinedDPS, "TotalDPS", o.TotalDPS, "MinionCombinedDPS", o.Minion and o.Minion.CombinedDPS, "FullDPS", o.FullDPS, "Spirit", o.SpiritUnreserved)
local f = io.open(outp, "wb"); f:write(build:SaveDB("code")); f:close()
