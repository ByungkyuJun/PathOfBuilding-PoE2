package.path = arg[1] .. "/?.lua;" .. package.path
local B = require("blib"); B.init()
for i = 2, #arg do
	local f = io.open(arg[i], "r"); local xml = f:read("*a"); f:close()
	loadBuildFromXML(xml, "t"); B.calc()
	local o = B.o()
	print(arg[i]:match("([^/]+)%.xml$"), string.format("%.0f", o.FullDPS or 0), string.format("%.0f", o.TotalDPS or 0), string.format("%.0f", o.TotalEHP or 0), o.Life, o.Spirit)
end
