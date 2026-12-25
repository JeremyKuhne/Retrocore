# The Apple II SCSI Card's firmware: conversion log

`src/Retrocore.Machines.Apple2/Roms/Scsi/`: the 16 KB ROM of Apple's Apple II SCSI Card, revision C, 341-0437-A, which
assembles byte-identically to its dump (SHA-256 `5E1EFE51...E5D5`). It was written in the maintained style from the
start, from a disassembly of the dump.

## Sources

- **The ROM dump** (`341-0437-A.bin`). Apple published no listing of this firmware, so every name is the SDK's own and there is no
  `Also:`. What a routine does was read from its code.
- **What the code talks to** came from documents: the ports from the card's schematic, the chip's registers from Zilog's Z5380 data
  sheet, the commands from the SCSI standard, the calls and device information blocks from the SmartPort chapter of IIGSFR87, and
  the partition map from INSIDEMAC5. The control codes that wrap one SCSI command each are named after
  the command; $20 to $2A are the AppleCD's.

## Decisions

- SC1. **One root for each bank.** The sixteen 1 KB banks all run at $CC00-$CFFF, so each is assembled by itself, as the
  Grappler+'s two are, and `SdkModules.AssembleScsi` puts them together. The names of one bank aren't known in another: a comment
  there gives a routine of another bank in code font instead of as a link.
- SC2. **Bank 8 is bank 0 again**, but for the last four bytes, which nothing reads. `ScsiProDos.asm` builds both, with
  `SECOND_COPY` set for the second. It is there because the card's page is the first 256 bytes of whichever half of the ROM
  the latch has.
- SC3. **The card's page** is at the start of bank 0, assembled at $C700 with `.logicalorg`. The debugger moves its source to
  the slot the card is in.
- SC4. **Calls between banks** are values: the bank in the lower half, the place in its table in the upper. `ScsiCalls.asm` has a
  `CALL_` constant for each, and every bank asserts, beside the entry in its table, that the constant leads there.
- SC5. **`CallBank` is one file** that every bank includes, as the code must be at the same address in each. Bank 3's
  copy lacks a CLC, one byte that `KEEPS_CARRY` leaves out, so its calls bring back the carry their routine left.
- SC6. **`-INDEX_BIAS`**: some loops reach a port with X nine higher than the slot's offset, from a base nine lower, so
  that the 6502's extra read in an indexed access that crosses a page doesn't touch a port.
- SC7. **65816 instructions** (`[BufferPointer],y`, `xce`) are in the transfer loops for a IIgs, so all the banks are
  assembled for the W65C816. Other computers don't come to them, but
  for one path that doesn't look: an extended READ or WRITE for a device without blocks.
- SC8. **What looks like a mistake in the firmware is kept and said in a comment**: control codes that read a setting from
  where the control list's address is (`SetBlockSize`, `SetTimeout`, `ControlFormat`), a pointer whose top byte comes back from the
  wrong place (`RescanIfChanged`), and `SCSI BOOT ERROR`, which prints without its last two letters, and on the top line, off
  which BASIC's first new line scrolls it.
- SC9. **Routines that nothing calls** say so. There are many, mostly copies of a bank's helpers.
