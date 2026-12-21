-- The "Make a group" box: a name, a list of items, and a box to drop items on.
local _, ns = ...

local S = ns.Style
local Text, PAD = S.Text, S.PAD
local W, MAX_LINES = 280, 14

local E = CreateFrame("Frame", "BankLoadoutsEditor", UIParent, "BackdropTemplate")
E:SetWidth(W)
E:Hide()
E:EnableMouse(true)
E:SetClampedToScreen(true)
S.Backdrop(E)
S.Sized(E)

local editing, items -- group index (nil = new group), list of item IDs

local heading = S.Header(E)
S.Close(E, function() E:Hide() end)

local nameLabel = S.Heading(E, "Group name")
nameLabel:SetPoint("TOPLEFT", PAD, -50)

local nameBox = CreateFrame("EditBox", nil, E, "InputBoxTemplate")
nameBox:SetSize(W - 36, 24)
nameBox:SetPoint("TOPLEFT", 20, -64)
nameBox:SetAutoFocus(false)
nameBox:SetMaxLetters(40)
nameBox:SetScript("OnEscapePressed", nameBox.ClearFocus)
nameBox:SetScript("OnEnterPressed", nameBox.ClearFocus)

local lines = {}
local function Line(i)
  if lines[i] then return lines[i] end
  local l = CreateFrame("Frame", nil, E)
  l:SetSize(W - 2 * PAD, 24)
  l.icon = l:CreateTexture(nil, "ARTWORK")
  l.icon:SetSize(20, 20)
  l.icon:SetPoint("LEFT")
  l.name = Text(l, "GameFontHighlightSmall")
  l.name:SetPoint("LEFT", 26, 0)
  l.name:SetPoint("RIGHT", -30, 0)
  l.remove = S.RedButton(l, "x", 24, function() table.remove(items, l.index); ns.DrawEditor() end, true)
  l.remove:SetPoint("RIGHT")
  S.Tip(l.remove, { "Take it out", "Takes this item out of the group. The item itself stays where it is." })
  lines[i] = l
  return l
end

local more = Text(E, "GameFontDisableSmall")

-- Drop an item here (drag it, or click while holding it).
local drop = CreateFrame("Button", nil, E, "BackdropTemplate")
drop:SetSize(W - 2 * PAD, 56)
S.Well(drop)
S.Wash(drop)
local dropText = Text(drop, "GameFontHighlight")
dropText:SetPoint("CENTER")
dropText:SetText("Drag an item here")
local function Drop()
  local kind, id = GetCursorInfo()
  if kind ~= "item" or not id then return end
  ClearCursor()
  for _, have in ipairs(items) do if have == id then return end end
  items[#items + 1] = id
  ns.DrawEditor()
end
drop:SetScript("OnReceiveDrag", Drop)
drop:SetScript("OnClick", Drop)

local problem = Text(E, "GameFontHighlightSmall")
problem:SetWidth(W - 2 * PAD)

local save = S.RedButton(E, "Save group", 120)
local cancel = S.RedButton(E, "Cancel", 90, function() E:Hide() end)
-- Order: "2nd of 3 groups", then Move up / Move down. A move happens right away, not on Save.
local orderText = Text(E, "GameFontDisableSmall")
local up, down = S.Link(E, "Move up", nil, true), S.Link(E, "Move down", nil, true)
up:SetWidth(52); down:SetWidth(64)
local function Ordinal(n)
  local last2, last = n % 100, n % 10
  local suffix = (last2 >= 11 and last2 <= 13) and "th" or ({ "st", "nd", "rd" })[last] or "th"
  return n .. suffix
end
local function Move(by)
  local groups = ns.Char().groups
  local to = editing and editing + by
  if not to or to < 1 or to > #groups then return end
  groups[editing], groups[to] = groups[to], groups[editing]
  editing = to
  ns.DrawEditor()
  ns.Refresh()
end
up:SetScript("OnClick", function() Move(-1) end)
down:SetScript("OnClick", function() Move(1) end)

-- Delete is a link on its own line, away from Save and Cancel. It still asks first.
local delete = S.Link(E, "Delete this group", nil, true)
delete:SetWidth(130)

local function ItemName(id)
  local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or (GetItemInfo and GetItemInfo(id))
  return name or ("Loading item " .. id .. "...")
end
local function ItemIcon(id)
  return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id)) or 134400
end

