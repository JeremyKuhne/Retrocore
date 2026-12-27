-- Copyright (c) 2025 Jeremy W Kuhne
-- SPDX-License-Identifier: MIT
-- See LICENSE file in the project root for full license information
--
-- MAME autoboot script for the Model III, 4 and II oracle (Trs80Model3OracleTests). It types a schedule of
-- keystrokes and, at the end, writes the CPU's 64K address space and then a memory share, such as video RAM, to a
-- file.
--
-- RETRO_SCRIPT: entries "seconds=text" separated by '|', where text may contain \r for ENTER and \u{F1}, a
--               character's code in hexadecimal, for one past ASCII, or is
--               "@port,field,state" to press (1) or release (0) a key the natural keyboard cannot type, such as
--               "@:LINE7,F1,1".
-- RETRO_END:    the emulated second to dump at.
-- RETRO_OUT:    the dump file.
-- RETRO_SHARE:  the memory share written after the address space, such as ":videoram".
-- RETRO_CPU:    the CPU's tag, ":maincpu" unless set.
-- RETRO_FIRED:  optional; a file to log, a line per entry, "seconds=fired": the entry's time and the emulated
--               second it fired.
-- RETRO_FLIP:   optional; "port,bits", both hexadecimal, such as "E0,06": the CPU reads the I/O port with those bits
--               inverted. It corrects MAME's trs80m2, which reads the drive's active-low two-sided and disk change
--               signals into the PIO's port A uninverted, where the Model II's Technical Reference Manual (Table 7)
--               gives 1 for a two-sided diskette and for a door opened since the last select.
-- RETRO_CLEAR:  optional; one of the driver's saved items, such as "m_rtc_int", to start at 0: MAME's trs80m2 leaves its
--               clock's divider uninitialized, so its phase differs from run to run.

local cpu = manager.machine.devices[os.getenv("RETRO_CPU") or ":maincpu"]
local space = cpu.spaces["program"]
local flip = os.getenv("RETRO_FLIP")
if flip and flip ~= "" then
  local port, bits = string.match(flip, "^(%x+),(%x+)$")
  if not port then error("RETRO_FLIP is not port,bits: " .. flip) end
  port, bits = tonumber(port, 16), tonumber(bits, 16)
  flip_tap = cpu.spaces["io"]:install_read_tap(port, port, "flip", function(offset, data, mask)
    if (offset & 0xFF) == port then return data ~ bits end
  end)
end
local clear = os.getenv("RETRO_CLEAR")
if clear and clear ~= "" then
  local index = manager.machine.devices[":"].items["0/" .. clear]
  if not index then error("RETRO_CLEAR names no item of the driver's: " .. clear) end
  emu.item(index):write(0, 0)
end
local schedule = {}
for entry in string.gmatch(os.getenv("RETRO_SCRIPT") or "", "[^|]+") do
  local at, text = string.match(entry, "^([%d%.]+)=(.*)$")
  if not tonumber(at) then error("RETRO_SCRIPT entry is not seconds=text: " .. entry) end
  local seconds = tonumber(at)
  text = text:gsub("\\r", "\r"):gsub("\\u{(%x+)}", function(code) return utf8.char(tonumber(code, 16)) end)
  schedule[#schedule + 1] = { at = seconds, time = emu.attotime.from_double(seconds), text = text }
end
-- MAME's time is whole seconds and attoseconds, so times are compared as attotimes: time.seconds drops a
-- fraction such as 2.5, and time:as_double() rounds a frame at 2.999999999999999880 up to 3, a frame early.
local finish = emu.attotime.from_double(tonumber(os.getenv("RETRO_END") or "10"))
local output = os.getenv("RETRO_OUT") or "memory.bin"
local share = os.getenv("RETRO_SHARE")
local fired_log = os.getenv("RETRO_FIRED")
local fired = {}
local next_entry = 1
local done = false
subscription = emu.add_machine_frame_notifier(function()
  local now = manager.machine.time
  while next_entry <= #schedule and now >= schedule[next_entry].time do
    local text = schedule[next_entry].text
    local port, field, state = string.match(text, "^@([^,]+),([^,]+),([01])$")
    if port then
      manager.machine.ioport.ports[port].fields[field]:set_value(tonumber(state))
    else
      manager.machine.natkeyboard:post(text)
    end
    fired[#fired + 1] = string.format("%.6f=%.6f", schedule[next_entry].at, now:as_double())
    next_entry = next_entry + 1
  end
  if not done and now >= finish then
    done = true
    local bytes = {}
    for address = 0, 0xFFFF do bytes[#bytes + 1] = string.char(space:read_u8(address)) end
    if share then
      local s = manager.machine.memory.shares[share]
      for offset = 0, s.size - 1 do bytes[#bytes + 1] = string.char(s:read_u8(offset)) end
    end
    local file = io.open(output, "wb")
    file:write(table.concat(bytes))
    file:close()
    if fired_log then
      local log = io.open(fired_log, "w")
      log:write(table.concat(fired, "\n"), "\n")
      log:close()
    end
    manager.machine:exit()
  end
end)
