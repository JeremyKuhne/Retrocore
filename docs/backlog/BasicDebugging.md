# Backlog: debugging BASIC programs

Status: **Disk images and Color BASIC's tapes left.** AppleSoft, Integer BASIC,
Apple-1 BASIC, Level II, Level I, Color BASIC on the CoCo 1, 2 and 3, Business BASIC, PET BASIC, BBC BASIC and MBASIC are done, each with some or
all of: the library ([`Retrocore.Basic`](../../src/Retrocore.Basic)), the command line, the machine-program editor
with import and export, the language support, the BASIC thread, BASIC variables, and workspace files with labels and
the `basic` launch. The [extension README](../../extension/README.md) describes them. Each dialect is a class
behind one interface (`BasicDialect`), so the steps below add a dialect and a file source without changing the
debugger or the editor.

## Level I

Level I BASIC, on the Model I and the Model III, has its dialect (`Level1Dialect`), the machine-program editor with
import and export of listings and its tapes, the language support, the BASIC thread and its variables, from the
symbols of [`Level1.asm`](../../src/Retrocore.Machines.Trs80/Roms/Level1.asm)'s build for each model, and the
`basic` launch of a `.level1.bas` file, in Start Machine and the Machine view too, where a file that names its
dialect keeps the ROM whose BASIC that is.

## Disk images

Import and export of programs as files on disk images, once the media library writes them
([the media manager](MediaManager.md), phase 3, and phase 7 for TRSDOS 2.3 and NEWDOS/80):

| Machine | Files |
| --- | --- |
| Apple II family | AppleSoft and Integer BASIC files on DOS 3.3 and ProDOS disks |
| Model I | Disk BASIC files on TRSDOS and NEWDOS/80 disks |

The **Import** and **Export** commands gain a disk image as a source and a destination, beside text listings,
tokenized files and tapes.

## Color BASIC

The Color Computer 1 and 2's Color, Extended and Disk Extended Color BASIC get what Level II has: the program as a
document behind the panel's BASIC button, import and export, the BASIC thread with its stops, steps, GOSUB frames
and variables, the `basic` launch, and language support. Their ROMs are SDK sources
([`ColorBasic.asm`](../../src/Retrocore.Machines.Coco/Roms/ColorBasic.asm), `ExtendedBasic.asm` and
`DiskBasic.asm`), so the hooks are named from them. The CoCo 3's Super Extended BASIC has them too, from its ROM's
sources, `Coco3.asm` and the CoCo 3's build of the others ([CocoRomSources.md](CocoRomSources.md), stage 4).

**Status:** steps 1-3 built 2026-11-12, awaiting review. Two things the plan did not foresee: a string's descriptor
has a spare byte before its address, and a string array's elements are five bytes; and a GOSUB takes seven bytes of
the stack, its entry over the statement loop's return, which RETURN returns through. Cassette import and export
(decision 6) are still to do.

### Decisions

1. **One dialect, `colorbasic`, at three levels.** The three BASICs share one token table, each adding to it: Color
   BASIC's commands from `$80` and functions from `$FF $80`, Extended BASIC's after them, and Disk BASIC's after
   those. A machine crunches with the words its ROMs know, so a word Disk BASIC adds stays text on a machine
   without the disk controller, as the ROM leaves it. Files are `.colorbasic.bas`, and the display name follows the
   ROMs: Color BASIC, Extended Color BASIC or Disk Extended Color BASIC.
2. **Two-byte function tokens.** `BasicDialect` learns a prefix byte (`$FF`) for a second keyword table, for
   crunching, listing and the language support. The other dialects have none.
3. **Big-endian memory.** The 6809 keeps line links, line numbers, pointers and string addresses high byte first.
   `BasicDialect` says its byte order, and the program, variables, current line and the BASIC thread's stack reads
   follow it.
4. **Statements start at `GONE2`.** Color BASIC's own loop, Extended BASIC's `XVEC20` and Disk BASIC 1.1's `DVEC20`
   all run each statement through it, so one breakpoint serves all three. The prompt is `OKPRMT`, the stops are
   `STOP`, `END`, BREAK and running off the program's end, and errors are taken at `ERROR` with B's code, named from
   the three ROMs' error tables. Color BASIC has no `ON ERROR`, so no error is handled.
5. **Variables as AppleSoft's.** Color BASIC keeps AppleSoft's layout: two name bytes, then a five-byte number or
   a string descriptor, and arrays with their sizes; only the byte order differs.
6. **Tapes later.** Import and export start with text listings and the crunched program image; `CSAVE`'s cassette
   blocks follow as their own step, with the media library.

### Steps

1. **The dialect and the program:** the token tables, crunching as `CRUNCH` does, listing as `LIST` does, the
   byte order, and the program document behind the BASIC button, with import and export of listings. Tests round-trip
   programs through the ROMs from source, typed in and read back.
2. **The BASIC thread:** `BasicRom` from the SDK's symbols, statement breakpoints, steps, GOSUB frames and FOR
   loops from BASIC's stack, errors, and the variables view. `tools/Test-CocoDap.mjs` debugs a program.
3. **The `basic` launch and language support:** `.colorbasic.bas` files launch on a CoCo 1 or 2, with highlighting,
   diagnostics, hover and completion from `Keywords.txt`, as Level II has.

### Super Extended Color BASIC

**Status:** built 2026-12-05. The CoCo 3 gets what the CoCo 1 and 2 have: the BASIC thread, the program document,
variables and `basic` launches of `.colorbasic.bas` files.

7. **Hooks in RAM.** The CoCo 3's start-up copies its ROM into the RAM under it, patches the copy (`PATCHTAB` in
   `Coco3.asm`) and switches the ROM out. The copy keeps the ROM's addresses, so the hooks are the CoCo 3 build's
   symbols of `ColorBasic.asm` and `ExtendedBasic.asm`; `GONE2`, `STOP` and `END` are not patched, and `OKPRMT` and
   `ERROR` are patched to jumps, which a breakpoint at their first instruction still sees. While BASIC's own map is in
   place (blocks `$3C-$3F` at `$8000`), that RAM counts as the interpreter's, for Step Into's machine-code check.
8. **The tokens.** `CRUNCH20` searches Super Extended BASIC's table after Disk BASIC's, or after Extended BASIC's
   without it, always from `$E2` for its 23 commands and `$FF $A9` for its 5 functions, after Disk BASIC's last
   function, `$FF $A7`, leaving `$FF $A8` empty. `colorbasic` names every word, the CoCo 3's too; a CoCo 3 crunches
   its own words, with Disk BASIC's only when the controller is fitted, and the tokens between are empty.
9. **ON ERR and ON BRK.** `ERROR20` sends an error in a running program to ON ERR's line, so the error is handled.
   ?HR and ?HP are Super Extended BASIC's errors, codes 76 and 78. ON BRK takes BREAK before `STOP`, so the program
   does not stop. Putting BASIC at its prompt turns both off and clears ERNO and ERLIN, as `RSTSTK20` does.
10. **A missing trap line.** A missing ON ERR or ON BRK line raises ?UL ERROR in the line that set it, from
    `ONTRAP_UL`, which jumps into ERROR past its hook; the BASIC thread stops for it at `ONTRAP_UL_RAISE`, the jump, as
    an error no handler takes (`BasicRom.UnhookedError`). It is the only path in the four BASICs that raises an error
    past ERROR's entry.
