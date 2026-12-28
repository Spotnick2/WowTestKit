-- The global override-binding functions (WowTestKit #157), into the
-- WoW.overrideBindings a snippet's SetBindingClick fills.
dofile("kit.lua")
Kit.load({ build = "71619", api = Kit.API })
Kit.checkCore()

local owner, other = CreateFrame("Frame"), CreateFrame("Frame")
local b = CreateFrame("Button", "KitBindTarget", UIParent)
local clicks = {}
b:SetScript("OnClick", function(_, button, down) clicks[#clicks + 1] = button .. ":" .. tostring(down) end)

SetOverrideBindingClick(owner, true, "F1", "KitBindTarget", "RightButton")
local o = WoW.overrideBindings.F1
check(o.owner == owner and o.name == "KitBindTarget" and o.button == "RightButton" and o.priority == true,
    "a click binding is kept in the snippets' shape")
check(WoW.pressKey("F1", true), "the key is taken")
eq(clicks[1], "RightButton:true", "and clicks the button with its mouse button")
SetOverrideBindingClick(owner, false, "F2", "KitBindTarget")
WoW.pressKey("F2")
eq(clicks[2], "LeftButton:false", "LeftButton by default")

SetOverrideBinding(owner, false, "F3", "CLICK KitBindTarget:MiddleButton")
WoW.pressKey("F3")
eq(clicks[3], "MiddleButton:false", "a CLICK command clicks too")
SetOverrideBinding(owner, false, "F4", "CLICK KitBindTarget")
WoW.pressKey("F4")
eq(clicks[4], "LeftButton:false", "with LeftButton when it names no button")
SetOverrideBinding(owner, false, "F5", "JUMP")
check(WoW.pressKey("F5", true), "another command takes the key")
WoW.pressKey("F5", false)
eq(table.concat(WoW.commands, ","), "JUMP", "and is recorded on the down edge only")
eq(#clicks, 4, "clicking nothing")

SetOverrideBinding(other, false, "F5", nil)
check(WoW.overrideBindings.F5, "no command: another owner's binding stays")
SetOverrideBinding(owner, false, "F5", nil)
eq(WoW.overrideBindings.F5, nil, "the owner's goes")
SetOverrideBinding(owner, false, "F5", "JUMP")
SetOverrideBinding(owner, false, "F5", "")
eq(WoW.pressKey("F5", true), false, 'an empty command frees the key too')

SetOverrideBindingClick(other, true, "F6", "KitBindTarget")
ClearOverrideBindings(owner)
check(not WoW.overrideBindings.F1 and not WoW.overrideBindings.F3, "ClearOverrideBindings drops the owner's")
check(WoW.overrideBindings.F6, "and nobody else's")
eq(WoW.pressKey("F1"), false, "a cleared key isn't taken")

-- UPDATE_BINDINGS inside the call, once a stub asks for it.
local updates = 0
owner:RegisterEvent("UPDATE_BINDINGS")
owner:SetScript("OnEvent", function() updates = updates + 1 end)
SetOverrideBindingClick(owner, true, "F1", "KitBindTarget")
eq(updates, 0, "UPDATE_BINDINGS isn't fired by default")
WoW.bindingEvents = true
SetOverrideBindingClick(owner, true, "F1", "KitBindTarget")
SetOverrideBinding(owner, true, "F2", "JUMP")
ClearOverrideBindings(owner)
eq(updates, 3, "WoW.bindingEvents fires it in each call")

-- Protected in combat.
WoW.combat = true
SetOverrideBindingClick(owner, true, "F1", "KitBindTarget")
SetOverrideBinding(owner, true, "F2", "JUMP")
ClearOverrideBindings(other)
eq(table.concat(WoW.blocked, ","), "SetOverrideBindingClick,SetOverrideBinding,ClearOverrideBindings",
    "each is refused in combat and recorded")
check(not WoW.overrideBindings.F1 and not WoW.overrideBindings.F2 and WoW.overrideBindings.F6, "changing nothing")
eq(updates, 3, "with no event")
WoW.secureCode = true
ClearOverrideBindings(other)
eq(WoW.overrideBindings.F6, nil, "Blizzard's own code may (WoW.secureCode)")
WoW.reset()
eq(#WoW.commands, 0, "a reset empties WoW.commands")

done("test_override_bindings")
