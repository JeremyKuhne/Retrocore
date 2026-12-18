# The Adam's printer firmware: naming log

`src/Retrocore.Machines.Coleco/Roms/Printer.asm`: the program of the Coleco Adam printer's 6801, MAME's `adam_prn`
set's `printer.u2` (`$F800`-`$FFFF`), an MC6801 in its single chip mode. It assembles byte for byte to that ROM
(`ColecoRomSourceTests`). Like [the keyboard's](Keyboard.md), its labels are **named but not yet converted** to the
maintained style ([ConvertingSources.md](../ConvertingSources.md)). Coleco documented none of the firmware's names, so
they are the SDK's own; the routines, tables and variables have doc blocks. Converting it, with a rename table for the
owner to review, is a later step.

## Sources and citations

- **ADAMTRM**: what the firmware does, before the code was read: the printer 6801 receives the text over ADAMnet into
  a 16-character buffer, acts on carriage return, line feed, backspace, escape, shift-out (which turns its left and
  right round) and shift-in, and runs the daisy wheel motor, the carriage motor, the platen, the print solenoid and
  the ribbon solenoid, moving the carriage, the wheel and the platen at once (chapter 2, the printer); ADAMnet's
  messages, the type in the high nibble and the device's address in the low, and the XOR checksum (chapter 3); the
  printer's address, `PRINTER_ID`, from its listings; and the 6801s' 1 MHz clock.
- **MC6801RM**: the 6801's registers and their bits, as for the keyboard.
- **SDK**: every routine, label, table and variable name, made for this source in the style of the keyboard's.
- ADAMTRM doesn't say which port line drives which part. The names of port 4's lines (the hammer, the ribbon, the
  platen's drive and brake, the margin switch, the detent, the wheel's home and the self-test pin) and of port 1's
  nibbles come from what the firmware does with each: which is pulsed per character, which is polled while homing,
  which is read once at reset. No other firmware listing or emulator source was read.

## How it was done

1. **Finding the code.** The vectors and the Adam's tests, the printing test among them, run with a scratch hook that
   recorded every address the printer's 6801 ran, gave the disassembler its entry points; what is left as data is the
   self-test's text, the motors' delay tables, each character's place on the wheel and its hammer strength, an unused
   RTI byte, the network's steps, the status message, the unused `$FF` fill and the vectors.
2. **Naming.** Each routine, label, table and variable, read from its code and checked against ADAMTRM's description.
3. **Writing the source.** A script wrote the source from the disassembly, the names and the doc blocks; from here
   it is maintained by hand. Each step was assembled and compared with the ROM.

## Decisions

The IDs are PRN.

- PRN-1. The names follow the keyboard's rules (KB-1, KB-2, KB-4): the SDK's, upper case with underscores, a message
  byte as its type and the printer's address (`RESPONSE_ACK | PRINTER_ID`), type 13 as `COMMAND_13`, and the tables
  of words as `.dbyt`. The printer answers type 13 with ACK while its receive buffer is free and NACK while it holds a
  message.
- PRN-2. The character tables (`WHEEL_PLACES`, `HAMMER_STRENGTHS`) are one line for each 16 characters, from the
  space to DEL, each line's comment listing its characters; the code indexes `WHEEL_PLACES` as
  `WHEEL_PLACES - ' '` and subtracts the space from the character for `HAMMER_STRENGTHS`. The delay tables are
  indexed from 1, as `TABLE - 1`.
- PRN-3. A wheel move's shorter way round is written with `PLACES` (`CMPB #PLACES / 2 + 1`, `SUBB #PLACES`); the
  masks in the stepping routines, which rotate a nibble of phases by a bit, stay numbers.
- PRN-4. Some behavior the code shows that a reader might not expect is said where it happens: nothing checks a
  message's length against the 16 bytes the status gives, so a longer one overwrites the variables after
  `RECEIVE_BUFFER` (`RECEIVED` among them, which its data can set early), and `TAKE_RECEIVED`'s copy of it
  overwrites those after `TEXT_BUFFER`; and a platen that doesn't move in about 2 seconds stops the printer for good
  (`PLATEN_STUCK`).
- PRN-5. As for the keyboard (KB-5), the Adam runs the dump, or this source's build without dumps; the
  debugger doesn't show it.
