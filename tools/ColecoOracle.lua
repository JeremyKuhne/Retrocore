-- Copyright (c) 2025 Jeremy W Kuhne
-- SPDX-License-Identifier: MIT
-- See LICENSE file in the project root for full license information
--
-- MAME autoboot script for the ColecoVision oracle (ColecoVisionOracleTests). It needs MAME's debugger (-debug, with
-- -debugger none) and traces every instruction the Z80 runs, with its clock count and registers before it, until the
-- emulated second given.
--
-- RETRO_END: the emulated second to stop at.
-- RETRO_OUT: the trace file; each line is "clocks af bc de hl ix iy sp|PC: disassembly", in hexadecimal but the
--   clocks, which count the Z80's T-states (wait states included) from power-on.
-- RETRO_POST: if set, text to type at the emulated second 5.
-- RETRO_POKE: if set, an address and the bytes to write from there at the emulated second 4, all in hexadecimal, such as
--   "4000:0102".
-- RETRO_SNAPSHOT: if set, no trace: at the end the screen is saved as a PNG to MAME's snapshot directory instead.

local output = (os.getenv("RETRO_OUT") or "trace.log"):gsub("\\", "/")
-- MAME's time is whole seconds and attoseconds, so times are compared as attotimes (see SoftCardOracle.lua).
local finish = emu.attotime.from_double(tonumber(os.getenv("RETRO_END") or "1"))
local snapshot = os.getenv("RETRO_SNAPSHOT") ~= nil
local post = os.getenv("RETRO_POST")
local poke = os.getenv("RETRO_POKE")
local poke_time = emu.attotime.from_double(4)
local post_time = emu.attotime.from_double(5)
local debugger = manager.machine.debugger
if not snapshot then
  debugger:command('trace ' .. output ..
    ',:maincpu,noloop,{tracelog "%d %04x %04x %04x %04x %04x %04x %04x|",totalcycles,af,bc,de,hl,ix,iy,sp}')
end
debugger.execution_state = "run"

subscription = emu.add_machine_frame_notifier(function()
  if post and manager.machine.time >= post_time then
    manager.machine.natkeyboard:post(post)
    post = nil
  end
  if poke and manager.machine.time >= poke_time then
    local address, bytes = poke:match("^(%x+):(%x+)$")
    address = tonumber(address, 16)
    for byte in bytes:gmatch("%x%x") do
      manager.machine.devices[":maincpu"].spaces["program"]:write_u8(address, tonumber(byte, 16))
      address = address + 1
    end
    poke = nil
  end
  if manager.machine.time >= finish then
    if snapshot then
      manager.machine.video:snapshot()
    else
      debugger:command("trace off,:maincpu")
    end
    manager.machine:exit()
  end
end)
