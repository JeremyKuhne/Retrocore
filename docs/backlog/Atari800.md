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
- **Acid800** 1.2, Altirra's hardware test disk, fails two tests on every model: ANTIC's NMIST/NMIRES and the PIA's
  interrupt control. The first gets as far as its last check, that an `NMIEN` write on cycle 7 of line 248 is too late
  to disable the vertical blank interrupt. The manual (4.8) has cycle 8 in time, and is followed here. Its MMU test
  also fails on the 800, which has no XL banking. Its POKEY serial status test comes and goes with the drive's place
  when it starts: the test waits by reading `VCOUNT` twice, and when the count changes between the two it waits a
  frame, by which time the drive has answered. Its DMA pattern test fails one start in 512, when it takes the 9-bit
  noise generator over from the 17-bit one with all nine bits in its lock-up state (5.5).
- **POKEY:** an `IRQEN` bit set less than four cycles before its source fires still lets the interrupt through.
- **Cartridges:** writing the flash memory of Corina, whose unlocking isn't documented; and keeping what a program
  stores in flash memory or in Corina's or Telelink II's EEPROM.
- **Disks:** a changed `.atx` disk saves only as an `.atr` or `.xfd`, without what copy protection needs. APE's and
  Altirra's extensions to `.atr`, which hold bad sectors too, aren't read.
- **The 810:** revision E of its ROM, with its download commands, is not built.
- **The 1050:** an `.atr` or `.xfd` image has one density, track 0's, so a track a program writes in the other isn't kept.
