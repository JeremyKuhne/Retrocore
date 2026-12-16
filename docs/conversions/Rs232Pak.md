# The Deluxe RS-232 Program Pak's terminal ROM: conversion log

`src/Retrocore.Machines.Coco/Roms/Rs232Pak.asm` and the seven `Rs232Pak*.asm` files it includes: the Deluxe RS-232
Program Pak's (26-2226) 4 KB terminal ROM, version 1.00.00, which assembles byte-identically to MAME's `coco_rs232`
dump, `deluxe_rs-232_program_pak_1983_26-2226_tandy.rom` (SHA-256 `25F3B915...4262F`). It was written in the maintained
style from the start, from a disassembly of the dump; no earlier source existed. Document cited: RS232PAK83, for
the menu's keys and modes and the program's start, in prose only.

## Sources

- No listing of the program was published, and the manual names none of its routines or RAM. Every name is the
  SDK's own, so no definition has `Also:`.
- The manual (the bibliography's RS232PAK83) gives the Protocol Menu's keys, settings and modes, the start with
  `EXEC &HC000`, and that the program does not return to the menu after a BASIC program is sent. The pak's schematic
  (Tandy drawing 8000148, on the Color Computer Archive beside the manual, checked but not cited by a source) gives CART
  as the 6551's IRQ and the ROM on CTS with twelve address lines, as MAME's `coco_rs232.cpp` has them.
- The terminal's escape codes, its identification `#RS5` and its DLE B packets are VIDTEX's, CompuServe's terminal
  protocol; the source describes what the code does with them rather than citing a protocol document.

## Decisions

- D1. One root, `Rs232Pak.asm`, with the program's description, the entry and the interrupt handler, and seven files
  in address order, each a subject: the equates, the menu's tables and the keyboard, the screen and escape codes, the
  packets and pages, the menu with the review and the printer, the BASIC and machine code transfers with the Modem
  II's dialing, and the keyboard, buffer and terminal loop.
- D2. The work area, which Y points into past its first 17 bytes, is the scope `Work` of offset constants
  (UPPER_SNAKE, as values), not a `.struct`: its fields run from -$10 to $53, and a structure cannot start below zero.
  Each file that uses it has `.using Work`.
- D3. The BASIC RAM and hardware it uses are Color BASIC's names from `ColorBasicEquates.asm`, which the root
  includes with `ColorBasicEntries.asm`, so their links resolve as in Disk BASIC. The bytes of page 1 it takes over
  are named for its use: `WorkPointer` (RVEC24's address) and `TerminalActive` (the high byte of SW2VEC's JMP address).
- D4. Routines entered part way are one `.proc` with the entries listed (`Escape::ReadCharacter` and `Next`,
  `ClearPage::Fill`, `PrintReceived::Send`, `SelectPage::AtAddress`, `SkipToPacketEnd::Check`,
  `ReceiveBasic::Reset`, `Terminal::CheckMode`). `PrintCharacter` returns through `ScreenToAscii::Done`, an RTS,
  as the original does.
- D5. Quirks are documented, not fixed: `ParseNumber` misses some overflows; a host's ESC G M picture ended by a
  control character other than ESC leaves semigraphics on, through the '4' `StartAcia` leaves in A; `Dial` sets the
  duplex from the word length, which after seven bits the menu neither shows nor steps; after the control key with
  BREAK the receiver's interrupt stays off; and two bytes at `$CFFE` are unused.
- D6. The menu's option records are written with an `Option` macro and `LabelOffset` for the labels, whose offsets
  count from `Labels`, the second character of `BasicProgramLabel`, as the program's `LEAX` does.
- D7. Words that are keys, BASIC's commands or the menu's text (CLEAR, EXEC, GO, LLIST, MODEM, ON, SCREEN, and Menu
  in "Protocol Menu") are excluded from `unlinked-name` file by file, since linking them would name BASIC's routines
  or the menu's proc where the text means the key or the word.

## Checks

- `CocoRomSourceTests.Rs232PakMatchesTheRom` pins the digest, and `Rs232PakMatchesTheDump` compares byte for byte
  when the dump is there.
- The editor's lint is clean (`CocoDocumentationIsCleanInTheEditor`, `EveryRepositorySourceIsCleanInTheEditor`).
- The machine runs the terminal from the source, or the dump when it is in the folder the Color Computer's dumps are
  looked for in
  (`CocoSerialTests.Rs232PakTerminalRunsFromItsRom`),
  and the debugger maps the ROM to the source (`Rs232PakRomDebugsAgainstItsSource`).
- A debugger run (a launch with `rs232Pak`, `checkContracts: "stop"` and the `contracts` exception filter, driven by
  `retro/key`) went through EXEC &HC000, each of the menu's settings, store and forward and the terminal with no
  finding; the same run with a false `Keeps: X` on `ShowText` stopped on it, so the check was live.
