# The Adam's ADAMnet master firmware: naming log

`src/Retrocore.Machines.Coleco/Roms/Master.asm`: the program of the master 6801 on the Coleco Adam's memory and I/O
board, MAME's `adam` set's `master rev a 174b.u6` (2K, `$F800`-`$FFFF`), an MC6801 in single-chip mode that runs
ADAMnet for the Z80 and reaches the Z80's RAM by DMA. It assembles byte for byte to that ROM
(`ColecoRomSourceTests`). Like [the keyboard's](Keyboard.md), [the printer's](Printer.md),
[the Data Pack's](DataPack.md) and [the disk drive's](Disk.md), its labels are **named but not yet converted** to
the maintained style ([ConvertingSources.md](../ConvertingSources.md)). Coleco documented none of the firmware's own
names, so they are the SDK's; the routines, tables and variables have doc blocks. Converting it, with a rename table
for the owner to review, is a later step.

## Sources and citations

- **ADAMTRM**: the master 6801 (2.1.2: single-chip mode, 2K of ROM, 128 bytes of RAM, 1 MHz) and the MIOC's DMA
  (2.1.2 and appendix 2, with BUSRQ in section 2's signal list); ADAMnet's messages (3.3), the checksum (figure 3-3)
  and the link speed (3.7); the DCB's fields (3.8, `DCB_CMD_STAT` to `DCB_NODE_TYPE`); and, from the EOS listing's
  equates, the PCB's fields (`P_COM_STAT`, `P_REL_ADDR`, `P_NUM_DCBS`, `P_SIZE`), the PCB's commands (`PCB_SYNC1` to
  `PCB_WAIT`, each answered with `$80` added, as the listing's `PCB_SNA+80H`-style comments and the firmware's
  MARK_DONE agree), the DCBs' commands (`DCB_STATUS` to `DCB_RD`), `MAX_DEV_ADDR` and `INIT_PCB_ADDR` (`$FEC0`). The
  listing's OCR gives `DCB_RD` as `06`; EOS's own calls and this firmware use 4, and the source says so. Its DCB
  equates ("general usage equates for use with DCB info") also name four of the results: `TIMEOUT` (`$9B`, which the
  source names so too), `CMND_FIN_STATUS` (`$80`, the source's `DONE`), and `KBD_NAK` and `PR_NAK` (`$8C` and `$86`,
  the keyboard's and the printer's refusals). The OCR garbles some of these (`B6H` for `$86`, `MAK` for `NAK`, an
  unreadable `$80`); the values are the firmware's, and EOS's own check of the status (`CP 080H`) agrees for `$80`.
  The source names those two `RECEIVE_REFUSED` and `READY_REFUSED`, after the step that yields them, and gives the
  listing's names in their docs. ADAMTRM doesn't say how the master's ports drive the DMA.
- **MC6801RM**: the 6801's registers and their bits, port 3's control and status register (`OSS`, `LATCH_ENABLE`:
  which access strobes OS3, and IS3's latch), and the serial interface's rate (`CC0`, E/16).
- **SDK**: every routine, label and variable name, and the other result codes' names, made for this source in the
  style of the disk drive's.
- The DMA lines come from Retrocore's own `AdamMasterPins` (ports 1 and 4 the address, port 3 the data, port 2's
  line 0 _DMA and line 2 _BWR, port 3's output strobe the access, a read latched by the input strobe), which phase 4
  derived from MAME's `adam.cpp` (BSD-3-Clause, copyright holder Curt Coder, credited in `AdamMachine` and
  THIRD-PARTY-NOTICES); the source's header names that. The firmware's own use of each line fits that wiring. No
  firmware listing or emulator source was read for this source itself.

## How it was done

1. **Finding the code.** The vectors and the Adam's tests, run with a scratch hook that recorded every address the
   6801 ran, gave the disassembler its entry points. The rest were found by reading: `NET_TRANSACTION`'s table of
   requests and its five entries, `NET_RESET` (only the PCB's reset and a DCB's reset reach it, which the tests
   didn't run), and two pieces of code nothing reaches, which set result `$99`. What is left as data is the
   requests' table, the unused `$FF` fill and the vectors.
2. **Naming.** Each routine, label, constant and variable, read from its code and checked against ADAMTRM, EOS's
   source (`SYNC`, `RELOC_PCB`, `SCAN_ACTIVE`, `READ_BLOCK`) and MC6801RM.
3. **Writing the source.** A script wrote the source from the disassembly, the names and the doc blocks; from here
   it is maintained by hand. Each step was assembled and compared with the ROM.

## Decisions

The IDs are MST.

- MST-1. The names follow the other firmware's rules (KB-1, KB-2, DSK-1): the SDK's, upper case with underscores,
  type 13 as `COMMAND_13`, and the requests' table and the vectors as `.dbyt`. The PCB's and DCBs' fields and
  commands keep ADAMTRM's names, so the source reads with EOS's listing: section 3.8's `DCB_` names for the DCB's
  fields, and the EOS listing's `P_` names for the PCB's (whose own `D_` names for the DCB's fields are the same
  offsets). The PCB command `PCB_WAIT` keeps its name, so the routine that runs it is `HOLD`.
- MST-2. A message's first byte is built at run time from a command constant (`COMMAND_STATUS`) ORed with
  `NET_ADDRESS`; the answers are compared by type alone, after `MESSAGE_TYPE`, so they are their own constants
  (`STATUS_TYPE`, `ACK_TYPE`, `SEND_TYPE`, `NACK_TYPE`), 8, 9, 11 and 12.
- MST-3. `DONE` (`$80`) is one constant for the three things it is: the bit set in a PCB's or DCB's command when it
  is done, a DCB's all-right status, and `NET_RESULT`'s all right (the EOS listing's `CMND_FIN_STATUS`, which names
  the all-right status). `$9B` keeps the listing's `TIMEOUT`. The other results are named for where they are set
  (`READY_`, `SEND_`, `RECEIVE_`, `CLEAR_`, `STATUS_`), and the DCB statuses the firmware makes itself
  (`LENGTH_MISMATCH`, `BUFFER_TOO_LONG`, `BAD_COMMAND`, `$E0` to `$E2`) are apart from them.
- MST-4. The DMA's port values are constants from the lines (`DMA_OUTPUTS`, `DMA_WRITE_LINES`), except
  `DMA_READ_LINES` (`$1E`), which also sets lines 1 and 3, inputs, so it is its own number with a doc that says so.
  The `LDD`/`LDX`/`LDS #0` that load several data direction registers at once keep their trick, with a comment for
  what each half sets: S is borrowed to clear P3DDR and P4DDR in one store, X P1DDR and P2DDR.
- MST-5. The two places `NET_RECEIVE_DATA` and `NET_SEND_DATA` copy `DMA_WRITE`'s and `DMA_READ`'s steps inline keep
  them as they are, with a heading naming the routine they copy.
- MST-6. What the code does that a reader might not expect is said where it happens: `NET_SEND_DATA` sends without
  taking back the bytes' echoes (only `COMMAND_13`'s and the checksum's are), and a timeout there leaves the byte on
  the stack, so `NET_SEND`'s return goes astray; a length of 0 sends or receives 65,536 bytes; `READ_CHARACTERS`
  takes the device's message whatever its length, so it can run past the buffer; an error status counts down the
  DCB's retries and leaves the DCB to run again (`SET_DCB_STATUS`), `LENGTH_MISMATCH` included, though `BAD_COMMAND`
  is set at once; a block device's
  read or write needs `DCB_BUF_LEN_LO` to be exactly `DCB_MAXL_LO`; `PCB_WAIT` repeated without `DONE` isn't answered
  again; and `IDLE_REQUEST` leaves `NET_RESULT` as it was, unless the transaction's restart set an error.
- MST-7. As for the keyboard (KB-5), the Adam runs the dump, or this source's build without dumps; the
  debugger doesn't show it.
