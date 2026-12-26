# The Apple IIc's firmware: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2cFirmware.asm` and its folder: the firmware of the four Apple IIc
ROMs and the IIc Plus's, `$C100`-`$CFFF`, in the ROMs of two banks the first one's. It is written by the SDK from the
ROMs' bytes, with the names of Apple's own listing of the first ROM (IICREF84, the listing in the *Apple IIc Reference
Manual*, volume 2), which each name's `Also:` line gives. No listing of the later ROMs was found; what they share with
the Enhanced IIe and the first Apple II (the mini-assembler, the step command) has the names of those listings.
`SystemSourceTests` checks each ROM by SHA-256, and against the dumps when they are there. The Monitor of the same ROMs
is [`Monitor.asm`](Monitor.md) with `MONITOR` 3.

`Apple2cSecondBank.asm` and its folder are the second bank of the later ROMs, `$C100`-`$FFFF`. The memory card's
routines there have their `Also:` names from the map of the ROM in the card's manual (IICMEM87). What only the IIc Plus
has is in `Apple2cPlus/`: the drivers of its 3.5-inch and 5.25-inch drives, SmartPort around them, the accelerator's
calls and the test of the ROM. Its names are Retrocore's, as no listing of it was found.

## Decisions

- N1. `ROM_VERSION` is the byte at `$FBBF`, as in the Monitor: `$FF` for the first ROM, then 0, 3 and 4, and 5 for the
  IIc Plus.
- N2. The files follow the ROM's addresses, so a scope that Apple put in several places, such as `Serial`, is continued
  from file to file.
- N3. What the Monitor and the firmware both use is in `Apple2cMemory.asm`. The Monitor's equates for the firmware's
  entries take their documentation from here (`Inherit:`), and the firmware's equates for the Monitor's take theirs from
  the Monitor, where the IIe's has the same routine.
- N4. The serial routines have the port in X as the high byte of its ROM page, `$C1` or `$C2`, so the equates of the
  screen holes are `$C0` lower than the holes. The chips' registers have Y, `$A0` or `$B0`, and are `$A0` lower.
- N5. Two routines of the listing are named for what else they do: `Scroll::Overflow` is an `rts` whose opcode sets the
  overflow flag for `bit`, and in the first ROM `Serial::ChipIndex` is two bytes of an instruction in
  `Serial::ServicePort`.
- N6. From ROM 0 on the ROM has two banks, which any access to `$C028` swaps. Each bank is a source of its own.
  `Apple2cFirmware/SecondBank.asm`, which both include, has the addresses where the first bank's jumps arrive in the
  second.
- N7. Routines that moved keep one source, included where each ROM has it: `NibbleTable.asm`, `MouseBasic.asm`,
  `PaddleOrMouse.asm`, `PortDefaults.asm` and `CopyInterruptVector.asm`, and those that went to the second bank,
  `AuxiliaryMoves.asm`, `MouseRoutines.asm`, `ReadMouseLine.asm`, `WriteNumber.asm` and `SerialSettings.asm`.
- N8. Where the two banks have the same bytes at the same address, so that a write to `$C028` can go on in the other, each
  bank's source names only what runs in it.
- N9. The memory card's test runs at `$2000`, so its source is assembled for there (`.logicalorg`). So are the IIc Plus's
  code that starts a disk, at `$0300`, and its test of the ROM, at `$0008`.
- N10. The IIc Plus's SmartPort keeps the routines' names of the earlier ROMs where they do the same, though its page zero
  is another. The IWM's switches are in `IwmSwitches.asm`, which the Apple IIgs's 3.5-inch driver has too.

## Found in the code

- The ROM has `$34` at `$C84C` and `$C9A9`, two bytes between routines that nothing reaches. The listing has `$00` there.
  The byte at `$CFFF` is `$67`, which nothing reads either.
- Two paths are joined in many places by the opcode of a branch that is never taken, or of an `ldy`, whose operand is the
  other path's first instruction.
- `EscapeControls` is 9 bytes long, and goes on in the first 11 of `ControlCharacters`. Control-D and Control-E are there
  without bit 7, so only an escape sequence turns the control characters off and on: a program can't print them.
- What the reset with both Apple keys runs in this ROM, `SelfTest`, tests nothing: it writes to memory under each setting of
  the switches, for ever. It never turns on writes to the language card's RAM, as it writes the switches where only reads
  do that.
- `IN#5` gives a program's `INPUT` the names of three people as if they were typed, kept as codes in `Names::NameCodes`.
- The entries at `$C500` and `$C700` start with `$FF`, which is no instruction on the IIc's 65C02, NCR's, and does nothing.
  On Rockwell's it is a `bbs7` that takes the next two bytes as its operands.
- The serial ports' status for Pascal looks at whether the other end is ready, but by a mistake in the test that never
  changes the answer.
