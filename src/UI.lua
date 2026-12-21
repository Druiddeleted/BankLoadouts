-- The panel beside the bank, the hover highlight, and the "Make a group" box.
local _, ns = ...

local S = ns.Style
local Text, PAD = S.Text, S.PAD
local W = 400
local INNER = W - 2 * PAD

-- Panel ---------------------------------------------------------------------

local P = CreateFrame("Frame", "BankLoadoutsFrame", UIParent, "BackdropTemplate")
P:SetWidth(W)
P:Hide()
P:EnableMouse(true)
S.Backdrop(P)
P:SetClampedToScreen(true)
S.Sized(P)
S.Header(P, "Bank Loadouts")

local function ClosePanel()
  if ns.pinned then ns.Pin(nil) end
  ns.Highlight(nil)
  P:Hide()
  if ns.CloseEditor then ns.CloseEditor() end
end
local closeBtn = S.Close(P, ClosePanel)
S.Tip(closeBtn, { "Close", "It opens again with your bank. Type /bl to bring it back now." })
S.Gear(P, closeBtn, function() S.OpenOptions() end)

local space = Text(P, "GameFontDisableSmall")
space:SetPoint("TOPLEFT", PAD, -48)

local setsHeader = S.Heading(P, "Equipment sets")
local groupsHeader = S.Heading(P, "My groups")
local otherHeader = S.Heading(P, "Not in any row")
local noSets = Text(P, "GameFontDisableSmall")
noSets:SetText("No sets yet. Make them on the character screen.")

local makeGroup = S.Link(P, "+ Make a group", function() ns.OpenEditor(nil) end)
local showOther = S.Link(P, "", function() ns.Char().hideOther = nil; ns.Refresh() end, true)

local divider = S.Solid(P, "ARTWORK", S.LINE)
divider:SetSize(INNER, 1)

local status = Text(P, "GameFontHighlightSmall")
status:SetWidth(INNER - 74)
status:SetWordWrap(true)

local undoBtn = S.RedButton(P, "Undo", 54, function() ns.Undo(); ns.Refresh() end, true)
S.Tip(undoBtn, { "Undo", "Moves back exactly what the last button moved." })

local awayBtn = S.RedButton(P, "Put it all away", INNER, function() ns.Queue("*", "away"); ns.Refresh() end)
S.Tip(awayBtn, { "Put it all away", "Puts every row's things in the bank. Worn gear and things in no row stay put." })

-- Drag the corner to change the size (also in the settings).
S.Grip(P)

