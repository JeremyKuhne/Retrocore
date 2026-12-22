# The Apple IIgs's 3.5-inch disk firmware: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsDisk35.asm` and its folder: the driver of the Apple 3.5 drives in
ROM 01's bank `$FF`, `$5600`-`$653F`, which the SmartPort firmware after it calls. It is written by the SDK from the
ROM's bytes; no Apple listing of it is known. `Apple2gsSourceTests` checks it by SHA-256, and against the dump when it
is there. `Apple2gsDisk35FirmwareTests` and `Apple2gsDiskTests` call it in the ROMs, through SmartPort.

Documents: IIGSFR87 (the *Apple IIGS Firmware Reference*), chapter 7, for SmartPort's calls and the drive's own; the
*Apple IIGS Technical Notes*, which correct it; Neil Parker's "Controlling the 3.5 Drive Hardware on the Apple IIGS"
(1994) for the drive's lines. Most names of what the 3.5 Disk Controller Card's source (`Roms/Disk35/`) has too are that
source's.

## Decisions

- N1. ROM 01 only, as `Apple2gsSerial.asm`. The root refuses the other ROMs, whose drivers are other revisions elsewhere
  in the bank.
- N2. The commands' routines are named `StatusCommand`, `ControlCommand` and so on, since the documents' words for them
  are too common for names that the editor finds in every Apple II source.
- N3. The IWM's switches are a scope, `Iwm`, of addresses in the data bank, `$E1`.
- N4. A hook's own routine has the hook's name and `Default`: `ReadDataField` jumps through its hook, normally to
  `ReadDataDefault`. Hook 5's is `FormatDisk`, and hook 8's `RunCommandDefault`.

## Found in the code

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
