-- luajit tests/rule_test.lua   (run from the repo root)
local ns = {}
assert(loadfile("src/Rule.lua"))("BankLoadouts", ns)

local fails = 0
local function eq(got, want, what)
  local g, w = table.concat(got, ","), table.concat(want, ",")
  if g ~= w then fails = fails + 1; print("FAIL " .. what .. ": got {" .. g .. "} want {" .. w .. "}")
  else print("ok   " .. what) end
end

-- Item IDs: 1 shared neck (Prot Raid + Fury), 2 Prot Raid trinket, 3 Fury helm,
-- 4 a ring Fury uses twice, 5 Scourgestones (group), 6 a worn Prot Raid shield.
local rows = {
  { key = "set:Prot Raid", items = { [1] = 1, [2] = 1, [6] = 1 } },
  { key = "set:Fury", items = { [1] = 1, [3] = 1, [4] = 2 } },
  { key = "group:Strat kit", items = { [5] = "all" } },
}
local function run(ticked, have)
  local want, inRow = ns.Want(rows, ticked)
  return ns.Decide(want, inRow, have)
end

-- Take Prot Raid, leave Fury: the shared neck stays, Fury goes in, the trinket comes out.
local toBank, toBags = run({ ["set:Prot Raid"] = true }, {
  [1] = { bags = 1 }, [2] = { bank = 1 }, [3] = { bags = 1 }, [4] = { bags = 2 }, [6] = { worn = 1 },
})
eq(toBank, { 3, 4 }, "unticked Fury goes to the bank, shared neck stays")
eq(toBags, { 2 }, "ticked Prot Raid trinket comes out; worn shield untouched")

-- Nothing ticked: everything in a row goes in, worn gear stays on.
toBank, toBags = run({}, { [1] = { bags = 1 }, [5] = { bags = 20 }, [6] = { worn = 1 } })
eq(toBank, { 1, 5 }, "nothing ticked: bag items in any row go in")
eq(toBags, {}, "nothing ticked: nothing comes out")

-- A set that uses a ring twice brings the second copy when only one is in the bags.
toBank, toBags = run({ ["set:Fury"] = true }, { [4] = { bags = 1, bank = 1 } })
eq(toBags, { 4 }, "two-ring set brings the second ring")
toBank, toBags = run({ ["set:Fury"] = true }, { [4] = { bags = 2, bank = 1 } })
eq(toBags, {}, "two rings already in bags: the spare stays in the bank")

-- A group moves every stack, even with some already in the bags.
toBank, toBags = run({ ["group:Strat kit"] = true }, { [5] = { bags = 20, bank = 7 } })
eq(toBags, { 5 }, "group brings every stack")

-- Already packed: nothing to do, so pressing again is harmless.
toBank, toBags = run({ ["set:Prot Raid"] = true }, { [1] = { bags = 1 }, [2] = { bags = 1 }, [6] = { worn = 1 } })
eq(toBank, {}, "already packed: nothing to bank")
eq(toBags, {}, "already packed: nothing to bring")

-- Missing: one ring of two is gone (mailed or sold).
local m = ns.Missing(rows[2], { [1] = { worn = 1 }, [3] = { bank = 1 }, [4] = { bags = 1 } })
eq({ m }, { 1 }, "missing counts a set item you don't own")

-- Row buttons: each one only moves its own row.
local have = { [1] = { bags = 1 }, [2] = { bank = 1 }, [3] = { bags = 1 }, [4] = { bags = 2 }, [5] = { bags = 20 }, [6] = { worn = 1 } }
local both = { ["set:Prot Raid"] = true, ["set:Fury"] = true }
eq(ns.RowMoves(rows, both, have, "set:Fury", "away"), { 3, 4 }, "put away Fury: neck stays for Prot Raid")
eq(ns.RowMoves(rows, { ["set:Fury"] = true }, have, "set:Fury", "away"), { 1, 3, 4 }, "put away Fury alone: neck goes too")
eq(ns.RowMoves(rows, {}, have, "set:Fury", "away"), { 1, 3, 4 }, "put away an unticked row with things in bags")
eq(ns.RowMoves(rows, {}, have, "set:Prot Raid", "take"), { 2 }, "take Prot Raid brings only its trinket")
eq(ns.RowMoves(rows, {}, have, "set:Prot Raid", "away"), { 1 }, "put away Prot Raid: worn shield never moves")
eq(ns.RowMoves(rows, both, have, "*", "away"), { 1, 3, 4, 5 }, "put it all away: everything in any row")
local _, after = ns.RowMoves(rows, both, have, "set:Fury", "away")
eq({ after["set:Fury"] and "on" or "off", after["set:Prot Raid"] and "on" or "off" }, { "off", "on" }, "put away unticks only that row")

if fails > 0 then print(fails .. " failed"); os.exit(1) end
print("all passed")