function ns.DrawEditor()
  local y = -98
  for i = 1, math.max(#items, #lines) do
    local id = items[i]
    if id and i <= MAX_LINES then
      local l = Line(i)
      l.index = i
      l.icon:SetTexture(ItemIcon(id))
      l.name:SetText(ItemName(id))
      l:ClearAllPoints()
      l:SetPoint("TOPLEFT", PAD, y)
      l:Show()
      y = y - 26
    elseif lines[i] then
      lines[i]:Hide()
    end
  end
  more:SetShown(#items > MAX_LINES)
  if #items > MAX_LINES then
    more:SetText(("and %d more"):format(#items - MAX_LINES))
    more:ClearAllPoints(); more:SetPoint("TOPLEFT", PAD, y - 2); y = y - 18
  end
  drop:ClearAllPoints(); drop:SetPoint("TOPLEFT", PAD, y - 6); y = y - 68
  problem:ClearAllPoints(); problem:SetPoint("TOPLEFT", PAD, y)
  if problem:GetText() and problem:GetText() ~= "" then y = y - problem:GetStringHeight() - 6 end
  save:ClearAllPoints(); save:SetPoint("TOPLEFT", PAD, y)
  cancel:ClearAllPoints(); cancel:SetPoint("LEFT", save, "RIGHT", 8, 0)
  local n = #ns.Char().groups
  local showOrder = editing ~= nil and n > 1
  orderText:SetShown(showOrder); up:SetShown(showOrder); down:SetShown(showOrder)
  local below = y - 40
  if showOrder then
    orderText:SetText(("%s of %d groups"):format(Ordinal(editing), n))
    orderText:ClearAllPoints(); orderText:SetPoint("TOPLEFT", PAD, below)
    up:ClearAllPoints(); up:SetPoint("LEFT", orderText, "RIGHT", 12, 0)
    down:ClearAllPoints(); down:SetPoint("LEFT", up.text, "RIGHT", 12, 0)
    up:SetOn(editing > 1); down:SetOn(editing < n)
    below = below - 24
  end
  delete:ClearAllPoints(); delete:SetPoint("TOPLEFT", PAD, below)
  delete:SetShown(editing ~= nil)
  E:SetHeight(-below + (editing and 28 or 0))
end

save:SetScript("OnClick", function()
  local name = strtrim(nameBox:GetText() or "")
  local groups = ns.Char().groups
  if name == "" then problem:SetText(S.Marked("warn", "Give the group a name.")) return ns.DrawEditor() end
  for i, g in ipairs(groups) do
    if i ~= editing and g.name:lower() == name:lower() then
      problem:SetText(S.Marked("warn", "You already have a group called " .. g.name .. ".")) return ns.DrawEditor()
    end
  end
  local ticked = ns.Char().ticked
  if editing then
    local g = groups[editing]
    if g.name ~= name then -- keep its tick when renamed
      ticked["group:" .. name] = ticked["group:" .. g.name]
      ticked["group:" .. g.name] = nil
    end
    g.name, g.items = name, items
  else
    groups[#groups + 1] = { name = name, items = items }
  end
  E:Hide()
  ns.Refresh()
end)

delete:SetScript("OnClick", function()
  local index = editing
  local g = ns.Char().groups[index]
  if not g then return end
  S.Popup({
    title = "Delete " .. g.name .. "?", text = "Your items stay where they are.", yes = "Delete", owner = E,
    onYes = function()
      table.remove(ns.Char().groups, index)
      ns.Char().ticked["group:" .. g.name] = nil
      E:Hide()
      ns.Refresh()
    end,
  })
end)

function ns.OpenEditor(index)
  editing = index
  local g = index and ns.Char().groups[index]
  items = {}
  if g then for i, id in ipairs(g.items) do items[i] = id end end
  heading:SetText(g and "Change group" or "Make a group")
  nameBox:SetText(g and g.name or "")
  problem:SetText("")
  E:ClearAllPoints()
  E:SetPoint("TOPLEFT", BankLoadoutsFrame, "TOPRIGHT", 4, 0)
  E:SetFrameStrata(ns.Strata(BankLoadoutsFrame:GetFrameStrata()))
  E:SetFrameLevel(BankLoadoutsFrame:GetFrameLevel() + 20)
  E:Show()
  ns.DrawEditor()
  if not g then nameBox:SetFocus() end
end

function ns.CloseEditor() E:Hide() end

-- Item names arrive from the server a moment after first asking.
E:RegisterEvent("GET_ITEM_INFO_RECEIVED")
E:SetScript("OnEvent", function() if E:IsShown() then ns.DrawEditor() end end)
