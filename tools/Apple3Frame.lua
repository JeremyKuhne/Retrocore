-- Copyright (c) 2025 Jeremy W Kuhne
-- SPDX-License-Identifier: MIT
-- See LICENSE file in the project root for full license information
--
-- MAME autoboot script for the Apple III frame oracle (Apple3OracleTests). It works the machine as the steps say, at
-- the emulated second given writes the screen as raw RGBA, 4 bytes a pixel, row by row, and exits.
--
-- RETRO_END: the emulated second to capture at.
-- RETRO_OUT: the file to write.
-- RETRO_STEPS: optional, one step a line, each an emulated second, a command and its argument:
--   type TEXT      types it on the keyboard, "\r" for RETURN
--   disk PATH      puts a disk in the built-in drive
--   write AAAA VV  writes a byte at an address, both hexadecimal, as the processor would
--   fill AAAA BBBB fills from an address up to another with a pattern that Apple3OracleTests.Pattern also makes
--   stop           parks the processor on a JMP to itself at $0300, with interrupts off

local output = os.getenv("RETRO_OUT") or "frame.rgba"
-- MAME's time is whole seconds and attoseconds, so times are compared as attotimes: time.seconds drops a
-- fraction such as 2.5, and time:as_double() rounds a frame at 2.999999999999999880 up to 3, a frame early.
local finish = emu.attotime.from_double(tonumber(os.getenv("RETRO_END") or "4"))

local steps = {}
for line in (os.getenv("RETRO_STEPS") or ""):gmatch("[^\n]+") do
  local seconds, command, argument = line:match("^(%S+) (%S+) ?(.*)$")
  steps[#steps + 1] = { time = emu.attotime.from_double(tonumber(seconds)), command = command, argument = argument }
end

local commands = {
  type = function(argument) manager.machine.natkeyboard:post((argument:gsub("\\r", "\r"))) end,
  disk = function(argument)
    local problem = manager.machine.images[":0:525"]:load(argument)
    if problem then print("disk: " .. tostring(problem)) end
  end,
  write = function(argument)
    local address, value = argument:match("^(%x+) (%x+)$")
    manager.machine.devices[":maincpu"].spaces["program"]:write_u8(tonumber(address, 16), tonumber(value, 16))
  end,
  fill = function(argument)
    local first, last = argument:match("^(%x+) (%x+)$")
    local space = manager.machine.devices[":maincpu"].spaces["program"]
    for address = tonumber(first, 16), tonumber(last, 16) - 1 do
      space:write_u8(address, ((address * 40503) >> 7) & 0xFF)
    end
  end,
  stop = function()
    local processor = manager.machine.devices[":maincpu"]
    local space = processor.spaces["program"]
    space:write_u8(0x0300, 0x4C)
    space:write_u8(0x0301, 0x00)
    space:write_u8(0x0302, 0x03)
    processor.state["P"].value = processor.state["P"].value | 4
    processor.state["PC"].value = 0x0300
  end
}

subscription = emu.add_machine_frame_notifier(function()
  while steps[1] and manager.machine.time >= steps[1].time do
    local step = table.remove(steps, 1)
    commands[step.command](step.argument)
  end

  if manager.machine.time < finish then return end
  local screen = manager.machine.screens[":screen"]
  local pixels, width, height = screen:pixels()
  local rgba = {}
  for i = 1, width * height do
    -- MAME gives 32-bit ARGB, little-endian: blue, green, red, alpha.
    local b, g, r = string.byte(pixels, (i - 1) * 4 + 1, (i - 1) * 4 + 3)
    rgba[#rgba + 1] = string.char(r, g, b, 255)
  end

  local file = io.open(output, "wb")
  file:write(table.concat(rgba))
  file:close()
  print(string.format("frame %dx%d", width, height))
  manager.machine:exit()
end)
