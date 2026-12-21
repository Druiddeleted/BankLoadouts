-- luajit tests/sim_test.lua (from the repo root)
-- A pretend WoW: fake bags, bank and frames, so the queue, Undo and the
-- row buttons can be clicked through without the game.

local function Obj()
  local o = { shown = true, text = "" }
  return setmetatable(o, { __index = function(t, k)
    if k == "IsShown" or k == "IsVisible" then return function(self) return self.shown end end
    if k == "Show" then return function(self) self.shown = true end end
    if k == "Hide" then return function(self) self.shown = false end end
    if k == "SetShown" then return function(self, v) self.shown = v and true or false end end
    if k == "SetText" then return function(self, v) self.text = v end end
    if k == "GetText" then return function(self) return self.text end end
    if k == "SetEnabled" then return function(self, v) self.enabled = v end end
    if k == "GetStringWidth" or k == "GetUnboundedStringWidth" or k == "GetStringHeight" then return function() return 10 end end
    if k == "CreateFontString" or k == "CreateTexture" then return function() return Obj() end end
    if k == "GetFrameStrata" then return function() return "MEDIUM" end end
    if k == "GetFrameLevel" or k == "GetID" then return function() return 1 end end
    if k == "SetScript" then return function(self, ev, fn) rawset(self, ev, fn) end end
    if k == "IsObjectType" then return function() return false end end
    if type(k) == "string" and k:match("^%u") then return function() end end
  end })
end

