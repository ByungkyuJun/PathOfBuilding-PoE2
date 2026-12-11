io.stdout:setvbuf("no")
package.path = arg[1] .. "/?.lua;" .. package.path
print("start", os.clock())
local B = require("blib")
local ok, err = pcall(B.init)
print("init", ok, tostring(err):sub(1, 600), os.clock())
print("build?", build ~= nil, "loadBuildFromXML?", loadBuildFromXML ~= nil)
