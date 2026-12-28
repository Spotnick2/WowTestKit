-- MinimalSliderWithSteppersTemplate and WowStyle1DropdownTemplate (WowTestKit #155).
dofile("kit.lua")
Kit.load({ build = "71619", api = Kit.API })
Kit.checkCore()
local function names(list) return table.concat(list, ",") end

-- The slider.
local s = CreateFrame("Frame", nil, UIParent, "MinimalSliderWithSteppersTemplate")
check(s.Slider:GetObjectType() == "Slider" and s.Back and s.Forward, "it has its slider and steppers")
local seen, me = {}, {}
local Event = MinimalSliderWithSteppersMixin.Event
eq(s:RegisterCallback(Event.OnValueChanged, function(o, v) seen[#seen + 1] = v; check(o == me, "the owner first") end, me), me,
    "RegisterCallback returns the owner")
s:Init(5, 0, 10, 5, { [MinimalSliderWithSteppersMixin.Label.Right] = CreateMinimalSliderFormatter(2, function(v) return v .. "%" end) })
eq(#seen, 0, "Init's value isn't a change")
eq(s.Slider:GetValueStep(), 2, "steps is the number of intervals")
check(s.RightText:GetText() == "5%" and s.RightText:IsShown(), "the formatter's label shows")
check(not s.LeftText:IsShown(), "the others stay hidden")
s:SetValue(6)
eq(names(seen), "6", "SetValue triggers OnValueChanged with the value")
eq(s.RightText:GetText(), "6%", "and formats the label")
WoW.click(s.Forward)
WoW.click(s.Forward)
eq(names(seen), "6,8,10", "Forward steps up")
check(not s.Forward:IsEnabled() and s.Forward:GetAlpha() == 0.5, "disabled at the top")
WoW.click(s.Forward)
eq(#seen, 3, "where a click does nothing")
WoW.click(s.Back)
eq(seen[4], 8, "Back steps down")
check(s.Forward:IsEnabled() and s.Forward:GetAlpha() == 1, "which enables Forward again")
s:SetValue(8.7)
WoW.click(s.Forward)
eq(seen[#seen], 10, "a step past the end stops at it")
s:SetEnabled(false)
check(not s.Slider:IsEnabled() and not s.Back:IsEnabled() and not s:IsSliderEnabled(), "SetEnabled(false) disables all three")
s:SetValue(4)
check(not s.Back:IsEnabled() and not s.Forward:IsEnabled(), "a new value leaves a disabled one's steppers disabled")
s:SetValue(10)
s:SetEnabled(true)
check(s.Slider:IsEnabled() and s.Back:IsEnabled() and not s.Forward:IsEnabled(), "enabled again, by its value")

local n = #seen
s:RegisterCallback(Event.OnValueChanged, function(_, extra, v) seen[#seen + 1] = extra .. v end, me, "x")
s:SetValue(2)
eq(seen[n + 1], "x2", "one callback per owner, the extra arguments before the value")
eq(#seen, n + 1, "the first one was replaced")
s:UnregisterCallback(Event.OnValueChanged, me)
s:SetValue(4)
eq(#seen, n + 1, "unregistered, it's silent")
check(not pcall(s.RegisterCallback, s, Event.OnValueChanged, nil), "a callback must be a function")
check(not pcall(s.TriggerEvent, s, "NoSuchEvent"), "an event the mixin lacks throws")
check(CreateMinimalSliderFormatter(1)(3) == 3 and CreateMinimalSliderFormatter(1, "off")(3) == "off", "the other formatters")
s:Release()
check(not s.RightText:IsShown() and s.Slider:GetScript("OnValueChanged") == nil, "Release undoes Init")

-- The dropdown.
local dd = CreateFrame("DropdownButton", nil, UIParent, "WowStyle1DropdownTemplate")
local choice, generated, args = "b", 0, nil
local function generator(owner, root)
    generated = generated + 1
    eq(owner, dd, "the generator gets the dropdown")
    root:CreateTitle("Pick")
    for _, k in ipairs({ "a", "b", "c" }) do
        root:CreateRadio(k:upper(), function(v) return choice == v end, function(...) choice = ...; args = { ... } end, k)
    end
end
check(not pcall(dd.SetupMenu, dd, nil), "SetupMenu needs a function")
dd:SetDefaultText("None")
dd:SetupMenu(generator)
eq(generated, 1, "a shown dropdown runs its generator at once")
eq(dd.Text:GetText(), "B", "and shows the selected choice")
local texts, selected = WoW.choices(dd)
eq(names(texts), "A,B,C", "WoW.choices lists the choices, not the title")
eq(selected, "B", "and the selected one")
check(WoW.pick(dd, "C"), "WoW.pick clicks one")
eq(choice, "c", "its setter gets the data")
check(args[2].context == 2 and args[2].buttonName == "LeftButton" and args[3].description,
    "then the input (MenuInputContext.MouseButton) and the menu")
eq(dd:GetText(), "C", "the text follows")
check(not dd:IsMenuOpen(), "a radio closes the menu")
eq(WoW.pick(dd, "Z"), false, "no such choice")
check(not dd:IsMenuOpen(), "which leaves no menu open")
eq(WoW.pick(dd, "Pick"), false, "a title can't be picked")
choice = "none"
dd:Update()
eq(dd.Text:GetText(), "None", "nothing selected: the default text")
dd:Disable()
eq(WoW.pick(dd, "A"), false, "a disabled dropdown can't be picked from")
eq(choice, "none", "and nothing is set")
dd:Enable()

-- Deferred while hidden.
dd:Hide()
generated = 0
dd:SetupMenu(generator)
eq(generated, 0, "a hidden dropdown waits")
dd:Show()
eq(generated, 1, "for its OnShow")

-- Its own hover handlers.
WoW.enter(dd)
eq(dd.over, true, "OnEnter sets over")
WoW.leave(dd)
eq(dd.over, nil, "OnLeave clears it")

-- Check boxes, a disabled element, a submenu, the events.
local on, order = { x = true, y = true }, {}
dd:RegisterCallback("OnMenuOpen", function() order[#order + 1] = "open" end, me)
dd:RegisterCallback("OnMenuClose", function() order[#order + 1] = "close" end, me)
local nextRadio, previousRadio
dd:RegisterCallback("OnUpdate", function(_, p, f) previousRadio, nextRadio = p, f end, me)
local deep
dd:SetupMenu(function(_, root)
    for _, k in ipairs({ "x", "y" }) do
        root:CreateCheckbox(k, function(v) return on[v] end, function(v) on[v] = not on[v] end, k)
    end
    root:CreateDivider()
    root:CreateButton("locked", function() deep = "locked" end):SetEnabled(false)
    local sub = root:CreateButton("more")
    sub:CreateButton("inner", function(d) deep = d end, 7)
end)
eq(dd:GetText(), "x, y", "the selected texts are joined")
check(WoW.pick(dd, "x"), "a check box is picked")
check(on.x == false and dd:IsMenuOpen(), "and keeps the menu open")
eq(dd:GetText(), "y", "with the text up to date")
check(WoW.pick(dd, "inner") and deep == 7, "a submenu's element too")
eq(names(order), "open,close", "one menu opened, then closed")
eq(WoW.pick(dd, "locked"), false, "a disabled one isn't")
eq(deep, 7, "and doesn't run")
for _, e in dd:GetMenuDescription():EnumerateElementDescriptions() do
    if e.text == "locked" then eq(e:Pick("MouseButton"), false, "nor through its own Pick") end
end
eq(deep, 7, "which runs nothing either")
eq(names((WoW.choices(dd))), "x,y,locked,inner", "in the menu's order")
dd:SetupMenu(function(_, root)
    local shut = root:CreateButton("shut")
    shut:SetEnabled(false)
    shut:CreateButton("unreachable", function() deep = "unreachable" end)
end)
eq(WoW.pick(dd, "unreachable"), false, "a disabled entry's submenu can't be reached")
eq(deep, 7, "and runs nothing")
local function tip() end
dd:SetTooltip(tip)
eq(dd.tooltipFunc, tip, "SetTooltip keeps its function")
-- One update for a click that closes the menu; an empty menu never opens.
choice = "a"
dd:SetupMenu(generator)
dd:OpenMenu()
local updates = 0
dd:RegisterCallback("OnUpdate", function() updates = updates + 1 end, order)
WoW.pick(dd, "C")
check(updates == 1 and not dd:IsMenuOpen(), "a click that closes the menu updates once")
dd:UnregisterCallback("OnUpdate", order)
for response, open in pairs({ [1] = true, [2] = true, [3] = false, [4] = false }) do
    dd:SetupMenu(function(_, root) root:CreateButton("go", function() return response end) end)
    WoW.pick(dd, "go")
    eq(dd:IsMenuOpen(), open, "MenuResponse " .. response .. (open and " keeps it open" or " closes it"))
    dd:CloseMenu()
end
for response, open in pairs({ [3] = true, [4] = false }) do
    dd:SetupMenu(function(_, root) root:CreateButton("sub"):CreateButton("go", function() return response end) end)
    WoW.pick(dd, "go")
    eq(dd:IsMenuOpen(), open, "from a submenu, MenuResponse " .. response .. (open and " leaves the dropdown open" or " closes it all"))
    dd:CloseMenu()
end
-- A responder that closes, reopens or regenerates its own menu.
local closed = 0
dd:RegisterCallback("OnMenuClose", function() closed = closed + 1 end, order)
dd:SetupMenu(function(_, root) root:CreateButton("go", function() dd:CloseMenu() end) end)
updates = 0
dd:RegisterCallback("OnUpdate", function() updates = updates + 1 end, order)
dd:OpenMenu()
updates = 0
check(WoW.pick(dd, "go") and not dd:IsMenuOpen(), "a responder may close its own dropdown")
check(closed == 1 and updates == 1, "closed once, updated once, with no response after")
dd:SetupMenu(function(_, root) root:CreateButton("go", function() dd:CloseMenu(); dd:OpenMenu() end) end)
check(WoW.pick(dd, "go") and dd:IsMenuOpen(), "one it opened again stays")
dd:CloseMenu()
dd:SetupMenu(function(_, root) root:CreateButton("go", function() dd:GenerateMenu(); return 3 end) end)
check(WoW.pick(dd, "go") and not dd:IsMenuOpen(), "one it regenerated still gets the response")
dd:UnregisterCallback("OnUpdate", order)
dd:UnregisterCallback("OnMenuClose", order)
local events = #order
dd:SetupMenu(function() end)
dd:OpenMenu()
check(not dd:IsMenuOpen() and WoW.pick(dd, "go") == false and #order == events, "a menu with no entries doesn't open")
choice = "b"
dd:SetupMenu(generator)
check(previousRadio.text == "A" and nextRadio.text == "C", "OnUpdate gives the radios on each side")

check(Kit.checkMethods() > 0, "the mixins' methods aren't widget calls")
done("test_settings_templates")
