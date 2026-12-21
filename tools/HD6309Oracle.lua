-- Runs a program on MAME's HD6309 and traces the registers before each instruction, for HD6309OracleTests. MAME runs
-- a CoCo with -debug -debugger none once BASIC is up, so its RAM and vectors are there.
-- RETRO_PROGRAM: the RAM from $0100 to the program's end; BASIC's IRQ, at $010C, starts it.
-- RETRO_STOP: the instruction that ends the run, in hex. RETRO_TRACE: the trace. RETRO_OUT: the RAM below $0E00 at
-- the end.
local cpu = manager.machine.devices[":maincpu"]
local space = cpu.spaces["program"]
local debugger = manager.machine.debugger

local file = assert(io.open(os.getenv("RETRO_PROGRAM"), "rb"))
local program = file:read("a")
file:close()
for index = 1, #program do
    local address = 0x00FF + index
    -- BASIC still runs, with its hooks here.
    if address < 0x0140 or address >= 0x0200 then space:write_u8(address, program:byte(index)) end
end

local registers = '%04X %d %04X %04X %04X %04X %04X %04X %04X %02X %02X %02X\\n",'
    .. 'pc,totalcycles,d,w,x,y,u,s,v,dp,cc,md'
debugger:command("trace " .. os.getenv("RETRO_TRACE") .. ',maincpu,noloop,{tracelog "@' .. registers .. "}")
cpu.debug:go()

-- The program ends in a branch to itself, which a frame's end can come in the middle of. PC is there already while the
-- instruction before it still writes, so a second frame decides.
local ended = false
local stop = tonumber(os.getenv("RETRO_STOP"), 16)
stopwatch = emu.add_machine_frame_notifier(function()
    local pc = cpu.state["PC"].value
    if pc < stop or pc > stop + 2 then return end
    if not ended then
        ended = true
        return
    end

    debugger:command("trace off")
    local out = assert(io.open(os.getenv("RETRO_OUT"), "wb"))
    for address = 0, 0x0DFF do out:write(string.char(space:read_u8(address))) end
    out:close()
    manager.machine:exit()
end)
