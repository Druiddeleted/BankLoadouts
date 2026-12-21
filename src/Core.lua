-- Reading the rows, your bags, bank and gear, and moving items one at a time.
local _, ns = ...

ns.Style.Setup({
  name = "Bank Loadouts", prefix = "BankLoadouts",
  settings = function()
    if not BankLoadoutsDB then return nil end
    BankLoadoutsDB.settings = BankLoadoutsDB.settings or {}
    return BankLoadoutsDB.settings
  end,
  samples = { { "good", "with you" }, { "warn", "missing" } },
  colours = "Changes \"With you\", missing items, a nearly full bank and the messages at the bottom.",
  changed = function() ns.Refresh() end,
})

-- Saved data: settings = { palette, size } for the account; per character: { ticked = { [rowKey] = true }, groups = { { name, items = { itemID, ... } } } }
function ns.Char()
  BankLoadoutsDB = BankLoadoutsDB or {}
  BankLoadoutsDB.log = nil -- left over from the 0.2.0 stacking debug
  BankLoadoutsDB.chars = BankLoadoutsDB.chars or {}
  local key = UnitName("player") .. "-" .. GetRealmName()
  local c = BankLoadoutsDB.chars[key] or {}
  c.ticked = c.ticked or {}
  c.groups = c.groups or {}
  BankLoadoutsDB.chars[key] = c
  return c
end

-- Containers --------------------------------------------------------------

