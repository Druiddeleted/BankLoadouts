-- The panel beside the bank, the hover highlight, and the "Make a group" box.
local _, ns = ...

local W = 340
local ACCENT = { 0.86, 0.65, 0.50 }

local function Backdrop(f, edge)
  f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
  f:SetBackdropColor(0.05, 0.04, 0.03, 0.96)
  local c = edge or { 0.23, 0.18, 0.14 }
  f:SetBackdropBorderColor(c[1], c[2], c[3], 1)
end

local function Text(parent, template, r, g, b)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
  fs:SetJustifyH("LEFT")
  if r then fs:SetTextColor(r, g, b) end
  return fs
end

-- Panel ---------------------------------------------------------------------

local P = CreateFrame("Frame", "BankLoadoutsFrame", UIParent, "BackdropTemplate")
P:SetWidth(W)
P:Hide()
P:EnableMouse(true)
Backdrop(P, ACCENT)

local title = Text(P, "GameFontNormalLarge", ACCENT[1], ACCENT[2], ACCENT[3])
title:SetPoint("TOPLEFT", 14, -12)
title:SetText("Bank Loadouts")

local space = Text(P, "GameFontDisableSmall")
space:SetPoint("TOPLEFT", 14, -34)

local setsHeader = Text(P, "GameFontDisableSmall")
setsHeader:SetText("EQUIPMENT SETS")
local groupsHeader = Text(P, "GameFontDisableSmall")
groupsHeader:SetText("MY GROUPS")
local noSets = Text(P, "GameFontDisableSmall")
noSets:SetText("No sets yet. Make them on the character screen.")

local makeGroup = CreateFrame("Button", nil, P)
makeGroup:SetSize(200, 18)
local makeGroupText = Text(makeGroup, "GameFontNormal")
makeGroupText:SetPoint("LEFT")
makeGroupText:SetText("+ Make a group")
makeGroup:SetScript("OnClick", function() ns.OpenEditor(nil) end)
makeGroup:SetScript("OnEnter", function() makeGroupText:SetTextColor(1, 1, 1) end)
makeGroup:SetScript("OnLeave", function() makeGroupText:SetTextColor(1, 0.82, 0) end)

