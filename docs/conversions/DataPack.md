# The Adam's Digital Data Pack firmware: naming log

`src/Retrocore.Machines.Coleco/Roms/DataPack.asm`: the program of the 6801 that runs the Coleco Adam's two Digital
Data Pack drives, MAME's `adam_ddp` set's `tape rev a 8865.u24` (`$F800`-`$FFFF`), an MC6801 with 1K of external RAM.
It assembles byte for byte to that ROM (`ColecoRomSourceTests`). Like [the keyboard's](Keyboard.md) and
[the printer's](Printer.md), its labels are **named but not yet converted** to the maintained style
([ConvertingSources.md](../ConvertingSources.md)). Coleco documented none of the firmware's names, so they are the
SDK's own; the routines, tables and variables have doc blocks. Converting it, with a rename table for the owner to
review, is a later step.

## Sources and citations

- **ADAMTRM**: what the firmware does, before the code was read. Chapter 2 (2.3): the data drive 6801 controls the
  tape's direction, speed, stopping, track and reading and writing, watches for a data pack and talks on ADAMnet; its
  1K of RAM; the drive's signals and their polarities (SPEED SELECT, STOP, GO FWD, GO REV, BRAKE, MSENSE, CIP, DATA
  IN, DATA OUT, TRACK A/B, WRENABLE); the two speeds; bi-phase mark recording on two tracks; 1K blocks. Chapter 3:
  ADAMnet's messages and the status message's transmit code (block mode), and the two kinds of tape (section 5:
  "Type GW tapes have block 0 at the end. Type HE tapes have block 0 in the middle"), which the firmware tells
  apart by the mark in each block's header (`GW_MARK`, `HE_MARK`). The EOS chapter and listings: `TAPE_ID`,
  that a block is read in at most three attempts, and the status codes (OK, checksum failed, block not found, no
  tape, no drive).
- **MC6801RM**: the 6801's registers and their bits, as for the keyboard, and port 4's address lines in the
  expanded multiplexed mode (3.4.4).
- **SDK**: every routine, label, constant and variable name, made for this source in the style of the keyboard's.
- ADAMTRM names the signals but not which port line carries each. That comes from what the firmware does with each
  line (which changes with the drive, which is low to go forward, which is polled while the tape moves, which is
  toggled to write), read with ADAMTRM's polarities (the firmware reads CIP inverted: a high `PACK_IN` line means a
  pack is in). ADAMTRM lists one drive's signals; the second drive's STOP, WRENABLE, MSENSE and CIP lines were
  found the same way. The port map was then checked against Retrocore's own pin map, `AdamDataPackPins`, which
  phase 6 derived from MAME's `ddp.cpp` (BSD-3-Clause, credited in `AdamDataPackController`); the check found
  nothing the firmware and ADAMTRM had not already shown, so it is fact checking and needs no further credit. No
  firmware listing or emulator source was read for this source itself.

## How it was done

1. **Finding the code.** The vectors and the Adam's tests, the Data Pack tests among them, run with a scratch hook
   that recorded every address the 6801 ran, gave the disassembler its entry points; what is left as data is the
   network's steps, the status message and an unused byte after it, the unused `$FF` fill and the vectors.
2. **Naming.** Each routine, label, constant and variable, read from its code and checked against ADAMTRM.
3. **Writing the source.** A script wrote the source from the disassembly, the names and the doc blocks; from here
   it is maintained by hand. Each step was assembled and compared with the ROM.

## Decisions

The IDs are DDP.

- DDP-1. The names follow the keyboard's rules (KB-1, KB-2, KB-4): the SDK's, upper case with underscores, a message
  byte as its type and the drives' address (`RESPONSE_ACK | TAPE_ID`), type 13 as `COMMAND_13`, and the network's
  steps and the vectors as `.dbyt`. The data drives acknowledge type 13.
- DDP-2. The drives' lines are named after ADAMTRM's signals (`GO_FORWARD` for GO FWD, `MOTION_SENSE_0` for drive 0's
  MSENSE), and port 1's values as the lines they set (`FAST_REVERSE_0 = WRITE_ENABLES | GO_FORWARD | STOP_1 |
  SPEED_SELECT`), so each value reads as which lines are high. A routine whose name a line took is named for what it
  does instead: the routines that would have been `GO_FORWARD` and `READ_DATA` are `START_FORWARD` and
  `READ_BLOCK`.
- DDP-3. A word variable's second byte is written as the first's name plus 1 (`HEADER_PLACE + 1`), except
  `NET_COUNT_LOW`, as in the printer's source.
- DDP-4. The timing padding stays as it is: `BRN *` (a 3-cycle instruction that never branches) and `NOP`s time
  the bit cells in `READ_BYTES` and `WRITE_BYTE`.
- DDP-5. What the code does that a reader might not expect is said where it happens: `WRITE_BYTE` shifts each byte
  out of memory, so writing empties the block buffer; a read's block stays named in `BUFFER_BLOCK` when its sum is
  wrong; `COMMAND_NO_PACK` stores `REQUESTED_DRIVE` back into itself; and the length of a data message isn't checked.
- DDP-6. As for the keyboard (KB-5), the Adam runs the data drives' dump, or this source's build without dumps; the
  debugger doesn't show it.
