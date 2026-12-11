local B = dofile(arg[1] .. "/blib.lua"); B.init()
local KW = { "consum", "frenz", "power_charge", "endurance", "infus", "combo", "glory", "rage", "frozen", "freez", "shock", "ignit", "electroc", "perfect", "timing", "stage", "stack", "charged", "empower", "final", "third", "fourth", "nth", "every", "whirlwind", "remnant", "detonat", "low_life", "full_life", "parr", "daze", "heavy_stun", "primed", "fully_broken", "armour_break", "exposure", "chill", "bleed", "poison", "corpse", "jagged", "cooldown", "channel", "release", "dodge", "block", "critical_strike_against", "on_kill", "kill", "sequence", "spirit", "elemental_infusion", "verisium", "volatil", "trap", "mark", "concoction", "flask", "ammo", "ammunition", "grenade", "fuse", "bell", "rune", "detonate", "rod", "seal", "projectile_count" }
local names = {}; for k, v in pairs(SkillType) do names[v] = k end
local out = io.open(arg[2], "w")
for id, gem in pairs(data.gems) do
  local ge = gem.grantedEffect
  if ge and not ge.support then
    local effs = { ge }; for _, a in ipairs(gem.additionalGrantedEffects or {}) do effs[#effs+1] = a end
    for _, e in ipairs(effs) do
      local st = {}
      for k, v in pairs(e.skillTypes or {}) do local n = names[k] if v and n and (n:find("Consume") or n:find("Charge") or n:find("Channel") or n:find("Combo") or n:find("Infus") or n:find("Condition") or n:find("Cooldown") or n:find("Trigger") or n:find("Detonat")) then st[#st+1] = n end end
      table.sort(st)
      out:write("SKILL\t", gem.name, "\t", e.id, "\t", table.concat(st, ","), "\n")
      for si, ss in ipairs(e.statSets or {}) do
        local hit = {}
        local function chk(n) local l = n:lower() for _, k in ipairs(KW) do if l:find(k, 1, true) then hit[#hit+1] = n return end end end
        for _, s in ipairs(ss.stats or {}) do chk(s) end
        for _, s in ipairs(ss.constantStats or {}) do chk(s[1] .. "=" .. tostring(s[2])) end
        local fl = {}; for k in pairs(ss.baseFlags or {}) do fl[#fl+1] = k end; table.sort(fl)
        out:write("  SS", si, "\t", tostring(ss.label), "\t[", table.concat(fl, ","), "]\t", table.concat(hit, " "), "\n")
      end
    end
  end
end
out:close()
