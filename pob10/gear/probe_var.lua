local dir = arg[1]
local B = dofile(dir .. "/blib.lua"); B.init()
main.defaultItemAffixQuality = 1
local rows = {}
for _, l in pairs(data.uniques) do
  if type(l) == "table" then for _, raw in ipairs(l) do if type(raw) == "string" then
    local r = "Rarity: Unique\n" .. raw:gsub("^%s+", "")
    local ok, item = pcall(function() return new("Item"):Item(r) end)
    if ok and item and item.title then
      local function active(it)
        local n = 0
        for _, ml in ipairs(it.explicitModLines) do if it:CheckModLineVariant(ml) then n = n + 1 end end
        return n
      end
      local grouped = item:UsesVersionedOrGroupedVariants()
      local nv = item.variantList and #item.variantList or 0
      local maxA, minA = active(item), active(item)
      if nv > 0 and not grouped then
        for v = 1, nv do
          local it2 = new("Item"):Item(r); it2.variant = v; it2:BuildAndParseRaw()
          local a = active(it2); maxA = math.max(maxA, a); minA = math.min(minA, a)
        end
      end
      rows[#rows+1] = string.format("%s\tgrouped=%s\tvariants=%d\tactive %d-%d\ttotal %d", item.title, tostring(grouped), nv, minA, maxA, #item.explicitModLines)
    end
  end end end
end
table.sort(rows)
for _, r in ipairs(rows) do print(r) end
