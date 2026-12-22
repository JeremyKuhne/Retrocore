# Backlog: the Atari 400, 800, XL and XE

Status: **built.** The 400, 800, 1200XL, 600XL, 800XL, 65XE and 130XE, the 410, the 810, the 1050, the ROM sources, the
debugger, the extension and the Desktop are done ([the guide](../Atari800.md)). What is left is below.

## Later

- The 1200XL's first OS, revision 10, as a build of `OsXl.asm`: many of its routines are in another order than
  revision 11's.
- The 850 interface's serial ports, `R1:` to `R4:`, and other serial bus devices.
- DOS 2.0S's menu, DUP.SYS, as an SDK source beside `Dos2.asm`.

## Known gaps

- **ANTIC:** abnormal DMA (`DMACTL` and `HSCROL` changed mid-line, beyond the playfield's start and stop) and the bug
  that shows a high-resolution mode on line 247.
- **Dropzone's** title shows a block of color in the left border on one line, probably from a mid-line write's timing.
- **Cartridges:** the rarest types (MegaCart, the switchable XEGS boards, Corina, aDawliah and Telelink II), a cartridge in
  SpartaDOS X's own slot, and writing the flash memory of SIC! and Atarimax cartridges.
- **Tapes:** the 410's audio track is not played, and a turbo tape's pulses aren't read from a WAV recording.
- **Disks:** an `.atr` image holds no bad or weak sectors and no timing, so copy protection fails. APE's and Altirra's
  extensions to the format do.
- **The 810:** revision E of its ROM, with its download commands, is not built.
- **The 1050:** an image has one density, track 0's, so a track a program writes in the other isn't kept.
- **Speed:** an idle 810 or 1050 runs its firmware all the time, which takes a third of the emulation's speed with one drive
  and over half with four; letting it sleep would save that.
