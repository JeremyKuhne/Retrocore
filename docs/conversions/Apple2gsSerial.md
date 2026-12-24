# The Apple IIgs serial firmware: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSerial.asm` and its folder: the firmware of the two serial ports in
bank `$FF`, `$4B00`-`$58FF` in ROM 00, `$4800`-`$55FF` in ROM 01 and `$0000`-`$0F12` in ROM 03, and its entries in slots
1 and 2's ROM pages, `$C100`-`$C2FF`. It is written by the SDK from the ROM's bytes; no Apple listing of it is known.
`Apple2gsSourceTests` checks it by SHA-256, and against the dump when it is there, and `Apple2gsSerialFirmwareTests`
calls the firmware in all three ROMs.

Documents: IIGSFR87 (the *Apple IIGS Firmware Reference*), chapter 5 for the commands, Pascal's entries and the extended
interface; the *Apple IIGS Hardware Reference* for the serial chip's registers; the *Apple IIGS Toolbox Reference* for
the Memory Manager's calls.

## Decisions

- N1. `ROM_VERSION` picks ROM 00 (0), ROM 01 (1, the default) or ROM 03 (3), and where they differ the source has `.if
  ROM_VERSION`.
- N2. The source assembles in bank `$00`, with zeros between its two parts. The slots' pages run there, and call bank
  `$FF` far.
- N3. `PortPage.asm` is one page's source. `SlotPages.asm` includes it in the scopes `PrinterSlot` and `ModemSlot`, so
  that each page has names of its own: `PrinterSlot::OutputEntry` is `$C107`, and `ModemSlot::OutputEntry` is `$C207`.
- N4. The mode bits are named for what the code does with them, not by IIGSFR87's names, which are wrong for two
  (below).

## Found in the code

These are ROM 01's, unless a line names another ROM. The last ones say what ROM 03 changed. What ROM 00 does otherwise
is under [ROM 00](#rom-00).

- The extended interface's results are 1 for a wrong count of parameters and 2 for a call that does not exist. IIGSFR87
  has them the other way round. `Apple2gsSerialFirmwareTests` checks this on all three ROMs.
- ROM 01's extended entry puts the caller's flags back after the call, so the carry that says there was an error is
  lost, and a program has to look at the list's result. ROM 00 does the same; ROM 03 returns the carry.
- Bit 4 of the modes, "accept keyboard" in IIGSFR87, leaves the keyboard out when it is set.
- Bit 3, "Delete LF after CR" there, keeps line feeds when it is set. When it is clear, the firmware leaves
  out every line feed that comes in, not only one after a return.
- A letter that only E or D can follow, such as X, makes a return or the command character after it the port's new
  command character: Control-I, X and Return leave the printer port's commands to start with a return.
- The `R` command does not take the Control Panel's settings again by itself: the port's next start does.
- `SendQueue`'s recharge address is used with its first and last bytes exchanged. That is no matter for a routine at the
  start of a page of bank `$00`, whose first and last bytes are both 0. An address whose two differ goes elsewhere.
- When `DisposeHandle` fails, `FreeQueues` pulls four bytes too many off the stack.
- While an XOFF stops the output, without buffers, the character that waits is counted on the line again and again, so
  the line's column is wrong afterwards.
- `SetIntInfo` writes the chip's register for changes of the line's inputs in the wrong bank: it pulls the kinds of
  interrupt into the data bank first. So asking for one of them doesn't make the chip interrupt for it.
- `StartPort` and `SendQueue` look for the network's flag with the chip's register number in X, not the port's page,
  unless the network has the port.
- A character with a framing or a parity error is read and left out, and the mode bits keep the error.
- `GetPortStat`'s second byte is the chip's register 3, the interrupts that are pending, and always 0 for the modem
  port.
- `PR#1` does not start a port that it has just started. The byte at `$E10143` for the printer, or `$E10144` for the
  modem, says so until a character, a reset, or the Control Panel keeping the port's settings clears it.
- Bit 7 of `NetworkFlag` sends a port's work through four vectors from `$E11026`, for AppleTalk's firmware.
- Each page's entries end with the letters `MSA`, which nothing in the ROM reads.
- Five places in the source join two paths by the opcode of a branch that is never taken, whose operand is the other
  path's first instruction, as in the functions.
- In ROM 03 either port can be AppleTalk's. The pages call `ChooseBasic` and `ChoosePascal`, which look at the Control
  Panel's setting and go on through jumps in bank `$E1`, to the serial chip's code or the network's. The extended
  interface does not look at the setting.

### ROM 00

- `LineModes` and `LineLength` have each other's place in the slot's screen holes.
- The character that a look at the port kept is read from an address without a bank, so it is right only when the data
  bank is `$E1`.
- A character with an error is always left out, also when the modes are to keep it.
- With 80 columns, `SerialOutput` does not keep the column in the 80-column firmware's own place.