- `SwitchRomIn` does not see whether the language card's RAM could be written, so `RestoreLanguageCard` leaves writes on.
- In the video firmware's status for Pascal, the screen is always ready.

In the later ROMs:

- Pascal's read of a serial port (`Port1::PascalRead`) pushes Y each time it looks for a character and pulls it once, so
  the stack is only right when the first look finds one. The IIc Plus's ROM corrects it.
- In ROM 3, `TestKeyboard` takes the keyboard buffer's position for reading from where ROM 0 had it, though the buffers'
  positions had moved. ROM 4 corrects it.
- In ROM 0, starting from AppleTalk (`IN#7`) calls the serial ports' status routine instead of AppleTalk's, two entries
  off in the table of bank calls, so it always shows `AppleTalk Offline`.
- Stepping through a `jmp` through an address that X is added to adds X to the program counter instead of to the operand,
  so the program goes on at the wrong place unless X is 0.

In the second bank:

- In ROM 0, a SmartPort packet of 256 to 511 bytes gets a wrong checksum when its buffer starts in the upper half of a
  page, as the carry into the address's high byte is lost (`SmartPort::PreparePacket`). ROMs 3 and 4 correct it. Blocks,
  of 512 bytes, are right.
- In ROM 0, ProDOS's status call doesn't say that a disk can't be written. ROMs 3 and 4 do.
- In ROM 3, emptying the keyboard's buffer sets the position for reading where ROM 0 had it (`FlushedReadPosition`), as
  `TestKeyboard` does. ROM 4 corrects it.
- When a device does not take the data of a write, SmartPort resets the bus, and if the last device answers that
  well, it goes on as if the data had been taken (`SmartPort::SendData`).
- The memory card's calls take a block number from `$4000` to `$7FFF` for the one `$4000` lower, with a buffer in
  auxiliary memory (`MemoryCard::ReadBlock`).
- A read from the memory card gives no count in X when its low byte is 0, as for a block; a write does
  (`MemoryCard::ReadBytes`).
- For DOS 3.3 the card's map of sectors leaves out track 17's sectors 16 to 31, though the directory is in 0 to 15
  (`MemoryCard::PrepareDos`), and a card of 256K also counts as 50 tracks, of which it has 32. Its volume number is 251,
  not the 254 of the card's manual.
- ROM 3 says that there is a card when there is none (`MemoryCard::PortStatus`).
- The card's test takes the serial buffer from the port that has it. Started by `CALL 50186`, it never returns to its
  caller: it ends in the Monitor, at a BRK that it comes to by chance (`MemoryCardTest::Run`).

In the IIc Plus's second bank:

- SmartPort's `Read` of a block with its tags fails on a protected 3.5-inch disk, as the check of the disk lets only
  `ReadBlock` have one (`Disk35::CheckDisk`).
- Units 6 and up go to the bus with a number one too low; a device among the first four units has its own. What unit 5 is
  comes from the byte that has the track of the first 5.25-inch drive's head (`SmartPort::Perform`).
- The 3.5-inch drives' `ReadBlock` and `WriteBlock` don't refuse every block past the disk's 1,600: the check compares the
  low byte alone, so `$0700`-`$073F`, `$0800`-`$083F` and so on get through (`Disk35::PrepareBlock`).
- When there are devices on the bus, the entry after the last one's in the table of units is not cleared, so what it had
  stays (`Disk35::FindDrives`).
- What `Status` says a 5.25-inch drive is has the name without the spaces that would make it 16 characters, so the type and
  the version are in the wrong place, and nine bytes of the code after it go with it (`SmartPort::GiveDevice`).
- Resetting the drives writes to `$C840`, `$C880` and `$C8C0`, where nothing answers. The MIG's lines that these probably
  mean are at `$CC40`, `$CC80` and `$CCC0` (`SmartPort::StartOrReset`).
- `Disk35::UnusedStartDrive` is a copy of the first part of `StartDrive`, which selects the drive. Nothing calls it, and
  it would not return for a drive outside.
- The bytes at `$E1CB` that nothing uses are text out of order: the letters of "aple computer.", then seven digits.
- The accelerator's call to write the control word takes the word where the manual (IICTRM89, appendix H) has its address,
  and uses only its low byte (`Accelerator::TakeWord`). Every call leaves 0 in the program's byte `$00`
  (`Accelerator::Perform`).
- The self-test gives its result on the disk port's phase 0 and 1 lines too, a byte with a clock. A bad switch gives 0
  there, as a pass does (`SelfTest::Failed`).
- The test of the ROM leaves out `$DD00`-`$DFFF` of this bank, besides the MIG's pages and its own sum
  (`SelfTest::RomParts`). The sum in the dump, `$E6B2` and `$60`, is right.
