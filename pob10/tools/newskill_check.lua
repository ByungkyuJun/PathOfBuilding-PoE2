io.stdout:setvbuf("no")
package.path = arg[1] .. "/?.lua;" .. package.path
local B = require("blib"); B.init()
print("LOADED build=", build ~= nil)
local n, act, sup = 0, 0, 0
for id, g in pairs(data.gems) do n = n + 1; if g.grantedEffect and g.grantedEffect.support then sup = sup + 1 else act = act + 1 end end
print("GEMS total", n, "active", act, "support", sup)
local want = { "Cyclone", "Perforate", "Earthrend", "Worldcutter", "Viper Strike", "Cobra Lash", "Dagger Stab", "Blade Vortex", "Ethereal Knives", "Whirling Blades", "Rain of Steel", "Shadow Assault" }
local byName = {}
for id, g in pairs(data.gems) do byName[g.name] = g end
for _, w in ipairs(want) do
	local g = byName[w]
	if not g then print("GEM", w, "MISSING") else
		local ge = g.grantedEffect
		local wt = {}
		for k in pairs(ge.weaponTypes or {}) do wt[#wt + 1] = k end
		table.sort(wt)
		print("GEM", w, "levels", #ge.levels, "statSets", ge.statSets and #ge.statSets or 0, "weapons", table.concat(wt, "/"))
	end
end
