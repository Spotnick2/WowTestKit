-- FrameXML's font objects as distinct globals (WowTestKit #152).
dofile("kit.lua")
Kit.load({ build = "71542", api = Kit.API })

-- Those #152 asks for, and the tooltip's (#146).
for _, name in ipairs({ "GameFontNormal", "GameFontNormalSmall", "GameFontNormalLarge",
                        "GameFontHighlight", "GameFontHighlightSmall", "GameFontHighlightLarge",
                        "GameFontDisable", "GameFontDisableSmall", "GameFontRed", "GameFontGreen",
                        "NumberFontNormal", "ChatFontNormal", "GameTooltipText", "GameTooltipHeaderText" }) do
    check(Kit.CORE_FONTS[name] and rawget(_G, name) ~= nil, "the core has " .. name)
end
local names, byObject = {}, {}
for name in pairs(Kit.CORE_FONTS) do names[#names + 1] = name end
table.sort(names)
for _, name in ipairs(names) do
    local o = rawget(_G, name)
    eq(o:GetName(), name, name .. " knows its name")
    eq(byObject[o], nil, name .. " is an object of its own")
    byObject[o] = name
end

-- What AltStable #694 couldn't see: which of two fonts was picked.
local f = CreateFrame("Frame", nil, UIParent)
local fs = f:CreateFontString(nil, "OVERLAY")
eq(fs:GetFontObject(), nil, "no template and nothing set: no font object")
fs:SetFontObject(GameFontHighlightSmall)
check(fs:GetFontObject() == GameFontHighlightSmall and fs:GetFontObject() ~= GameFontHighlight,
    "GetFontObject tells the small font from the normal one")

-- A template's font object, until another font is set.
local t = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
eq(t:GetFontObject(), GameFontNormal, "a template's font string has its font object")
t:SetFontObject(GameFontDisable)
eq(t:GetFontObject(), GameFontDisable, "until SetFontObject gives another")
local u = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
u:SetFont("Fonts\\ARIALN.TTF", 9, "")
eq(u:GetFontObject(), nil, "or SetFont a file")
eq(f:CreateFontString(nil, "OVERLAY", "KitNoSuchFont"):GetFontObject(), nil, "nil for a template the core hasn't")
-- The object is the one the template named when the string was made: a test's
-- stand-in, then the global put back, changes no string already made.
local real, standIn = GameFontHighlight, {}
local before = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
GameFontHighlight = standIn
local during = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
eq(before:GetFontObject(), real, "rebinding the global leaves an existing string alone")
eq(during:GetFontObject(), standIn, "a string made meanwhile has the stand-in")
GameFontHighlight = real
eq(during:GetFontObject(), standIn, "and keeps it once the global is put back")

-- Its font, and nothing on it that isn't modelled.
local file, size, flags = GameTooltipHeaderText:GetFont()
check(file == "Fonts\\FRIZQT__.TTF" and size == 14 and flags == "", "GetFont gives the file, height and flags")
GameFontNormal:SetFont("Fonts\\ARIALN.TTF", 20, "OUTLINE")
eq(select(2, GameFontNormal:GetFont()), 20, "SetFont changes it")
eq(select(2, GameFontNormalLeft:GetFont()), 12, "and no other font")
eq(GameFontNormal.SetTextColor, nil, "a method that isn't modelled reads nil")

-- A fresh client has its own, over the stub's strict globals too.
local old = GameFontNormal
Kit.strict({})
Kit.freshClient()
check(GameFontNormal ~= old, "a fresh client has new font objects")
eq(select(2, GameFontNormal:GetFont()), 12, "with their own font again")

-- Against Blizzard's XML, where the clone is on this disk (not CI): each font
-- is defined there, with the roman file, height and outline it inherits.
local SRC = (os.getenv("WOWTESTKIT_UI_SOURCE") or "C:/Projects/WoW/wow-ui-source")
    .. "/Interface/AddOns/Blizzard_Fonts_Shared/"
local defs, read = {}, 0
for _, path in ipairs({ "Mainline/Fonts.xml", "Shared/Fonts.xml", "Shared/GameFonts.xml", "Mainline/GameFonts.xml",
                        "Shared/FontStyles.xml", "Mainline/FontStyles.xml", "Mainline/GameFontStyles.xml",
                        "Shared/GameFontStyles.xml" }) do
    local h = io.open(SRC .. path, "r")
    if h then
        local s = h:read("*a"):gsub("<!%-%-.-%-%->", "")
        h:close()
        read = read + 1
        for name, body in s:gmatch('<FontFamily name="([^"]+)"[^>]*>(.-)</FontFamily>') do
            defs[name] = body:match('alphabet="roman">%s*<Font ([^>]*)>')
        end
        for name, attrs in s:gmatch('<Font name="([^"]+)"([^>]*)>') do defs[name] = attrs end
    end
end
if read > 0 then
    eq(read, 8, "every font file Blizzard_Fonts_Shared.toc loads in game is there")
    for _, name in ipairs(names) do
        local got, at, depth = {}, name, 0
        while at and defs[at] and depth < 16 do
            local attrs = " " .. defs[at]
            for _, k in ipairs({ "font", "height", "outline" }) do
                got[k] = got[k] or attrs:match("%s" .. k .. '="([^"]*)"')
            end
            at, depth = attrs:match('%sinherits="([^"]*)"'), depth + 1
        end
        local want = Kit.CORE_FONTS[name]
        check(defs[name] ~= nil, name .. " is in Blizzard's XML")
        eq(got.font, want[1], name .. "'s file there")
        eq(tonumber(got.height), want[2], name .. "'s height there")
        eq(got.outline == "NORMAL" and "OUTLINE" or "", want[3], name .. "'s outline there")
    end
end
io.write("test_font_objects: " .. (read > 0 and "compared with" or "no") .. " wow-ui-source clone\n")
done("test_font_objects")
