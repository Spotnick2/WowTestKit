-- A protected frame in combat refuses WoW.PROTECTED's methods and records
-- each refusal in WoW.blocked (WowTestKit #12).
dofile("kit.lua")
Kit.load({ build = "70532", api = Kit.API })

WoW.templates.KitSecureTemplate = function(w) w._protected = true end
local b = CreateFrame("Button", "KitSecure", UIParent, "KitSecureTemplate")
b:SetSize(10, 10)
b:SetAttribute("type", "macro")
b:EnableMouse(true)
b:SetPoint("TOPLEFT")
b:SetClampedToScreen(true)
UIParent:SetScale(2)
local plain = CreateFrame("Frame", nil, UIParent)

WoW.combat = true
local calls = {
    { "SetAttribute", "type", "item" },
    { "SetWidth", 20 }, { "SetHeight", 30 }, { "SetSize", 40, 50 },
    { "StartMoving" }, { "StopMovingOrSizing" }, { "SetClampedToScreen", false },
    { "RegisterForClicks", "AnyDown" },
    { "SetShown", false }, { "SetPoint", "CENTER" },
    -- LibGroupBuffsProbe's combat sweep, 70959 (#83).
    { "SetScale", 2 }, { "SetFrameStrata", "HIGH" }, { "SetFrameLevel", 9 },
    { "EnableMouse", false },
    -- Flagged protected in the build's API documentation (#96's review).
    { "ClearPoint", "TOPLEFT" }, { "StartSizing", "BOTTOMRIGHT" },
    { "SetIgnoreParentScale", true },   -- flagged too (#126's review)
}
for i, c in ipairs(calls) do
    b[c[1]](b, select(2, unpack(c)))
    eq(WoW.blocked[i], "KitSecure:" .. c[1], c[1] .. " is refused and recorded")
end
eq(#WoW.blocked, #calls, "one record per refused call")
eq(b:GetAttribute("type"), "macro", "the refused SetAttribute changed nothing")
eq(b:GetWidth(), 10, "the refused SetWidth changed nothing")
eq(b:GetHeight(), 10, "nor SetHeight / SetSize")
check(b:IsShown(), "the refused SetShown(false) left it shown")
check(b:GetFrameStrata() ~= "HIGH", "the refused SetFrameStrata changed nothing")
check(b:GetFrameLevel() ~= 9, "nor SetFrameLevel")
eq(b:GetPoint(1), "TOPLEFT", "nor ClearPoint")
check(not b._sizing, "nor StartSizing")
check(b:IsMouseEnabled(), "nor EnableMouse(false)")
check(b:IsClampedToScreen(), "nor SetClampedToScreen(false) (#104)")
eq(b:IsIgnoringParentScale(), false, "nor SetIgnoreParentScale(true) (#126)")
eq(b:GetEffectiveScale(), 2, "so its effective scale still takes its parent's")
UIParent._scale = nil
check(WoW.methodsCalled["Button:SetAttribute"], "a refused call is still recorded for the methods check")

-- A consumer's replacement keeps the refusal.
local ran, coreSetSize = false, WoW.Methods.SetSize
WoW.Methods.SetSize = function() ran = true end
b:SetSize(1, 1)
check(not ran, "a consumer's SetSize doesn't run on a refused call")
WoW.Methods.SetSize = coreSetSize

-- A stub calling the core's SetAttribute directly is refused too.
local n = #WoW.blocked
WoW.Methods.SetAttribute(b, "type", "spell")
eq(b:GetAttribute("type"), "macro", "a direct Methods.SetAttribute is refused in combat")
eq(WoW.blocked[n + 1], "KitSecure:SetAttribute", "and recorded")

-- Measured as allowed on 70959 (#83): SetAlpha on the protected frame, and
-- its regions' writes.
local n2 = #WoW.blocked
b:SetAlpha(0.5)
eq(b:GetAlpha(), 0.5, "SetAlpha on a protected frame goes through in combat")
local tex = b:CreateTexture()
local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
tex:Hide(); fs:Hide()
check(not tex:IsShown() and not fs:IsShown(), "a protected frame's regions hide in combat")
tex:Show(); fs:SetShown(true)
check(tex:IsShown() and fs:IsShown(), "and show")
tex:SetTexture("Interface\\Buttons\\WHITE8X8")
eq(#WoW.blocked, n2, "with nothing recorded")

-- A consumer extends the list.
WoW.PROTECTED.SetParent = true
b:SetParent(UIParent)
eq(WoW.blocked[#WoW.blocked], "KitSecure:SetParent", "a consumer can add a protected method")
WoW.PROTECTED.SetParent = nil

-- Not protected, or not in combat: everything goes through.
local before = #WoW.blocked
plain:SetSize(5, 6)
plain:SetAttribute("k", 1)
eq(plain:GetWidth(), 5, "an unprotected frame resizes in combat")
eq(plain:GetAttribute("k"), 1, "and takes attributes")
eq(#WoW.blocked, before, "with nothing recorded")
WoW.combat = false
b:SetAttribute("type", "item")
b:SetSize(40, 50)
eq(b:GetAttribute("type"), "item", "out of combat a protected frame takes attributes")
eq(b:GetWidth(), 40, "and resizes")

-- A frame that parents a protected frame is protected too (#42; porting
-- guide, measured on 69913).
local grand = CreateFrame("Frame", "KitGrand", UIParent)
local parent = CreateFrame("Frame", "KitParent", grand)
local secureChild = CreateFrame("Button", "KitChild", parent, "KitSecureTemplate")
local hid = 0
secureChild:SetScript("OnHide", function() hid = hid + 1 end)
local imp, exp = parent:IsProtected()
check(imp and not exp, "IsProtected: the parent is protected, not explicitly")
imp, exp = secureChild:IsProtected()
check(imp and exp, "the secure frame: both")
local lone = CreateFrame("Frame", nil, UIParent)
check(not lone:IsProtected(), "a frame with no protected descendant isn't")
WoW.combat = true
WoW.blocked = {}
parent:Hide()
check(parent:IsShown(), "the parent of a secure frame refuses to hide in combat")
check(secureChild:IsVisible() and hid == 0, "so the secure child stays visible, with no OnHide")
eq(WoW.blocked[1], "KitParent:Hide", "the refusal is recorded")
grand:SetPoint("TOP")
eq(WoW.blocked[2], "KitGrand:SetPoint", "a grandparent too")
lone:Hide()
check(not lone:IsShown(), "a frame with no protected descendant still hides in combat")
WoW.combat = false
parent:Hide()
check(not parent:IsShown() and hid == 1, "out of combat it hides, and the child gets its OnHide")

-- One hook decides every refusal (#140): a stub's WoW.refused reaches the
-- methods that check again, and WoW.apiRefused the state drivers.
WoW.reset()
local h = CreateFrame("Frame", "KitHook", UIParent, "KitSecureTemplate")
WoW.combat = true
local function touch()
    h:SetPoint("CENTER")
    h:SetAllPoints(UIParent)
    h:SetAttribute("k", 1)
    h:Hide()
end
touch()
eq(#WoW.blocked, 4, "refused, each recorded once")
check(#h._points == 0 and h:IsShown() and h:GetAttribute("k") == nil, "and nothing changed")
local coreRefused, coreApi = WoW.refused, WoW.apiRefused
WoW.refused = function() return false end
touch()
eq(#h._points, 2, "a replaced WoW.refused lets SetPoint and SetAllPoints through")
check(h:GetAttribute("k") == 1 and not h:IsShown(), "SetAttribute and Hide too")
h:ClearAllPoints()
eq(#h._points, 0, "and ClearAllPoints")
h:Show()
check(h:IsShown(), "and Show")
-- Asked once per call, through the widget or straight from Methods.
local asked = 0
WoW.refused = function() asked = asked + 1; return false end
for _, call in ipairs({ { "SetPoint", "LEFT" }, { "ClearAllPoints" }, { "SetAllPoints" }, { "SetAttribute", "k", 2 }, { "Hide" }, { "Show" },
        { "SetShown", false }, { "SetShown", true } }) do
    asked = 0
    h[call[1]](h, call[2], call[3])
    eq(asked, 1, call[1] .. " through the widget asks once")
    WoW.Methods[call[1]](h, call[2], call[3])
    eq(asked, 2, "WoW.Methods." .. call[1] .. " asks too")
end
local allowance = 1
WoW.refused = function() allowance = allowance - 1; return allowance < 0 end
h:ClearAllPoints()
eq(#h._points, 0, "a one-shot allowance lets one call through")
h:SetPoint("CENTER")
eq(#h._points, 0, "and not the next")
-- A stub's method that never reaches the core's leaves nothing allowed.
local coreShow = WoW.Methods.Show
WoW.Methods.Show = function() end
asked = 0
WoW.refused = function() asked = asked + 1; return false end
h:Show()
WoW.Methods.Show = coreShow
WoW.Methods.Show(h)
eq(asked, 2, "a later direct call still asks")
-- Nor one that raises.
WoW.Methods.Show = function() error("stub", 0) end
local ok, err = pcall(h.Show, h)
WoW.Methods.Show = coreShow
check(not ok and err == "stub", "a stub's method raises its own error")
h:Hide()
WoW.refused = function() return true end
WoW.Methods.Show(h)
check(not h:IsShown(), "and a later direct call is refused")
local allowed = 1
WoW.refused = function() allowed = allowed - 1; return allowed < 0 end
h:SetShown(true)
check(h:IsShown(), "a one-shot allowance covers a SetShown")
WoW.refused = function() asked = asked + 1; return false end
-- A stub's method that calls another first: each is asked about once.
WoW.Methods.Show = function(w) w:SetWidth(5); w:SetPoint("LEFT"); coreShow(w) end
asked = 0
h:Show()
eq(asked, 3, "Show, SetWidth and SetPoint, once each")
WoW.Methods.Show = coreShow
-- One that raised is void for the next call on the same widget too, even
-- before that call has asked (a WoW.onMethodCall hook runs first).
WoW.refused = function() return false end
h:Hide()
WoW.Methods.Show = function() error("stub", 0) end
pcall(h.Show, h)
local early = function(w, m) if m == "Show" then coreShow(w) end end
table.insert(WoW.onMethodCall, early)
WoW.refused = function() return true end
h:Show()
table.remove(WoW.onMethodCall)
check(not h:IsShown(), "a failed call's answer doesn't serve the next call")
-- A caught failure inside a method leaves the method's own answer.
local corePoint = WoW.Methods.SetPoint
WoW.Methods.SetPoint = function() error("stub", 0) end
WoW.Methods.Show = function(w) pcall(w.SetPoint, w, "LEFT"); coreShow(w) end
asked = 0
WoW.refused = function() asked = asked + 1; return false end
h:Show()
eq(asked, 2, "Show and the SetPoint it caught, once each")
WoW.Methods.SetPoint, WoW.Methods.Show = corePoint, coreShow
-- A coroutine it resumes has answers of its own, and leaves the method's.
local function inCoroutine(fn) return assert(coroutine.resume(coroutine.create(fn))) end
WoW.Methods.Show = function(w) inCoroutine(function() w:SetPoint("LEFT") end); coreShow(w) end
asked = 0
h:Show()
eq(asked, 2, "Show and the SetPoint in its coroutine, once each")
WoW.Methods.Show = function(w) inCoroutine(function() coreShow(w) end) end
asked = 0
h:Show()
eq(asked, 2, "a direct call in another coroutine asks for itself")
WoW.Methods.Show = coreShow
asked = 0
inCoroutine(function() h:SetShown(true) end)
eq(asked, 1, "SetShown inside a coroutine asks once")
-- Nor does a call its own script makes.
h:Hide()
h:SetScript("OnShow", function(self) WoW.Methods.Show(self) end)
asked = 0
h:Show()
eq(asked, 2, "a direct call from the method's own script asks for itself")
h:SetScript("OnShow", nil)
WoW.refused = coreRefused
WoW.apiRefused = function() return false end
RegisterStateDriver(h, "kit", "on")
eq(h:GetAttribute("state-kit"), "on", "a replaced WoW.apiRefused lets a driver register")
SecureHandlerExecute(h, [[ ran = true ]])
eq(WoW.secureEnvironment(h).ran, true, "and the SecureHandler functions run")
WoW.apiRefused = coreApi

-- Blizzard's own code in a test.
WoW.blocked = {}
WoW.secureCode = true
h:SetPoint("LEFT")
h:SetWidth(33)
RegisterStateDriver(h, "kit", "off")
check(h:GetPoint(1) == "LEFT" and h:GetWidth() == 33, "WoW.secureCode: a protected frame's methods go through in combat")
eq(h:GetAttribute("state-kit"), "off", "a driver registers")
eq(#WoW.blocked, 0, "with nothing recorded")
WoW.secureCode = false
h:SetPoint("RIGHT")
eq(#h._points, 1, "cleared, it refuses again")
WoW.secureCode = true
WoW.reset()
eq(WoW.secureCode, false, "WoW.reset clears it")

done("test_protected")
