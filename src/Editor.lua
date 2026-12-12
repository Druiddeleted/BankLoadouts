-- The "Make a group" box: a name, a list of items, and a box to drop items on.
local _, ns = ...

local W, MAX_LINES = 280, 14

local E = CreateFrame("Frame", "BankLoadoutsEditor", UIParent, "BackdropTemplate")
E:SetWidth(W)
E:Hide()
E:EnableMouse(true)
E:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
E:SetBackdropColor(0.05, 0.04, 0.03, 0.97)
E:SetBackdropBorderColor(0.86, 0.65, 0.50, 1)

local editing, items -- group index (nil = new group), list of item IDs

local heading = E:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
heading:SetPoint("TOPLEFT", 14, -12)

local nameLabel = E:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
nameLabel:SetPoint("TOPLEFT", 14, -40)
nameLabel:SetText("Group name")

local nameBox = CreateFrame("EditBox", nil, E, "InputBoxTemplate")
nameBox:SetSize(W - 36, 24)
nameBox:SetPoint("TOPLEFT", 20, -54)
nameBox:SetAutoFocus(false)
nameBox:SetMaxLetters(40)
nameBox:SetScript("OnEscapePressed", nameBox.ClearFocus)
nameBox:SetScript("OnEnterPressed", nameBox.ClearFocus)

local lines = {}
local function Line(i)
  if lines[i] then return lines[i] end
  local l = CreateFrame("Frame", nil, E)
  l:SetSize(W - 28, 24)
  l.icon = l:CreateTexture(nil, "ARTWORK")
  l.icon:SetSize(20, 20)
  l.icon:SetPoint("LEFT")
  l.name = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  l.name:SetPoint("LEFT", 26, 0)
  l.name:SetPoint("RIGHT", -30, 0)
  l.name:SetJustifyH("LEFT")
  l.remove = CreateFrame("Button", nil, l, "UIPanelButtonTemplate")
  l.remove:SetSize(24, 20)
  l.remove:SetPoint("RIGHT")
  l.remove:SetText("x")
  l.remove:SetScript("OnClick", function() table.remove(items, l.index); ns.DrawEditor() end)
  lines[i] = l
  return l
end

local more = E:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")

-- Drop an item here (drag it, or click while holding it).
local drop = CreateFrame("Button", nil, E, "BackdropTemplate")
drop:SetSize(W - 28, 56)
drop:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
drop:SetBackdropColor(0.08, 0.07, 0.05, 1)
drop:SetBackdropBorderColor(0.35, 0.28, 0.21, 1)
local dropText = drop:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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
drop:SetScript("OnEnter", function() drop:SetBackdropBorderColor(0.86, 0.65, 0.50, 1) end)
drop:SetScript("OnLeave", function() drop:SetBackdropBorderColor(0.35, 0.28, 0.21, 1) end)

local problem = E:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
problem:SetTextColor(1, 0.55, 0.48)
problem:SetWidth(W - 28)
problem:SetJustifyH("LEFT")

local save = CreateFrame("Button", nil, E, "UIPanelButtonTemplate")
save:SetSize(110, 26)
save:SetText("Save group")
local cancel = CreateFrame("Button", nil, E, "UIPanelButtonTemplate")
cancel:SetSize(70, 26)
cancel:SetText("Cancel")
cancel:SetScript("OnClick", function() E:Hide() end)
-- Order: "2nd of 3 groups", then Move up / Move down. A move happens right away, not on Save.
local orderText = E:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
local function Link(label)
  local b = CreateFrame("Button", nil, E)
  b:SetSize(80, 16)
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.text:SetPoint("LEFT")
  b.text:SetText(label)
  b:SetScript("OnEnter", function() if b:IsEnabled() then b.text:SetTextColor(1, 1, 1) end end)
  b:SetScript("OnLeave", function() b:Refresh() end)
  function b:Refresh() if self:IsEnabled() then self.text:SetTextColor(1, 0.82, 0) else self.text:SetTextColor(0.35, 0.31, 0.27) end end
  return b
end
local up, down = Link("Move up"), Link("Move down")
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

