# Backlog: the IBM PC and PC AT

Status: **started, 2026-12-25.** Jeremy asked for the 8088 and 8086 and the original IBM PC and AT with the CGA and EGA
cards. The PC (5150) with either adapter, and with the monochrome one, is done: [IbmPc.md](../IbmPc.md) has its launch
options, its hardware and its documents. So is the AT (5170): [IbmPcAt.md](../IbmPcAt.md).

## Decisions

These go ahead as written unless Jeremy changes them.

1. **The 64/256K system board of 1983**, whose schematics are in the April 1983 technical reference, with the BIOS of
   10/27/82. The older BIOSes run too; they don't look for an adapter's ROM, which the EGA has.
2. **640 KB, two 360 KB drives and an 80-column color display** when nothing else is asked for. More than 256 KB is
   memory cards, which are as fast as the board's own.
3. **The CGA is IBM's own first card**, with its waits and its snow.
4. **The EGA has 256 KB and the enhanced color display** when nothing else is asked for. Its switches follow the monitor.

## Phases

1. **The PC with the CGA.** Done.
2. **The EGA**, with its BIOS in ROM, 64 to 256 KB of memory and IBM's three displays. Done.
3. **Launch and debug**: a debug target with the 8086's call stacks, VS Code, the Desktop and the guide. Done.
4. **The PC AT (5170)**, on the 80286, with its 1.2 MB drives and fixed disks. Done. Left out: the 80287 and the
   101-key keyboard. Its board has not been compared with MAME's `ibm5170` yet.
5. **Cards and devices**: the monochrome adapter, the printer port, the joysticks and the serial port are done. Next are
   the CGA's later version and the cassette recorder, then a serial mouse.
