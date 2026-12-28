# Moving to a new Kit.API

`Kit.API` (in `kit.lua`) goes up for a change to the kit's own contract that every consumer must
act on (API 2: `WoW.tick(elapsed)` started moving the clock, #24). A correction that makes the
core behave more like the client stays within the API, even when it changes what a test exercises
without an error: it's listed under the current API, with what it changes silently and the
consumers it affected. A consumer says which API it was written for in `tests/kit.pin`
(`api=`). When the pinned kit's API is another one, `Kit.load` stops with the kit's "migrate"
error instead of running the tests under a meaning they weren't written for.

To move: bump `sha=` in `tests/kit.pin`, follow each step of the new API below, set `api=` to it,
and run the tests. Compare the counts with the run before the bump. A count may change only for a
reason the steps name. `pwsh tests/kit.ps1 -Compare HEAD` does the comparison (README, "Comparing
two pins") once the new `bootstrap/kit.ps1` is in `tests/`.

## Within API 2

Changes to check when you bump an API 2 pin, with no `api=` change. Most fail loudly, with a
message, where they affect a consumer. Some also change what a test exercises without an error,
and their entry says so (#128's feature checks): read those against your stub and tests even when
the counts match.

- **The 2026-12 backlog (#140 to #158).** Eleven additions and corrections in one pin. The run of
  every consumer against the kit changed five: GlassHouse (counts only), GlassUnitFrames, GuildSpy,
  LibGlass and NodeRadar. Each is named below. In the others, a stub's own version still wins.
  - **`SetVertexColor`'s alpha is the region's alpha (#153)**: `GetAlpha()` reads it, with no
    `SetAlpha` call. Without an alpha argument it stays. **Silently, a test that reads
    `t._alpha` or `GetAlpha()` after a `SetVertexColor(r, g, b, a)` now sees that alpha.**
    - **LibGlass**: four checks of `test_material` fail, on a bug in the library: `SetSurfaceRim`
      with a colour and no alpha calls `SetVertexColor(r, g, b, 1)`, which on the client sets the
      rim's alpha to 1 instead of keeping it. Pass no alpha there.
    - **GlassUnitFrames**: `test_power`'s "never the texture's own SetAlpha" reads `track._alpha`,
      which LibGlass's vertex colour now sets. Check for a `SetAlpha` call instead (`w._log`).
    - GlassUI's `-- WowTestKit #153:` block goes.
  - **The Settings widgets' templates (#155)**, `MinimalSliderWithSteppersTemplate` and
    `WowStyle1DropdownTemplate`, with `WoW.choices(dd)` and `WoW.pick(dd, text)`. Their methods are
    set on the frame, **so they win over a stub's `WoW.Methods.SetupMenu`**, and a dropdown's
    generator now runs at `SetupMenu` when it's shown. A stub's own `WoW.templates` entry wins.
    - **GuildSpy** (`test_ui`) and **NodeRadar** (`test_options`, and `test_methods`' count of 100
      recorded methods, now 99) read `dd._menu`, set by their `Methods.SetupMenu`: use `WoW.choices` and
      `WoW.pick`, or set `WoW.templates.WowStyle1DropdownTemplate = nil` after the kit to keep
      theirs for now.
    - Buffy's, Magely's, Priestly's and Wildly's own models can go.
  - **A tooltip's points and lines (#145, #146).** `SetOwner` drops the points set before it, unless
    the anchor is `ANCHOR_PRESERVE`: an addon that anchors a tooltip first has a bug the tests now
    show. A named tooltip's lines are the font strings `<name>TextLeft<n>` and `<name>TextRight<n>`,
    `OnTooltipCleared` runs on `SetOwner`, `ClearLines` and `Hide`, and `CreateFont` exists.
    **Silently, code behind `if _G[name .. "TextLeft1"] then`, and an `OnTooltipCleared` script, now
    run.** GlassHouse's two blocks can go. Its counts drop by up to 2 a file even before that, since
    its stub finds the kit's strings and no longer makes its own.
  - **The error handler (#158)**: `geterrorhandler()` and `seterrorhandler(fn)`. The default one
    keeps each error in `WoW.errors`. **Silently, an error an addon hands to it is recorded where the
    missing global used to stop the test**: end such a test with `eq(#WoW.errors, 0, ...)`. A stub's
    own (Priestly) can go: the kit keeps the error as given, not through `tostring`.
  - **`date` and `GetServerTime` (#142, #149)** read `time()`, so `WoW.epoch`. ParsePartout's fixed
    `1797000000` becomes `WoW.epoch = 1797000000` in its stub.
  - **One place decides a combat refusal (#140).** `Show`, `Hide`, `SetPoint`, `ClearAllPoints`,
    `SetAllPoints` and `SetAttribute` now ask the stub's `WoW.refused` when it replaces the core's,
    and `WoW.apiRefused(record)` decides for the state drivers, the `SecureHandler*` functions and
    the override bindings. **Silently, a replacement that returns false now lets those six through.**
    `WoW.secureCode = true` lets Blizzard's own code run in combat. GlassRaidFrames' copies of the
    point methods can go.
  - **Override bindings from an addon (#157)**: `SetOverrideBindingClick`, `SetOverrideBinding` and
    `ClearOverrideBindings`, refused in combat. ParsePartout's can go. `UPDATE_BINDINGS` is fired only
    with `WoW.bindingEvents = true`.
  - **Macro conditionals in a snippet (#156)**: the 30 names Blizzard's environment gives
    (`UnitExists`, `IsShiftKeyDown`, …) call the test's global of that name. One the stub doesn't
    define is an error naming it. LibGroupBuffs' and ParsePartout's lists can go.
  - **Aura groups, and `Kit.allowMethods` by intrinsic (#141).** `CustomAuraContainerTemplate` has
    `AddAuraGroup` and the rest. An allowed method can be named on the intrinsic
    (`["AuraContainer:SetUnit"]`), and a plain Frame that calls it then fails. A method the base type
    lacks is recorded on the intrinsic (`WoW.methodsCalled["DropdownButton:SetupMenu"]`, before
    `"Button:SetupMenu"`). An entry on the base type still passes the check.
- **FrameXML's font objects are defined (#152).** `Kit.CORE_FONTS` lists them: the common
  `GameFont*`, `NumberFontNormal`, `ChatFontNormal`, `GameTooltipText`, `GameTooltipHeaderText`,
  `MailTextFontNormal` and `InvoiceTextFontNormal`. Each is its own global with `GetName`,
  `GetFont` and `SetFont`, its file and height read in Blizzard's XML. Before, they were undefined:
  an `allowNil` entry made them `nil`, and an `eq` between `GetFontObject()` and one of them passed
  whichever font was set. `GetFontObject()` on a font string made from a template now returns the
  template's font object, the one its global held when the string was made, until `SetFontObject`
  or `SetFont` (read in Blizzard's source for XML font
  strings, not measured for `CreateFontString`). `SetFontObject("GameFontNormal")` still reads back
  as the string. A stub's own global of the same name still wins.
  **Silently, a check that a font exists now takes the client's branch.** The run against the kit
  changed no result, and two counts:
  - **GlassGear**: `UI/Window.lua`'s `rawget(_G, ...)` finds its font, so `test_methods` also
    checks `EditBox:SetFontObject` (one more check).
  - **ParsePartout**: its buttons get their font objects, so `test_methods` also checks
    `Button:SetNormalFontObject`, `SetHighlightFontObject` and `SetDisabledFontObject` (three more).
  - **AltStable**: the stand-in fonts in `tests/test_sheetui.lua`'s faction-header block go, and so
    do the fonts in the stub's `allowNil`.
  - A stub's own copies can go: `GameFontNormal, GameFontHighlight = {}, {}` (123, Apotheca,
    PortalRoulette) and GlassMail's three `newWidget("Font")`. GlassHouse keeps its
    `-- WowTestKit #146:` block, which also has `CreateFont` and the tooltip's lines.
- **Every test file must end with its result (#109).** The runners pass a file only if it exits 0
  and its last non-blank line is `<name>: N passed, 0 failed`, `<name>: SKIPPED (why)` or
  `SKIPPED: why` (blank lines after it don't count). A file with its own reporter gets "missing
  successful final test result": end it with `done(name)`. The run against the kit showed
  PetStable affected (8 files end with `PASS: ...`). `Kit.skip` after a failed assertion now
  reports the failure.
- **Both bootstraps check the pin (#109).** Copy the new `bootstrap/kit.ps1` and
  `bootstrap/fetch_kit.sh` into `tests/` when bumping the pin. In both, `sha=` must be 40
  lowercase hex, a trailing ` # comment` is dropped, and the last `sha=` line is the one that
  counts. `tests/fetch_kit.sh` now refuses `sha=<40 hex> extra`.
- **`-Compare` runs each side on a fixed pin (#123).** Copy the new `bootstrap/kit.ps1` and
  `bootstrap/kit.lua` into `tests/` together. `-Compare` writes each side's pin to a file of its
  own and names it in `WOWTESTKIT_PIN`, which both read instead of `tests/kit.pin`. An older
  `tests/kit.lua` still reads `tests/kit.pin`, so a change to it during a run could reach the
  tests. Nothing changes outside `-Compare`, where `WOWTESTKIT_PIN` isn't set.
- **`StartMoving` on a frame that isn't movable raises (#129)**
  `"Frame:StartMoving(): Frame is not movable"` at the caller's line and starts nothing, as on the
  client (measured on 1.60.1 from a player's report, PortalRoulette #68). Only the frame's own
  `SetMovable(true)` counts; a movable parent doesn't. A test that hits it has found the addon's
  bug, or its fixture skipped `SetMovable`. In combat a protected frame still refuses
  `StartMoving` first, without the error. `StartSizing` isn't checked against `SetResizable`
  (unmeasured). Every kit consumer's tests, run against the kit with this change (`-KitDev`),
  gave the same results as without it, so none was affected. PortalRoulette's
  `-- WowTestKit #129:` workaround goes.
- **The core's methods follow the build (#128).** A core implementation reads as a method only on
  a type the build gives it (or `Kit.allowMethods`, or a type the build doesn't have). Before,
  141 of them read on types that lack them (`SetMovable` / `RegisterEvent` on a texture,
  `SetIgnoreParentScale` on an AnimationGroup, `GetText` on a plain Frame). A call to one now
  fails where it's made (`attempt to call method 'X' (a nil value)`), as on the client, and a
  feature check (`if region.SetMovable then`) takes the client's branch. **That second change is
  silent**: a test that never checks which side ran stays green while it stops covering the side
  it was written for. Look at your addon's `if x.Method then` checks on widgets, and make sure each
  test still reaches the branch it means to. A consumer's own `Methods.X`, new or replacing the
  core's, still reads on every type (#22). The run against the kit showed:
  - **123**: `test_options` and `test_sacrifice` call `c:GetText()` on every child of the options
    panel, plain frames included: `c.GetText and c:GetText()`.
  - **GlassRaidFrames**: `test_stub` calls each of its `WoW.PROTECTED_METHODS` on a plain Frame,
    `RegisterForClicks`, `Enable`, `Disable` and `SetEnabled` included, which only a Button has.
  - **Bugsy**: the addon's `GetStringHeight` check on a Frame and a Button now takes the client's
    branch. Its 4 `method exists ... GetStringHeight` failures go away.

## API 1 → 2

API 2 is every kit change after `134d55a`, the last API-1 commit (every API-1 pin is at or
before it). The first three sections below need a code change in most consumers; the rest change
what a test sees, and name the consumers the run against the kit showed affected. Check each
against your stub and tests.

**`done()` adds a check to every test file** (no swallowed secret touch, below), so each file's
"passed" count goes up by one. A file that ends with its own report instead (AltStable's
`WoW.finish`) gains nothing, and has no swallowed-secret check: call `done()`, or check
`WoW.secretBlocked` in that report. `Kit.checkCore()` checks the core's new globals too (`pcall`,
`xpcall`, `GetCursorPosition`, the four `SecureHandler*`), so a file that calls it gains those
checks.

### `WoW.tick(elapsed)` moves the clock (WowTestKit #9)

One rendered frame now moves `WoW.now`, so `GetTime()`, by `elapsed` before OnUpdate runs, as on
the client. Before, only `WoW.advance` moved the clock. Timers are still run by `WoW.advance` and
`WoW.flushTimers` only.

- **A wrapper that moved the clock itself goes.** GlassActionBars' `-- WowTestKit #9:` wrapper
  around `WoW.tick` would now move it twice per tick.
- **A step helper that advances, then ticks, goes: the core's `WoW.step(dt)` is one.** Apotheca's
  `WoW.step(elapsed)` (`WoW.advance(elapsed); WoW.tick(elapsed)`) would now move the clock by twice
  `elapsed`. The core's `WoW.step(dt)` (WowTestKit #66) moves it once: the clock moves on by `dt`,
  the timers due by then run, then OnUpdate runs with `dt`. Don't replace the helper with
  `WoW.advance(dt); WoW.tick(0)`: that hands every OnUpdate `elapsed = 0`, so one that throttles by
  adding up `elapsed` (`self.t = self.t + elapsed; if self.t < 0.1 then return end`) never runs.
  Measured on Apotheca's move (Apotheca#99): with `tick(0)`, 14 of 26 test files failed.
  On a kit older than `WoW.step`, the same frame is
  `WoW.advance(dt); WoW.now = WoW.now - dt; WoW.tick(dt)`.
- **A test helper that moved `WoW.now` and ticked** (GlassMail's `test_openall` and `test_inbox`
  `step`: `WoW.now = WoW.now + dt; WoW.tick(dt)`) drops its own line.
- **Code timed by `GetTime()` inside OnUpdate now sees time pass under ticks.** A test that
  relied on it standing still (GlassChat's `test_idle`, Apotheca's `test_xpfood`, measured in
  the run against the kit) needs its expectations moved to the client's behaviour.

### A method the build lacks reads as `nil` (WowTestKit #22)

A widget's capitalised key used to answer every name with a recording function. Now it answers
only when the widget's type has that method on the pinned build, when the stub has a `Methods`
implementation for it, or when it's allowed with `Kit.allowMethods`. Anything else reads as `nil`,
as on the client, so `if type(f.GetModel) == "function"` takes the client's branch and a call
fails where it's made ("attempt to call method 'X' (a nil value)").

- **A Blizzard mixin method allowed only at the check moves to `Kit.allowMethods`, before the
  addon loads.** `Kit.checkMethods({ allow = { ["GameTooltip:SetItemByID"] = "…" } })` with no
  `Methods.SetItemByID` in the stub let the call through before; now the call fails first. Put
  the pair in `Kit.allowMethods({ ["GameTooltip:SetItemByID"] = "<the Blizzard file>" })` in the
  stub (`Kit.checkMethods` accepts those too), or give the stub an implementation. Measured in the
  run against the kit: Apotheca (`GameTooltip:SetItemByID`, test_frames and test_methods) and
  GlassActionBars (`GameTooltip:SetSpellByID`, test_feedpet). AltStable, GlassMail, GlassPearls
  and NodeRadar allow pairs the same way: check each.
- **GameTooltip's setters are Lua methods**: `SetHyperlink`, `SetItemByID`, `SetSpellByID`,
  `SetBagItem`, `SetLootItem`, `SetInventoryItem` and the rest come from
  `TooltipDataHandlerMixin` (`Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua`), which the
  dump's widget walk doesn't see. Allow each one the addon calls. **A call inside a `pcall` fails
  silently**: no test fails, the tooltip code just stops running. Measured: AltStable
  (`SetHyperlink`, `SetInventoryItem`; `test_methods` records them no more) and GlassPearls
  (`SetBagItem`, `SetLootItem`; `SetItemByID` is the method `test_books_compass` loses).
- **A workaround that faked an absent method goes.** AltStable's `-- WowTestKit #22:`
  `rawset(f, "GetModel", false)` is now the kit's own behaviour.

### `SetGradient` drops an alpha set before it, and takes colour objects (WowTestKit #37)

Measured on 70374 (porting guide section 3): a texture with a gradient reads `GetAlpha()` 1 and
ignores `SetAlpha`, whichever comes first. The core used to keep an alpha set before
`SetGradient`. It now drops it, and `SetGradient` throws on colours that aren't colour objects
(the dump's `colorRGBA`, from `CreateColor`).

- **A stub override that did this goes.** Glass UI's `SetGradient` override (`_alpha = 1`, table
  colours) is now the kit's own behaviour.
- **A test that read the earlier alpha back from a gradient texture** now reads 1, as on the client.
- **A test passing numbers as the colours** passes colour objects (a table with `r`, `g`, `b`, `a`
  is enough for the stub).

### A swallowed secret touch fails the file (WowTestKit #13, #47)

The core's `pcall` and `xpcall` count every blocked operation on a secret they catch
(`WoW.secretBlocked`), as the client writes each to taint.log caught or not, and `done()` fails
on one, naming the first. `string.format` on a secret counts too. Lua's "attempt to compare …
userdata" counts while a secret proxy is alive in the test.

- **A stub that touches its own secrets fails the files that reach it.** GlassPearls' stub
  concatenated a secret faction in `UnitFactionGroup` (`test_books`, `test_restock_plan`): the
  client returns the secret without an error, so the stub must too.
- **A test that touches a secret on purpose** uses `WoW.rawpcall`, or reads the count and sets it
  back to 0.
- **A stub's own counted `pcall` goes** (Apotheca's `-- WowTestKit #13:`): kept, each touch counts
  twice.

### Tickers repeat (WowTestKit #18, #34)

`C_Timer.NewTicker` repeats until cancelled or its `iterations` are used up; its handle has
`Cancel` and `IsCancelled`, and the callback gets the handle. `WoW.advance` fires it once per
period; `WoW.flushTimers` runs it once and keeps it.

- **A loop that flushes until `WoW.timers` is empty never ends while a ticker lives.** Cancel it
  first, or flush a fixed number of times.
- **A test that counted one run** after several flushes or a long `advance` now sees one per
  flush or period.
- A record a stub put in `WoW.timers` itself still runs once (GlassChat's own `NewTicker`).

### Timers run at their due time (WowTestKit #86, #76, #103)

Not a `Kit.API` change: a pin bumped past it sees it with `api=` unchanged. `WoW.advance(dt)` runs
each due timer in due order with `GetTime()` at its due time (or now, if it was already overdue),
and a timer scheduled inside one counts from that time; then the clock is at `now + dt`. Before,
every timer in the advance read its end. `WoW.step` follows: its timers run at their due times,
then OnUpdate at the step's end.

- **A timer that reads `GetTime()` inside a multi-second advance** now reads its due time: a
  `C_Timer.After(2, fn)` in `WoW.advance(4)` reads 2, not 4, as on the client. A test that
  expected the end of the advance moves to the due time. GuildSpy's `test_scanner` needed it
  (GuildSpy#68).
- **A chain of timers** (one scheduled inside another) now runs within one long advance:
  `After(1)` scheduling `After(1)` runs both in `WoW.advance(5)`, at 1 and 2. Before, the second
  counted from 5 and waited for a later advance, so a test that counted runs after a long advance
  may now see more. A loop or stub wrapper that stepped the clock from one due time to the next
  for this can go (GuildSpy's `WoW.advance` in `tests/wow_stubs.lua`).
- **A 0-second ticker fires once per advance, `WoW.advance(0)` included** (#76), first thing,
  with the clock where the advance started. Before, `advance(0)` fired it only the first time. A
  stub's `advance(0)` that moved the clock by `1e-9` to work around it can go (PortalRoulette's
  `tests/wow_stubs.lua`).
- **A calendar clock, `time()`** (#103), reads `WoW.epoch` (1790000000 until a test sets it),
  which moves with `WoW.now` wherever the core moves it: `WoW.advance` at each timer's due time,
  `WoW.tick` and `WoW.step`. It stays whole seconds (the core carries the fraction), so
  `time() == WoW.epoch` always. `WoW.reset` leaves it where it is, as it does `WoW.now`. The
  fraction carried is dropped by `WoW.reset` and when a test changes either clock, so a reset hook
  that starts both over at the same epoch begins its session at a whole second. `time(t)` is
  `os.time(t)`. A stub's own `time()` still wins. One
  that returns `WoW.epoch` (GuildSpy, Gnomesweeper, Shatter, GlassGear) now sees it move with
  the clock, in whole seconds; their tests pass unchanged, and the stub's `time()` can go.
  GuildSpy's `-- WowTestKit #103:` `WoW.advance` override goes too (its 21 files pass without
  it). A stub whose `time()` reads another field (`WoW.now`, `WoW.clock`, `WoW.time`) is
  unaffected until it moves to `WoW.epoch`. `Kit.checkCore()` checks `time` too: two more
  checks in a file that calls it.

### OnShow / OnHide fire on a visibility change, down the tree (WowTestKit #21, #46, #99)

`Show` / `Hide` fire the frame's and its descendants' scripts only where visibility changed:
`Show` on a shown frame fires nothing, a frame under a hidden parent gets nothing until the parent
shows, and showing or hiding a parent reaches its shown children. `WoW.reset()` takes the old
frames out of the parents that survive it.

- **A frame the stub never shows keeps its children invisible.** GlassMail's `test_openall` and
  `test_inbox` expected `OpenAllMail`'s OnShow while its mail frame was hidden in the stub: the
  stub shows the mail frame at `MAIL_SHOW`, as the client does.
- **A stub's own propagation goes** (Apotheca's `-- WowTestKit #21:`): kept, children get their
  scripts twice.
- **A stub that writes `_shown` directly** bypasses the scripts; use `Show` / `Hide`, or
  `WoW.setShown(frame, shown)` for secure code's path (no combat refusal).
- **Children first, and on a reparent too** (#99, measured on 70959 by WowTestKitProbe; see
  `docs/FOREVER-PROBE.md`). The scripts of one walk run on a frame's descendants before the frame
  itself (#21 had them parents first, unmeasured). A test asserting the order of a walk's
  scripts reads it reversed. `SetParent` that changes a frame's visibility now runs the walk, so
  its OnShow / OnHide fire during the call (with `GetParent()` the new parent); one that leaves it
  visible, or hidden, fires nothing. LibShowcase's `-- WowTestKit #99:` `SetParent` goes.
- **`SetParent` sets the frame level** (#99, measured): the new parent's + 1, raised or lowered,
  0 with no parent, and each descendant one above its parent. A test reading a level after a
  reparent reads the new one; one that relied on a level surviving it (LibShowcase's "level not
  restored" mutant) now sees it change.

### Protected frames: one list, and parents of protected frames (WowTestKit #12, #42)

In combat a protected frame refuses every method in `WoW.PROTECTED` (Show, Hide, SetShown,
SetPoint, ClearAllPoints, SetAllPoints, SetAttribute, RegisterForClicks, SetSize, SetWidth,
SetHeight, SetScale, SetFrameStrata, SetFrameLevel, EnableMouse, StartMoving, StopMovingOrSizing,
SetClampedToScreen, ClearPoint, StartSizing) and records `name:Method` in
`WoW.blocked`. A frame that parents a protected one, at any depth, is protected too (measured);
`IsProtected()` returns `protected, explicitly`.

- **Tests asserting `WoW.blocked` stays empty now also catch** `SetAttribute`, resizing, moving,
  clamping and `RegisterForClicks` in combat, and any of these on a frame above a secure one,
  `UIParent` included.
- **A refused `SetShown` is recorded as `name:SetShown`**, no longer `name:Show` / `name:Hide`.
- **A stub's own guards go** (Apotheca's and GlassUnitFrames' `-- WowTestKit #12:`). Add the
  methods you rely on beyond the list: `WoW.PROTECTED.SetParent = true`.
- **SetScale, SetFrameStrata, SetFrameLevel and EnableMouse joined the list** (measured on 70959,
  WowTestKit #83). A stub that added one itself (LibGroupBuffs' `SetScale`) drops its line. SetAlpha,
  and every write to a protected frame's regions, stay out: the client allows them.
- **Clearing `f._protected` no longer frees a frame that parents protected ones.** A helper that
  acts as Blizzard that way (GlassActionBars' `WoW.blizzard`, `test_edges`: MultiBar5 is
  protected through its buttons) clears `WoW.combat` for the call instead, which both the
  dispatch and the core's methods check. `InCombatLockdown()` then reads false inside the call,
  so a helper whose code asks it shows or hides with `WoW.setShown(frame, shown)` instead (no
  refusal at all). A stub's guard that checks `w._protected` checks `WoW.isProtected(w)`.
- **Replacing `WoW.refused` changes every check** (since #140; before, only the dispatch's: `Show`,
  `Hide`, `SetPoint`, `ClearAllPoints`, `SetAllPoints` and `SetAttribute` refused again on their own).
  A replacement that raises works too: Apotheca's `WoW.strictLockdown` (an error at the call) moves
  there, as the dispatch refuses before a `Methods` wrapper runs.

### Unit events (WowTestKit #17, #94)

`Frame:RegisterUnitEvent(event, unit1, unit2, …)` delivers the event only for those units;
`IsEventRegistered` returns them; `WoW.fireAllRegistered()` fires a unit event once per registered
unit, with it as the payload.

- **A stub's shim that registered the plain event goes** (Apotheca's `RegisterUnitEvent`): kept,
  it hides the unit filter.
- **`w._unitEvents[event]` is a set** (`{ target = true }`), not the unit string GlassUnitFrames'
  stub kept.
- **`WoW.fireAllRegistered(units)` takes an optional list of units** (#94): every event a frame
  registered plainly fires once per unit in it (sorted, each once, together with its
  `RegisterUnitEvent` units), instead of once with no payload. Without the list, or with an
  empty one, nothing changes. GlassRaidFrames' `-- WowTestKit #94:` `fireAllRegistered` goes:
  pass it the units it modelled (`WoW.units` and `"player"`).

### Refused events (WowTestKit #79)

- **`RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")` returns `false` and registers nothing**, as on
  Forever (measured; the client raises `ADDON_ACTION_FORBIDDEN`). Each refusal is recorded in
  `WoW.forbidden` (`"name:RegisterEvent:EVENT"`, cleared by `WoW.reset()`), not in `WoW.blocked`.
  The set is `WoW.REFUSED_EVENTS`; a stub adds one it measured. A test that registered the
  combat log and fired it now sees nothing arrive. Stakeout's `-- WowTestKit #79:` override
  (`WoW.refusedEvents`) goes.

### The status bar colour (WowTestKit #19)

`SetStatusBarColor` sets the fill's vertex colour and drops a gradient painted on it (measured,
LibGlass#64). GlassUnitFrames' `-- WowTestKit #19:` override goes.

### Secure handlers (WowTestKit #20, #43, #44)

The core now defines `SecureHandlerWrapScript`, `SecureHandlerUnwrapScript`,
`SecureHandlerSetFrameRef`, `SecureHandlerExecute` and `GetCursorPosition`, and the secure
templates (`SecureActionButtonTemplate`'s OnClick is the secure action, `WoW.secureActionClick`).

- **A stub's own model goes** (Apotheca's `-- WowTestKit #20:`). `WoW.overrideBindings[key]` is
  `{ owner, name, button, priority }`; `owner` is an environment global in a snippet.
- **A stub that defines `SecureActionButtonTemplate` itself replaces the kit's**: its buttons set
  `OnClick` to `WoW.secureActionClick`, or keep their own.
- **A secure button has an OnClick**, as on the client. AltStable's `test_sheetui` asserted it had
  none.
- **Snippets follow the client's rules:** no `function` keyword or table literals; `SetAttribute`
  refuses `_` names and table values; `SetPoint` needs a protected relative frame; in combat a
  handle reaches only protected frames.
- **State drivers** (#77): the core defines `RegisterStateDriver`, `UnregisterStateDriver`,
  `RegisterAttributeDriver`, `UnregisterAttributeDriver` and `SecureCmdOptionParse`, so
  `Kit.checkCore()` gains ten checks. A stub's own (Apotheca's `-- WowTestKit #77:`) goes. A
  driver resolves at registration, then every 0.2 s of `WoW.tick` / `WoW.step`, and on the next
  frame after `WoW.fire("PLAYER_REGEN_DISABLED")` (or `_ENABLED`, and the client's other wake
  events): flipping `WoW.combat` alone waits out the 0.2 s. Registering in combat is refused (in
  `WoW.blocked`). The core's conditions are `[combat]` and `no...`; any other is an error until
  the stub adds it to `WoW.CONDITIONS`. `[group]`, `[party]` and `[raid]` read false in combat, as
  measured. `_onstate-<s>` snippets don't run (OnAttributeChanged isn't modelled).
- **The secure action resolves modified attributes** (#88): `*type1`, `shift-type*`, `type`...
  for the mouse button and the modifiers the stub's `IsShiftKeyDown` / `IsControlKeyDown` /
  `IsAltKeyDown` report (none held when it has none), and `WoW.secureActions` records the
  resolved values. A stub's own `SecureActionButtonTemplate` for this (Shatter's) goes. **An edge
  whose type resolves to nothing records nothing now**: a test that counted an entry for a button
  with no `type` (or for a right click on a `*type1` button) counts one less. With
  `WoW.useKeyHeldSpell` (the `ActionButtonUseKeyHeldSpell` CVar, off by default) or a
  `pressAndHoldAction` attribute, the up edge acts on `typerelease` (`release = true`).
- **`SecureHandlerWrapScript` wraps `OnEnter`, `OnLeave`, `OnShow` and `OnHide` too** (#93), as
  the client does; other scripts but `OnClick` are still refused. GlassRaidFrames'
  `-- WowTestKit #93:` wrap, execute and frame-ref stubs go, and its tests drive the snippets
  through the kit: `WoW.enter(frame)` / `WoW.leave(frame)` run `OnEnter` / `OnLeave` with
  `motion` (true unless given). The enter and leave pre snippets get `self` only (no `motion`),
  run only on a motion, and a leave's only after an enter (`_wrapentered`). Handles have
  `control:RunFor(otherHandle, body, ...)`.

### A fresh client (WowTestKit #8, #45, #48)

Loading the stub again in the same test file is a fresh client: the counts, strays, methods called
and swallowed-secret count carry over; the old client's named widgets leave `_G`; the API is
checked again. GlassActionBars' and GlassUnitFrames' `-- WowTestKit #8:` blocks go.

- **A reload that replays the counts goes.** NodeRadar's `fresh()` reads `Kit.counts()`, reloads
  and then calls `check(true)` once per earlier pass: the kit already carried them, so each
  reload doubles the count (`test_locate`: 55 checks became 14,980,609; `test_locate2` was still
  running when the machine ran low on memory).

### Widget methods the stubs had (WowTestKit #78, #89, #92, #97, #104, #107, #126, #133)

The core now implements methods most consumers had in their own stub. Each read as a method
before (it's in the build's lists) and returned nil. A stub's own copy still wins; drop it, unless
its model is one the tests rely on.

- **`GetSize()` returns the width and height** (#78), as `GetWidth` / `GetHeight` read them. The
  `-- WowTestKit #78:` one-liners go (Apotheca, GlassMiniMap, GlassMiniMapBar, GlassQuestTracker,
  GlassUI, NodeRadar, PortalRoulette, Shatter, Stakeout).
- **The `-- WowTestKit #89:` methods** (Shatter, GlassRaidFrames, Gnomesweeper, TimeIsMoney):
  `GetNumPoints`, `SetScale` / `GetScale` (1 until set), `SetMovable` / `IsMovable`,
  `StartMoving` / `StartSizing` / `StopMovingOrSizing` (`_moving`, `_sizing`),
  `SetResizeBounds` (`_resizeBounds`), `RegisterForClicks`, the ScrollFrame's scroll child and
  vertical scroll, EditBox focus, GameTooltip's lines and owner, `GetTexture`, `GetMinMaxValues`
  (0, 0 until set), and `GetStringWidth` / `GetStringHeight`. Where a stub's names differ, its
  tests move to the core's:
  - `RegisterForClicks` keeps the clicks in `_registeredClicks` (`_clicks` is
    `SetMouseClickEnabled`'s already): TimeIsMoney and GlassRaidFrames read `_clicks`.
  - `GetVerticalScrollRange` reads a test's `_yrange` (Shatter's `_vscrollRange`, Apotheca's
    `_vrange`), and `SetVerticalScroll` fires `OnVerticalScroll` on a change.
  - A tooltip's lines are `_lines` (left texts) and `_linesRight` (an `AddDoubleLine`'s right
    text): a test that read a double line as one `"left|right"` or `"left\tright"` string reads
    the two. `SetOwner` clears the lines and `SetText` makes its text the only line (Shatter's
    model); TimeIsMoney's, whose `SetOwner` kept them and which kept them in `lines`, differs.
  - **One edit box has the focus at a time** (`WoW.focus`): `SetFocus` on another fires the first
    one's `OnEditFocusLost`.
  - **The string metrics are an approximation** (6 units a character, 14 a line, wrapped at the
    width set): a test that asserted a stub's own numbers keeps its stub's method.
- **`GetEffectiveScale` follows `SetScale`** (#89): unset, it's the product of the scales up the
  parents (porting guide, "GetCenter is in the frame's OWN space"), so 1 only while nothing is
  scaled. A test's `_escale` still wins. A test that scaled a frame and expected 1 sets `_escale`;
  Gnomesweeper's chain goes.
- **`SetPoint` replaces the anchor a frame already has for that point** (#92), as the client keeps
  one anchor per point; a secure handle's `SetPoint` too, and a second `SetAllPoints` replaces the
  first. `ClearPoint(point)` removes one. A frame re-anchored without `ClearAllPoints` now counts
  each point once in `#f._points` and `GetNumPoints()`, and a replaced anchor moves to the end of
  the list, so `GetPoint(i)` / `f._points[i]` may read another anchor than before. GlassRaidFrames'
  `-- WowTestKit #92:` `SetPoint` and its `ClearPoint` go.
- **`GetVertexColor()` and `GetNumMaskTextures()`** (#97) read back what `SetVertexColor` and
  `AddMaskTexture` / `RemoveMaskTexture` set: white and 0 until set, and an alpha left out reads 1
  (both defaults unmeasured). GlassNameplates' `-- WowTestKit #97:` pair goes.
- **`SetClampedToScreen` keeps the clamp** (#104) in `_clamped`, which `IsClampedToScreen()`
  reads (false until set; only `true` clamps, as with `SetMovable`). A protected frame in combat
  still refuses it, and keeps its clamp. Gnomesweeper's `-- WowTestKit #104:` pair goes.
- **`GetUnboundedStringWidth()` and `GetUnboundedStringWidthForText(text)`** (#107) follow
  `GetStringWidth`'s approximation: 6 units a character of the widest line, the width set ignored;
  the second measures its argument, not the string's text. Stakeout's `-- WowTestKit #107:`
  `GetUnboundedStringWidth` goes; it counted every character, so a multi-line text now reads its
  widest line.
- **`SetIgnoreParentScale(ignore)` keeps it** (#126) in `_ignoreParentScale`, which
  `IsIgnoringParentScale()` reads (false until set; only `true` ignores, as with `SetMovable`), and
  **`GetEffectiveScale` stops at the first widget up the chain that ignores its parent's scale**,
  its own scale included. Read in Blizzard's `HouseFinderFrameMixin:SelectPlot`, not measured. A
  test that turned it on and expected the whole chain's product sets `_escale`. In combat a
  protected frame refuses `SetIgnoreParentScale` (`WoW.PROTECTED`; flagged `IsProtectedFunction`
  in the build's API documentation, not measured), so it keeps its flag. LibShowcase's
  `-- WowTestKit #126:` block goes; its `SetIgnoreParentScale` took any true value, the core's
  only `true`.
- **Word wrap and the line limit** (#133). `SetWordWrap(wrap)` keeps `_wordWrap`, which
  **`CanWordWrap()`** reads (true until set; only `true` wraps). The client has no `GetWordWrap`.
  `SetMaxLines(n)` keeps `_maxLines`, which `GetMaxLines()` reads: 0 (no limit) until set on a
  FontString, and 120 until set on a ScrollingMessageFrame, which has the same pair for its
  history. The FontString defaults are read in Blizzard's `UI.xsd` (`wordwrap="true"`,
  `maxLines="0"`), the ScrollingMessageFrame's in its intrinsic (`OnPreLoad` makes a 120-line
  buffer), none measured. **`GetStringHeight` follows them**: with `SetWordWrap(false)` each
  `"\n"` line counts once, unwrapped, and with `SetMaxLines(n)`, `n > 0`, the count stops at `n`.
  Silently, a font string set not to wrap (LibGlass's `Font()` does) and measured at a set width
  now reads fewer lines. The run against the kit, logging every height that changed, found none in
  any consumer's suite. Move a stub's setter, getter and field reads together, never the getter
  alone: the core's `CanWordWrap` reads only `_wordWrap`.
  - **AltStable**: `tests/wow_stubs.lua:538-539` keep `_wrap` (`SetWordWrap` stores `not not v`
    and returns the font string; `GetWordWrap` reads it). Drop both, or keep both: dropping only
    `GetWordWrap` leaves `SetWordWrap` writing `_wrap` while `CanWordWrap` reads `_wordWrap`, so
    it reports true after `SetWordWrap(false)`. Dropping both moves together: the `GetWordWrap()`
    reads (`test_roster.lua:2495-2507`, `:2562`; `test_search.lua:186-187`;
    `test_sheetui.lua:6579`) become `CanWordWrap()`, and `test_sheetui.lua:3387`'s `st._wrap`
    becomes `st._wordWrap`. The core's `SetWordWrap` returns nothing and keeps `wrap == true`, so a
    truthy non-boolean no longer wraps; `SetWordWrap(nil)` still turns it off.
  - **PortalRoulette**: its `-- WowTestKit #133:` block goes as a whole (it keeps `_wordWrap` and
    `_maxLines` already), and its `GetWordWrap` checks become `CanWordWrap`.
  - **GlassChat**: its own `SetMaxLines` / `GetMaxLines` (default 128) still win, as before.
  - **GlassRaidFrames**: its `SetWordWrap` keeps the value as given, the core's `wrap == true`;
    `test_layout` reads `_wordWrap == false` after `SetWordWrap(false)`, the same either way.

### Smaller ones (WowTestKit #7, #38, #41, #62, #84, #87, #90, #91)

- **The widget metatable's `__index` is a method table per type** (#7): GlassMiniMapBar's
  `-- WowTestKit #7:` block goes.
- **Every widget starts with empty `_children` and `_regions`** (#38): Glass UI's `CreateFrame`
  wrapper goes. A test checking `f._children == nil` for "no children" checks `#f._children == 0`.
- **`SetID` keeps a frame's ID and `GetID` returns it, 0 until set** (#41), on handles too: Glass
  UI's `-- WowTestKit #41:` `SetID` / `GetID` go. A test that read `nil` from `GetID` reads 0.
- **The core defines `GetLocale`** (#62): `WoW.locale`, `"enUS"` until a test sets it, cleared by
  `WoW.reset()`. AltStable's, LibGroupBuffs' and Gnomesweeper's own `GetLocale` stubs can go (one
  kept after the kit's still wins). `Kit.checkCore()` checks it too, so a file that calls it
  gains two checks.
- **A click on a CheckButton toggles its checked state before PreClick and OnClick** (#87), as
  Blizzard's check box handlers expect: `WoW.click(b)` / `b:Click()` on an enabled CheckButton,
  each call once. GlassGear's `-- WowTestKit #87:` override of `Methods.Click` goes. A test that
  clicked a check box and asserted the old state, or clicked both edges (`down` true, then
  false) of one click, now sees it toggled (twice for the two edges).
- **`xpcall(f, handler, ...)` passes `...` to `f`** (#91), as the client's does, and still counts a
  swallowed secret touch. Gnomesweeper's and AltStable's `xpcall` overrides go (Gnomesweeper's is
  `-- WowTestKit #91:`).
- **`Kit.checkToc` takes `{ version = "dev" }`** (#84) for an addon that's never packaged: it
  checks that whole `## Version:` line instead of the packager's token (the default, unchanged).
  ForeverProbe's `-- WowTestKit #84:` checks go.
- **A model scene actor is a `ModelSceneActor` widget** (#90): each build's widget methods have
  that type (the dump's `FrameAPIModelSceneFrameActor` and `...ActorBase` functions), and the
  core's `ModelScene:CreateActor()` makes one, kept in `scene._actors`. `Kit.checkMethods` checks
  an actor's calls like any widget's: Gnomesweeper's `-- WowTestKit #90:` `allow` entries go, and
  its and AltStable's own `CreateActor` can go (one kept still wins). An actor method the build
  lacks now reads `nil`, as on any widget (#22): a mixin's (`ModelSceneActorMixin`'s
  `SetOnModelLoadedCallback`...) needs `Kit.allowMethods`.

### A state-only reset, a hook on every call, a frame's masks, intrinsics (WowTestKit #80, #81, #82, #85)

- **A state-only reset** (#80): `WoW.reset({ keepFrames = true })` keeps the frames made so far
  (with their state drivers, #77), `WoW.widgets` and `WoW.methodsCalled`. LibGroupBuffs' `-- WowTestKit #80:` `WoW.reset` (it
  emptied `WoW.frames` before the kit's reset, then put the three back) goes: call the kit's with
  `{ keepFrames = true }`. `WoW.reset()` with no opts is unchanged.
- **A hook on every widget call** (#81): each function in `WoW.onMethodCall` runs as
  `fn(widget, methodName, ...)`, before the combat refusal. LibGroupBuffs' `-- WowTestKit #81:`
  workaround (a metatable on `WoW.PROTECTED` answering truthy for every state write, and a wrapped
  `WoW.refused` that recorded the touch, then refused only what `rawget(WoW.PROTECTED, method)`
  names) goes: `WoW.PROTECTED` and `WoW.refused` stay the kit's, and `WoW.combatTouches` is filled
  by a hook that returns unless `WoW.combat` and `WoW.isProtected(widget)`, skips `SetScript` /
  `HookScript`, and records `name:Method` for a state write (`Show`, `Hide`, `EnableMouse`,
  `Raise`, `Lower`, `Set*`, `Start*`, `Stop*`, `Clear*`). The stub clears `WoW.combatTouches` in a
  `WoW.onReset` function; the hook itself survives `WoW.reset`.
- **A frame's masks are in `f._maskTextures`** (#82), in creation order, and move with `SetParent`.
  `GetRegions()` still doesn't return them: whether the client's does is unmeasured, and
  Blizzard's source doesn't settle it. A test that walks a frame's masks walks `f._maskTextures`.
  LibGroupBuffs' `-- WowTestKit #82:` `CreateMaskTexture` (which added each mask to the regions,
  as its pre-kit stub did) goes; kept, its tests also rely on `GetRegions()` listing masks, which
  nobody has measured.
- **An XML intrinsic is a widget of its base type** (#85): `CreateFrame("EventFrame")` makes a
  `Frame`, `CreateFrame("DropdownButton")` a `Button` (`WoW.INTRINSIC`, every intrinsic in
  Blizzard's source but `ScrollingMessageFrame`, which the build lists as a type). Before, the
  widget's type was the intrinsic's name: every name read as a method on it, and
  `Kit.checkMethods` failed each call ("widget type exists on Forever …: EventFrame:SetPoint").
  Now `w._type` and `GetObjectType()` are the base type (the client's `GetObjectType` for an
  intrinsic is unmeasured), `w._intrinsic` keeps the name, and the calls are recorded on the base
  type. **A method the base type lacks now reads `nil`**: the intrinsic's mixin methods
  (`DropdownButtonMixin:SetupMenu`) are allowed on the base type,
  `Kit.allowMethods({ ["Button:SetupMenu"] = "…" })`, and a pair allowed under the intrinsic's
  name (`DropdownButton:SetupMenu`) moves there. GuildSpy's `-- WowTestKit #85:` `CreateFrame`
  wrapper goes. A stub's `if w._type == "DropdownButton"` reads `w._intrinsic`.
