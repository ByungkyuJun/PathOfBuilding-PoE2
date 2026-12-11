local G, S = "Metadata/Items/Gems/SkillGemSummonBeast", "SummonBeastPlayer"
local SP = { { "Weapon 1", "Spear" } }
local B1 = "Metadata/Monsters/GoreCharger/GoreCharger"
local B2 = "Metadata/Monsters/Quadrilla/Quadrilla"
local B3 = "Metadata/Monsters/Werewolves/WerewolfProwler1"
return {
 { tag = "Companion Boar", asc = "Spirit Walker", items = SP, beasts = { B1 }, groups = { { { "Companion: Diretusk Boar", B1, G, S } } } },
 { tag = "Companion x3", asc = "Spirit Walker", items = SP, beasts = { B1, B2, B3 }, groups = { { { "Companion: Diretusk Boar", B1, G, S } }, { { "Companion: Quadrilla", B2, G, S } }, { { "Companion: Werewolf", B3, G, S } } } },
 { tag = "Magus+Fireball sceptre", asc = "Infernalist", items = { { "Weapon 1", "Staff" } }, groups = { { "Demon Magus", "Fireball" } } },
}
