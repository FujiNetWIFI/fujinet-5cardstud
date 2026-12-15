-- shots.lua -- runs the card's zxtext.lua (the scenario steps) and, as well, takes a
-- MAME snapshot every ZX_SNAP_EVERY emulated seconds (default 2) into the snapshot
-- directory, naming each in the log with its time, so a screen in a `dump` can be
-- matched to its picture; only from ZX_SNAP_FROM to ZX_SNAP_UNTIL seconds, if given.
-- ZX_TEXT_LUA is zxtext.lua's path.
--
-- MAME runs an autoboot script again at every soft reset (the card resets the Spectrum
-- into the tape): the notifier already running goes on.
if SHOTS_FRAME == nil then
    dofile(os.getenv("ZX_TEXT_LUA"))

    local machine = manager.machine
    local every = tonumber(os.getenv("ZX_SNAP_EVERY") or "2")
    local from = tonumber(os.getenv("ZX_SNAP_FROM") or "0")
    local untilsecs = tonumber(os.getenv("ZX_SNAP_UNTIL") or "1e9")
    local next_at = math.max(every, from)
    local count = 0

    -- (the notifier is kept in a global: MAME drops one nobody holds)
    SHOTS_FRAME = emu.add_machine_frame_notifier(function()
        local now = machine.time:as_double()
        if now >= next_at and now <= untilsecs then
            next_at = now + every
            count = count + 1
            machine.video:snapshot()
            print(string.format("SNAP %d at %.2f s", count, now))
        end
    end)
end
