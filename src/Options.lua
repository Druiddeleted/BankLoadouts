-- Options > AddOns > Bank Loadouts. Laid out like the other addons' pages (see Style.lua).
local _, ns = ...
local S = ns.Style

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event)
  if event ~= "PLAYER_LOGIN" then return end
  ns.Char() -- makes the saved table the first time
  local o = S.Options()
  if not o then return end
  o:Header("At the bank")
  o:Toggle("showOther", "Show \"Everything else\"", true,
    function() return not ns.Char().hideOther end,
    function(v)
      ns.Char().hideOther = not v or nil
      if not v and ns.pinned == "other" then ns.Pin(nil) end
      ns.Refresh()
    end,
    "A row for things in no set or group, on this character. Click it to light them up. They're never moved.")
  o:EasyToSee()
  o:Done()
end)
