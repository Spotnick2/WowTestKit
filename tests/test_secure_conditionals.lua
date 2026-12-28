-- The macro-conditional functions a snippet calls directly (WowTestKit #156).
dofile("kit.lua")
Kit.load({ build = "71619", api = Kit.API })

local functions = Kit.data("functions")
for _, name in ipairs(WoW.MACRO_CONDITIONALS) do
    check(functions[name], name .. " is a function of the build")
    eq(type(WoW.SECURE_SCOPE[name]), "function", name .. " is in the snippets' scope")
end

local header = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
local function run(body) SecureHandlerExecute(header, body) end
local units = { target = true }
UnitExists = function(u) return units[u] == true, u end
run([[ hit, unit = UnitExists("target") ]])
local env = WoW.secureEnvironment(header)
check(env.hit == true and env.unit == "target", "a snippet calls the test's own UnitExists, with its arguments and returns")
UnitExists = function() return false end
run([[ hit = UnitExists("target") ]])
eq(env.hit, false, "looked up at the call: a later stub is the one it gets")

WoW.combat = false
run([[ form = SecureCmdOptionParse("[combat] in; out") ]])
eq(env.form, "out", "SecureCmdOptionParse is the core's")

Kit.strict({})
local ok, err = pcall(run, [[ local x = IsStealthed() ]])
check(not ok and tostring(err):find("IsStealthed", 1, true), "one the stub doesn't define is an error naming it")

-- Against Blizzard's list, where the clone is on this disk (not CI).
local f = io.open((os.getenv("WOWTESTKIT_UI_SOURCE") or "C:/Projects/WoW/wow-ui-source")
    .. "/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/RestrictedEnvironment.lua", "r")
if f then
    local body = f:read("*a"):match("DIRECT_MACRO_CONDITIONAL_NAMES = (%b{})")
    f:close()
    local theirs, ours = {}, {}
    for name in body:gmatch('"([%w_]+)"') do theirs[#theirs + 1] = name end
    for i, name in ipairs(WoW.MACRO_CONDITIONALS) do ours[i] = name end
    table.sort(theirs); table.sort(ours)
    eq(table.concat(ours, " "), table.concat(theirs, " "), "the list is Blizzard's")
end
io.write("test_secure_conditionals: " .. (f and "compared with" or "no") .. " wow-ui-source clone\n")
done("test_secure_conditionals")
