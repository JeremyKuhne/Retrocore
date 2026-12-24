# The Apple IIgs's 3.5-inch disk firmware: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsDisk35.asm` and its folder: the driver of the Apple 3.5 drives in
bank `$FF`, `$6500`-`$73FF` in ROM 00, `$5600`-`$653F` in ROM 01 and `$3C00`-`$55FF` in ROM 03, which the SmartPort
firmware next to it calls. It is written by the SDK from the ROM's bytes; no Apple listing of it is known.
`Apple2gsSourceTests` checks it by SHA-256, and against the dump when it is there. `Apple2gsDisk35FirmwareTests` and
`Apple2gsDiskTests` call it in the ROMs, through SmartPort.

Documents: IIGSFR87 (the *Apple IIGS Firmware Reference*), chapter 7, for SmartPort's calls and the drive's own; the
*Apple IIGS Technical Notes*, which correct it; Neil Parker's "Controlling the 3.5 Drive Hardware on the Apple IIGS"
(1994) for the drive's lines. Most names of what the 3.5 Disk Controller Card's source (`Roms/Disk35/`) has too are that
source's.

## Decisions

- N1. `ROM_VERSION` picks ROM 00 (0), ROM 01 (1, the default) or ROM 03 (3), and where they differ the source has `.if
  ROM_VERSION`. ROM 03's driver is largely new: it has another order, for which some files are small, and four files of
  its own.
- N2. The commands' routines are named `StatusCommand`, `ControlCommand` and so on, since the documents' words for them
  are too common for names that the editor finds in every Apple II source.
- N3. The IWM's switches are a scope, `Iwm`, of addresses in the data bank, `$E1`.
- N4. A hook's own routine has the hook's name and `Default`: `ReadDataField` jumps through its hook, normally to
  `ReadDataDefault`. Hook 5's is `FormatDisk`, and hook 8's `RunCommandDefault`.
- N5. ROM 03's commands 10 to 12 are in no document that this source follows. The *GS/OS Reference*, volume 1, names the
  subcalls GetFormatOptions and SetFormatOptions, which give 11 and 10 their names; what their lists have is worked out
  from the code. `ReadRaw`, 12, is this source's name. `Apple2gsDisk35FirmwareTests` calls the three.

## Found in the code

These are ROM 01's, unless a line names another ROM. The last ones say what ROM 03 changed. What ROM 00 does otherwise
is under [ROM 00](#rom-00).

- `SetHook` with bit 7 set in the hook's number puts the program's routine in place of the drive's own; without it the
  drive's own runs after it, unless the hook had bit 7 before and was not reset since. IIGSFR87 does not say so.
- There is a hook 8, which IIGSFR87 does not list: the whole command. A number over 8 gives the error `$30`, but in
  `ResetHook` that way out takes a byte from the stack that it did not put there.
- `SetMark` and `ResetMark` never give an error: the one for a list that does not fit is cleared on the way out. A list
  with no byte after the place changes 256 bytes.
- `SetSides` takes a list of one byte, where IIGSFR87 has four. `ResetHook` takes four and `SetInterleave` one, as the
  Technical Notes correct it.
- `SetInterleave` takes 1 to 12, and in ROM 03 1 to 8.
- SmartPort's Read, with the tags, works in ROM 01 and 03. ROM 00 moves the four bytes from the count of bytes, not
  those from the block's number, so the number's low bytes stay where its high bytes belong, and only block 0 is found.
- `WaitTwice` calls `Wait` and falls into it, so the waits for the motor and for a new speed are twice the values that
  they are given: 550 ms and later 100 for the motor.
- The first call after the start of the machine, or after SmartPort's Init of unit 0, ejects a disk on which it finds no
  address field. An eject that fails is tried again at each call.
- `Initialize` gives no unit to a second drive without a first.
- Every disk has 1,600 blocks for the check of a block's number, also one with one side.
- A read that succeeds after a bad field gives the error `$67` with the block read. A ProDOS call gives none.
- Only an extended call's status says that the disk was changed, and only an extended call has the error for it.
- Nothing calls `NoDriveError`, `UnusedControl`, `SelectCurrentDrive`, `SeekTrack`, `WaitLineSet` and `SelectSideLine`,
  and nothing reads `UnusedBlockCounts`.
- ROM 03 keeps what it knows of each drive's disk, so that it reads a disk only once to learn its sides, and checks a
  block's number against them. Its table of kinds has the sizes 1,440 and 2,880 blocks too, which a SuperDrive's disks
  have, and it looks for SuperDrives, but it never finds a disk of those kinds.
- A read in ROM 03 gives the count of its bytes less 1, or 0 when it read the block right into the buffer. ROM 01 gives
  512 or 524.
- `TestDirectRead` in ROM 03 lets a buffer in the text pages or among the switches pass when no graphics are copied.
- ROM 03 reads a block right into the buffer when that is fast memory, and writes a track without a copy of each nibble.
- `StatusDescription` in ROM 03 was to set bit 0 of the subtype for an extended call, but its branch tests a bit that is
  never set.
- `TestPage` in ROM 03 tests page zero's `$08` where it was to test a bit of the Shadow register, so whether a block for
  bank 1's `$6000`-`$9FFF` is read right into place depends on what is there. For `$2000`-`$5FFF` it does not look at
  the Super Hi-Res bit.
- `DetectDrives` in ROM 03 was to leave a disk unread for one kind of extended `Write`. It compares the command with a
  value that it cannot have.
- A read of a known disk that does not turn gives the error `$20` in ROM 03, not `$2F`: the bit for `DiskErrors` is in
  A. For a disk of a kind not known yet it gives `$27`.
- `FormatDisk` in ROM 03 ejects a disk that does not read after its format, and gives no error if the disk turns.
- `ReadRawSector` in ROM 03 compares only the first byte of a sector's mark, so it finds a mark and not a sector, and it
  counts its tries by what `ReadTracks` left.
- `SetFormatOptions` in ROM 03, without a list, changes a byte of the marks and not the drive's choice. The byte does
  not matter.
- In ROM 03 nothing calls `UnusedReturn`, `NoDriveError`, `UnusedControl`, `DeselectDrives` and `SelectSideLine`, and
  nothing in the ROM reads `UnusedStatusBits`, `LastError`, `LastStatus`, `LastParameters`, `DriveCount` and
  `DetectMark`.

### ROM 00

- `Read` and `Write` have the numbers 8 and 9, and the code takes a command from there on for one with tags. But
  `ReadTagged` and `WriteTagged` run the commands of plain blocks, so the tags are never moved.
- `WriteTagged` moves the low two bytes of the block's number; the byte after them stays the number's low byte, so a
  block whose low byte is not 0 is refused as one that the disk does not have.
- It has six status codes. The first byte of a drive's status comes from the error that the drive gave, so it does not
  say that the disk was switched.
- `StartMotor` sets the two bytes of `UnreadTimes`, which nothing reads.
