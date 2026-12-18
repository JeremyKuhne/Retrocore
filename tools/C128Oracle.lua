-- Copyright (c) 2025 Jeremy W Kuhne
-- SPDX-License-Identifier: MIT
-- See LICENSE file in the project root for full license information
--
-- MAME autoboot script for the Commodore 128's oracle tests (C128OracleTests). It needs MAME's debugger (-debug, with
-- -debugger none) and traces every instruction one of the 128's processors runs, with its cycle count and registers
-- before it, until the emulated second given. Run MAME with -iec8 "", so that no drive is traced. MAME starts with the
-- 40/80 key down (the 80-column screen); a c128.cfg in the configuration directory with the :40_80 port's value 1
-- starts it up (the 40-column screen). The script also taps the 8502's reads of the configuration register at $FF00 and
-- $D500, to give back the bit 7 written (see below).
--
-- RETRO_CPU: the processor's tag: :u6 (the 8502, the default) or :u10 (the Z80).
-- RETRO_END: the emulated second to stop at.
-- RETRO_OUT: the trace file, every field hexadecimal except the cycles, which are decimal: the Z80's T-states from
--   power-on, or the 8502's cycles, which MAME counts only once the Z80 has handed it the bus. The 8502's lines are
--   "cycles a x y p sp|PC: disassembly"; the Z80's are "cycles af bc de hl ix iy sp|PC: disassembly".
-- RETRO_TYPE: text to type with MAME's natural keyboard, starting at the emulated second given by RETRO_TYPE_AT
--   (default 3).

local output = (os.getenv("RETRO_OUT") or "trace.log"):gsub("\\", "/")
-- MAME's time is whole seconds and attoseconds, so times are compared as attotimes.
local finish = emu.attotime.from_double(tonumber(os.getenv("RETRO_END") or "1"))
local cpu = os.getenv("RETRO_CPU") or ":u6"
local debugger = manager.machine.debugger
local log = '{tracelog "%d %02x %02x %02x %02x %02x|",totalcycles,a,x,y,p,sp}'
if cpu == ":u10" then
  log = '{tracelog "%d %04x %04x %04x %04x %04x %04x %04x|",totalcycles,af,bc,de,hl,ix,iy,sp}'
end

-- MAME reads the configuration register's bit 7 as 1 whatever was written to it, where the documents give the
-- register as read and write. The taps follow the configuration register as the 8502 writes it, at $FF00, through a
-- load configuration register (the preconfiguration register as written at $D501-$D504) or at $D500 while the I/O
-- is in (bit 0 clear), and give back the bit 7 last written, so that the traces show the register as written. They
-- start from 0, before the 8502's first write: its start-up code at $1100 writes $FF00 before it reads it.
local program = manager.machine.devices[":u6"].spaces["program"]
local configuration = 0
local preconfiguration = { 0, 0, 0, 0 }
local function ioIn()
  return configuration & 1 == 0
end
local function writeHigh(offset, data, mask)
  if offset == 0xff00 then
    configuration = data
  else
    configuration = preconfiguration[offset - 0xff00]
  end
end
local function writeIo(offset, data, mask)
  if ioIn() then
    if offset == 0xd500 then
      configuration = data
    else
      preconfiguration[offset - 0xd500] = data
    end
  end
end
local function readHigh(offset, data, mask)
  return (data & 0x7f) | (configuration & 0x80)
end
local function readIo(offset, data, mask)
  if ioIn() then
    return (data & 0x7f) | (configuration & 0x80)
  end
end
configurationTaps = {
  program:install_write_tap(0xff00, 0xff04, "retro_cr_write", writeHigh),
  program:install_write_tap(0xd500, 0xd504, "retro_cr_write_io", writeIo),
  program:install_read_tap(0xff00, 0xff00, "retro_cr_read", readHigh),
  program:install_read_tap(0xd500, 0xd500, "retro_cr_read_io", readIo)
}

debugger:command('trace ' .. output .. ',' .. cpu .. ',noloop,' .. log)

-- tracelog writes to the visible processor's trace only.
debugger.visible_cpu = manager.machine.devices[cpu]
debugger.execution_state = "run"

local text = os.getenv("RETRO_TYPE")
local typeAt = emu.attotime.from_double(tonumber(os.getenv("RETRO_TYPE_AT") or "3"))

subscription = emu.add_machine_frame_notifier(function()
  if text ~= nil and manager.machine.time >= typeAt then
    manager.machine.natkeyboard:post(text)
    text = nil
  end

  if manager.machine.time >= finish then
    debugger:command("trace off," .. cpu)
    manager.machine:exit()
  end
end)
