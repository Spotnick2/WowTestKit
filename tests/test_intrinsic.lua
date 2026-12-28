-- CreateFrame of an XML intrinsic makes a widget of its base type
-- (WowTestKit #85).
dofile("kit.lua")
Kit.load({ build = "70959", api = Kit.API })

-- Every intrinsic maps to a widget type the build has, and none is a type of its own.
local types = {}
for pair in pairs(Kit.data("widgetMethods")) do types[pair:match("^([%w_]+):")] = true end
for name, base in pairs(WoW.INTRINSIC) do
    check(types[base] and not types[name], name .. " -> " .. base .. ": a build type, and not one itself")
end
eq(WoW.INTRINSIC.EventFrame, "Frame", "EventFrame is a Frame (EventFrame.xml:3)")
eq(WoW.INTRINSIC.DropdownButton, "Button", "DropdownButton is a Button (DropdownButton.xml:3)")

-- The base type, the name asked for, and the template.
local built
WoW.templates.KitDropTemplate = function(w) built = w end
local d = CreateFrame("DropdownButton", "KitDrop", UIParent, "KitDropTemplate")
eq(d._type, "Button", "a DropdownButton is a Button")
eq(d._intrinsic, "DropdownButton", "which keeps the name asked for")
eq(built, d, "a template given to CreateFrame still applies")
eq(rawget(_G, "KitDrop"), d, "a named one is a global")
eq(UIParent._children[#UIParent._children], d, "and its parent's child")
eq(d:GetObjectType(), "Button", "GetObjectType returns the base type (unmeasured on the client)")
check(d:IsObjectType("Button") and d:IsObjectType("Frame"), "IsObjectType follows the base type")

-- Its methods are the base type's.
d:SetPoint("CENTER")
d:SetSize(10, 10)
check(WoW.methodsCalled["Button:SetPoint"] and WoW.methodsCalled["Button:SetSize"], "the calls are recorded on Button")
check(not WoW.methodsCalled["DropdownButton:SetPoint"], "not on the intrinsic's name")
eq(d.SetupMenu, nil, "a mixin method reads nil until allowed")
Kit.allowMethods({ ["Button:SetupMenu"] = "DropdownButtonMixin (Blizzard_Menu/DropdownButton.lua:237)" })
eq(type(d.SetupMenu), "function", "allowed on the base type, it reads as a method")
d:SetupMenu(function() end)
local ev = CreateFrame("EventFrame", nil, UIParent)
eq(ev._type, "Frame", "an EventFrame is a Frame")
eq(ev.SetNormalFontObject, nil, "with a Frame's methods only (feature detection as on the client)")
ev:SetPoint("TOP")
check(Kit.checkMethods() > 0, "Kit.checkMethods passes every call made on them")

-- A mixin method allowed on the intrinsic's name is on it alone (#141).
Kit.allowMethods({ ["AuraContainer:SetUnit"] = "Blizzard_AuraContainer.lua:28" })
local ac = CreateFrame("AuraContainer", nil, UIParent)
eq(type(ac.SetUnit), "function", "allowed on AuraContainer, a container has it")
eq(CreateFrame("Frame").SetUnit, nil, "a plain Frame doesn't")
eq(CreateFrame("EventFrame").SetUnit, nil, "nor another intrinsic Frame")
ac:SetUnit("player")
check(WoW.methodsCalled["AuraContainer:SetUnit"] and not WoW.methodsCalled["Frame:SetUnit"],
    "its call is recorded on the intrinsic")
ac:SetSize(1, 2)
check(ac:GetWidth() == 1 and WoW.methodsCalled["Frame:SetSize"], "the base type's methods stay the Frame's")
check(WoW.isWidget(ac), "and it's a widget")
local hooked = 0
hooksecurefunc(getmetatable(ac).__index, "SetAlpha", function() hooked = hooked + 1 end)
CreateFrame("Frame"):SetAlpha(1)
ac:SetAlpha(1)
eq(hooked, 2, "it shares its base type's method table: a hook there reaches both")
check(Kit.checkMethods() > 0, "Kit.checkMethods takes the pair")

-- A stub's own Methods entry reads on every type: only the container's call
-- passes the check. A pair allowed on the base type covers both.
local realCheck, results = check, {}
local function outcome(opts)
    results = {}
    check = function(ok, msg) results[tostring(msg):match("[%w_]+:[%w_]+") or msg] = ok and true or false end
    Kit.checkMethods(opts)
    check = realCheck
    return results
end
function WoW.Methods.KitMixinCall() end
WoW.methodsCalled = {}
ac:KitMixinCall()
CreateFrame("Frame"):KitMixinCall()
local r = outcome({ allow = { ["AuraContainer:KitMixinCall"] = "a mixin's" } })
check(r["AuraContainer:KitMixinCall"] == true, "the container's call passes")
check(r["Frame:KitMixinCall"] == false, "a plain Frame's fails")
r = outcome({ allow = { ["Frame:KitMixinCall"] = "a mixin's" } })
check(r["AuraContainer:KitMixinCall"] == true and r["Frame:KitMixinCall"] == true, "allowed on Frame: both pass")
r = outcome()
check(r["AuraContainer:KitMixinCall"] == false, "allowed nowhere: the container's fails")
WoW.Methods.KitMixinCall = nil
WoW.methodsCalled = {}

-- A plain type, and a type that is one on the build, are unchanged.
local b = CreateFrame("Button")
check(b._type == "Button" and b._intrinsic == nil, "a plain Button has no _intrinsic")
eq(CreateFrame("ScrollingMessageFrame")._type, "ScrollingMessageFrame",
    "ScrollingMessageFrame stays a type of its own (the build lists it)")

-- A consumer adds its own; the base type's set-up applies.
WoW.INTRINSIC.KitBar = "StatusBar"
local bar = CreateFrame("KitBar")
check(bar._type == "StatusBar" and bar._intrinsic == "KitBar", "a consumer's intrinsic maps too")
eq(bar:GetValue(), 0, "with the base type's set-up (a status bar's value)")

done("test_intrinsic")
