local dir = arg[1]
local B = dofile(dir .. "/blib.lua"); B.init()
local cnt = {}
for i = 2, #arg do
  local f = io.open(arg[i], "rb"); local xml = f:read("*a"); f:close()
  loadBuildFromXML(xml, "x")
  for id, it in pairs(build.itemsTab.items) do
    if it.base and it.base.socketLimit then
      local k = string.format("%s|lim%d|n%d|%s|%s", it.base.type, it.base.socketLimit, it.itemSocketCount or 0, it.corrupted and "C" or "-", it.rarity)
      cnt[k] = (cnt[k] or 0) + 1
    end
  end
end
local ks = {} for k in pairs(cnt) do ks[#ks+1]=k end table.sort(ks)
for _, k in ipairs(ks) do print(k, cnt[k]) end
