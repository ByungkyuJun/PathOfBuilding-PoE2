io.stdout:setvbuf("no")
package.path = arg[1] .. "/?.lua;" .. package.path
-- print the first mod with a nil value together with the Lua stack
local hooked = false
local realNewClass
local function hook()
	local cls = common and common.classes and common.classes["ModDB"]
	if cls and not hooked then
		hooked = true
		local orig = cls.SumInternal
		cls.SumInternal = function(self, context, modType, cfg, flags, keywordFlags, source, ...)
			for i = 1, select("#", ...) do
				local modList = self.mods[(select(i, ...))]
				if modList then for _, mod in ipairs(modList) do
					if mod.type == modType and not mod[1] and mod.value == nil then
						print("NILMOD name=" .. tostring(mod.name) .. " type=" .. tostring(mod.type) .. " source=" .. tostring(mod.source))
						print(debug.traceback("stack", 2):sub(1, 1500))
						os.exit(3)
					end
				end end
			end
			return orig(self, context, modType, cfg, flags, keywordFlags, source, ...)
		end
	end
end
debug.sethook(function() if not hooked then hook() end end, "c", 0)
local B = require("blib")
pcall(B.init)
print("done hooked=", hooked)
