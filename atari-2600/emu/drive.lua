-- drive.lua -- type a name, sit down, and play a hand.
--
-- Waits on the CLIENT'S OWN state -- the console's bank (k36.lua's write tap,
-- not $1F0E, which names the kernel's bank mid-picture) and CDENT at $BB --
-- and never on frame numbers. A network round trip takes as long as the
-- server takes, and a harness that counts frames instead passes on a fast day
-- and fails on a slow one.
--
-- Inputs are EDGE-DETECTED by the client (INSCAN returns only what is newly
-- pressed), so every press must be released again with frames in between.

local K36    = dofile((os.getenv("CDEMU") or ".") .. "/k36.lua")
local CDENT  = 0xBB
local CDCNT  = 0xAB
local CDNPLR = 0xAC
local CDROUND = 0xAD
local CDSEL  = 0xAA

local B_LOB, B_GAM, B_NET, B_MNU, B_NAM = 0, 1, 2, 3, 4

local sp, n, phase, hold, step, waited = nil, 0, "boot", 0, 1, 0
local seq = {}
local fails = 0

local function press(name)
    local tag = name:match("^P1") and ":joyport1:joy:JOY" or ":SWB"
    manager.machine.ioport.ports[tag].fields[name]:set_value(1)
    hold = 6                                    -- frames held
    _G._held = { tag = tag, name = name }
end

local function release()
    if _G._held then
        manager.machine.ioport.ports[_G._held.tag]
            .fields[_G._held.name]:set_value(0)
        _G._held = nil
    end
end

local function say(f, ...) print("DRIVE: " .. string.format(f, ...)) end

local function done(ok)
    release()
    manager.machine.video:snapshot()
    say(ok and "PASS" or "FAIL")
    phase = "exit"
    n = 0
end

_G._drive = emu.add_machine_frame_notifier(function()
    n = n + 1
    if phase == "exit" then
        -- the exit must not share a frame with the snapshot or the file
        -- never flushes
        if n > 20 then manager.machine:exit() end
        return
    end
    if n == 2 then K36.bank() end               -- the tap, from the start
    if n < 120 then return end                  -- let it boot
    sp = sp or manager.machine.devices[":maincpu"].spaces["program"]

    if hold > 0 then
        hold = hold - 1
        if hold == 0 then release() end
        return
    end
    if _G._gap and _G._gap > 0 then
        _G._gap = _G._gap - 1
        return
    end

    local bank = K36.bank()

    if phase == "boot" then
        if bank == B_NAM then
            say("the keyboard is up; typing")
            -- The cursor is the character: row 1 is '@' onward, so DOWN and
            -- RIGHT is 'A'. Type "ABC", then SELECT opens the menu on
            -- ACCEPT and FIRE takes it.
            seq = { "P1 Down", "P1 Right", "P1 Button 1",
                    "P1 Right", "P1 Button 1",
                    "P1 Right", "P1 Button 1",
                    "Select Game", "P1 Button 1" }
            step = 1
            phase = "typing"
        elseif bank == B_LOB then
            phase = "lobby"                      -- the appkey already had one
        end
        return
    end

    if phase == "typing" then
        if step > #seq then
            say("name entered; waiting for the lobby")
            phase = "tolobby"
            return
        end
        press(seq[step])
        say("press %-14s col=%d row=%d len=%d |%s|",
            seq[step], sp:readv_u8(0x9E), sp:readv_u8(0x9F),
            sp:readv_u8(0xA0), K36.text(1))
        _G._gap = 4
        step = step + 1
        return
    end

    if phase == "tolobby" then
        waited = waited + 1
        if waited % 180 == 0 then
            say("waiting: bank=%d ent=%02X len=%d ack=%02X",
                bank, sp:readv_u8(CDENT), sp:readv_u8(0xA2),
                sp:readv_u8(0x1F00))
        end
        if bank == B_LOB then phase = "lobby" end
        if waited > 3600 then say("never reached the lobby"); done(false) end
        return
    end

    if phase == "lobby" then
        local cnt = sp:readv_u8(CDCNT)
        say("at the lobby, %d tables", cnt)
        K36.dump(say)
        manager.machine.video:snapshot()
        if cnt == 0 then
            say("the lobby is empty -- nothing to sit at")
            done(false)
            return
        end
        press("P1 Button 1")                     -- sit at the first one
        _G._gap = 4
        waited = 0
        phase = "sitting"
        return
    end

    if phase == "sitting" then
        waited = waited + 1
        if waited % 180 == 0 then
            say("sitting: bank=%d ent=%02X err=%02X nplr=%d", bank,
                sp:readv_u8(CDENT), sp:readv_u8(0x9A), sp:readv_u8(CDNPLR))
        end
        if bank == B_GAM and sp:readv_u8(CDNPLR) > 0 then
            say("seated: %d players, round %d",
                sp:readv_u8(CDNPLR), sp:readv_u8(CDROUND))
            waited = 0
            phase = "playing"
        elseif waited > 3600 then
            say("never got a table state")
            done(false)
        end
        return
    end

    if phase == "playing" then
        waited = waited + 1
        -- Catch the frame the client leaves the table bank, and dump
        -- everything: which bank, the PC, and all 64 bytes of zero page.
        if sp:readv_u8(CDENT) > 8 and not _G._caught then
            _G._caught = true
            local cpu = manager.machine.devices[":maincpu"]
            local pc = "?"
            if cpu.state and cpu.state["PC"] then
                pc = string.format("%04X", cpu.state["PC"].value)
            end
            say("CDENT CHANGED at f%d: bank=%d pc=%s ent=%02X", n, bank, pc,
                sp:readv_u8(CDENT))
            local z = ""
            for a = 0x80, 0xBF do
                z = z .. string.format("%02X", sp:readv_u8(a))
                if a % 8 == 7 then z = z .. " " end
            end
            say("zp80 %s", z)
            local m = ""
            for a = 0xB0, 0xBF do
                m = m .. string.format("%02X ", sp:readv_u8(a))
            end
            say("zpB0 %s  (CDMOVE=B8 CDENT=BB)", m)
            manager.machine.video:snapshot()
        end
        if waited % 300 == 0 then
            say("f%d bank=%d ent=%02X err=%02X players=%d round=%d sel=%d " ..
                "nmv=%d act=%02X clk=%d lrpg=%d", n, bank,
                sp:readv_u8(CDENT), sp:readv_u8(0x9A), sp:readv_u8(CDNPLR),
                sp:readv_u8(CDROUND), sp:readv_u8(CDSEL), sp:readv_u8(0xAF),
                sp:readv_u8(0xAE), sp:readv_u8(0xB1), sp:readv_u8(0xB4))
            manager.machine.video:snapshot()
        end
        -- The hand, as the reply has it and as the row shows it. Reading
        -- the cartridge's own rows is how a display bug is found; squinting
        -- at a screenshot is how the family's survived.
        if waited == 310 then
            local h = ""
            for i = 0, 10 do
                local c = sp:readv_u8(0x1B00 + 154 + 22 + i)
                h = h .. (c == 0 and "." or string.char(c))
            end
            say("hand0 '%s'", h)
            K36.dump(say)
        end
        -- Snapshot the interesting moments the moment they happen: a
        -- five-sample-a-minute sweep walks straight past a banner that holds
        -- a page for a second and a half.
        if sp:readv_u8(0xB4) ~= 0 and not _G._shotlr then
            _G._shotlr = true
            say("the end-of-hand banner is up")
            K36.dump(say)
            manager.machine.video:snapshot()
        end
        if sp:readv_u8(0xAF) > 0 and sp:readv_u8(0xAE) == 0
           and sp:readv_u8(0xB1) > 0 and not _G._shotmv then
            _G._shotmv = true
            say("our turn: %d moves, clock %d",
                sp:readv_u8(0xAF), sp:readv_u8(0xB1))
            K36.dump(say)
            manager.machine.video:snapshot()
        end
        if waited > tonumber(os.getenv("PLAY_FRAMES") or "1500") then
            done(sp:readv_u8(CDNPLR) > 0)
        end
        return
    end
end)
