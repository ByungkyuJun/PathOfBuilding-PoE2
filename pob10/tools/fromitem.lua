io.stdout:setvbuf("no")
package.path = arg[1] .. "/?.lua;" .. package.path
local B = require("blib"); local P = print; B.init()
local st = {}
for _, gem in pairs(data.gems) do
	local ge = gem.grantedEffect
	if ge and not ge.support then
		local s = st[gem.name] or { item = 0, gem = 0 }
		if ge.fromTree then s.tree = true end if ge.fromItem or ge.fromTree then s.item = s.item + 1 else s.gem = s.gem + 1 end
		st[gem.name] = s
	end
end
for n, s in pairs(st) do if s.gem == 0 then P((s.tree and "TREE\t" or "BAD\t") .. n) end end
