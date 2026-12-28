-- GameTooltip: SetOwner drops the points (WowTestKit #145), the lines as font
-- strings, OnTooltipCleared and CreateFont (#146).
dofile("kit.lua")
Kit.load({ build = "71619", api = Kit.API })

local owner = CreateFrame("Button", nil, UIParent)
local tt = CreateFrame("GameTooltip", "KitTip", UIParent, "GameTooltipTemplate")

-- The points.
tt:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 4, 5)
tt:SetOwner(owner, "ANCHOR_NONE")
eq(tt:GetNumPoints(), 0, "SetOwner drops the points set before it")
tt:SetPoint("CENTER")
eq(tt:GetNumPoints(), 1, "a point set after it holds")
tt:SetOwner(owner, "ANCHOR_PRESERVE")
eq(tt:GetPoint(1), "CENTER", "ANCHOR_PRESERVE keeps them")
tt:SetOwner(owner, "ANCHOR_RIGHT")
eq(tt:GetNumPoints(), 0, "another anchor drops them")

-- The lines.
check(KitTipTextLeft1 and KitTipTextRight2 and tt.TextLeft1 == KitTipTextLeft1 and tt.TextRight2 == KitTipTextRight2,
    "GameTooltipTemplate makes lines 1 and 2 at once, as globals and keys")
check(not KitTipTextLeft1:IsShown() and KitTipTextRight1:GetFontObject() == GameTooltipHeaderText, "hidden, in their fonts")
eq(rawget(_G, "KitTipTextLeft3"), nil, "no other string before its line")
local first = KitTipTextLeft1
local regions = select("#", tt:GetRegions())
tt:AddLine("title")
tt:AddLine("body")
tt:AddDoubleLine("left", "right")
eq(KitTipTextLeft1:GetText(), "title", "line 1 is <name>TextLeft1")
eq(KitTipTextLeft1, first, "the one the template made")
eq(KitTipTextLeft2:GetText(), "body", "line 2 TextLeft2")
check(KitTipTextLeft3:GetText() == "left" and KitTipTextRight3:GetText() == "right", "a double line has a right string")
check(not KitTipTextRight2:IsShown(), "a single line shows none")
eq(KitTipTextLeft1:GetFontObject(), GameTooltipHeaderText, "line 1 is in the header's font")
eq(KitTipTextLeft2:GetFontObject(), GameTooltipText, "the others in the text's")
check(KitTipTextLeft1:IsShown() and KitTipTextLeft1:GetParent() == tt, "shown, on the tooltip")
eq(select("#", tt:GetRegions()) - regions, 2, "and among its regions")

-- Reused, with the font they were given.
local small = CreateFont("KitSmallFont")
small:SetFont("Fonts\\FRIZQT__.TTF", 6, "")
KitTipTextLeft2:SetFontObject(small)
local second = KitTipTextLeft2
tt:ClearLines()
check(not second:IsShown() and second:GetText() == nil, "a cleared line's string is hidden, with no text")
tt:AddLine("a"); tt:AddLine("b")
eq(KitTipTextLeft2, second, "the next content reuses the string")
check(second:IsShown() and second:GetText() == "b", "with its text")
eq(second:GetFontObject(), small, "and the font it was left with")
check(not KitTipTextRight3:IsShown(), "a line not reached stays hidden")
tt:SetText("only")
check(KitTipTextLeft1:GetText() == "only" and not second:IsShown(), "SetText leaves line 1 alone")

-- An unnamed tooltip, and a global that is the stub's.
local bare = CreateFrame("GameTooltip", nil, UIParent)
bare:AddLine("x")
eq(bare:NumLines(), 1, "an unnamed tooltip keeps its lines")
eq(select("#", bare:GetRegions()), 0, "with no strings")
local loose = CreateFrame("GameTooltip", nil, UIParent, "SharedNoHeaderTooltipTemplate")
loose:AddLine("x")
check(loose.TextLeft1:GetText() == "x" and loose.TextLeft1:GetFontObject() == GameTooltipText,
    "the template's strings need no name, and SharedNoHeaderTooltipTemplate's first is plain text")
local art = CreateFrame("GameTooltip", nil, UIParent, "SharedTooltipArtTemplate")
check(art.TextLeft1:GetFontObject() == GameTooltipText and art.TextRight1:GetFontObject() == GameTooltipText,
    "the art template alone leaves line 1 in the text's font")
eq(CreateFrame("GameTooltip", nil, UIParent, "SharedTooltipTemplate").TextLeft1:GetFontObject(), GameTooltipHeaderText,
    "SharedTooltipTemplate gives it the header's")
local theirs = {}
rawset(_G, "KitTip2TextLeft1", theirs)
local tt2 = CreateFrame("GameTooltip", "KitTip2", UIParent)
tt2:AddLine("x")
check(KitTip2TextLeft1 == theirs and next(theirs) == nil, "a stub's own global of that name is left alone")
local again = CreateFrame("GameTooltip", "KitTip", UIParent)
again:AddLine("new")
check(KitTipTextLeft1:GetText() == "new" and KitTipTextLeft1:GetParent() == again,
    "a tooltip made again under the same name takes the names")

-- A scanning tooltip's own strings are its lines.
local scan = CreateFrame("GameTooltip", "KitScan", UIParent)
local own = scan:CreateFontString("KitScanTextLeft1", nil, "GameTooltipText")
scan:AddLine("hello")
check(KitScanTextLeft1 == own and own:GetText() == "hello", "a string the addon made on the tooltip is the line's")
eq(select("#", scan:GetRegions()), 1, "with no second one")

-- OnTooltipCleared.
local cleared, linesThen = 0, nil
again:SetScript("OnTooltipCleared", function(self) cleared = cleared + 1; linesThen = self:NumLines() end)
again:SetOwner(owner, "ANCHOR_NONE")
check(cleared == 1 and linesThen == 0, "SetOwner runs it once, the lines gone")
again:AddLine("x")
eq(cleared, 1, "a line doesn't")
again:ClearLines()
eq(cleared, 2, "ClearLines runs it")
again:Hide()
eq(cleared, 3, "Hide runs it")
again:Hide()
eq(cleared, 3, "not on a hidden tooltip")
again:SetShown(true); again:SetShown(false)
eq(cleared, 4, "SetShown(false) is a Hide")

-- CreateFont.
eq(rawget(_G, "KitSmallFont"), small, "a font made by CreateFont is a global")
eq(small:GetName(), "KitSmallFont", "which knows its name")
eq(select(2, small:GetFont()), 6, "and its font")
eq(CreateFont("KitOther"):GetFont(), nil, "none until SetFont")
eq(CreateFont("KitSmallFont"), small, "the same name gives the same object")
check(Kit.checkMethods() > 0, "every call above is one the build has")
Kit.freshClient()
eq(rawget(_G, "KitSmallFont"), nil, "a fresh client has none of them")
eq(rawget(_G, "KitTipTextLeft1"), nil, "nor the lines")

done("test_tooltip_lines")
