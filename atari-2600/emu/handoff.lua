-- handoff.lua -- the lobby's join reaches the game.
--
-- The lobby writes the joined table's server url, "<server>?table=<id>", to
-- the game's appkey before it boots the game. The client must find it, sit
-- down at that table WITHOUT showing its own list, talk to THAT server (the
-- build is baked with a different one), and forget it on LEAVE.
--
-- Run it against a key file the rig has staged (see README).
local K36 = dofile((os.getenv("CDEMU") or ".") .. "/k36.lua")

local CDENT, CDCNT, CDNPLR = 0xBB, 0xAB, 0xAC
local B_LOB, B_GAM, B_MNU = 0, 1, 3

local space = manager.machine.devices[":maincpu"].spaces["program"]
local function ram(addr) return space:readv_u8(addr) end

local fails = 0
local function check(good, what)
    print((good and "PASS: " or "FAIL: ") .. what)
    if not good then fails = fails + 1 end
end
local function frames(total) for frame = 1, total do coroutine.yield() end end
local function wait(done, limit, what)
    for frame = 1, limit do
        if done() then return true end
        coroutine.yield()
    end
    check(false, "timed out waiting for " .. what)
    return false
end
local KEYS = {
    down = {":joyport1:joy:JOY", "P1 Down"}, fire = {":joyport1:joy:JOY", "P1 Button 1"},
    rst = {":SWB", "Reset Game"},
}
local function press(name, times)
    local pair = KEYS[name]
    local field = manager.machine.ioport.ports[pair[1]].fields[pair[2]]
    for each = 1, times or 1 do
        field:set_value(1) frames(4) field:set_value(0) frames(6)
    end
end

local sawlist = false
_G._handofflist = space:install_write_tap(0xAB, 0xAB, "cdcnt", function(offset, data)
    if data > 0 and K36.bank() == B_LOB then sawlist = true end
end)

local function body()
    local seated = wait(function() return K36.bank() == B_GAM and ram(CDNPLR) > 0 end,
                        3600, "the table the lobby chose")
    check(seated, "seated without the client's own list")
    check(not sawlist, "the client's table list was never shown")
    frames(200)                                     -- a few polls, on the lobby's server
    check(ram(CDNPLR) > 0, "players on the lobby's server")
    -- a poll is another bank, and only the table takes input: press until it opens
    for attempt = 1, 40 do
        wait(function() return K36.bank() == B_GAM end, 600, "the table")
        press("rst")
        if K36.bank() == B_MNU then break end
        frames(5)
        if K36.bank() == B_MNU then break end
    end
    check(K36.bank() == B_MNU, "the menu")
    frames(20)
    press("down", 2)
    press("fire")                                   -- LEAVE: the key, /leave, /tables
    wait(function() return K36.bank() == B_LOB and ram(CDCNT) > 0 end, 3600, "the list after LEAVE")
    check(true, "the list after LEAVE")
    frames(60)
end

local script = coroutine.create(body)
_G._handoffh = emu.add_machine_frame_notifier(function()
    if coroutine.status(script) == "dead" then return end
    local good, err = coroutine.resume(script)
    if not good then print("ERROR: " .. tostring(err)) fails = fails + 1 end
    if coroutine.status(script) == "dead" then
        print(fails == 0 and "RESULT: PASS" or string.format("RESULT: FAIL (%d)", fails))
        manager.machine:exit()
    end
end)
