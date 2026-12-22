# CP/M 2.2 for the Kaypro II: source log

`src/Retrocore.Machines.Kaypro/Roms/Cpm/`: the system on the first tracks of Kaypro's CP/M 2.2 disk. Four roots assemble
byte for byte to the disk's records (`KayproCpmTests`):

| Root | Where it runs | On the disk | What it is |
| --- | --- | --- | --- |
| `KayproBootRecord.asm` | Nowhere (the ROM reads it to `$FA00`) | Record 0 | Where the system loads, where it starts and how many records it has |
| `Ccp.asm`, with `CcpCommands.asm` | `$E400-$EBFF` | Records 1-16 | Digital Research's command processor, the CCP |
| `Bdos.asm`, with five modules | `$EC00-$F9FF` | Records 17-44 | Digital Research's BDOS, which programs call at `$0005` |
| `KayproBios.asm` | `$FA00-$FBFF` | Records 45-48 | Kaypro's BIOS, which the BDOS calls |

The records are counted from track 0's first, 40 to a track; the directory's 16, the first 16 of track 1, are left out.
`CpmEquates.asm` has what the parts share: page zero, the BDOS's functions, the file control block and where each part
lies.

The sources were written in the maintained style, so there is no earlier version and no rename table.

## Sources

- **The disk**: Kaypro's CP/M 2.2 system disk for the 81-149 ROM. It is not in the repository; the digests are in
  `KayproCpmTests`, and `RETROCORE_KAYPRO` names the folder with `cpm22-rom149.img` that the comparison reads.
- **DRICPM22**: Digital Research's CP/M 2.2 sources ([Bibliography](../Bibliography.md)). The CCP and the BDOS are its
  `os2ccp.asm` and `os3bdos.asm`, with new names and comments; the BIOS's routines have the names of its skeletal BIOS,
  `cbios.asm`, in `Also:`. The owner of CP/M permits its use and distribution
  ([THIRD-PARTY-NOTICES](../../THIRD-PARTY-NOTICES)).
- **CPM22OSM**: the CP/M manual, for the functions' names and contracts, the BIOS entries' names in capitals, the
  logical devices and the file control block.
- **`Kaypro2.asm`**: the SDK's source of the monitor ROM, which does most of the BIOS's work.
- Kaypro's own source is not published, and no one else's listing of its BIOS was read.

## How it was done

1. **Comparing with Digital Research's source.** `os2ccp.asm` and `os3bdos.asm`, assembled at the Kaypro's addresses,
   match the disk except in the six bytes described [below](#where-the-disk-differs-from-digital-researchs-source).
2. **Writing the CCP and the BDOS** in the style, from that source and the manual, and assembling after each routine
   against the disk's bytes.
3. **Working out the BIOS** from the disk's code, with the ROM's entries it calls and the manual's contracts.
4. **Running it.** `SourceBuiltDiskBoots` boots a disk with nothing on it but the four roots' bytes, and saves, lists,
   renames, types and erases files.

## Decisions

The IDs are CP.

- CP-1. Four roots, not one. The CCP and the BDOS each have their own `open`, `search` and other labels in Digital
  Research's source, and an old name can be cited once in an assembly. The parts also meet only at fixed addresses, and
  another machine's CP/M can use the CCP and the BDOS without Kaypro's BIOS.
- CP-2. `CCP_BASE` places all of them. `CpmEquates.asm` gives the Kaypro's, `$E400`, unless a root defines it first.
- CP-3. Names are the SDK's, and Digital Research's are in `Also:`. The functions' names are the manual's, in
  `BdosFunction`; `CpmBdos` has the same list for the debugger, and a test compares the two.
- CP-4. Digital Research's `$` in a name (`get$block`) means nothing to its assembler, so `Also:` has the name without
  it. Its names for registers (`arech` and the others in `seek`) are not kept: the comments say what each register
  holds. Nor are its CCP's names for the fields of its two FCBs (`submod`, `subrc`, `subcr` and `comrec`), which are
  `FileControlBlock`'s.
- CP-5. The file control block is a `.struct`, `FileControlBlock`, and the directory's entry is its first 32 bytes.
- CP-6. The manual's names of the BIOS's entries (BOOT, SELDSK) are in comments, not `Also:`, as in
  [SoftCard's log](SoftCard.md) (SC-9): the ROM has entries of the same names.
- CP-7. The ROM's entries are the `Rom` enum, by the low byte that `CallRom` takes, each linked to its routine in
  `Kaypro2.asm`.
- CP-8. What was meant to be changed on the disk (the IOBYTE, whether writes go to the disk at once, the baud rate and
  the arrow and keypad keys' characters) has its own section, with labels for each.

## Where the disk differs from Digital Research's source

- The first byte of the CCP's command buffer is 0, and a space in the source. The CCP leaves a 0 there after an empty
  command, so the disk's system was probably saved from a running one.
- Five bytes of the BDOS's write (`$F6D2`, `WriteFileRecord::CheckUpdate`). The source marks an FCB as changed only
  when a write gives the file a new block or makes the extent longer. The disk has two `NOP`s and a load of HL that
  nothing uses in place of the test, so every write marks it, and closing the file always writes its directory entry.
  The load's operand is the CCP's address, which looks like a patch to `LD HL,0` that the program that builds a system
  for a memory size relocated as it would the jump that was there.

## What the code does that its documents don't say

- Function 6 with `$FE` calls the BIOS's console status but returns 0 to the program whatever it is. The manual lists
  only `$FF` and a character.
- The BIOS turns the drive motors off after 256 calls of its console status with no read or write between them, and
  whenever a program waits for a key. The BDOS asks for the status as functions 2 and 9 print.
- A warm boot that can't read the system tries again for ever.
- With the list device UL1:, output goes to the serial port, but the list status is never ready, so a program that
  waits for the status prints nothing.
- The BIOS changes the Z80's other DE and AF when it calls the ROM, so a program loses what it kept there.
- SAVE never says that it couldn't close its file. The CCP's call of the BDOS adds one to the result, so that an error's
  `$FF` is 0, and SAVE adds one again before it tests for 0.
- `REN B:NEW=O?D` leaves the prompt on B:. The question mark is an error, which goes back to the drive the last name
  parsed had, and that was none.
- A function that logs a drive in, as the first to use it does, leaves `$FF` as its result when the user has a file
  there whose name starts with a dollar sign. That is how the CCP learns of a SUBMIT file, but a sequential read or
  write of another drive's file, within an extent, then returns it too, the write without writing. A program that
  opens its files first doesn't see it, unless it resets a drive.
