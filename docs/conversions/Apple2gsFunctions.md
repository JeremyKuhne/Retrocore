# The Apple IIgs firmware's functions: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsFunctions.asm` and its folder: `$86CC`-`$C0FF` of ROM 00's bank
`$FF`, `$86BB`-`$C0FF` of ROM 01's, and `$7600`-`$C0FF` of ROM 03's: what the Monitor and the 80-column firmware have
`CallFirmware` do, but for six functions in the 80-column firmware ([its log](Apple2gsFirmware.md)), and with it the
Control Panel, with the messages and the menu at the start, the mouse firmware, the clock chip's memory and time, the
interrupt handler, the startup screen, the code that the hardware's vectors go to, and the printing of messages. ROM 01
has the Toolbox's Scheduler here too, and ROM 03 the data mover, the calls for the speed and the slots, and the ADB
microcontroller's start. `Apple2gsSamples.asm` and its folder are `$1000`-`$3BFF` of ROM 03's bank `$FF`: the sound of
its credits, and a jump to AppleTalk's start between its two parts. All of it is written by the SDK from the ROM's
bytes; no Apple listing of it is known. `Apple2gsSourceTests` checks it by SHA-256, and against the dump when it is
there.

Documents: IIGSFR87 (the *Apple IIGS Firmware Reference*), chapter 3 for what the commands do, chapter 8 for the
interrupt handler, chapter 10 for the mouse, appendix G for the Control Panel and appendix D for the vectors in bank
`$E1`; for ROM 03, Apple's IIgs technical notes: #26 for what it changed, #69 for the slot arbiter, and the one with the
vectors of GS/OS's `MOVE_INFO`, `SET_SYS_SPEED` and `DYN_SLOT_ARBITER`; the *Apple IIGS Toolbox Reference* for the
Toolbox's calls, with the *Toolbox Quick Reference* for the Scheduler's; the *Apple IIGS Hardware Reference* for the
registers.

## Decisions

- N1. `ROM_VERSION` picks ROM 00 (0), ROM 01 (1, the default) or ROM 03 (3), and where they differ the source has `.if
  ROM_VERSION`. ROM 03 has the files in another order, so the root includes them once for each order.
- N2. The source assembles in bank `$00`, as the Monitor's does, so that the editor assembles it as it is. The addresses
  that need their bank add `FIRMWARE_BANK`, and the debugger maps the module in bank `$FF` alone.
- N3. A name for code or memory outside the source is an equate in `Equates.asm`: with `Inherit:` for what the Monitor's
  and the 80-column firmware's sources document, and with its address and what this code does with it for the rest.
  Those become labels as the source grows.
- N4. `CallCharacterOut`, `CallScreenOut` and `CallResetScreen` keep the names that the Monitor's source gives them. The
  Monitor's equates of them moved to `Apple2gsMonitor/FunctionEntries.asm`, which this source leaves out.
- N5. The disassembler's tables are built by macros from the modes' names and the mnemonics, as the IIe Monitor's are,
  in the scope `Opcodes`, since the IIe Monitor's names for its own tables are in the shared `MonitorEntries.asm`.

## Found in the code

