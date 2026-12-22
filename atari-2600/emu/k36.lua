-- k36.lua -- the screen on the 36-column kernel, for the harnesses.
--
--   local K36 = dofile((os.getenv("CDEMU") or ".") .. "/k36.lua")
--
-- The kernel's glyphs are code operands, so there are no planes to decode. The
-- MAME device mirrors the cartridge's model into its k36text share: rows * cols
-- characters, a text colour a row, the selection bar's row, then a background
-- a row and the bar's.
--
-- THE LIVE BANK IS NOT $1F0E. While the kernel draws, FN_B_BANK names the
-- kernel's bank ($10-$1D), and a frame notifier samples mid-picture. K36.bank()
-- is the console's own bank, from a write tap on the bank select itself.

-- One copy for every harness in the run: resetleave loads drive, and a second
-- copy's tap would replace the first's and leave it reading a stale bank.
if _G._K36 then return _G._K36 end
local K36 = { COLS = 36, ROWS = 14 }
_G._K36 = K36
local share, bank

local function get()
    if not share then
        for tag, found in pairs(manager.machine.memory.shares) do
            if tag:find("k36text") then share = found end
        end
    end
    return share
end

local function byte(off) return get():read_u8(off) end

-- Row `row` as the cartridge holds it, suits as their CP437 codes (3-6).
function K36.row(row)
    local chars = {}
    if not get() then return string.rep("?", K36.COLS) end
    for col = 0, K36.COLS - 1 do
        chars[#chars + 1] = string.char(byte(row * K36.COLS + col))
    end
    return table.concat(chars)
end

-- This client's card glyphs (src/cards.inc), code $80 up, one character each:
-- the back, the faces A-K, the pips, then the hole card's brackets. A card
-- reads as two: "Ah", "#".
K36.CARDS = "#A23456789TJQKhdcs[]"

-- The same, printable: suits as h d c s, cards as above, trailing blanks
-- dropped.
function K36.text(row)
    local suit = { ["\3"] = "h", ["\4"] = "d", ["\5"] = "c", ["\6"] = "s" }
    return (K36.row(row):gsub("[\3-\6]", suit):gsub("[\128-\255]", function(chr)
        local idx = chr:byte() - 0x7F
        return idx <= #K36.CARDS and K36.CARDS:sub(idx, idx) or "?"
    end):gsub("%s+$", ""))
end

function K36.colour(row) return byte(K36.ROWS * K36.COLS + row) end
function K36.bar() return byte(K36.ROWS * K36.COLS + K36.ROWS) end
function K36.back(row) return byte(K36.ROWS * K36.COLS + K36.ROWS + 1 + row) end
function K36.barcol() return byte(K36.ROWS * K36.COLS + 2 * K36.ROWS + 1) end

-- Characters that are not blank, over the whole screen.
function K36.inked()
    local count = 0
    for row = 0, K36.ROWS - 1 do
        local text, inked = K36.row(row):gsub("[^ ]", "")
        count = count + inked
    end
    return count
end

function K36.dump(say)
    for row = 0, K36.ROWS - 1 do
        say(string.format("%2d %02X/%02X |%s", row, K36.back(row),
                          K36.colour(row), K36.text(row)))
    end
    say(string.format("   bar row %d in %02X", K36.bar(), K36.barcol()))
end

-- The console's bank: selects of $0F and up are the kernel's.
function K36.bank()
    if not bank then
        local space = manager.machine.devices[":maincpu"].spaces["program"]
        bank = space:readv_u8(0x1F0E)
        if bank >= 0x0F then bank = 0 end
        _G._k36bank = space:install_write_tap(0x1D80, 0x1D9F, "k36bank",
            function(off) if off - 0x1D80 < 0x0F then bank = off - 0x1D80 end end)
    end
    return bank
end

return K36
