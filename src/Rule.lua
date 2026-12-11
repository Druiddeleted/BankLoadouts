-- The one rule. No WoW API in here, so tests/rule_test.lua can run it with luajit.
--
--   worn gear never moves
--   an item in any ticked row belongs in your bags
--   an item only in unticked rows belongs in the bank
--   an item in no row is never touched
local _, ns = ...

-- rows:   { { key = "set:Fury", items = { [itemID] = count | "all" } }, ... }
--         a set's count is how many of its slots use that item (two identical rings = 2);
--         a group's items are "all": every one you own moves.
-- ticked: { [key] = true }
-- Returns want ([itemID] = count | "all", only items in a ticked row) and inRow ([itemID] = true).
function ns.Want(rows, ticked)
  local want, inRow = {}, {}
  for _, row in ipairs(rows) do
    for id, n in pairs(row.items) do
      inRow[id] = true
      if ticked[row.key] then
        local cur = want[id]
        if n == "all" or cur == "all" then
          want[id] = "all"
        else
          want[id] = math.max(cur or 0, n)
        end
      end
    end
  end
  return want, inRow
end

-- have: { [itemID] = { bags = n, bank = n, worn = n } } (item counts)
-- Returns two sorted lists of itemIDs: toBank (put away) and toBags (bring out).
function ns.Decide(want, inRow, have)
  local toBank, toBags = {}, {}
  for id in pairs(inRow) do
    local h = have[id] or {}
    local bags, bank, worn = h.bags or 0, h.bank or 0, h.worn or 0
    local w = want[id]
    if not w then
      if bags > 0 then toBank[#toBank + 1] = id end
    elseif w == "all" then
      if bank > 0 then toBags[#toBags + 1] = id end
    elseif bank > 0 and bags + worn < w then
      toBags[#toBags + 1] = id
    end
  end
  table.sort(toBank)
  table.sort(toBags)
  return toBank, toBags
end

-- How many of a set's items you don't have anywhere (mailed, sold, on another character).
function ns.Missing(row, have)
  local missing = 0
  for id, n in pairs(row.items) do
    if n ~= "all" then
      local h = have[id] or {}
      local owned = (h.bags or 0) + (h.bank or 0) + (h.worn or 0)
      if owned < n then missing = missing + (n - owned) end
    end
  end
  return missing
end

-- What one row's button would move, as a list of itemIDs.
--   action "take": the row comes with you; items of it still in the bank come out.
--   action "away": the row goes in the bank; items of it in your bags go in,
--                  except ones another row that's with you still uses.
-- key "*" means every row: "away" puts everything away, "take" brings out all ticked rows.
function ns.RowMoves(rows, ticked, have, key, action)
  local t = {}
  if not (key == "*" and action == "away") then
    for k, v in pairs(ticked) do t[k] = v end
  end
  if key ~= "*" then t[key] = (action == "take") or nil end
  local want, inRow = ns.Want(rows, t)
  local toBank, toBags = ns.Decide(want, inRow, have)
  local list = action == "take" and toBags or toBank
  if key == "*" then return list, t end
  local mine
  for _, row in ipairs(rows) do if row.key == key then mine = row.items end end
  local out = {}
  for _, id in ipairs(list) do if mine and mine[id] then out[#out + 1] = id end end
  return out, t
end
