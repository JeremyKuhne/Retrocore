# Backlog: the Atari 400, 800, XL and XE

Status: **built.** The 400, 800, 600XL, 800XL, 65XE and 130XE, the 410, the 810, the 1050, the ROM sources, the debugger, the
extension and the Desktop are done ([the guide](../Atari800.md)). What is left is below.

## Later

- The XL and XE: left are the 1200XL's OS and the 800XE's (rev. 3) as `VERSION` builds of `OsXl.asm`, launching the
  1200XL and its function keys.
- The 850 interface, printers and other serial bus devices.
- Atari DOS 2.0S as an SDK source, as DOS 3.3 is.
- The 810's and 1050's 6507 as a second processor in the debugger.
- A display list view, beyond the memory views and `Os.asm`'s names for ANTIC's registers.
- Hover help for Atari BASIC's words in `Keywords.txt`.

## Known gaps

- **ANTIC:** abnormal DMA (`DMACTL` and `HSCROL` changed mid-line, beyond the playfield's start and stop) and the bug
  that shows a high-resolution mode on line 247.
- **Dropzone's** title shows a block of color in the left border on one line, probably from a mid-line write's timing.
- **Cartridges:** OSS's 034M and 043M (BASIC XL, MAC/65 and Action!), whose banks AND two chips together, and the rarer
  types (Atrax, SpartaDOS X, Blizzard, Phoenix, SIC!, Turbo).
- **Tapes:** `AtariTapeWave` turns a tape into a WAV recording, but no client writes one and none is read, the `pwm`
  chunks of newer `.cas` files are not read, and the 410's audio track is not played.
- **Disks:** an `.atr` image holds no bad or weak sectors and no timing, so copy protection fails. APE's and Altirra's
  extensions to the format do.
- **The 810:** revision E of its ROM, with its download commands, is not built. The firmware times the motor's run-on
  after a command with two FD1771 Restores that no track 0 sensor ends. The emulated FD1771 ends them at once, so the
  motor stops sooner than a real one.
- **The 1050:** an image has one density, track 0's, so a track a program writes in the other isn't kept.
- **Speed:** an idle 810 or 1050 runs its firmware all the time; letting it sleep would save that.
