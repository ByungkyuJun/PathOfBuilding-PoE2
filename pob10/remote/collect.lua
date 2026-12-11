-- Collect remote results into one text file: for each out/<tag>.txt its last lines, and the <Tree>...</Tree> block of out/<tag>.xml
-- usage: luajit collect.lua <batchDir> <jobsFile> <resultFile>
local dir, jobs, res = arg[1], arg[2], arg[3]
local out = io.open(res, "w")
for line in io.lines(jobs) do
	local tag = line:match("/out (%S+) ")
	if tag then
		out:write("=====JOB " .. tag .. "\n")
		local f = io.open(dir .. "/out/" .. tag .. ".txt")
		if f then
			local t = {}
			for l in f:lines() do t[#t + 1] = l end
			f:close()
			for i = math.max(1, #t - 5), #t do out:write("TXT " .. t[i] .. "\n") end
		else
			out:write("TXT MISSING\n")
		end
		local x = io.open(dir .. "/out/" .. tag .. ".xml")
		if x then
			local s = x:read("*a"); x:close()
			local tree = s:match("<Tree.-</Tree>")
			out:write("TREE " .. (tree and tree:gsub("[\r\n]+%s*", " ") or "NOTREE") .. "\n")
		else
			out:write("TREE MISSING\n")
		end
	end
end
out:close()
