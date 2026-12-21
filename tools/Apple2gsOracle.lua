-- Copyright (c) 2025 Jeremy W Kuhne
-- SPDX-License-Identifier: MIT
-- See LICENSE file in the project root for full license information
--
-- MAME autoboot script for the Apple IIgs's oracle test (Apple2gsOracleTests). It needs MAME's debugger (-debug, with
-- -debugger none) and traces every instruction the 65C816 runs until the emulated second given.
--
-- RETRO_END: the emulated second to stop at.
-- RETRO_OUT: the trace file; each line is "cycles a x y s d p bank:PC: disassembly", every field hexadecimal except the
--   cycles, which are decimal and count MAME's processor cycles, slow and fast alike.

local output = (os.getenv("RETRO_OUT") or "trace.log"):gsub("\\", "/")
local finish = emu.attotime.from_double(tonumber(os.getenv("RETRO_END") or "1"))
local debugger = manager.machine.debugger
debugger:command('trace ' .. output .. ',:maincpu,noloop,{tracelog "%d %04x %04x %04x %04x %04x %02x ",totalcycles,a,x,y,s,d,p}')
debugger.execution_state = "run"

subscription = emu.add_machine_frame_notifier(function()
  if manager.machine.time >= finish then
    debugger:command("trace off,:maincpu")
    manager.machine:exit()
  end
end)
