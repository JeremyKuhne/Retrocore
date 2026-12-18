# The Adam's disk drive firmware: naming log

`src/Retrocore.Machines.Coleco/Roms/Disk.asm`: the program of the 6801 in the Coleco Adam's disk drive, MAME's
`adam_fdc` set's `adam disk u10 ad 31 rev a 09-27-84.u10` (4K, `$F000`-`$FFFF`, with the program in the upper half
and the lower half blank), an MC6801 in mode 2 with a WD2793 and 1K of external RAM. It assembles byte for byte to
that ROM (`ColecoRomSourceTests`). Like [the keyboard's](Keyboard.md), [the printer's](Printer.md) and
[the Data Pack's](DataPack.md), its labels are **named but not yet converted** to the maintained style
([ConvertingSources.md](../ConvertingSources.md)). Coleco documented none of the firmware's names, so they are the
SDK's own; the routines, tables and variables have doc blocks. Converting it, with a rename table for the owner to
review, is a later step.

## Sources and citations

- **ADAMTRM**: ADAMnet's messages, the status message's transmit code (block mode), the device numbers (4 and 5 for
  the disk drives) and the 1K block. ADAMTRM describes neither the disk drive's board nor its status codes; the codes
  0 to 4 are those EOS gives the data drives (TEST_TAPE), which the firmware uses with the same meanings.
- **WD279X**: Western Digital's WD279X-02 data sheet (1984 Storage Management Products Handbook, pages 111 to 136;
  its text is in the plans repository, `RetroCore/assets/docs/coleco/wd279x-data-sheet.txt`): the registers and how
  A0 and A1 select them, the commands and their flags (table 1), the stepping rates at 1 MHz (table 3), the status
  bits (table 4), INTRQ and DRQ, ENP, and WRITE TRACK's double-density bytes (`$F5`, `$F7`, the gaps).
- **MC6801RM**: the 6801's registers and their bits, mode 2 (figure 2-1: internal RAM, no ROM, a multiplexed bus,
  port 4 the high address lines) and its memory map (figure 2-10: `$04`-`$07` off the chip), and the RAM control
  register.
- **SDK**: every routine, label, constant and variable name, made for this source in the style of the keyboard's.
- The bus addresses come from what the firmware does at each (status read in NMI, commands written at `$1800`, the
  track, sector and data registers written at `$3800`, `$5800` and `$7800`, blocks received at `$0400` and sent from
  `$1400`, and a load at `$6C00`/`$7C00` on each DRQ whose value is thrown away), read with WD279X's register select:
  A11 selects the WD2793, A13 and A14 are its A0 and A1, A10 the RAM, and A12 the direction. The port lines the
  firmware reads or sets by what they do (the no-disk line it polls with DRQ, DRQ itself, the motor) come from its
  use. ENP on port 1 line 1 is inferred: the firmware sets it from track 18 in, as write precompensation is, and the
  source says so. What the firmware can't show, which of port 1's lines 4, 5 and 7 are the side select, the drive
  select and SW3, and that line 3 is _DDEN, is from Retrocore's own `AdamDiskPins`, which phase 6 derived from MAME's
  `fdc.cpp` (BSD-3-Clause, copyright holder Curt Coder, credited in `AdamDiskController` and THIRD-PARTY-NOTICES);
  the source's header names that. The bus map was checked against `AdamDiskBus` (the same origin) and agrees. No
  firmware listing or emulator source was read for this source itself.

## How it was done

1. **Finding the code.** The vectors and the Adam's tests, the disk drive's CP/M boot among them, run with a scratch
   hook that recorded every address the 6801 ran, gave the disassembler its entry points. The rest were found by
   reading: the network's steps, `NMI_RETURN`'s targets (each command's continuation), the two routines that only
   a jump or a fall-through reaches, and `FORMAT`, which no test runs. What is left as data is the blank lower half,
   a byte before `NET_INTERRUPT`, the network's steps, the status message and an unused byte after it,
   `SECTOR_SKEW`, the unused `$FF` fill and the vectors.
2. **Naming.** Each routine, label, constant and variable, read from its code and checked against ADAMTRM and
   WD279X.
3. **Writing the source.** A script wrote the source from the disassembly, the names and the doc blocks; from here
   it is maintained by hand. Each step was assembled and compared with the ROM.

## Decisions

The IDs are DSK.

- DSK-1. The names follow the keyboard's and the Data Pack's rules (KB-1, KB-2, KB-4, DDP-1): the SDK's, upper case
  with underscores, type 13 as `COMMAND_13`, and the network's steps and the vectors as `.dbyt`. The drive's address
  is a variable (`NODE`, 4 or 5 from SW3), so a message byte is its type ORed with `NODE` at run time
  (`LDAA #RESPONSE_ACK`, `ORAA NODE`). The disk drive acknowledges type 13.
- DSK-2. The WD2793's registers are named for the register and direction the firmware uses (`FDC_STATUS`,
  `FDC_COMMAND`, `FDC_TRACK`), its commands and flags after WD279X's (`SEEK_COMMAND | VERIFY | STEP_20_MS`), and the
  two transfer windows for what a read there does (`DATA_TO_RAM`, `RAM_TO_DATA`).
- DSK-3. The values SEEK, READ_SECTOR and WRITE_SECTOR give back are constants of their own (`RESULT_OK` to
  `RESULT_NO_DISK`), apart from the drive's status codes (`OK` to `WRITE_PROTECTED`), since the two differ: 3 is a
  read's bad data or a write's write-protect (`RESULT_BAD_DATA`, `RESULT_PROTECTED`), and `READ_FAILED` and
  `WRITE_FAILED` map them to status codes.
- DSK-4. The two blocks a write treats specially are constants by their block numbers, `READY_BLOCK` (`$CA53`) and
  `FORMAT_BLOCK` (`$FACE`); the code compares `REQUESTED_BLOCK`'s first two bytes, low byte first, as a big-endian
  word, so the compare is written `CPX #(<FORMAT_BLOCK << 8) | >FORMAT_BLOCK`.
- DSK-5. The chip's blank lower half is a `.res $0800, $FF` before the program, so the source assembles to the whole
  4K chip at `$F000`, as AdamRoms loads it.
- DSK-6. What the code does that a reader might not expect is said where it happens: a read or write for drive 1 is
  dropped and, if a byte came during NET_RETURN's DROP_ECHO wait, leaves the receive interrupt off until the drive is
  powered on again; with no disk a read or write runs again and again until one is put in; `LOCATE` uses only the
  block number's low ten bits, so blocks 1024 apart are the same; SEEK's own status isn't checked; a bad checksum on
  a received message sets drive 0's status to NOT_FOUND, whichever drive it was for; `COMMAND_NO_DISK` names the
  requested block as the buffer's, though after a read it isn't there; `CHECK_FORMAT_BLOCK` stores `REQUESTED_BLOCK`
  more than once; the second half of a read loads `TRACK` for nothing; `STATUS_SENT` is never read; and `MOTOR_OFF`,
  `SET_NO_DISK`, `COMMAND_DONE_DRIVE_1` and `IGNORE_NMI` are never reached.
- DSK-7. As for the keyboard (KB-5), the Adam runs the disk drive's dump, or this source's build without dumps; the
  debugger doesn't show it.
