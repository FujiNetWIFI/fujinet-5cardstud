-- shots.lua -- runs the card's c1ptext.lua (the scenario steps) and, as well, takes
-- a MAME snapshot every C1P_SNAP_EVERY emulated seconds (default 2) into the
-- snapshot directory, naming each in the log with its time, so a screen in a
-- `dump` can be matched to its picture. C1P_TEXT_LUA is c1ptext.lua's path.
dofile(os.getenv("C1P_TEXT_LUA"))

local machine = manager.machine
local every = tonumber(os.getenv("C1P_SNAP_EVERY") or "2")
local next_at = every
local count = 0
-- (the notifier is kept in a global: MAME drops one nobody holds)

SHOTS_FRAME = emu.add_machine_frame_notifier(function()
    local now = machine.time:as_double()
    if now >= next_at then
        next_at = now + every
        count = count + 1
        machine.video:snapshot()
        print(string.format("SNAP %d at %.2f s", count, now))
    end
end)
