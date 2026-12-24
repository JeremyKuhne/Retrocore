# The Apple IIgs's slot pages: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSlots.asm` and its folder: the ROM pages of slots 4 to 7 in bank
`$FF`, `$C400`-`$C7FF`: the mouse's, SmartPort's, the 5.25-inch drives' and AppleTalk's. It is written by the SDK from
the ROM's bytes; no Apple listing of it is known. `Apple2gsSourceTests` checks it by SHA-256, and against the dump when
it is there. `Apple2gsMouseFirmwareTests` and `Apple2gsSlotFirmwareTests` call the pages in the ROMs.

Documents: IIGSFR87 (the *Apple IIGS Firmware Reference*), chapter 7 for SmartPort and chapter 10 for the mouse; the
*Apple IIGS Hardware Reference* for the registers. The Disk II's names are those of the SDK's `Boot16.asm`.

## Decisions

- N1. `ROM_VERSION` picks ROM 00 (0), ROM 01 (1, the default) or ROM 03 (3), and where they differ the source has `.if
  ROM_VERSION`.
- N2. Each page is a scope, `MouseSlot`, `SmartPortSlot`, `DiskSlot` and `NetworkSlot`, since the pages have entries of
  the same kinds.
- N3. What the pages call lower in bank `$FF` is an equate in `Equates.asm`: SmartPort's code and the 5.25-inch drive's
  start. AppleTalk's jumps in bank `$E1` and the serial firmware's two entries are in `NetworkEquates.asm`, which the
  serial firmware includes too. The functions' equates of slot 4's routines moved to
  `Apple2gsFunctions/SlotEntries.asm`, which this source leaves out.

## Found in the code

These are ROM 01's, unless a line names another ROM. The last ones say what ROM 03 changed. What ROM 00 does otherwise
is under [ROM 00](#rom-00).

- `ClampMouse` goes on to `ReadMouse`. IIGSFR87 says that CLAMPMOUSE moves the mouse to its low limits, as HOMEMOUSE
  does. ROMs 00 and 01 read the mouse there instead, and ROM 03 leaves the position as it is, as
  `Apple2gsMouseFirmwareTests` checks.
- `ServeMouse` sets the interrupt bits of the vertical blanking, the button and the movement for every interrupt of the
  mouse's own, and does not say which it was.
- `SetMouse` turns the vertical blanking's interrupt on, also for a mouse that is off, and never turns it off.
- SmartPort's first `xce` keeps the carry in E while the second changes to native mode: that is how the SmartPort code
  hears that it is a start from the disk.
- SmartPort compares the count of parameters with `CommandCounts` only for calls to unit 0.
- The status of a 3.5-inch drive without a disk is `$2B`, "write protected", in ROM 01 and `$2F`, "off line", in ROMs 00
  and 03.
- `PR#6` without a disk goes to `BASIC`, where a Disk II waits without end: `StartDisk525` looks for a first nibble
  about 50 times. With one, the page gives up after 255 searches for a field; each looks at up to 255 nibbles that
  start none, and a field of another sector or with an error uses one up too. DOS 3.3 and ProDOS find its sector reader
  at `$C65C`, as in the Disk II's ROM.
- AppleTalk's entries go through jumps from `$E11000` that the start of the machine makes. Until the network's code is
  loaded, BASIC's return at once, and Pascal's return `$FF` in X.
- `$C7D8` and `$C7DC` go to the serial firmware's entries for BASIC and Pascal. Nothing in the ROM calls them.
- Slot 4's page has the letters `FAB` twice, and slot 7's the names of three people.
- In ROM 03 slot 7's page has only AppleTalk's entries, and no names. Slot 1's and slot 2's pages have the entries too,
  as either serial port can have the network.
- ROM 03's RAM disk compares the count of parameters too.
- Until the network's code is loaded, Pascal's entries of AppleTalk return at once in ROM 03, with X as it was.

### ROM 00

- SmartPort's entry can be called in native mode with 8-bit registers: the caller gets its mode, its direct page and its
  data bank back.
- Slot 7's page does not have the jumps to the serial firmware at `$C7D8` and `$C7DC`.
- Slot 4's page ends with a 0 after `FAB`, where ROM 01 has 1.
