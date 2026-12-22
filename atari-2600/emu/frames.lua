-- frames.lua -- every picture starts on line 40 of a 262-line frame, on every
-- screen and through every network call, and VSYNC keeps its rhythm.
--
-- The failure this exists for is silent: work that outlasts the vertical
-- blank delays the picture, or stops VSYNC, and the TV shows a jump or a
-- roll. MAME's own screen does not. So the program's VSYNC and VBLANK writes
-- are timed. Work may leave a frame blank, but a blank frame must still be
-- within BLANKSLACK lines of 262, and a frame with a picture is exactly 262.
--
-- MAME's cart answers inside the store that launches a transaction, so a wait
-- would never wait and the poll's gaps would run together. A real cart, or the
-- desktop, takes a round trip: ACKSEQ is held back for LAG seconds after each
-- launch.
--
-- The whole client in one run: the name from the appkey, the table list, the
-- keyboard (SELECT from the list, a character, then CANCEL), a seat, a few
-- polls, the move cursor, the menu, and LEAVE.
--
--   make frames        (needs a server and a fujinet-pc; see the README)
--
-- BLANKBANK=<n> also prints what happened in every blank frame in bank n:
-- a blank frame is legal, but one at the table is a blink.

local LINES, PICTURE, BLANKSLACK = 262, 40, 6
local LINE = 76 / 1193182               -- seconds per scanline, NTSC
local LAG = tonumber(os.getenv("LAG") or "0.02")   -- seconds per round trip
local FNRSEL, FR_SEQ, FNCMT, FNACKS = 0x1D00, 0x10, 0x1DFF, 0x1F00
local K36 = dofile((os.getenv("CDEMU") or ".") .. "/k36.lua")
local CDENT, CDCNT, CDNPLR = 0xBB, 0xAB, 0xAC
local B_LOB, B_GAM, B_NET, B_MNU, B_NAM, B_CMP = 0, 1, 2, 3, 4, 5

local space = manager.machine.devices[":maincpu"].spaces["program"]
local cpu = manager.machine.devices[":maincpu"]
local function now() return manager.machine.time:as_double() end
local function ram(addr) return space:readv_u8(addr) end
local last, pic = nil, false
local count, nblank, bad = 0, 0, 0
local hist, ctx = {}, {}