-- Bags 0-4, plus the reagent bag (5 on Forever), so its items count and can be put away.
local REAGENT = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
local BAGS = { 0, 1, 2, 3, 4 }
if REAGENT and REAGENT > 4 then BAGS[#BAGS + 1] = REAGENT end
local BANK = {}
do
  local seen = {}
  local function add(id) if id and not seen[id] then seen[id] = true; BANK[#BANK + 1] = id end end
  if Enum and Enum.BagIndex then
    add(Enum.BagIndex.Bank)
    for i = 1, 9 do add(Enum.BagIndex["CharacterBankTab_" .. i]) end
  end
  add(BANK_CONTAINER)
end
ns.BAGS, ns.BANK = BAGS, BANK

local function Slots(bag) return C_Container.GetContainerNumSlots(bag) or 0 end

-- Only plain bags take any item; a herb bag or quiver can't hold a helm.
local function PlainBag(bag)
  if bag == REAGENT then return false end
  local _, family = C_Container.GetContainerNumFreeSlots(bag)
  return (family or 0) == 0
end

-- Equipment Manager sets: items by ID. Forever's GetItemLocations can crash the
-- client (see EllesmereUIBags_Categories.lua), so this never calls it.
local function SetRows()
  local rows = {}
  if not C_EquipmentSet then return rows end
  for _, setID in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
    local name, icon = C_EquipmentSet.GetEquipmentSetInfo(setID)
    local items = {}
    for _, id in pairs(C_EquipmentSet.GetItemIDs(setID) or {}) do
      if type(id) == "number" and id > 0 then items[id] = (items[id] or 0) + 1 end
    end
    if name then rows[#rows + 1] = { key = "set:" .. name, kind = "set", name = name, icon = icon, items = items } end
  end
  table.sort(rows, function(a, b) return a.name < b.name end)
  return rows
end

local function GroupRows()
  local rows = {}
  for i, g in ipairs(ns.Char().groups) do
    local items = {}
    for _, id in ipairs(g.items) do items[id] = "all" end
    rows[#rows + 1] = { key = "group:" .. g.name, kind = "group", name = g.name, index = i, items = items }
  end
  return rows
end

function ns.Rows()
  local rows = SetRows()
  for _, r in ipairs(GroupRows()) do rows[#rows + 1] = r end
  return rows
end

-- What you have and where. bankOpen = false reads only bags and gear.
function ns.Have(bankOpen)
  local have = {}
  local function add(id, where, n)
    local h = have[id] or { bags = 0, bank = 0, worn = 0, slots = { bags = 0, bank = 0, worn = 0 } }
    h[where] = h[where] + n
    h.slots[where] = h.slots[where] + 1
    have[id] = h
  end
  for _, bag in ipairs(BAGS) do
    for slot = 1, Slots(bag) do
      local info = C_Container.GetContainerItemInfo(bag, slot)
      if info then add(info.itemID, "bags", info.stackCount or 1) end
    end
  end
  if bankOpen then
    for _, bag in ipairs(BANK) do
      for slot = 1, Slots(bag) do
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info then add(info.itemID, "bank", info.stackCount or 1) end
      end
    end
  end
  for slot = 1, 19 do
    local id = GetInventoryItemID("player", slot)
    if id then add(id, "worn", 1) end
  end
  return have
end

-- What one row's button would move right now: a list of itemIDs, plus the ticks after it.
-- "Ticked" now just means "this row is with you"; the buttons set it.
function ns.Moves(key, action, rows, have)
  rows = rows or ns.Rows()
  have = have or ns.Have(true)
  return ns.RowMoves(rows, ns.Char().ticked, have, key, action)
end

-- Moving ---------------------------------------------------------------------

local function FindItem(bags, id)
  for _, bag in ipairs(bags) do
    for slot = 1, Slots(bag) do
      if C_Container.GetContainerItemID(bag, slot) == id then return bag, slot end
    end
  end
end

-- Empty slots in plain bags, for the panel's "Bags: N free".
function ns.FreeSlots(bags)
  local n = 0
  for _, bag in ipairs(bags) do
    if PlainBag(bag) then n = n + (C_Container.GetContainerNumFreeSlots(bag) or 0) end
  end
  return n
end

-- How many slots hold any of these item IDs. A plan names items; this turns it into slots.
function ns.StacksOf(bags, ids)
  local want = {}
  for _, id in ipairs(ids) do want[id] = true end
  local n = 0
  for _, bag in ipairs(bags) do
    for slot = 1, Slots(bag) do
      local id = C_Container.GetContainerItemID(bag, slot)
      if id and want[id] then n = n + 1 end
    end
  end
  return n
end

local function AnyLocked()
  for _, list in ipairs({ BAGS, BANK }) do
    for _, bag in ipairs(list) do
      for slot = 1, Slots(bag) do
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info and info.isLocked then return true end
      end
    end
  end
  return false
end

-- The queue. Each button adds a job; jobs run one at a time, one move per tick.
-- A job: { key = rowKey or "*", action = "take" | "away", name = "Fury", before = ticks to restore on Undo }
local queue, job, ticker, moved, waited, tried = {}, nil, nil, 0, 0, nil

-- Asked of the game itself, not just our own bank-open flag.
local function BankIsOpen()
  if not ns.bankOpen then return false end
  local pim, kind = C_PlayerInteractionManager, Enum and Enum.PlayerInteractionType
  if pim and pim.IsInteractingWithNpcOfType and kind and kind.Banker
    and pim.IsInteractingWithNpcOfType(kind.Banker) then return true end
  local function shown(f) return f and f.IsShown and f:IsShown() end
  return shown(BankFrame) or shown(EUI_BankFrame) or false
end
ns.last = nil

local function Stop(message, ok)
  if ticker then ticker:Cancel(); ticker = nil end
  if GetCursorInfo() then ClearCursor() end
  queue, job, tried = {}, nil, nil
  ns.packing = false
  ns.OnPackDone(message, ok)
end

local function Done()
  local verb = job.action == "take" and "moved to your bags" or "moved to the bank"
  local what
  if job.undo then what = "Undone"
  elseif job.key == "*" then what = job.action == "away" and "Put it all away" or "Took it all back"
  else what = (job.action == "take" and "Took " or "Put away ") .. job.name end
  local message = ("%s: %d %s."):format(what, moved, verb)
  if job.kept then message = message .. " " .. job.kept end
  if not job.undo then ns.last = job else ns.last = nil end
  job = table.remove(queue, 1)
  moved, waited, tried = 0, 0, nil
  if not job then return Stop(message, true) end
  ns.OnPackDone(message, true)
  ns.packing = true
end

-- One step: work out the job's moves again from scratch, then make the first one.
-- Starting over each time is what makes stopping halfway harmless.
local function Step()
  if not ns.bankOpen then return Stop("The bank closed. Open it and press the button again to finish.") end
  if InCombatLockdown() then return Stop("Stopped for combat. Press the button again after.") end
  if GetCursorInfo() or AnyLocked() then
    waited = waited + 1
    if waited > 40 then return Stop("The game didn't finish a move. Press the button again.") end
    return
  end
  waited = 0
  local list = ns.RowMoves(ns.Rows(), ns.Char().ticked, ns.Have(true), job.key, job.action)
  local id = list[1]
  if not id then return Done() end
  local from = job.action == "take" and BANK or BAGS
  local sb, ss = FindItem(from, id)
  if not sb then return Stop("Couldn't find an item to move. Press the button again.") end
  -- The same stack, untouched, still here after we moved it: the game had nowhere to put it.
  local info = C_Container.GetContainerItemInfo(sb, ss)
  local try = ("%d:%d:%d:%d"):format(sb, ss, id, info and info.stackCount or 1)
  if try == tried then
    local left = ns.StacksOf(from, list)
    if from == BAGS then return Stop(("The bank is full: %d didn't fit. Make room, then press again."):format(left)) end
    return Stop(("Your bags are full: %d still in the bank. Make room, then press again."):format(left))
  end
  tried = try
  -- Right-click with the bank open: the game moves it and picks the spot (stacks,
  -- quiver, ammo pouch, reagent bag). Without the bank open it would use or equip it.
  if not BankIsOpen() then return Stop("The bank closed. Open it and press the button again to finish.") end
  moved = moved + 1
  if moved > 400 then return Stop("Stopped after 400 moves. Press the button again to carry on.") end
  C_Container.UseContainerItem(sb, ss)
  ns.OnPackStep(job, moved)
end

-- Queue a button press. The row's "with you" mark changes right away, so the
-- next button you press already plans around it.
function ns.Queue(key, action, name, kept)
  if not ns.bankOpen or InCombatLockdown() then return end
  name = name or key:gsub("^%a+:", "")
  local c = ns.Char()
  local before = {}
  for k, v in pairs(c.ticked) do before[k] = v end
  local _, after = ns.Moves(key, action)
  c.ticked = after
  queue[#queue + 1] = { key = key, action = action, name = name, before = before, kept = kept }
  if not ticker then
    job = table.remove(queue, 1)
    ns.packing, moved, waited = true, 0, 0
    ticker = C_Timer.NewTicker(0.15, Step)
  end
end

-- Undo the last finished button: put the marks back, then move the same row the other way.
function ns.Undo()
  local last = ns.last
  if not last or ns.packing or not ns.bankOpen then return end
  ns.last = nil
  ns.Char().ticked = last.before
  queue[1] = { key = last.key, action = last.action == "take" and "away" or "take", name = last.name, before = {}, undo = true }
  if last.key == "*" then queue[1].action = "take" end
  job = table.remove(queue, 1)
  ns.packing, moved, waited = true, 0, 0
  ticker = C_Timer.NewTicker(0.15, Step)
end

function ns.Queued(key)
  if job and (job.key == key or job.key == "*") then return "moving" end
  for _, j in ipairs(queue) do if j.key == key or j.key == "*" then return "waiting" end end
end
