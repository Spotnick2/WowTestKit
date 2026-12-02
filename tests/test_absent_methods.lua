-- A method the build lacks reads as nil, so feature detection behaves as on
-- the client (WowTestKit #22).
dofile("kit.lua")
Kit.load({ build = "70532", api = Kit.API })

local model = CreateFrame("PlayerModel", nil, UIParent)
eq(model.GetModel, nil, "PlayerModel:GetModel (absent on Forever) reads as nil")
local branch = type(model.GetModel) == "function" and "GetModel" or "fallback"
eq(branch, "fallback", "so a feature check takes the client's branch")
check(not pcall(function() return model:GetModel() end), "a call to it fails where it's made")
eq(WoW.methodsCalled["PlayerModel:GetModel"], nil, "and isn't recorded")
check(type(model.SetModel) == "function", "a method the build has reads as a function")
check(type(model.Show) == "function", "and an implemented one too")

local f = CreateFrame("Frame", nil, UIParent)
check(type(f.SetHitRectInsets) == "function", "a real method without an implementation reads as a function")
eq(f.GetMapID, nil, "a mixin method reads as nil until allowed")
Kit.allowMethods({ ["Frame:GetMapID"] = "MapCanvasMixin (Blizzard_MapCanvas)" })
check(type(f.GetMapID) == "function", "allowed, it reads as a function")
f:GetMapID()
check(WoW.methodsCalled["Frame:GetMapID"], "and its call is recorded")
eq(CreateFrame("Button").GetMapID, nil, "an allowed pair is that type's only")
check(not pcall(Kit.allowMethods, { ["Frame:SetBackdrop"] = "" }), "allowing without a reason throws")
check(not pcall(Kit.allowMethods, { SetBackdrop = "Backdrop.lua" }), "a pair must read Type:Method")

-- A consumer's Methods implementation reads as present on every type (the stub's say).
WoW.Methods.KitOwnMethod = function() return 7 end
eq(f:KitOwnMethod(), 7, "an implemented method is callable")
check(WoW.methodsCalled["Frame:KitOwnMethod"], "and recorded, so checkMethods still catches it")
WoW.Methods.KitOwnMethod = nil

-- The core's own implementations follow the build (#128).
local tex = f:CreateTexture()
local group = f:CreateAnimationGroup()
check(type(f.SetMovable) == "function" and type(f.RegisterEvent) == "function", "a frame has the core's SetMovable, RegisterEvent")
eq(tex.SetMovable, nil, "the core's SetMovable reads as nil on a texture")
eq(tex.RegisterEvent, nil, "and RegisterEvent")
check(type(tex.SetPoint) == "function", "a texture keeps the core's SetPoint, which it has")
eq(group.IsIgnoringParentScale, nil, "an AnimationGroup has no IsIgnoringParentScale (#127's review)")
eq(group.SetIgnoreParentScale, nil, "nor SetIgnoreParentScale")
local guarded = group.IsIgnoringParentScale and "guard" or "fallback"
eq(guarded, "fallback", "so a guard takes the client's branch")
local calls = WoW.methodsCalled["Texture:SetMovable"]
check(not pcall(function() tex:SetMovable(true) end), "a call to it fails where it's made")
eq(WoW.methodsCalled["Texture:SetMovable"], calls, "and isn't recorded")
-- A consumer's replacement of a core method reads on every type, as #22's rule.
local coreSetMovable = WoW.Methods.SetMovable
WoW.Methods.SetMovable = function(w, on) w._movable = on end
check(type(tex.SetMovable) == "function", "a stub's own SetMovable reads on a texture")
tex:SetMovable(true)
check(WoW.methodsCalled["Texture:SetMovable"], "and its call is recorded, for checkMethods")
WoW.Methods.SetMovable = coreSetMovable
eq(tex.SetMovable, nil, "the core's put back reads as nil again")

-- Animation subtypes: their own methods or Animation's.
local alpha = CreateFrame("Frame"):CreateAnimationGroup():CreateAnimation("Alpha")
check(type(alpha.SetFromAlpha) == "function", "an Alpha's own method")
check(type(alpha.SetDuration) == "function", "an Animation method on an Alpha")
eq(alpha.SetScaleFrom, nil, "Scale's method on an Alpha reads as nil")

-- A type the build doesn't have keeps every method, for checkMethods to name.
check(type(WoW.newWidget("Gizmo").Spin) == "function", "an unknown widget type answers as before (Gizmo:Spin)")


-- Lower-case keys are fields.
eq(f.someField, nil, "a lower-case key reads as nil")

done("test_absent_methods")
