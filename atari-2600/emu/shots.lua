-- shots.lua -- a snapshot of every screen, for the eye: the keyboard and its
-- menu, the table list, the table, your turn, the end-of-hand banner, the
-- in-game menu and its help. Each is announced as "SHOT <file> <name>" with
-- the cartridge's rows beside it.
--
-- Start it with no username appkey, or the keyboard is skipped. MAME's
-- snapshot is a frame behind, so each is taken a few frames after its rows.
--
--   make shots        (needs a server and a fujinet-pc; see the README)

local K36 = dofile((os.getenv("CDEMU") or ".") .. "/k36.lua")
local space = manager.machine.devices[":maincpu"].spaces["program"]
local function ram(addr) return space:readv_u8(addr) end
local CDENT, CDCNT, CDNPLR, CDACT, CDNMV, CDLRPG = 0xBB, 0xAB, 0xAC, 0xAE, 0xAF, 0xB4
local B_LOB, B_GAM, B_MNU, B_NAM = 0, 1, 3, 4
local shot, fails = 0, 0

local function frames(total) for each = 1, total do coroutine.yield() end end
local function wait(done, limit, what)
    for each = 1, limit do
        if done() then return true end
        coroutine.yield()
    end
    print("FAIL: timed out waiting for " .. what)
    fails = fails + 1
    return false
end
local KEYS = {
    up = {":joyport1:joy:JOY", "P1 Up"}, down = {":joyport1:joy:JOY", "P1 Down"},
    left = {":joyport1:joy:JOY", "P1 Left"}, right = {":joyport1:joy:JOY", "P1 Right"},
    fire = {":joyport1:joy:JOY", "P1 Button 1"},
    sel = {":SWB", "Select Game"}, rst = {":SWB", "Reset Game"},
}
local function press(name, times)
    local pair = KEYS[name]
    local field = manager.machine.ioport.ports[pair[1]].fields[pair[2]]
    for each = 1, times or 1 do
        field:set_value(1) frames(4) field:set_value(0) frames(6)
    end
end
local function snap(name)
    frames(4)
    manager.machine.video:snapshot()
    print(string.format("SHOT %04d %s", shot, name))
    K36.dump(function(line) print("  " .. line) end)
    shot = shot + 1
end

local function body()
    K36.bank()
    if wait(function() return K36.bank() == B_NAM and K36.text(0):find("YOUR NAME") end,
            1200, "the keyboard") then
        frames(30)
        press("down") press("right") press("fire")              -- A
        press("right") press("fire")                            -- B
        press("right") press("fire")                            -- C
        snap("keyboard")
        press("sel")
        snap("keyboard-menu")
        press("fire")                                           -- ACCEPT
    end
    wait(function() return K36.bank() == B_LOB and ram(CDCNT) > 0 end, 3600, "the list")
    frames(30)
    press("down")
    snap("list")
    press("up")
    press("fire")
    wait(function() return K36.bank() == B_GAM and ram(CDNPLR) > 0 end, 3600, "a seat")
    frames(120)
    snap("table")
    if wait(function() return ram(CDACT) == 0 and ram(CDNMV) > 0 and ram(CDLRPG) == 0
                              and K36.bar() < 14 end, 7200, "our turn") then
        frames(20)
        snap("turn")
    end
    if wait(function() return ram(CDLRPG) ~= 0 end, 10800, "a banner") then
        frames(60)
        snap("banner")
    end
    wait(function() return K36.bank() == B_GAM end, 600, "the table")
    press("rst")
    if wait(function() return K36.bank() == B_MNU end, 600, "the menu") then
        frames(20)
        snap("menu")
        press("down") press("fire")
        frames(40)
        snap("help")
        press("fire") frames(20) press("left")
    end
    print(fails == 0 and "RESULT: PASS" or string.format("RESULT: FAIL (%d)", fails))
end

local script = coroutine.create(body)
_G._shots = emu.add_machine_frame_notifier(function()
    if coroutine.status(script) == "dead" then return end
    local good, err = coroutine.resume(script)
    if not good then print("ERROR: " .. tostring(err)) end
    if coroutine.status(script) == "dead" then manager.machine:exit() end
end)
