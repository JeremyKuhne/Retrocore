# The Apple II Monitor: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Monitor.asm` and its subject files in `Monitor/`: one source for the 1978
Monitor, the Autostart Monitor, the original and Enhanced IIe's, the IIc's four and the IIc Plus's, chosen by
`MONITOR`, `ENHANCED` and `ROM_VERSION`. Documents cited: A2RM78, A2RM79 (the Apple II Reference Manuals), IIEROM82
(the IIe ROM listings), IIETRM85 (the IIe Technical Reference Manual), IICREF84 (the listing in the Apple IIc
Reference Manual), IICTRM89 (the Apple IIc Technical Reference Manual), UNKN. `Monitor.asm` asserts the values its
digests check.

| Build | `MONITOR` | Other switch |
| --- | --- | --- |
| Apple II (1978) | 0 | |
| Autostart, Apple II Plus (1979) | 1 | |
| Apple IIe | 2 | `ENHANCED` 0 |
| Enhanced Apple IIe | 2 (default) | `ENHANCED` 1 (default) |
| Apple IIc, the original ROM | 3 | `ROM_VERSION` `$FF` (default) |
| Apple IIc, UniDisk 3.5 ROM | 3 | `ROM_VERSION` 0 |
| Apple IIc, memory expansion ROM | 3 | `ROM_VERSION` 3 |
| Apple IIc, revised memory expansion ROM | 3 | `ROM_VERSION` 4 |
| Apple IIc Plus | 3 | `ROM_VERSION` 5 |

1. Every name is renamed to the style, including Apple names that already fit (`HOME` is `Home`); the old name goes
   in `Also:`. LOC1 and CV wait for DOS, and the firmware's entry equates for the firmware (7).
2. The lo-res graphics family is the scope `LowRes`.
3. Apple labels nothing references (PRBL3, INITAN, SETPG3, RTS4C, VFYOK, RESTR1, MD3) stay as named locals with
   `Also:`: a label with a documented name is kept.
