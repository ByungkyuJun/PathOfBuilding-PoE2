-- vrow.lua <toolsDir> <build.xml> : independent read of a finished build
io.stdout:setvbuf("no")
package.path = arg[1] .. "/?.lua;" .. package.path
local B = require("blib")
local realPrint = print
B.init()
local f = io.open(arg[2], "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "v"); B.calc()
local o = B.o()
local env = build.calcsTab.mainEnv
local used = 0; for _ in pairs(build.spec.allocNodes) do used = used + 1 end
realPrint("ROW", arg[2]:match("([^/\\]+)%.xml$"), "FullDPS", math.floor(o.FullDPS or 0), "Combined", math.floor(o.CombinedDPS or 0), "EHP", math.floor(o.TotalEHP or 0), "Life", o.Life, "ES", o.EnergyShield, "res", o.FireResist, o.ColdResist, o.LightningResist, o.ChaosResist, "nodes", used, "str", o.Str, o.ReqStr, "dex", o.Dex, o.ReqDex, "int", o.Int, o.ReqInt, "spirit", o.SpiritUnreserved, "mana", o.ManaUnreserved)
for _, g in ipairs(build.skillsTab.socketGroupList) do
	local t = {}
	for _, gm in ipairs(g.gemList) do t[#t+1] = gm.nameSpec .. "(" .. tostring(gm.level) .. ")" end
	realPrint("GRP", g.enabled and "on" or "off", g.includeInFullDPS and "full" or "-", table.concat(t, ", "))
end
for slot, s in pairs(build.itemsTab.slots) do
	local it = s.selItemId and build.itemsTab.items[s.selItemId]
	if it then realPrint("ITEM", slot, it.rarity, it.name or it.baseName) end
end
