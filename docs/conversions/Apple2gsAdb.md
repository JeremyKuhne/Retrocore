# The Apple IIgs's Apple Desktop Bus tools: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsAdb.asm` and its folder: the Toolbox's tool set 9, with the
microcontroller's reset in bank `$FF` of ROM 00, `$8000`-`$86CB`, and of ROM 01, `$8000`-`$86BA`, and without it in ROM
03's bank `$FC`, `$D6B2`-`$DBDE`. It is written by the SDK from the ROM's bytes; no Apple listing of it is known.
`Apple2gsSourceTests` checks it by SHA-256, and against the dump when it is there. `Apple2gsAdbToolTests` calls the
tools in the ROMs, through the Toolbox's dispatcher.

Documents: IIGSFR87 (the *Apple IIGS Firmware Reference*), chapter 9, for the microcontroller's commands and status
bytes; the *Apple IIGS Toolbox Quick Reference* (1989) for the functions, their arguments and errors; the *Apple IIGS
Toolbox Reference*, volume 3 (draft of 1989), and Apple II technical note IIgs #106 for what volume 1 has wrong or
leaves out.

## Decisions

- N1. `ROM_VERSION` picks ROM 00 (0), ROM 01 (1, the default) or ROM 03 (3), and where they differ the source has `.if
  ROM_VERSION`. ROM 03 has the reset in bank `$FF`, with the functions.
- N2. The functions have Retrocore's names. A comment starts with the Toolbox's.
- N3. A function's page zero is on the stack, so its names in `Equates.asm` are offsets from the page. The arguments
  are above it, the last one first.

## Found in the code

These are ROM 01's, unless a line names another ROM. The last ones say what ROM 03 changed. What ROM 00 does otherwise
is under [ROM 00](#rom-00).

- `SyncADBReceive` never works in ROMs 00 and 01. It says that a command waits, and then waits for that command's answer
  before it sends anything, so it gives up with `$0910`. ROM 03 sends the command, but does not wait for the answer
  either: the completion routine gets it later, as with `AsyncADBReceive`.
- The byte after the command `$48` is the bus's own command, with the device's address in the high four bits. IIGSFR87
  has them the other way round.
- `SRQPoll` returns to the wrong place when the microcontroller does not answer in time: the subtraction that gives page
  zero back is one off when the carry is set. An address without a device is no such case: the microcontroller says so,
  and the error is `$0983`.
- `SyncADBReceive` with a completion routine's address of more than 24 bits returns to the wrong place too.
- A completion routine gets a pointer to the answer on the stack, at `4,s` for `AsyncADBReceive` and `7,s` for
  `SRQPoll`. The first byte is the count less one, and 0 for no answer, so an answer of one byte cannot be told from
  none. The rest are in the order that the device sent them.
- A request for service does not say who asks. The handler tries one device of the list for each request. When none had
  data, it stops the requests of all addresses but the keyboard's, and lets those in the list ask again.
- The Toolbox's start of the tools lets absolute devices be polled, which is the state that `ReadAbs` gives, but each
  reset of the microcontroller stops them.
- Function 12 of the table is the reset, which ends with RTS: a program cannot call it.
- The microcontroller's memory at `$51` has `$A5` after a reset. When it is not there the machine just came on. ROM 00
  does this too, and ROM 03 does not leave it there.
- The date "March 17, 1987" is after the code. Nothing in the ROM uses it.
- In ROM 03 function 12 of the table is a call that does nothing.

### ROM 00

- `AbsOn`, `AbsOff` and `ReadAbs` use the data bank `$C2`, and not `$E1`. Bank `$C2` has no memory.
- The errors of `AsyncADBReceive` lack the tool set's number: `$10` and not `$0910`. While a command waits, `SRQRemove`
  runs on into wrong instructions and gives no error. A fatal error has the code `$0400`.
- `ADBStatus` gives 1 for running tools, and the version is `$8100`.
- The text at the end is "18:00:00 June 18, 1986", and no March 17, 1987.