-- Delete is plain red text on its own line, away from Save and Cancel. It still asks first.
local delete = CreateFrame("Button", nil, E)
delete:SetSize(130, 18)
local deleteText = delete:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
deleteText:SetPoint("LEFT")
deleteText:SetText("Delete this group")
deleteText:SetTextColor(1, 0.45, 0.4)
delete:SetScript("OnEnter", function() deleteText:SetTextColor(1, 0.65, 0.6) end)
delete:SetScript("OnLeave", function() deleteText:SetTextColor(1, 0.45, 0.4) end)

local function ItemName(id)
  local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or (GetItemInfo and GetItemInfo(id))
  return name or ("Loading item " .. id .. "...")
end
local function ItemIcon(id)
  return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id)) or 134400
end

function ns.DrawEditor()
  local y = -88
  for i = 1, math.max(#items, #lines) do
    local id = items[i]
    if id and i <= MAX_LINES then
      local l = Line(i)
      l.index = i
      l.icon:SetTexture(ItemIcon(id))
      l.name:SetText(ItemName(id))
      l:ClearAllPoints()
      l:SetPoint("TOPLEFT", 14, y)
      l:Show()
      y = y - 26
    elseif lines[i] then
      lines[i]:Hide()
    end
  end
  more:SetShown(#items > MAX_LINES)
  if #items > MAX_LINES then
    more:SetText(("and %d more"):format(#items - MAX_LINES))
    more:ClearAllPoints(); more:SetPoint("TOPLEFT", 14, y - 2); y = y - 18
  end
  drop:ClearAllPoints(); drop:SetPoint("TOPLEFT", 14, y - 6); y = y - 68
  problem:ClearAllPoints(); problem:SetPoint("TOPLEFT", 14, y)
  if problem:GetText() and problem:GetText() ~= "" then y = y - problem:GetStringHeight() - 6 end
  save:ClearAllPoints(); save:SetPoint("TOPLEFT", 14, y)
  cancel:ClearAllPoints(); cancel:SetPoint("LEFT", save, "RIGHT", 6, 0)
  local n = #ns.Char().groups
  local showOrder = editing ~= nil and n > 1
  orderText:SetShown(showOrder); up:SetShown(showOrder); down:SetShown(showOrder)
  local below = y - 40
  if showOrder then
    orderText:SetText(("%s of %d groups"):format(Ordinal(editing), n))
    orderText:ClearAllPoints(); orderText:SetPoint("TOPLEFT", 14, below)
    up:ClearAllPoints(); up:SetPoint("LEFT", orderText, "RIGHT", 12, 0)
    down:ClearAllPoints(); down:SetPoint("LEFT", up.text, "RIGHT", 12, 0)
    up:SetEnabled(editing > 1); down:SetEnabled(editing < n)
    up:Refresh(); down:Refresh()
    below = below - 24
  end
  delete:ClearAllPoints(); delete:SetPoint("TOPLEFT", 14, below)
  delete:SetShown(editing ~= nil)
  E:SetHeight(-below + (editing and 28 or 0))
end

save:SetScript("OnClick", function()
  local name = strtrim(nameBox:GetText() or "")
  local groups = ns.Char().groups
  if name == "" then problem:SetText("Give the group a name.") return ns.DrawEditor() end
  for i, g in ipairs(groups) do
    if i ~= editing and g.name:lower() == name:lower() then
      problem:SetText("You already have a group called " .. g.name .. ".") return ns.DrawEditor()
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

StaticPopupDialogs.BANKLOADOUTS_DELETE = {
  text = "Delete %s? Your items stay where they are.",
  button1 = DELETE or "Delete",
  button2 = CANCEL or "Cancel",
  OnAccept = function(_, index)
    local g = table.remove(ns.Char().groups, index)
    if g then ns.Char().ticked["group:" .. g.name] = nil end
    E:Hide()
    ns.Refresh()
  end,
  timeout = 0, whileDead = true, hideOnEscape = true,
}
delete:SetScript("OnClick", function()
  local g = ns.Char().groups[editing]
  if g then StaticPopup_Show("BANKLOADOUTS_DELETE", g.name, nil, editing) end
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
  E:SetFrameLevel(BankLoadoutsFrame:GetFrameLevel() + 5)
  E:Show()
  ns.DrawEditor()
  if not g then nameBox:SetFocus() end
end

function ns.CloseEditor() E:Hide() end

-- Item names arrive from the server a moment after first asking.
E:RegisterEvent("GET_ITEM_INFO_RECEIVED")
E:SetScript("OnEvent", function() if E:IsShown() then ns.DrawEditor() end end)