-- the last few frames, dumped with the first bad one: what led up to it
local ring = {}
local function note(msg)
    ring[#ring + 1] = msg
    if #ring > 14 then table.remove(ring, 1) end
end
-- what happened inside the current frame, for the first few bad ones
local events = {}
local function evnote(msg)
    if last then
        events[#events + 1] = string.format("+%6.1f %s", (now() - last) / LINE, msg)
        if #events > 40 then table.remove(events, 1) end
    end
end
_G._framesrt = space:install_write_tap(0x296, 0x297, "timer", function(off, data)
    local stack = ""
    if off == 0x297 then            -- the return addresses on the stack
        local sptr = cpu.state["SP"].value & 0xFF
        for depth = 1, 9, 2 do
            local cell = (sptr + depth) & 0xFF
            local low, high = space:read_u8(0x100 + cell), space:read_u8(0x100 + ((cell + 1) & 0xFF))
            stack = stack .. string.format(" %02X%02X", high, low)
        end
    end
    evnote(string.format("%s <- %d%s", off == 0x296 and "TIM64T" or "T1024T", data, stack))
end)
local function judge(what)
    bad = bad + 1
    if bad <= 8 then
        for index, line in ipairs(ring) do print("   before: " .. line) end
    end
    if bad <= 8 then
        for index, line in ipairs(events) do print("   event " .. line) end
    end
    if bad <= 12 then
        print(string.format("BAD FRAME %d: %s in bank %d, entry %02X",
                            count, what, K36.bank(), ram(CDENT)))
    end
end

_G._frames = space:install_write_tap(0x00, 0x00, "vsync", function(offset, data)
    if (data & 0x02) == 0 then return end           -- VSYNC going on only
    local stamp = now()
    if last then
        local lines = math.floor((stamp - last) / LINE + 0.5)
        count = count + 1
        if pic then
            if lines ~= LINES then
                judge(string.format("%d lines with a picture", lines))
            end
        else
            nblank = nblank + 1
            local key = string.format("blank bank %d entry %02X, %d lines",
                                      K36.bank(), ram(CDENT), lines)
            ctx[key] = (ctx[key] or 0) + 1
            if math.abs(lines - LINES) > BLANKSLACK then
                judge(string.format("%d lines, blank", lines))
            elseif os.getenv("BLANKBANK") and K36.bank() == tonumber(os.getenv("BLANKBANK")) then
                for index, line in ipairs(events) do print("   blank event " .. line) end
                print(string.format("BLANK FRAME %d in bank %d, entry %02X", count, K36.bank(), ram(CDENT)))
            end
        end
        if lines ~= LINES then hist[lines] = (hist[lines] or 0) + 1 end
        note(string.format("f%d %d lines %s, bank %d entry %02X step %02X", count, lines,
                           pic and "picture" or "blank", K36.bank(), ram(CDENT), ram(0xAB)))
    end
    last, pic = stamp, false
    events = {}
end)

_G._framesvb = space:install_write_tap(0x01, 0x01, "vblank", function(offset, data)
    if (data & 0x02) ~= 0 or not last then return end
    pic = true
    evnote("VBLANK off")
    local line = math.floor((now() - last) / LINE + 0.5)
    if line ~= PICTURE then
        judge(string.format("a picture starting on line %d", line))
    end
end)

-- The launch is FR_SEQ armed, then the commit carrying the sequence. Until
-- LAG has passed, FNACKS reads as the sequence before it.
local armed, held, until_t = false, nil, 0
_G._framesarm = space:install_write_tap(FNRSEL, FNCMT, "launch", function(off, data)
    if off == FNCMT then
        if armed then held, until_t = (data - 1) & 0xFF, now() + LAG end
        armed = false
    else
        armed = off == FNRSEL + FR_SEQ
    end
end)
_G._framesack = space:install_read_tap(FNACKS, FNACKS, "ackseq", function(offset, data)
    if held and now() < until_t then return held end
    held = nil
end)

-- ---- the straight-line script, a step a frame ---------------------------
local fails = 0
local function frames(total) for frame = 1, total do coroutine.yield() end end
local function wait(done, limit, what)
    for frame = 1, limit do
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
local function hold(name, down)
    local pair = KEYS[name]
    manager.machine.ioport.ports[pair[1]].fields[pair[2]]:set_value(down and 1 or 0)
end
local function press(name, times)
    for each = 1, times or 1 do
        hold(name, true) frames(4) hold(name, false) frames(6)
    end
end
local function say(format, ...) print("FRAMES: " .. string.format(format, ...)) end

local function body()
    K36.bank()                                      -- the bank tap
    -- the name (an appkey call), then /tables
    wait(function() return K36.bank() == B_LOB and ram(CDCNT) > 0 end, 3600, "the lobby list")
    say("the lobby, %d tables", ram(CDCNT))
    frames(40)
    press("down") press("up")                       -- the list cursor
    frames(20)
    press("sel")                                    -- the keyboard
    wait(function() return K36.bank() == B_NAM end, 300, "the keyboard")
    frames(60)
    press("down") press("right") press("fire")      -- an 'A'
    press("sel")                                    -- ACCEPT / CANCEL / CLEAR
    frames(20)
    press("down") press("fire")                     -- CANCEL
    wait(function() return K36.bank() == B_LOB end, 300, "the list again")
    frames(60)
    press("fire")                                   -- sit down
    wait(function() return K36.bank() == B_GAM and ram(CDNPLR) > 0 end, 3600, "a seat")
    say("seated, %d players", ram(CDNPLR))
    frames(tonumber(os.getenv("PLAY") or "700"))    -- a handful of polls
    press("down") press("up")                       -- the move cursor, if it is ours
    frames(120)
    press("rst")                                    -- the menu
    wait(function() return K36.bank() == B_MNU end, 300, "the menu")
    frames(30)
    press("down") press("up")
    press("fire")                                   -- RESUME
    wait(function() return K36.bank() == B_GAM end, 300, "the table again")
    frames(200)
    press("rst")
    wait(function() return K36.bank() == B_MNU end, 300, "the menu again")
    frames(20)
    press("down", 2)
    press("fire")                                   -- LEAVE: /leave, then /tables
    wait(function() return K36.bank() == B_LOB and ram(CDCNT) > 0 end, 3600, "the lobby after LEAVE")
    frames(60)
    local keys = {}
    for lines in pairs(hist) do keys[#keys + 1] = lines end
    table.sort(keys)
    for each, lines in ipairs(keys) do say("%d frames of %d lines", hist[lines], lines) end
    local cks = {}
    for context in pairs(ctx) do cks[#cks + 1] = context end
    table.sort(cks)
    for each, context in ipairs(cks) do say("%3d x %s", ctx[context], context) end
    say("%d frames, %d blank, %d bad", count, nblank, bad)
    if not (count > 300 and bad == 0) then
        print(string.format("FAIL: %d frames, %d with a late picture, a short frame or a "
                            .. "blank one more than %d lines from 262", count, bad, BLANKSLACK))
        fails = fails + 1
    end
end

local script = coroutine.create(body)
_G._framesh = emu.add_machine_frame_notifier(function()
    if coroutine.status(script) == "dead" then return end
    local good, err = coroutine.resume(script)
    if not good then print("ERROR: " .. tostring(err)) fails = fails + 1 end
    if coroutine.status(script) == "dead" then
        print(fails == 0 and "RESULT: PASS" or string.format("RESULT: FAIL (%d)", fails))
        manager.machine:exit()
    end
end)