local frames = {}
function CreateFrame(_, name) local f = Obj(); frames[#frames + 1] = f; if name then _G[name] = f end; return f end
UIParent = Obj(); GameTooltip = Obj(); BankFrame = Obj()
function hooksecurefunc(t, m, fn) local old = t[m]; t[m] = function(...) old(...); fn(...) end end
function EnumerateFrames() return nil end
function UnitName() return "Tester" end
function GetRealmName() return "Forever" end
function InCombatLockdown() return false end
date = os.date
local cursor
function GetCursorInfo() return cursor and "item" or nil end
function ClearCursor() cursor = nil end
function GetInventoryItemID(_, slot) return ({ [2] = 1, [16] = 6 })[slot] end
SlashCmdList = {}
StaticPopupDialogs = {}
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
Enum = { BagIndex = { Bank = -1, CharacterBankTab_1 = 6, ReagentBag = 5 }, PlayerInteractionType = { Banker = 8 } }

-- Containers: bag -> slots -> { id, n } or false. 0..4 bags (bag 1-4 tiny), -1 and 6 bank.
local C = {}
local function bag(id, size) C[id] = {}; for i = 1, size do C[id][i] = false end end
bag(0, 8); bag(1, 0); bag(2, 0); bag(3, 0); bag(4, 2); bag(-1, 9); bag(6, 0); bag(5, 2)
local function put(b, s, id, n) C[b][s] = { id = id, n = n or 1 } end
-- Item IDs: 1 neck (Prot Raid + Fury, worn), 2 PR trinket, 3 Fury helm, 4 Fury ring x2,
-- 5 Scourgestones (group), 6 PR shield (worn), 7 2H axe (owned nowhere)
put(0, 1, 3); put(0, 2, 4); put(0, 3, 4); put(0, 4, 5, 20); put(0, 5, 99) -- 99 = in no row
put(-1, 1, 2); put(-1, 2, 5, 7)

MAX = { [5] = 20, [8] = 20 }  -- stack sizes; everything else 1
setmetatable(MAX, { __index = function() return 1 end })
REAGENTS = { [97] = true, [96] = true }
BAGFAM = { [4] = 1 }    -- bag 4 is a quiver (family 1: arrows)
ITEMFAM = { [94] = 1 }  -- 94: arrows
C_Item = {
  GetItemFamily = function(id) return ITEMFAM[id] or 0 end,
  GetItemMaxStackSizeByID = function(id) return MAX[id] end,  -- Forever's name for it
  GetItemInfo = function(id) return "item" .. id, nil, nil, nil, nil, nil, nil, MAX[id], nil, nil, nil, nil, nil, nil, nil, nil, REAGENTS[id] or false end,
}
put(0, 6, 8, 1); put(-1, 3, 8, 3)  -- 8 = Corrupted Scourgestone: 1 in bags, a stack of 3 in the bank

C_Container = {
  GetContainerNumSlots = function(b) return C[b] and #C[b] or 0 end,
  GetContainerNumFreeSlots = function(b) local n = 0; for _, v in ipairs(C[b] or {}) do if not v then n = n + 1 end end; return n, BAGFAM[b] or 0 end,
  GetContainerItemInfo = function(b, s) local v = C[b] and C[b][s]; return v and { itemID = v.id, stackCount = v.n, isLocked = false } or nil end,
  GetContainerItemID = function(b, s) local v = C[b] and C[b][s]; return v and v.id or nil end,
  -- Right-click with the bank open: bags <-> bank, topping up a stack first, else the first empty slot.
  UseContainerItem = function(b, s)
    if not BankFrame.shown then error("UseContainerItem without the bank open would use or equip it") end
    local v = C[b][s]
    local dest = (b >= 0 and b <= 5) and { -1, 6 } or { 0, 1, 2, 3, 4 }
    for _, d in ipairs(dest) do for i, w in ipairs(C[d] or {}) do
      if w and w.id == v.id and w.n + v.n <= MAX[v.id] then w.n = w.n + v.n; C[b][s] = false; return end
    end end
    for _, d in ipairs(dest) do for i, w in ipairs(C[d] or {}) do
      if not w then C[d][i] = v; C[b][s] = false; return end
    end end
  end,
  PickupContainerItem = function(b, s)
    local here = C[b][s]
    if cursor and here and here.id == cursor.id and here.n + cursor.n <= MAX[here.id] then here.n = here.n + cursor.n; cursor = nil  -- the game stacks them
    elseif cursor then C[b][s], cursor = cursor, here or nil else cursor = here; C[b][s] = false end
  end,
}
local tickFn
slowFn = nil
C_Timer = {
  After = function(_, fn) fn() end,
  NewTicker = function(t, fn)
    if t >= 1 then slowFn = fn; return { Cancel = function() slowFn = nil end } end  -- the lit row's re-light
    tickFn = fn; return { Cancel = function() tickFn = nil end }
  end,
}
C_EquipmentSet = {
  GetEquipmentSetIDs = function() return { 1, 2, 3 } end,
  GetEquipmentSetInfo = function(id) return ({ "Prot Raid", "Fury", "2H" })[id], 0 end,
  GetItemIDs = function(id) return ({ { 1, 2, 6 }, { 1, 3, 4, 4 }, { 7 } })[id] end,
}

local ns = {}
for _, f in ipairs({ "Style.lua", "Rule.lua", "Core.lua", "UI.lua", "Editor.lua", "Options.lua" }) do assert(loadfile("src/" .. f))("BankLoadouts", ns) end
BankLoadoutsDB = { chars = { ["Tester-Forever"] = { ticked = { ["set:Fury"] = true }, groups = { { name = "Argent Dawn", items = { 5 } }, { name = "Corrupted", items = { 8 } } } } } }

local fails = 0
local function check(cond, what) if cond then print("ok   " .. what) else fails = fails + 1; print("FAIL " .. what) end end
local function where(id) local out = {}; for b, slots in pairs(C) do for _, v in ipairs(slots) do if v and v.id == id then out[#out + 1] = b >= 0 and b <= 5 and "bags" or "bank" end end end; table.sort(out); return table.concat(out, ",") end
local function run() local n = 0; while tickFn and n < 200 do tickFn(); n = n + 1 end end
local P = BankLoadoutsFrame
local function rowNamed(name) for _, f in ipairs(frames) do local n = rawget(f, "name"); if n and rawget(f, "take") and n.text == name then return f end end end

-- Open the bank: the event handler is the last frame's OnEvent.
for _, f in ipairs(frames) do if f.OnEvent then f.OnEvent(f, "BANKFRAME_OPENED") end end
check(P.shown, "panel shows when the bank opens")
local fury, pr, two, ad = rowNamed("Fury"), rowNamed("Prot Raid"), rowNamed("2H"), rowNamed("Argent Dawn")
check(fury and pr and two and ad, "a row for each set and the group")
check(two.chip.text:find("Nothing found") ~= nil, "2H: Nothing found, not 'in bank'")
check(not two.take.enabled and not two.away.enabled, "2H: both buttons off")
check(pr.take.text == "Take 1", "Prot Raid: Take 1 (trinket)  got " .. pr.take.text)
check(fury.away.text == "Put away 3", "Fury: Put away 3 (helm + 2 rings)  got " .. fury.away.text)
check(not fury.take.enabled, "Fury: nothing to take")

-- Put away Fury, then Take Prot Raid, clicked back to back.
fury.away.OnClick(); pr.take.OnClick(); run()
check(where(3) == "bank" and where(4) == "bank,bank", "Fury's helm and rings went in")
check(where(2) == "bags", "Prot Raid's trinket came out")
check(where(99) == "bags", "the item in no row was never touched")
check(where(5) == "bags,bank", "Argent Dawn untouched by Fury/Prot Raid buttons")
check(P and ns.Char().ticked["set:Prot Raid"] and not ns.Char().ticked["set:Fury"], "with-you marks follow the buttons")

-- Undo the last one (Take Prot Raid).
ns.Undo(); run()
check(where(2) == "bank", "Undo put the trinket back")
check(where(3) == "bank", "Undo only undid the last button")

-- Put it all away.
ns.Queue("*", "away"); run()
check(where(5) == "bank,bank", "Put it all away banked the Scourgestones")
check(where(99) == "bags", "Put it all away left the item in no row")

-- Put away tops up the stack already in the bank instead of taking a new slot.
local function stacks(id) local out = {}; for b, slots in pairs(C) do for _, v in ipairs(slots) do if v and v.id == id then out[#out + 1] = (b >= 0 and b <= 4 and "bags" or "bank") .. ":" .. v.n end end end; table.sort(out); return table.concat(out, ",") end
check(stacks(8) == "bank:4", "Put it all away also stacked the Corrupted ones  got " .. stacks(8))
for b, slots in pairs(C) do for i, v in ipairs(slots) do if v and v.id == 8 then slots[i] = false end end end
put(0, 6, 8, 1); put(-1, 3, 8, 3)
check(stacks(8) == "bags:1,bank:3", "setup: 1 Corrupted in bags, 3 in the bank  got " .. stacks(8))
ns.Queue("group:Corrupted", "away"); run()
check(stacks(8) == "bank:4", "Put away stacked onto the bank's 3 (one slot of 4)  got " .. stacks(8))
ns.Queue("group:Corrupted", "take"); run()
check(stacks(8) == "bags:4", "Take brings the stack of 4 back  got " .. stacks(8))
ns.Queue("group:Corrupted", "away"); run()

-- Click a row: its things stay lit until it's clicked again, another row is clicked, or the bank closes.
pr.OnClick(pr, "LeftButton")
check(ns.pinned == "set:Prot Raid" and pr.stripe.shown, "click Prot Raid: it's lit, with the gold stripe")
check(slowFn ~= nil, "a slow re-light runs while a row is lit")
check(where(2) == "bank", "lighting a row moved nothing")
fury.OnClick(fury, "LeftButton")
check(ns.pinned == "set:Fury" and fury.stripe.shown and not pr.stripe.shown, "click Fury: the light moves to Fury")
fury.OnClick(fury, "LeftButton")
check(ns.pinned == nil and not fury.stripe.shown and slowFn == nil, "click Fury again: nothing lit, re-light stopped")
ad.OnClick(ad, "RightButton")
check(ns.pinned == nil, "right-click still edits a group, it doesn't light it")
if ns.CloseEditor then ns.CloseEditor() end

-- Everything else: items in no set or group, never moved, can be hidden.
local other = rowNamed("Everything else")
check(other and other.row.items[99] and not other.row.items[5], "Everything else holds the item in no row, not group items")
check(other and other.never.shown and not other.take.shown and not other.away.shown, "Everything else: 'Never moved', no buttons")
other.OnClick(other, "LeftButton")
check(ns.pinned == "other", "Everything else can be lit too")
other.hide.OnClick()
check(ns.Char().hideOther and ns.pinned == nil and not (rowNamed("Everything else") or {}).shown, "Hide folds it away and unlights it")
ns.Char().hideOther = nil; ns.Refresh()
check(rowNamed("Everything else") and rowNamed("Everything else").shown, "Show brings it back")
pr.OnClick(pr, "LeftButton")
for _, f in ipairs(frames) do if f.OnEvent then f.OnEvent(f, "BANKFRAME_CLOSED") end end
check(ns.pinned == nil and slowFn == nil, "closing the bank turns the light off")
for _, f in ipairs(frames) do if f.OnEvent then f.OnEvent(f, "BANKFRAME_OPENED") end end

-- The reagent bag: its items show up and can be put away. Where things land is the game's call.
put(5, 1, 97, 5)  -- 97: a reagent in no row, in the reagent bag (2 slots)
ns.Refresh()
local other2 = rowNamed("Everything else")
check(other2 and other2.row.items[97], "a reagent-bag item shows in Everything else")
check(not C[5][2], "Take Argent Dawn earlier put nothing in the reagent bag (not reagents)")
ns.Char().groups[#ns.Char().groups + 1] = { name = "Mats", items = { 97, 96 } }
put(-1, 9, 96, 4)  -- 96: another reagent, already in the bank
ns.Refresh()
ns.Queue("group:Mats", "away"); run()
check(where(97) == "bank" and not C[5][1], "Put away takes it out of the reagent bag")
table.remove(ns.Char().groups)
for _, b in ipairs({ 0, 5 }) do for s = 1, #C[b] do if C[b][s] and REAGENTS[C[b][s].id] then C[b][s] = false end end end
ns.Refresh()

-- Reorder groups from the editor: Move up / Move down act right away.
local function link(label) for _, f in ipairs(frames) do local t = rawget(f, "text"); if type(t) == "table" and t.text == label then return f end end end
local before = ns.Char().groups[1].name .. "," .. ns.Char().groups[2].name
ns.OpenEditor(2)
local up, down = link("Move up"), link("Move down")
check(up and down and up.shown and up.enabled and not down.enabled, "editing the last group: Move up on, Move down off")
up.OnClick()
check(ns.Char().groups[1].name .. "," .. ns.Char().groups[2].name ~= before and not up.enabled and down.enabled, "Move up swapped it to the top, right away")
down.OnClick()
check(ns.Char().groups[1].name .. "," .. ns.Char().groups[2].name == before, "Move down put it back")
ns.CloseEditor()
ns.OpenEditor(nil)
check(not up.shown, "a new group has no Move up / Move down")
ns.CloseEditor()

-- Bank full: fill the bank's free slots, then Take nothing / Put away fails cleanly.
ns.Queue("group:Argent Dawn", "take"); run()
check(where(5) == "bags,bags", "Take Argent Dawn brought both stacks")
BankFrame:Hide()  -- the game says the bank closed before our event arrived
ns.Queue("group:Argent Dawn", "away"); run()
check(where(5) == "bags,bags" and not ns.packing, "bank window gone: stops, never right-clicks an item")
BankFrame:Show()
ns.Queue("group:Argent Dawn", "take"); run()
for s = 1, #C[-1] do if not C[-1][s] then put(-1, s, 98) end end
ns.Queue("group:Argent Dawn", "away"); run()
check(where(5) == "bags,bags" and not ns.packing, "full bank: stops without moving anything")

-- Deleting a group asks in our own popup, over the panel, and only Delete does it.
local nGroups = #ns.Char().groups
ns.OpenEditor(1)
local del = link("Delete this group")
del.OnClick()
check(BankLoadoutsPopup and BankLoadoutsPopup.shown and #ns.Char().groups == nGroups, "Delete asks first")
BankLoadoutsPopup.yes.OnClick()
check(not BankLoadoutsPopup.shown and #ns.Char().groups == nGroups - 1, "Delete in the popup deletes it")

-- Settings: size and colours are saved for the account.
ns.Style.SetSize(133)
check(BankLoadoutsDB.settings.size == 135 and ns.Style.Scale() == 1.35, "size goes in steps of 5%")
ns.Style.SetSize(900)
check(BankLoadoutsDB.settings.size == 150, "size stops at 150%")
BankLoadoutsDB.settings.palette = "protanopia"; ns.Refresh()
check(ns.Style.ColorOf("good")[3] == 1.00, "the colour choice is used")

if fails > 0 then print(fails .. " failed"); os.exit(1) end
print("all passed")
