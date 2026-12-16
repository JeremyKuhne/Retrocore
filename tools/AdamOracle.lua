-- Copyright (c) 2025 Jeremy W Kuhne
-- SPDX-License-Identifier: MIT
-- See LICENSE file in the project root for full license information
--
-- MAME autoboot script for the Coleco Adam's oracle tests. It needs MAME's debugger (-debug, with -debugger none)
-- and traces every instruction one of the Adam's processors runs, with its cycle count and registers before it, until
-- the emulated second given.
--
-- RETRO_CPU: the processor's tag: :u1 (the Z80), :u6 (the ADAMnet master 6801) or :net1:kb:u2 (the keyboard's).
-- RETRO_END: the emulated second to stop at.
-- RETRO_OUT: the trace file, every field hexadecimal except the cycles, which are decimal and count the processor's
--   cycles (a 6801's E cycles from its first instruction, the Z80's T-states from power-on). A 6801's lines are
--   "cycles a b x s cc|PC: disassembly"; the Z80's are "cycles af bc de hl ix iy sp|PC: disassembly", as
--   ColecoOracle.lua writes them.
-- RETRO_SNAPSHOT: if set, no trace: at the end the screen is saved as a PNG to MAME's snapshot directory instead.
-- RETRO_TYPE: text to type on the keyboard with MAME's natural keyboard, starting at the emulated second given by
--   RETRO_TYPE_AT (default 10).

local output = (os.getenv("RETRO_OUT") or "trace.log"):gsub("\\", "/")
local finish = emu.attotime.from_double(tonumber(os.getenv("RETRO_END") or "1"))
local cpu = os.getenv("RETRO_CPU") or ":net1:kb:u2"
local snapshot = os.getenv("RETRO_SNAPSHOT") ~= nil
local debugger = manager.machine.debugger
if not snapshot then
  local log = '{tracelog "%d %02x %02x %04x %04x %02x|",totalcycles,a,b,x,s,cc}'
  if cpu == ":u1" then
    log = '{tracelog "%d %04x %04x %04x %04x %04x %04x %04x|",totalcycles,af,bc,de,hl,ix,iy,sp}'
  end

  debugger:command('trace ' .. output .. ',' .. cpu .. ',noloop,' .. log)

  -- tracelog writes to the visible processor's trace (found running MAME 0.289: without this line it writes nothing).
  debugger.visible_cpu = manager.machine.devices[cpu]
end

debugger.execution_state = "run"

local text = os.getenv("RETRO_TYPE")
local typeAt = emu.attotime.from_double(tonumber(os.getenv("RETRO_TYPE_AT") or "10"))

subscription = emu.add_machine_frame_notifier(function()
  if text ~= nil and manager.machine.time >= typeAt then
    manager.machine.natkeyboard:post(text)
    text = nil
  end

  if manager.machine.time >= finish then
    if snapshot then
      manager.machine.video:snapshot()
    else
      debugger:command("trace off," .. cpu)
    end
    manager.machine:exit()
  end
end)
