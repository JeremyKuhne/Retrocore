# Backlog: the Atari 400, 800, XL and XE

Status: **built.** The 400, 800, 1200XL, 600XL, 800XL, 65XE and 130XE, the 410, the 810, the 1050, the ROM sources, the
debugger, the extension and the Desktop are done ([the guide](../Atari800.md)). What is left is below.

## Later

- Serial bus devices besides the drives, the 410 and the 850.

## Known gaps

- **Bomb Jake** (on a Corina cartridge, PAL) shows its title and credits, but with half its colors and a
  garbled logo. Its display list interrupts run into each other, and the third, from line 55, writes `WSYNC` on cycle
  104, one past the last that counts for its line, so the rest fall out of step. The DMA, the interrupt's start, `WSYNC`
  and the instructions' cycles from line 51 to there agree with the Altirra Hardware Reference Manual's text and charts,
  so where the cycle comes from isn't known.
- **Cartridges:** writing the flash memory of Corina, whose unlocking isn't documented, and of the 256 KB SIC!, whose
  chip isn't known; and keeping what a program stores in flash memory or in Corina's or Telelink II's EEPROM.
- **Disks:** a changed `.atx` disk saves only as an `.atr` or `.xfd`, without what copy protection needs. APE's and
  Altirra's extensions to `.atr`, which hold bad sectors too, aren't read.
- **The 810:** revision E of its ROM, with its download commands, is not built.
- **The 1050:** an `.atr` or `.xfd` image has one density, track 0's, so a track a program writes in the other isn't kept.
