-- Copyright (c) 2025 Jeremy W Kuhne
-- SPDX-License-Identifier: MIT
-- See LICENSE file in the project root for full license information
--
-- MAME autoboot script for the Coleco Adam's oracle tests. It needs MAME's debugger (-debug, with -debugger none)
-- and traces every instruction one of the Adam's 6801s runs, with its cycle count and registers before it, until the
-- emulated second given.
--
-- RETRO_CPU: the processor's tag, such as :net1:kb:u2 (the keyboard) or :u6 (the ADAMnet master).
-- RETRO_END: the emulated second to stop at.
-- RETRO_OUT: the trace file; each line is "cycles a b x s cc|PC: disassembly", every field hexadecimal except the
--   cycles, which are decimal and count the processor's E cycles from its first instruction.

local output = (os.getenv("RETRO_OUT") or "trace.log"):gsub("\\", "/")
local finish = emu.attotime.from_double(tonumber(os.getenv("RETRO_END") or "1"))
local cpu = os.getenv("RETRO_CPU") or ":net1:kb:u2"
local debugger = manager.machine.debugger
debugger:command('trace ' .. output .. ',' .. cpu ..
  ',noloop,{tracelog "%d %02x %02x %04x %04x %02x|",totalcycles,a,b,x,s,cc}')

-- tracelog writes to the visible processor's trace (found running MAME 0.289: without this line it writes nothing).
debugger.visible_cpu = manager.machine.devices[cpu]
debugger.execution_state = "run"

subscription = emu.add_machine_frame_notifier(function()
  if manager.machine.time >= finish then
    debugger:command("trace off," .. cpu)
    manager.machine:exit()
  end
end)
