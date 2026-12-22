-- peek.lua -- boot, and dump the screen every PEEK frames (default 300).
local K36 = dofile((os.getenv("CDEMU") or ".") .. "/k36.lua")
local every = tonumber(os.getenv("PEEK") or "300")
local frame = 0
_G._peek = emu.add_machine_frame_notifier(function()
    frame = frame + 1
    if frame == 2 then K36.bank() end
    if frame % every == 0 then
        print(string.format("PEEK f%d bank %d", frame, K36.bank()))
        K36.dump(print)
        manager.machine.video:snapshot()
    end
end)