-- One row per set or group: name and where it is, then Take and Put away.
local rowPool = {}
local hovering, pinnedItems = false, nil
local function Row(i)
  if rowPool[i] then return rowPool[i] end
  local r = S.Row(P)
  r:SetSize(W - 4, 40)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.name = Text(r, "GameFontHighlight")
  r.name:SetPoint("TOPLEFT", PAD - 2, -6)
  r.name:SetWordWrap(false)
  r.chip = Text(r, "GameFontNormalSmall")
  r.chip:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
  r.counts = Text(r, "GameFontDisableSmall")
  r.counts:SetPoint("BOTTOMLEFT", PAD - 2, 6)
  r.counts:SetWordWrap(false)
  r.away = S.RedButton(r, "Put away", 92, nil, true)
  r.away:SetPoint("RIGHT", -PAD + 2, 0)
  r.take = S.RedButton(r, "Take", 66, nil, true)
  r.take:SetPoint("RIGHT", r.away, "LEFT", -4, 0)
  r.counts:SetPoint("RIGHT", r.take, "LEFT", -6, 0)
  r.never = Text(r, "GameFontDisableSmall")
  r.never:SetText("Never moved")
  r.never:SetPoint("RIGHT", -52, 0)
  r.hide = S.Link(r, "Hide", function()
    if ns.pinned == "other" then ns.Pin(nil) end
    ns.Char().hideOther = true
    ns.Refresh()
  end, true)
  r.hide:SetSize(26, 18)
  r.hide:SetPoint("RIGHT", -PAD + 2, 0)

  r:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      if r.row.kind == "group" then ns.OpenEditor(r.row.index) end
    else
      ns.Pin(ns.pinned ~= r.row.key and r.row.key or nil)
    end
  end)
  r.take:SetScript("OnClick", function() ns.Queue(r.row.key, "take", r.row.name); ns.Refresh() end)
  r.away:SetScript("OnClick", function() ns.Queue(r.row.key, "away", r.row.name, r.keptNote); ns.Refresh() end)

  local function Enter()
    hovering = true
    ns.Highlight(r.row.items)
    local lines = { r.row.name }
    if r.row.kind == "other" then
      lines[2] = "Things in no set or group. Bank Loadouts never moves these."
    elseif r.nothing then
      lines[2] = "None of this is in your bags or bank. Is it on another character, or sold?"
    else
      lines[2] = "Its things are lit up in your bags and bank."
    end
    lines.hint = {}
    if not r.nothing then
      lines.hint[1] = ns.pinned == r.row.key and "Click to stop keeping them lit." or "Click to keep them lit."
    end
    if r.row.kind == "group" then lines.hint[#lines.hint + 1] = "Right-click to change, move or delete this group." end
    S.ShowTip(r, lines)
  end
  local function Leave()
    hovering = false
    ns.Highlight(pinnedItems)
    GameTooltip:Hide()
  end
  r:SetScript("OnEnter", Enter)
  r:SetScript("OnLeave", Leave)
  r.take:SetScript("OnEnter", function(b) ns.Highlight(r.row.items); S.ShowTip(b, r.takeTip) end)
  r.take:SetScript("OnLeave", Leave)
  r.away:SetScript("OnEnter", function(b) ns.Highlight(r.row.items); S.ShowTip(b, r.awayTip) end)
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

-- Everything in your bags or bank that no set or group names. Worn gear isn't counted.
local function OtherRow(rows, have)
  local named = {}
  for _, row in ipairs(rows) do for id in pairs(row.items) do named[id] = true end end
  local items, count = {}, 0
  for id, h in pairs(have) do
    if not named[id] and h.slots.bags + h.slots.bank > 0 then
      items[id] = true
      count = count + h.slots.bags + h.slots.bank
    end
  end
  return { key = "other", kind = "other", name = "Everything else", items = items, count = count }
end

-- Keep one row's things lit until it's clicked again or the bank closes.
-- A slow re-light catches bag windows that open, scroll or re-sort after the click.
local relight
function ns.Pin(key)
  ns.pinned = key
  lastMessage = nil
  if relight then relight:Cancel(); relight = nil end
  if key then relight = C_Timer.NewTicker(1, function() if not hovering then ns.Highlight(pinnedItems) end end) end
  ns.Refresh()
  if not key and not hovering then ns.Highlight(nil) end
end

function ns.Refresh()
  if not P:IsShown() then return end
  local rows = ns.Rows()
  local have = ns.Have(true)
  local busy = ns.packing
  local bankFree, bagsFree = ns.FreeSlots(ns.BANK), ns.FreeSlots(ns.BAGS)
  local bankText = bankFree .. " free"
  space:SetText("Bank: " .. (bankFree < 10 and S.Marked("warn", bankText) or S.Paint(S.BODY, bankText))
    .. "   ·   Bags: " .. S.Paint(S.BODY, bagsFree .. " free"))

  local y = -70
  local i = 0
  local function Place(region, height, x)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", x or PAD, y)
    y = y - height
  end

  local other = OtherRow(rows, have)
  local hideOther = ns.Char().hideOther
  local list = { rows, rows, { other } }
  local found
  for pass = 1, 3 do
    local kind = ({ "set", "group", "other" })[pass]
    if pass == 3 then
      Place(makeGroup, 26)
      otherHeader:SetShown(not hideOther)
      showOther:SetShown(hideOther and true or false)
      if hideOther then
        showOther:SetLabel(("+ Show everything else (%d)"):format(other.count))
        Place(showOther, 20)
        break
      end
    end
    Place(({ setsHeader, groupsHeader, otherHeader })[pass], 16)
    local any = false
    for _, row in ipairs(list[pass]) do
      if row.kind == kind then
        any = true
        i = i + 1
        local r = Row(i)
        r.row = row
        if row.key == ns.pinned then found = row end
        r:SetPicked(row.key == ns.pinned)
        local isOther = row.kind == "other"
        r.never:SetShown(isOther)
        r.hide:SetShown(isOther)
        r.take:SetShown(not isOther)
        r.away:SetShown(not isOther)
        r.name:SetText((row.key == ns.pinned and S.PICKED or "") .. row.name)
        local bags, bank, worn = Where(row, have)
        local kept, keptBy = Kept(row, rows, have)
        r.nothing = bags + bank + worn == 0
        local q = ns.Queued(row.key)
        if q == "moving" then r.chip:SetText(S.Paint(S.GOLD, "Moving..."))
        elseif q == "waiting" then r.chip:SetText(S.Paint(S.GOLD, "Waiting"))
        elseif r.nothing then r.chip:SetText(S.Paint(S.QUIET, "Nothing found"))
        elseif bank == 0 then r.chip:SetText(S.Marked("good", "With you"))
        elseif bags + worn == 0 then r.chip:SetText(S.Paint(S.BODY, "In the bank"))
        else r.chip:SetText(S.Paint(S.BODY, "Some of each")) end
        if isOther then r.chip:SetText("") end
        r.name:SetWidth(0)
        local full = r.name.GetUnboundedStringWidth and r.name:GetUnboundedStringWidth() or r.name:GetStringWidth()
        -- Room for the name: the row, less its left edge, the chip, and what sits on the right.
        local right = isOther and (r.never:GetStringWidth() + 52 + 10) or (66 + 4 + 92 + PAD - 2 + 10)
        local chipW = isOther and 0 or (r.chip:GetStringWidth() + 6)
        r.name:SetWidth(math.min(full + 2, W - 4 - (PAD - 2) - right - chipW))

        local parts = {}
        if bags > 0 then parts[#parts + 1] = bags .. " in bags" end
        if worn > 0 then parts[#parts + 1] = worn .. " worn" end
        if bank > 0 then parts[#parts + 1] = bank .. " in bank" end
        if kept > 0 then parts[#parts + 1] = kept .. " used by " .. keptBy end
        if row.kind == "set" then
          local missing = ns.Missing(row, have)
          if missing > 0 and not r.nothing then parts[#parts + 1] = S.Marked("warn", missing .. " missing") end
        end
        r.counts:SetText(r.nothing and (isOther and "Everything has a row" or "Not in your bags or bank") or table.concat(parts, " · "))

        r:SetAlpha(r.nothing and 0.7 or 1)

        if not isOther then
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
        end
        Place(r, 40, 2)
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
  if ns.pinned and not found then ns.pinned = nil end
  pinnedItems = found and found.items or nil

  local all = ns.StacksOf(ns.BAGS, (ns.RowMoves(rows, ns.Char().ticked, have, "*", "away")))
  awayBtn:SetText(all > 0 and ("Put it all away (" .. all .. ")") or "Put it all away")
  awayBtn:SetEnabled(all > 0 and not busy)
  Place(awayBtn, 32)
  Place(divider, 8)

  if busy then
    status:SetText(S.Paint(S.GOLD, stepMsg or "Moving..."))
  elseif lastMessage then
    status:SetText(S.Marked(lastOk and "good" or "warn", lastMessage))
  elseif found then
    status:SetText(S.Paint(S.GOLD, ("Lit: %s's things. Click it again to stop."):format(found.name)))
  else
    status:SetText(S.Paint(S.QUIET, "Each button only moves its own row."))
  end
  undoBtn:ClearAllPoints()
  undoBtn:SetPoint("TOPRIGHT", P, "TOPRIGHT", -PAD, y + 2)
  undoBtn:SetShown(ns.last ~= nil and not busy and lastOk)
  Place(status, math.max(status:GetStringHeight(), 18) + 8)
  P:SetHeight(-y + 10) -- room for the size corner under the last line
  if not hovering then ns.Highlight(pinnedItems) end -- last, so a bag addon's frame can't stop the layout
end

function ns.OnPackStep(job, n)
  local what = job.undo and "Undoing" or job.key == "*" and "Putting it all away"
    or (job.action == "take" and "Taking " or "Putting away ") .. job.name
  stepMsg = ("%s... %d moved"):format(what, n)
  status:SetText(S.Paint(S.GOLD, stepMsg))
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

-- The bag and slot an item button shows, or nothing. Some frames (EllesmereUI's aura
-- icons) answer with "secret" values an addon may not test, so this runs in pcall.
local function SlotOf(f)
  if not (f:IsObjectType("ItemButton") or f.GetBagID) then return end
  local parent = f:GetParent()
  local bag = parent and parent.GetID and parent:GetID()
  local slot = f:GetID()
  if bag and inContainer[bag] and slot and slot >= 1 and f:IsVisible() then return bag, slot end
end

function ns.Highlight(items)
  if not items then
    for _, tex in pairs(shades) do tex:Hide() end
    return
  end
  local f = EnumerateFrames()
  while f do
    local ok, bag, slot = pcall(SlotOf, f)
    if ok and bag then
      do
        local id = C_Container.GetContainerItemID(bag, slot)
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

local ORDER = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
function ns.Strata(s) return (ORDER[s] or 0) > ORDER.HIGH and s or "HIGH" end

local function Anchor()
  S.ApplyScale()
  local bank = (EUI_BankFrame and EUI_BankFrame:IsShown() and EUI_BankFrame)
    or (BankFrame and BankFrame:IsShown() and BankFrame)
  P:ClearAllPoints()
  if bank then
    -- At least HIGH, so unit frames and the like (MEDIUM) can't draw over the panel.
    P:SetFrameStrata(ns.Strata(bank:GetFrameStrata()))
    P:SetFrameLevel(bank:GetFrameLevel() + 5)
    P:SetPoint("TOPLEFT", bank, "TOPRIGHT", 4, 0)
  else
    P:SetFrameStrata("HIGH")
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
  ClosePanel()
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
SlashCmdList.BANKLOADOUTS = function(arg)
  if strtrim(arg or ""):lower() == "settings" then
    S.OpenOptions()
  elseif not ns.bankOpen then
    S.Say("open your bank to use it. /bl settings opens the settings.")
  elseif P:IsShown() then
    ClosePanel()
  else
    Anchor(); P:Show(); ns.Refresh()
  end
end
