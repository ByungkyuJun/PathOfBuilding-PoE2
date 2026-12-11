package.path = "../runtime/lua/?.lua;../runtime/lua/?/init.lua;" .. package.path
package.cpath = "../runtime/?.dll;" .. package.cpath
dofile("HeadlessWrapper.lua")
for _, pct in ipairs({ 120, 162, 192, 216, 270 }) do
	local item = new("Item"):Item("Item Class: Wands\nRarity: Unique\nRuneseeker's Call\nRunic Fork\n--------\nSockets: S S S S S\n--------\nItem Level: 86\n--------\nGain " .. pct .. "% of Damage as Extra Lightning Damage (rune)\nRemnants you create have 75% reduced effect (rune)\nRemnants can be collected from 150% further away (rune)\n--------\nGrants Skill: Level 20 The Stars Answer\n--------\n{ Unique Modifier }\nOnly Runes can be Socketed in this item — Unscalable Value\n{ Unique Modifier }\n200% increased effect of Socketed Runes — Unscalable Value\n--------\nCorrupted")
	print(pct, table.concat(item.runes or {}, ", "))
end
