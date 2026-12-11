io.stdout:setvbuf("no")
package.path = arg[1] .. "/?.lua;" .. package.path
local B = require("blib"); B.init()
local tree = main.tree["1_0"] or build.spec.tree
local n, bad, lines = 0, 0, {}
for id, node in pairs(tree.nodes) do
	for _, line in ipairs(node.sd or {}) do
		n = n + 1
		local list, extra = modLib.parseMod(line)
		if not list or extra then bad = bad + 1; lines[#lines + 1] = line end
	end
end
print(string.format("TREEPARSE lines %d unparsed %d (%.1f%%)", n, bad, bad / n * 100))
if arg[2] then table.sort(lines); local f = io.open(arg[2], "w"); f:write(table.concat(lines, "\n")); f:close() end