-- A quiet flat button: dark box, thin border, greys out when there's nothing to do.
local function Flat(parent, w, h, edge)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(w, h)
  Backdrop(b, edge)
  local fs = b:CreateFontString(nil, "OVERLAY")
  fs:SetPoint("CENTER")
  b:SetFontString(fs)
  b:SetNormalFontObject("GameFontHighlightSmall")
  b:SetHighlightFontObject("GameFontNormalSmall")
  b:SetDisabledFontObject("GameFontDisableSmall")
  b.edge = edge or { 0.23, 0.18, 0.14 }
  hooksecurefunc(b, "SetEnabled", function(self, on)
    local c = on and self.edge or { 0.16, 0.13, 0.10 }
    self:SetBackdropBorderColor(c[1], c[2], c[3], 1)
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

local function Tip(owner, lines)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  for i, l in ipairs(lines) do
    if i == 1 then GameTooltip:AddLine(l) else GameTooltip:AddLine(l, 1, 1, 1, true) end
  end
  GameTooltip:Show()
end

local divider = P:CreateTexture(nil, "ARTWORK")
divider:SetColorTexture(0.23, 0.18, 0.14, 1)
divider:SetSize(W - 28, 1)

local status = Text(P, "GameFontHighlightSmall")
status:SetWidth(W - 28 - 50)
status:SetWordWrap(true)

local undoBtn = Flat(P, 44, 18)
undoBtn:SetText("Undo")
undoBtn:SetScript("OnClick", function() ns.Undo(); ns.Refresh() end)
undoBtn:SetScript("OnEnter", function(b) Tip(b, { "Undo", "Moves back exactly what the last button moved." }) end)

local awayBtn = Flat(P, W - 28, 24)
awayBtn:SetScript("OnClick", function() ns.Queue("*", "away"); ns.Refresh() end)
awayBtn:SetScript("OnEnter", function(b)
  Tip(b, { "Put it all away", "Puts every row's things in the bank. Worn gear and things in no row stay put." })
end)

-- One row per set or group: name and where it is, then Take and Put away.
local rowPool = {}
local function Row(i)
  if rowPool[i] then return rowPool[i] end
  local r = CreateFrame("Button", nil, P, "BackdropTemplate")
  r:SetSize(W - 28, 40)
  Backdrop(r)
  r:RegisterForClicks("RightButtonUp")
  r.name = Text(r, "GameFontHighlight")
  r.name:SetPoint("TOPLEFT", 8, -6)
  r.name:SetWordWrap(false)
  r.chip = Text(r, "GameFontNormalSmall")
  r.chip:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
  r.counts = Text(r, "GameFontDisableSmall")
  r.counts:SetPoint("BOTTOMLEFT", 8, 6)
  r.counts:SetWordWrap(false)
  r.away = Flat(r, 76, 24)
  r.away:SetPoint("RIGHT", -6, 0)
  r.take = Flat(r, 58, 24, ACCENT)
  r.take:SetPoint("RIGHT", r.away, "LEFT", -4, 0)
  r.counts:SetPoint("RIGHT", r.take, "LEFT", -6, 0)

  r:SetScript("OnClick", function()
    if r.row.kind == "group" then ns.OpenEditor(r.row.index) end
  end)
  r.take:SetScript("OnClick", function() ns.Queue(r.row.key, "take", r.row.name); ns.Refresh() end)
  r.away:SetScript("OnClick", function() ns.Queue(r.row.key, "away", r.row.name, r.keptNote); ns.Refresh() end)

  local function Enter()
    r:SetBackdropBorderColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    ns.Highlight(r.row.items)
    local lines = { r.row.name }
    if r.nothing then
      lines[2] = "None of this is in your bags or bank. Is it on another character, or sold?"
    else
      lines[2] = "Its things are lit up in your bags and bank."
    end
    if r.row.kind == "group" then lines[#lines + 1] = "|cffb3b3b3Right-click to change or delete this group.|r" end
    Tip(r, lines)
  end
  local function Leave()
    r:SetBackdropBorderColor(0.23, 0.18, 0.14, 1)
    ns.Highlight(nil)
    GameTooltip:Hide()
  end
  r:SetScript("OnEnter", Enter)
  r:SetScript("OnLeave", Leave)
  r.take:SetScript("OnEnter", function(b) ns.Highlight(r.row.items); Tip(b, r.takeTip) end)
  r.take:SetScript("OnLeave", Leave)
  r.away:SetScript("OnEnter", function(b) ns.Highlight(r.row.items); Tip(b, r.awayTip) end)
  r.away:SetScript("OnLeave", Leave)
  rowPool[i] = r
  return r
end

-- Slots, not item counts: 60 Scourgestones in two stacks is "2", like the bank shows.
local function Where(row, have)
  local bags, bank, worn = 0, 0, 0
  for id in pairs(row.items) do
    local h = have[id]
    if h then bags, bank, worn = bags + h.slots.bags, bank + h.slots.bank, worn + h.slots.worn end
  end
  return bags, bank, worn
end

-- Things of this row in your bags that another row that's with you also uses.
local function Kept(row, rows, have)
  local ticked = ns.Char().ticked
  local n, by = 0, nil
  for id in pairs(row.items) do
    local h = have[id]
    if h and h.bags > 0 then
      for _, other in ipairs(rows) do
        if other.key ~= row.key and ticked[other.key] and other.items[id] then
          n, by = n + h.slots.bags, by or other.name
          break
        end
      end
    end
  end
  return n, by
end

local lastMessage, lastOk, stepMsg

function ns.Refresh()
  if not P:IsShown() then return end
  local rows = ns.Rows()
  local have = ns.Have(true)
  local busy = ns.packing
  local bankFree, bagsFree = ns.FreeSlots(ns.BANK), ns.FreeSlots(ns.BAGS)
  local color = bankFree < 10 and "|cffffb070" or "|cffd8cfc4"
  space:SetText(("Bank: %s%d free|r   ·   Bags: %d free"):format(color, bankFree, bagsFree))

  local y = -54
  local i = 0
  local function Place(region, height, x)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", x or 14, y)
    y = y - height
  end

  for pass = 1, 2 do
    local kind = pass == 1 and "set" or "group"
    Place(pass == 1 and setsHeader or groupsHeader, 16)
    local any = false
    for _, row in ipairs(rows) do
      if row.kind == kind then
        any = true
        i = i + 1
        local r = Row(i)
        r.row = row
        r.name:SetText(row.name)
        local bags, bank, worn = Where(row, have)
        local kept, keptBy = Kept(row, rows, have)
        r.nothing = bags + bank + worn == 0
        local q = ns.Queued(row.key)
        if q == "moving" then r.chip:SetText("|cffdca77fMoving...|r")
        elseif q == "waiting" then r.chip:SetText("|cffdca77fWaiting|r")
        elseif r.nothing then r.chip:SetText("|cff7d7064Nothing found|r")
        elseif bank == 0 then r.chip:SetText("|cff8fd19bWith you|r")
        elseif bags + worn == 0 then r.chip:SetText("|cffc9bba9In the bank|r")
        else r.chip:SetText("|cffe6c08fSome of each|r") end
        r.name:SetWidth(0)
        local full = r.name.GetUnboundedStringWidth and r.name:GetUnboundedStringWidth() or r.name:GetStringWidth()
        r.name:SetWidth(math.min(full + 2, W - 28 - 156 - r.chip:GetStringWidth()))

        local parts = {}
        if bags > 0 then parts[#parts + 1] = bags .. " in bags" end
        if worn > 0 then parts[#parts + 1] = worn .. " worn" end
        if bank > 0 then parts[#parts + 1] = bank .. " in bank" end
        if kept > 0 then parts[#parts + 1] = kept .. " used by " .. keptBy end
        if row.kind == "set" then
          local missing = ns.Missing(row, have)
          if missing > 0 and not r.nothing then parts[#parts + 1] = "|cffff8a7a" .. missing .. " missing|r" end
        end
        r.counts:SetText(r.nothing and "Not in your bags or bank" or table.concat(parts, " · "))
        r:SetAlpha(r.nothing and 0.7 or 1)

        local t = ns.StacksOf(ns.BANK, (ns.RowMoves(rows, ns.Char().ticked, have, row.key, "take")))
        local a = ns.StacksOf(ns.BAGS, (ns.RowMoves(rows, ns.Char().ticked, have, row.key, "away")))
        r.take:SetText(t > 0 and ("Take " .. t) or "Take")
        r.away:SetText(a > 0 and ("Put away " .. a) or "Put away")
        r.take:SetEnabled(t > 0 and not q)
        r.away:SetEnabled(a > 0 and not q)
        r.takeTip = { "Take", t > 0 and ("Brings " .. t .. " from the bank to your bags.") or "Nothing of this is in the bank." }
        if a > 0 then
          r.awayTip = { "Put away", "Puts " .. a .. " from your bags in the bank." .. (kept > 0 and (" " .. kept .. " more stay: " .. keptBy .. " uses them.") or "") }
        elseif kept > 0 then
          r.awayTip = { "Put away", "What's in your bags is also used by " .. keptBy .. ", which is with you." }
        elseif worn > 0 and bags == 0 then
          r.awayTip = { "Put away", "You're wearing it. Worn gear never moves." }
        else
          r.awayTip = { "Put away", "Nothing of this is in your bags." }
        end
        r.keptNote = kept > 0 and (kept .. " stayed: " .. keptBy .. " uses " .. (kept > 1 and "them." or "it.")) or nil
        Place(r, 44)
        r:Show()
      end
    end
    if pass == 1 then
      noSets:SetShown(not any)
      if not any then Place(noSets, 20) end
    end
    y = y - 8
  end
  for j = i + 1, #rowPool do rowPool[j]:Hide() end

  Place(makeGroup, 26)
  Place(divider, 8)

  if busy then
    status:SetText("|cffdca77f" .. (stepMsg or "Moving...") .. "|r")
  elseif lastMessage then
    status:SetText(lastOk and ("|cff8fd19b" .. lastMessage .. "|r") or ("|cffffb070" .. lastMessage .. "|r"))
  else
    status:SetText("|cffb3a594Each button only moves its own row.|r")
  end
  local top = y
  Place(status, math.max(status:GetStringHeight(), 18) + 8)
  undoBtn:ClearAllPoints()
  undoBtn:SetPoint("TOPRIGHT", P, "TOPRIGHT", -14, top + 1)
  undoBtn:SetShown(ns.last ~= nil and not busy and lastOk)

  local all = ns.StacksOf(ns.BAGS, (ns.RowMoves(rows, ns.Char().ticked, have, "*", "away")))
  awayBtn:SetText(all > 0 and ("Put it all away (" .. all .. ")") or "Put it all away")
  awayBtn:SetEnabled(all > 0 and not busy)
  Place(awayBtn, 30)
  P:SetHeight(-y + 6)
end

function ns.OnPackStep(job, n)
  local what = job.undo and "Undoing" or job.key == "*" and "Putting it all away"
    or (job.action == "take" and "Taking " or "Putting away ") .. job.name
  stepMsg = ("%s... %d moved"):format(what, n)
  status:SetText("|cffdca77f" .. stepMsg .. "|r")
end

function ns.OnPackDone(message, ok)
  lastMessage, lastOk, stepMsg = message, ok, nil
  ns.Refresh()
end

-- Highlight -------------------------------------------------------------------
-- Dims every bag and bank slot that isn't in the hovered row. Works on any item
-- slot that follows Blizzard's layout (bag = parent's ID, slot = own ID), which
-- EllesmereUIBags does. If a bag addon update breaks it, only the dimming stops.

local inContainer = {}
for _, b in ipairs(ns.BAGS) do inContainer[b] = true end
for _, b in ipairs(ns.BANK) do inContainer[b] = true end
local shades = setmetatable({}, { __mode = "k" })

function ns.Highlight(items)
  if not items then
    for _, tex in pairs(shades) do tex:Hide() end
    return
  end
  local f = EnumerateFrames()
  while f do
    if f:IsVisible() and (f:IsObjectType("ItemButton") or f.GetBagID) then
      local parent = f:GetParent()
      local bag = parent and parent.GetID and parent:GetID()
      if bag and inContainer[bag] then
        local id = C_Container.GetContainerItemID(bag, f:GetID())
        local tex = shades[f]
        if not tex then
          tex = f:CreateTexture(nil, "OVERLAY", nil, 7)
          tex:SetAllPoints(f)
          tex:SetColorTexture(0, 0, 0, 0.75)
          shades[f] = tex
        end
        tex:SetShown(not (id and items[id]))
      end
    end
    f = EnumerateFrames(f)
  end
end

-- Showing with the bank -------------------------------------------------------

local function Anchor()
  local bank = (EUI_BankFrame and EUI_BankFrame:IsShown() and EUI_BankFrame)
    or (BankFrame and BankFrame:IsShown() and BankFrame)
  P:ClearAllPoints()
  if bank then
    P:SetFrameStrata(bank:GetFrameStrata())
    P:SetFrameLevel(bank:GetFrameLevel() + 5)
    P:SetPoint("TOPLEFT", bank, "TOPRIGHT", 4, 0)
  else
    P:SetPoint("LEFT", UIParent, "CENTER", 60, 0)
  end
end

local function BankOpened()
  ns.bankOpen = true
  lastMessage = nil
  C_Timer.After(0.1, function()
    if not ns.bankOpen then return end
    Anchor()
    P:Show()
    ns.Refresh()
  end)
end

local function BankClosed()
  ns.bankOpen = false
  ns.Highlight(nil)
  P:Hide()
  if ns.CloseEditor then ns.CloseEditor() end
end

local pending = false
local function RefreshSoon()
  if pending or not P:IsShown() then return end
  pending = true
  C_Timer.After(0.2, function() pending = false; ns.Refresh() end)
end

local BANKER = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.Banker
local ev = CreateFrame("Frame")
for _, e in ipairs({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
  "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED",
  "EQUIPMENT_SETS_CHANGED", "PLAYER_EQUIPMENT_CHANGED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, arg)
  if event == "BANKFRAME_OPENED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and arg == BANKER) then
    if not ns.bankOpen then BankOpened() end
  elseif event == "BANKFRAME_CLOSED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and arg == BANKER) then
    if ns.bankOpen then BankClosed() end
  else
    RefreshSoon()
  end
end)

SLASH_BANKLOADOUTS1 = "/bankloadouts"
SLASH_BANKLOADOUTS2 = "/bl"
SlashCmdList.BANKLOADOUTS = function()
  if not ns.bankOpen then
    print("|cffdca77fBank Loadouts:|r open your bank to use it.")
  elseif P:IsShown() then
    P:Hide()
  else
    Anchor(); P:Show(); ns.Refresh()
  end
end