These are ROM 01's, unless a line names another ROM. The last part has what ROM 03 changed. What ROM 00 does otherwise
is under [ROM 00](#rom-00).

- `ShowFatalError` prints its caller's message with the carry clear and its own with it set, as IIGSFR87 says of the
  vector at `$E1001C`.
- Control-N with both Apple keys down at **Check startup device!** shows the names of the people who made the machine.
- `SetTime` sets the clock with the last six numbers when seven are typed, and leaves the first on the stack.
- `=T` writes the time's text over the registers that a BRK saved, the stack pointer among them, so `R` after it starts
  the program with a wrong stack.
- `Go` runs a program that returns with `rts` over a stub on its stack: `clc`, `xce` and a `jml` to `ProgramReturn`.
- `PowerUp` starts the Toolbox again, without end, for as long as it reports an error.
- The disassembler and the mini-assembler use the same tables: each opcode's mode, each mode's format and length, and
  128 places for mnemonics, which the odd opcodes and `$x6` and `$xE` share. The mini-assembler decodes one opcode
  after another until one fits what was typed. When none does, it goes through all 256 a second time if the
  operand is a number whose second byte is 0.
- An immediate operand takes its length from the digits typed: `LDA #12` is one byte and `LDA #0012` two, whatever `m`
  and `x` are.
- The disassembler prints the block moves as one address, the source bank and then the destination's, `MVN 0102`, and
  the mini-assembler reads them the same way.
- `Z` with a range of one byte, `5<2010.2010Z`, fills the whole bank: it counts the bytes after the first as 65,536.
  Tried in the emulator, it ends the Monitor, whose page zero and stack are in bank `$00`.
- `P` does not find a pattern whose last byte is the range's last byte.
- In the mini-assembler, a blank right after the colon of a line of numbers, `: 12 34`, also stores a byte 255 bytes
  above the address, since the blank ends a number with no digits.
- `GetLength6502` gives `$34`, `$3C` and `$57` an operand, though the 6502 does not have them.
- At power-up `PrepareClock` sends the clock chip the command `$37` with `$55`. Apple's documents of the chip, for the
  Macintosh, do not have it: there `$35` writes the write-protect register.
- "Fern Bachman Jr.", the author's name, and "1977 Microsoft" are among the startup screen's messages, but each is
  after a message with nothing in it, and no message starts at either, so the screen leaves both out.
- An interrupt from a serial port that neither the network nor the firmware's own handler serves goes back to the
  program at once: no vector's routine and no user's handler hears of it.
- After any interrupt, but for the serial chip's that no user's handler gets, the language card's RAM can be written,
  whether the program had it so or not: the state register does not say, so `RestoreProgram` turns writing on.
- Five places join two paths by the opcode of a branch that is never taken, whose operand is the other path's first
  instruction: `ColdStart` in the devices' reset, `SchBootInit`, `NativeBreak`, `Abort` and `SaveScreenHoles`.
- `DecrementBusy` runs the queue's tasks also when the busy word was 0 already.
- A message whose first byte is 0 or a count is printed as it is, up to a 0, and any other ends with a character from
  `$A0` up, or at a 0.
- `SchVersion` returns `$0200`. The table of versions in Apple's IIgs technical note #100 has `$0300`: it is for system
  software 6.0.
- `SchAddTask` counts its task before it stores the address, and does not turn interrupts off for that.
- `ClampMouse` swaps limits in the wrong order when both have the same sign, but for a positive low one from `$80` to
  `$FF`: that becomes a negative number, as if the program had stored only 8 bits. A positive low limit with a negative
  high one keeps its order: that is a range that goes past `$7FFF`.
- `LimitMouse` looks at the signs of Y's limits for an X position that passes `$7FFF` in such a range.
  With two positive limits for Y it goes to the low limit instead, as `Apple2gsMouseFirmwareTests` checks.
- A position that a program stores outside two limits of the same sign goes to the wrong one of them if its first
  movement passes 0 towards them: from -1 with the limits 0 and 1023, a movement of 40 goes to 1023.
- The Control Panel does not let the text and the background have the same color: `ChangeDisplay` goes on to the next
  one. A program or an earlier setting may still have made them the same.
- `CheckPorts` keeps the slots' screen open while slots 1, 2 and 7 all have their built-in firmware, since AppleTalk
  needs one of the ports. That is how the Control Panel makes sure that one port is off, as chapter 5 says it does.
- The clock's screen finds February's length by the year's last two digits alone, which is right for every year that it
  sets: 40 to 99 are 1940 to 1999, and 0 to 39 are 2000 to 2039.
- `ShowScreen` calls `FillLine` once more after the line it draws over a screen's name. The cursor is at the line's end
  by then, so that draws nothing.
- `GetRowValue` gives the RAM disk's sizes a limit of 255 with 8 MB of expansion memory or more, but 0, which stands for
  256, with 32 KB less than that. So the largest size with more memory is one unit of 32 KB smaller.
- After Return on the RAM disk's screen, the Control Panel calls function `$0B` of tool set `$0D`, which does nothing in
  this ROM. Apple's documents have no functions for that tool set; function `$0C` gives the RAM disk's size.

ROM 03:

- `S` and `T` run the program. In ROM 01 they only print a word, unless a debugger takes their vectors. `Step` runs an
  instruction in a buffer, and follows a jump, a branch, a call or a return itself.
- `Step` pulls a return address wrongly in both modes. In native mode `PullByte` never carries to the stack pointer's
  high byte, so an `rts` with the stack pointer at `$09FE` takes the high byte of its address from `$0900`. In emulation
  mode, when the low byte comes to 0, it increments it once more.
- A GS/OS call that is stepped over from a program in a bank from `$F8` up gets two bytes too many on its stack.
- While a program steps, the keys `T`, `L`, `M`, `H` and `S` pick a screen and also turn double width graphics on, with
  `$C05E`. Only `D` turns them off, with `$C05F`.
- `P` compares a pattern's byte again after the end of a bank, and not its next one, so it does not find a pattern that
  goes over the end.
- `GetLength6502` has the right lengths for `$34`, `$3C` and `$57`.
- `ResetAdb` sends the microcontroller the command `$13`, with the settings that the battery RAM's copy has at
  `$E1/02F2` and `$E1/02F3`. The *Firmware Reference* does not have the command or the settings.
- The `pha` at `$A1EC` is never reached, and nothing calls `PrintApples`.
- The Control Panel has AppleTalk as a setting of slots 1 and 2, and Return does not leave the slots' screen while slot
  7 has AppleTalk and neither of them does, or while both do.
- Control-N at **Check startup device!** plays a sound with the names, from the 11,264 bytes at `$FF/1000`. At `$1C06`,
  between its parts, is a jump to AppleTalk's `PrepareNetwork`, where ROM 01's AppleTalk has a far entry to the same.
  Nothing in the ROMs calls either.
- The keyboard's screen was to leave out the rows for the fast space bar and the dual speed keys with an older ADB
  microcontroller. The rows moved and the numbers in the code did not, so both rows stay.
- `Z` with a range of one byte writes two, but at `$0000` it still fills the bank.

### ROM 00

- The machine looks for its sound chip as the power comes on, with two bytes in the chip's volume registers. The
  interrupt handler asks the chip only when it is there.
- The interrupt handler does not keep the sound memory's address, which a program may be using.
- Nothing prints the copyright notice, which has the years 1977-1986 and "FAB". The credits have two pages, for the
  firmware and for the hardware.
- A `BRK` does not save the text screen. The later ROMs call the Desk Manager for it, when Pascal's 80 columns are on.
- The Control Panel does not stop the RAM disk's sizes at `RAM_DISK_LIMIT_BANKS`.
- `ResetTextState` turns annunciators 2 and 3 on, and does not turn 0 and 1 off.
- It does not look for tools in a ROM card, and it has no "Visit Monitor".
- The bell and the reading of a paddle let interrupts in.
- The Toolbox's Scheduler is not here but in bank `$FE`.
