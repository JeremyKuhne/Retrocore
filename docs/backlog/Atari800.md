# Backlog: the Atari 400, 800, XL and XE

Status: **built.** The 400, 800, 1200XL, 600XL, 800XL, 65XE and 130XE, the 410, the 810, the 1050, the ROM sources, the
debugger, the extension and the Desktop are done ([the guide](../Atari800.md)). What is left is below.

## Later

- Serial bus devices besides the drives, the 410 and the 850.

## Known gaps

- **ANTIC:** abnormal DMA (`DMACTL` and `HSCROL` changed mid-line, beyond the playfield's start and stop) and the bug
  that shows a high-resolution mode on line 247.
- **Bomb Jake** (on a Corina cartridge) shows its title, but its demo's display list interrupts fall a scan line behind
  and the picture stays black. They write `WSYNC` around cycle 104, so a cycle's difference in ANTIC's timing decides it.
- **Dropzone's** title shows a block of color in the left border on one line, probably from a mid-line write's timing.
- **Cartridges:** writing the flash memory of Corina, whose unlocking isn't documented, and of the 256 KB SIC!, whose
  chip isn't known; and keeping what a program stores in flash memory or in Corina's or Telelink II's EEPROM.
- **Disks:** an `.atr` image holds no bad or weak sectors and no timing, so copy protection fails. APE's and Altirra's
  extensions to the format do.
- **The 810:** revision E of its ROM, with its download commands, is not built.
- **The 1050:** an image has one density, track 0's, so a track a program writes in the other isn't kept.
