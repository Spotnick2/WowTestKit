-- geterrorhandler / seterrorhandler, recording the errors (WowTestKit #158).
dofile("kit.lua")
Kit.load({ build = "71619", api = Kit.API })
Kit.checkCore()

local went = false
local ok = xpcall(function() error("boom", 0) end, geterrorhandler())
went = true
check(not ok and went, "an isolated call fails and the code goes on")
eq(#WoW.errors, 1, "the error is reported once")
eq(WoW.errors[1], "boom", "as it was raised")
local t = {}
geterrorhandler()(t)
eq(WoW.errors[2], t, "a value that isn't a string is kept as given")
eq(geterrorhandler(), geterrorhandler(), "the handler in place is one function")

-- An addon's own handler.
local mine, got = nil, nil
mine = function(e) got = e end
seterrorhandler(mine)
eq(geterrorhandler(), mine, "seterrorhandler replaces it")
geterrorhandler()("x")
eq(got, "x", "which gets the errors")
eq(#WoW.errors, 2, "and the default one doesn't")
WoW.reset({ keepFrames = true })
eq(#WoW.errors, 0, "a reset empties WoW.errors")
eq(geterrorhandler(), mine, "a state-only reset keeps the addon's handler")
WoW.reset()
check(geterrorhandler() ~= mine, "a full reset puts the default one back")
geterrorhandler()("y")
eq(WoW.errors[1], "y", "which records again")
Kit.freshClient()
eq(#WoW.errors, 0, "a fresh client has none")

done("test_error_handler")