4. Locals that jump on to a firmware routine are `ToFirmware`, not `CallFirmware`.
5. Names are cited only from documents in hand, and only names checked against each document's listing: A2RM78 the
   Apple II Monitor, A2RM79 that and the Autostart Monitor, IIEROM82 the original IIe's, IIETRM85 the Enhanced IIe's.
   A routine that descends through the builds is one lineage (the owner's decision): each of its definitions, even
   one written per build, cites every document that names the routine in any build, so CLEOLZ (the Apple II's
   spelling) and CLREOLZ (the IIe's) are on every build's ClearLineFrom. A document whose builds lack the routine is
   not cited (STEP and BRANCH have no IIe document).
6. Names that may be this source's own (MEMFIND, MINIASM, TITLE2E, RDKEYHOOK ...) stay in `Also:` as UNKN;
   XGOTOCX (IIEROM82) and DOCOUT1 (IIETRM85), which the IIe listings give, cite them. Obviously generated numbered
   locals (`GETLN_1`, `CLREOP_2`) are dropped with no `Also:`.
7. The firmware's entry equates (B_FUNC, BASICIN, IRQHANDLER ...) waited for the firmware conversion (since done).
8. Families spread through the ROM are continued scopes: `Commands`, `Startup`, `Stepper` (the 1978 STEP's
   stepping; TRACE is `Commands::Trace`), each later piece `.scope X continued` with a plain comment saying which part.
9. Widely called documented entry points are top level (SetKeyboard, SetScreen, GetLine, ReadHexNumber); family
   scopes hold what is internal to them.
10. Where builds differ only in places, the routine is one `.proc` with `.if` inside it (the owner's D5), so the
    source shows what each version changed: Decode, GetLine, Echo, SetHook and ReadKey. Return, the same in every
    build, is written once between the per-build cassette code, and again in the IIc's, whose order differs. The
    routines that differ throughout (the IIe's calls into its firmware, the Enhanced IIe's cassette stubs, the Apple
    II's TRACE and STEP) are a `.proc` per build under `.if`. Both IIes' ClearToEndOfLine and ClearLineFrom have one
    shape, but the original IIe flips the carry, keeps the column at $1F instead of BAS2L and leaves through Scroll's
    firmware call instead of KeyboardIn's, so an `.if` would sit on most lines; they stay a `.proc` per build.
11. VLINEZ is a scope-level label `LowRes::NextVerticalRow`, shared by the family's routines.
12. SLOTRTS on the original IIe is `Commands::UserText` (Control-Y runs the text bytes and falls into USR), and on
    the Enhanced IIe `SelectSlotRom`; the Apple II and Autostart Monitors have none.
13. The Enhanced IIe's `CompareSlot3Rom` is a top-level proc outside `Disassembler`, which continues after it.
14. The disassembler's addressing-mode enum's members are full words (ZERO_PAGE_X, INDIRECT_INDEXED).
15. RESET is `Startup::Reset` (Also: RESET); `ResetToMonitor` mentions the 1978 listing's RESET in prose only.
16. GETLN1 is `GetLine::NoPrompt` (Also: GETLN1); the source's GETLN_1 spelling is dropped.
17. INSDS2 is `Disassembler::Decode::Opcode` ($F88E), where DOS's relocator, the Apple II's Integer BASIC
    mini-assembler and Programmer's Aid, and the Enhanced IIe's firmware call it with the opcode in A; `Decode`
    ($F88C) loads the opcode first.
18. Top level is for the I/O everything uses; subsystem routines stay in their families even when programs call
    them (LowRes::Plot, Disassembler::PrintInstruction, Cassette::WriteHeader, Startup::PowerUp).
19. `Commands` is one scope in nine pieces on the Enhanced IIe and in the IIc's later ROMs, and eight in the other
    builds.
20. `Escape` opens under an `.if` per build: in the 1978 build empty in Screen.asm, in the others in Registers.asm,
    each opening with the scope's `;;` block; later pieces are `.scope Escape continued`.
21. No per-line address comments: each documented entry point states its address once (per build where they
    differ) and `.assert`s it.
22. Both models' SLOTRTS definitions keep `Also: SLOTRTS`; the tools resolve an old name to the definition the
    build assembles.
23. The IIe's escape-key reader is `Escape::ReadEscapeKey`, so `ReadKey` always means the top-level routine; for
    the same reason lo-res's row address is `LowRes::RowAddress` and line input's backspace `GetLine::TakeBack`.
24. More of the IIe listings' Apple names are in `Also:`. On the Monitor's own routines: 10 only the 1985 listing
    gives (IIETRM85: NEWBREAK, FUNCEXIT, RETCX1, NNBL, TSTROM ...), three the 1982 listing gives (IIEROM82: the
    original IIe's FUNCEXIT, SNIFFIRQ, and IORTS in every build), and F8VERSION from both. On the firmware entry
    equates (item 7): the 1985 listing's IRQFIX, XHEADER, WRITE2, XREAD and DOINST. `IORTS` ($FF58) is
    `SaveRegisters::Return`.
25. The IIc's Monitors are `MONITOR` 3 of this source, not a source of their own: most of the routines are the IIe's,
    in the same places. A routine that the IIc writes throughout in another way is a `.proc` in one of the
    `Monitor/Apple2c*.asm` files, and one that differs in places has an `.if` inside it (10).
26. `ROM_VERSION` is the byte at $FBBF, by which Apple tells programs to know the ROM, so $FF is the first ROM's and
    0 the second's. The four later ROMs differ from each other in few places, so most `.if`s ask only for $FF or not.
27. IICREF84 is the only listing of a IIc ROM that was found, and it is of the first ROM. A lineage (5) that the IIc's
    Monitor continues cites it for each of the ROM's names in its symbol table; the page-zero equates shared with the
    IIe's sources don't cite it, but for MACSTAT. What only a later ROM has (the reset of the IIc Plus's accelerator,
    the machine's state among the registers shown, the switches to the second bank) has this source's own names, and
    no `Also:` but the bank switch's ROMBANK (IICTRM89). Two of the listing's names are only in comments: BELL1, which
    it moves from RingBell's start ($FBD9, its CHKBELL) to the tone at $FBDD, as one old name can't reach two places;
    and RESET.X, which isn't a name here.
28. The later ROMs' command table has an entry for Q that no document gives: it runs from the second byte of
    `Commands`' instruction at $FE00. The table's comment says so, and the bytes stay.
