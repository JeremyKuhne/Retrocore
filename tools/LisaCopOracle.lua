-- Copyright (c) 2025 Jeremy W Kuhne
-- SPDX-License-Identifier: MIT
-- See LICENSE file in the project root for full license information
--
-- MAME autoboot script for the Lisa COP oracles (Cop421OracleTests, LisaCopsOracleTests). It needs MAME's debugger
-- (-debug, with -debugger none) and traces every instruction the I/O board's COP and the keyboard's COP run, until
-- the emulated second given.
--
-- RETRO_END: the emulated second to stop at.
-- RETRO_OUT: the I/O board's COP's trace file; each line is "PC: disassembly". MAME leaves out skipped instructions.
-- RETRO_KEYBOARD_OUT: the keyboard's COP's trace file, the same way.

local output = (os.getenv("RETRO_OUT") or "trace.log"):gsub("\\", "/")
local keyboard = (os.getenv("RETRO_KEYBOARD_OUT") or "keyboard.log"):gsub("\\", "/")
local finish = emu.attotime.from_double(tonumber(os.getenv("RETRO_END") or "1"))
local debugger = manager.machine.debugger
debugger:command('trace ' .. output .. ',:iocop,noloop')
debugger:command('trace ' .. keyboard .. ',:kbcop,noloop')
debugger.execution_state = "run"

subscription = emu.add_machine_frame_notifier(function()
  if manager.machine.time >= finish then
    debugger:command("trace off,:iocop")
    debugger:command("trace off,:kbcop")
    manager.machine:exit()
  end
end)
