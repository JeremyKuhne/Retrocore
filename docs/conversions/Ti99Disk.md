# The TI-99/4A's disk controller's ROM: naming log

`src/Retrocore.Machines.Ti99/Roms/Ti99Disk.asm`: the 8K device service routine of the Peripheral Expansion System's
disk controller card (`$4000`-`$5FFF`, whose last 16 bytes the controller's registers hide). It assembles byte for byte
to MAME's `ti99_fdc` set, `fdc_dsr.u26` and then `fdc_dsr.u27` (`Ti99RomSourceTests`).

## Sources and citations

- **TIDISKSW**, TI's software specification of the disk peripheral ([Bibliography](../Bibliography.md)): the three
  levels of the software, the disk's layout (the volume information, the index, the descriptor records and their
  clusters), and what each operation does.
- **TIDISKGPL**, its interface for GPL programs: the subprograms `$10` to `$16`, their parameters and their errors.
- **TIDISKFN**, its functional specification: the devices' names, the errors, the catalog and `CALL FILES`.
- The FD1771's manual, by way of the card's emulation (`Ti99DiskController`): the controller's commands, its status and
  the format of a track; and TI's Theory of Operation for the expansion system for the card's CRU bits.
- **TIEA81**, the Editor/Assembler manual: the peripheral access block, and what the search for a device leaves in the
  scratchpad.
- Our own reading of the code for the rest. No published disassembly was used.

## How it was done

As the [console's](Ti99Console.md): the ROM was disassembled and read whole against the specifications, and a script
wrote the source from it and from the names and comments given by address. From here it is maintained by hand.

The copy at hand wasn't TI's: the bytes under the controller's registers (`$5FF0`-`$5FFF`) had been given values that
the registers would read as. With `$FF` there, but `$3CB8` in the last word, the second ROM has the checksum of MAME's.

## Decisions

The IDs are TIDISK.

- TIDISK-1. The names are ours, from what the code does and the specifications' words for it.
- TIDISK-2. The scratchpad's variables are offsets from `$8300`, as the code reaches them through R9, and those of an
  open file's block are offsets in it. Both are in upper case like other offsets.
- TIDISK-3. The routines that the code calls through the stack in VDP RAM, and the one that pushes, pops and sets the
  VDP's address, are used through macros (`call`, `push`, `pop`, `vread`, `vwrite`), since the word after each call is
  its operand.
- TIDISK-4. The controller's data lines are inverted on the card, so the commands are written as the processor
  sends them, with the FD1771's own value in the comment. The code inverts the status for some tests, and
  tests the inverted bits in the others.
- TIDISK-5. The constants that are bytes of other instructions are written as in the console's ROM (TI99-2).

## Where the ROM and the specifications differ

- A file that isn't on the disk gives error 2 (bad attribute) when it is opened for INPUT, not the
  specification's error 7 (file error).
- STATUS shows a file of type DISPLAY with records of fixed length as one of variable length, unless it is protected.
  The status bits themselves are as in the Editor/Assembler manual.
- STATUS gives the physical end of the disk only for records of fixed length. A file of variable length is at its
  logical end, also on a full disk.

## Open questions

- What the last word (`$3CB8`) is. The controller's registers are at its address, so nothing can read it from there.
