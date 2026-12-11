-- leave-one-out value of each human item: DPS/EHP with that slot emptied
local dir, xmlPath = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "x"); B.calc()
local o0 = build.calcsTab.mainOutput
local useFull = (o0.FullDPS or 0) > 0
local function M(o) if useFull then return o.FullDPS or 0 end return math.max(o.CombinedDPS or 0, o.Minion and o.Minion.CombinedDPS or 0) end
local calc = build.calcsTab:GetMiscCalculator()
local base = calc({}, useFull)
print(string.format("BASE M %.0f EHP %.0f", M(base), base.TotalEHP or 0))
for name, slot in pairs(build.itemsTab.slots) do
  local it = build.itemsTab.items[slot.selItemId or 0]
  if it and (not slot.nodeId or build.spec.allocNodes[slot.nodeId]) then
    local o = calc({ repSlotName = name, repItem = nil }, useFull)
    print(string.format("%-14s %-40s M x%.3f  EHP x%.3f  res %d/%d/%d", name, (it.title or it.name) .. " [" .. tostring(it.baseName) .. "] " .. it.rarity, M(o) / math.max(M(base), 1), (o.TotalEHP or 0) / math.max(base.TotalEHP or 1, 1), o.FireResist or 0, o.ColdResist or 0, o.LightningResist or 0))
  end
end
