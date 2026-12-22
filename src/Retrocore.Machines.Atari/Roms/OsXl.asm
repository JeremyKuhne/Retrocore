;; ATARI XL AND XE OPERATING SYSTEM ($C000-$FFFF)
;;
;; The operating system of the Atari 1200XL, 600XL, 800XL, 65XE, 130XE and 800XE: a 16K ROM at $C000-$FFFF, but for the
;; page of the hardware's registers, with the floating point package in it. It does most of what the 400's and 800's
;; does (Os.asm), of whose rev. B most of its routines are a copy, and adds the RESET key's start-up, the self-test,
;; HELP and the function keys, fine scrolling, an international character set, devices on the parallel bus and handlers
;; that load from their peripherals. It has no blackboard mode, right cartridge or controller ports 3 and 4. The ROM is
;; in parts, each in its own file in OsXl unless another folder is named, in the order they sit in the ROM, at the
;; 800XL's addresses, which other builds move a little and the 1200XL's revision 10 puts in another order; the 1200XL's
;; and revision 3's own parts are after them:
;;
;; - Interrupts.asm ($C000-$C28F): the first half's identity, the IRQ and NMI handlers, the vertical blank and SETVBV.
;; - Reset.asm ($C290-$C6A2): the start-up, warm and cold, and the boots.
;; - Disk.asm ($C6A3-$C744): the resident disk handler, DSKINV.
;; - HandlerLoader.asm ($C745-$C8FB): the relocating loader of the peripherals' handlers.
;; - ParallelDevices.asm ($C8FC-$CA28): SIO and CIO for devices on the parallel bus.
;; - SelfTestText.asm ($CA57-$CBF0): the self-test's text, with ScreenCodes.asm's macros.
;; - HandlerChecksum.asm ($CBF1-$CBFF): a loaded handler's checksum.
;; - InternationalCharacterSet.asm ($CC00-$CFFF): the 128 characters with accented letters.
;; - SelfTest.asm ($D000-$D7FF): the self-test, which runs at $5000.
;; - FloatingPoint/Conversion.asm, Arithmetic.asm and Functions.asm ($D800-$DFFF): the floating point package, as in the
;;   400 and 800 (FloatingPoint.asm), except that LOG and LOG10 of 0 are errors.
;; - Os/CharacterSet.asm ($E000-$E3FF): the 400's and 800's 128 characters.
;; - Vectors.asm ($E400-$E4C0): the handlers' vector tables and the documented jump vectors.
;; - Cio.asm ($E4C1-$E738): CIO.
;; - PeripheralHandlers.asm ($E739-$E95B): the polls for peripherals' handlers, and the chain of those loaded.
;; - Sio.asm ($E95C-$EE10): SIO, the serial bus and the cassette's records.
;; - SioTimes.asm ($EE11-$EE1C): SIO's times for each video standard.
;; - Tables.asm ($EE1D-$EEBB): the display modes' tables.
;; - HandlerNames.asm ($EEBC-$EEF8): HATABS's additions.
;; - HandlerPoll.asm ($EEF9-$EF25): an open's poll for a device that HATABS doesn't have.
;; - HandlerPut.asm ($EF26-$EF6D): the PUT BYTE that loads its handler.
;; - Editor.asm ($EF6E-$F2F7): the display handler's open and the screen editor's get and put.
;; - Keyboard.asm ($F2F8-$F3DF): the keyboard handler, K:.
;; - ControlCodes.asm ($F3E0-$F564): the screen editor's control characters.
;; - Screen.asm ($F565-$F9AE): the display handler's and screen editor's shared routines.
;; - Draw.asm ($F9AF-$FB03): DRAWTO and FILL.
;; - KeyboardTables.asm ($FB04-$FC18): the control codes and the keyboard's definitions.
;; - KeyboardInterrupt.asm ($FC19-$FCDA): the keyboard interrupt, and fine scrolling's.
;; - Cassette.asm ($FCDB-$FE98): the cassette handler, C:.
;; - Printer.asm ($FE99-$FF72): the printer handler, P:.
;; - Checksum.asm ($FF73-$FFEA): the ROM's checksums.
;; - RomEnd.asm ($FFEE-$FFFF): the second half's identity and the 6502's vectors.
;; - HandlerAtOpen.asm ($CA29-$CA56): the loading of a peripheral's handler at an open; revision 11's is in Vectors.asm.
;; - Logo.asm: the 1200XL's logo, in the place of ParallelDevices.asm, or in revision 10 after KeyboardInterrupt.asm.
;; - SelfTestBanks.asm: revision 3's test of the RAM and the 130XE's extra memory, in SelfTest.asm.
;; - SelfTestTextPlaces.asm: the places of the self-test's texts, in SelfTest.asm, or revision 3's Vectors.asm.
;;
;; VERSION selects the build, and is the revision the ROM gives itself, though the 1200XL's came first:
;;
;; - VERSION_1200XL_FIRST: revision 10 (co60616a and co60617a), the 1200XL's first.
;; - VERSION_1200XL: revision 11 (co60616b and co60617b), the 1200XL's.
;; - VERSION_600XL: revision 1 (co62024), the 600XL's.
;; - VERSION_800XL, the default: revision 2 (co61598b), which the 800XL, 65XE and 130XE have.
;; - VERSION_800XE: revision 3 (c300717), the 800XE's.
;;
;; Revision 11 changed revision 10 in these ways:
;;
;; - Many of the routines are in another order.
;; - The logo has the trademark's sign, and draws in graphics mode 6 with only the keyboard's interrupt on, on a screen
;;   below $4000, where revision 10 draws in mode 7 below RAMTOP. IRQs wait while its rainbow runs.
;; - CTRL+F4 swaps CHBAS with CHSALT, so that a program can choose the other character set, and doesn't repeat.
;;   Revision 10 has no CHSALT.
;; - The close of the screen ends fine scrolling, which revision 10 leaves on.
;; - The reset waits before it looks for a power-up, and a warm start after the screen editor has failed to open gives it
;;   back the memory below APPMHI (DERRF).
;; - Attract mode dims the text in a critical section too.
;; - A screen open that fails keeps its status in DERRF rather than on the stack, and two hooks are gone: a definition
;;   for a key that stops the machine (`KEYDEF_GONZO`), and a text window for GRAPHICS 0 (`DISPLAY_SPLIT_TEXT`).
;; - $EF6B has a JMP to the cassette's open for reading, past its beep, for programs that call it at rev. B's address.
;;
;; Revision 1 changed the 1200XL's in these ways:
;;
;; - It has the parallel bus, whose handlers replace the logo. With nothing to run it goes to the self-test at once.
;; - It has the built-in BASIC, which OPTION held at power-up turns off.
;; - A fault that the start-up finds always leads to the self-test. The 1200XL looks for its jumper J1 first, and its
;;   ROM test always finds one (<COLD_START>), so that J1 alone leads there.
;;
;; Revision 2 changed revision 1 in these ways:
;;
;; - A cartridge that goes in or comes out with the power on stops the machine, which revision 1 starts again after a
;;   short wait. That code is 14 bytes shorter, so all from there to SelfTestText.asm's last text is 14 bytes lower.
;; - A warm start sets NGFLAG too, which revision 1 leaves as it was.
;; - The printer handler's PUT BYTE takes the printer's number from the IOCB that X selects.
;; - The self-test's keyboard test presses the keys of "Copyright 1983 Atari" itself when it runs with the other tests,
;;   where revision 1 presses those of "Michael Colburn".
;;
;; Revision 3 changed revision 2 in these ways:
;;
;; - The self-test's memory test covers the 130XE's extra memory, though only half of it (`SELF_TEST_BANK_BITS`), and is
;;   quicker. Its keyboard test shows the XE's keys, with no function keys.
;; - SIO starts a frame's checksum before it sends the first byte, not after.
;;
;; Names follow Atari's documentation where it gives them: the XL Addendum and the OS User's Manual name the vectors and
;; the database, which OsEquates.asm defines with the registers. Other labels are named after what the code does, and
;; are Os.asm's where the code is. In the parts' comments, rev. A and rev. B are the 400's and 800's OS's.
;;
;; Maintained by hand. AtariXlOsSourceTests check that each build assembles byte-identically to its chips.

.cpu Mos6502

VERSION_600XL = 1                   ;; revision 1, the 600XL's
VERSION_800XL = 2                   ;; revision 2, the 800XL's, 65XE's and 130XE's
VERSION_800XE = 3                   ;; revision 3, the 800XE's and the last 65XE's and 130XE's
VERSION_1200XL_FIRST = 10           ;; revision 10, the 1200XL's first
VERSION_1200XL = 11                 ;; revision 11, the 1200XL's

.ifndef VERSION
VERSION = VERSION_800XL
.endif
OS_1200XL_FIRST = VERSION = VERSION_1200XL_FIRST ;; 1 for the 1200XL's revision 10, 0 for all the others
OS_1200XL = (VERSION = VERSION_1200XL) | OS_1200XL_FIRST ;; 1 for the 1200XL's OS, 0 for the later machines'
.assert ((VERSION >= VERSION_600XL) & (VERSION <= VERSION_800XE)) | OS_1200XL, "VERSION is 1, 2, 3, 10 or 11."

; The identities' bytes (<ROM_1_IDENTITY>), and the checksums, which a changed source makes wrong: the start-up then
; goes to the self-test, and its memory test shows the bad ROM.

.if VERSION = VERSION_600XL
ROM_DAY = $11                       ;; the date's day, in BCD
ROM_MONTH = $03                     ;; its month
ROM_PART = $00                      ;; the part number's last two digits
ROM_1_SUM = $9BBF                   ;; the first half's checksum, <CHECKSUM_ROM_1>'s
ROM_2_SUM = $6B18                   ;; the second half's, <CHECKSUM_ROM_2>'s
.elseif OS_1200XL_FIRST
ROM_DAY = $26                       ;; the date's day, in BCD
ROM_MONTH = $10                     ;; its month
ROM_PART = $00                      ;; the part number's last two digits
ROM_1_SUM = $14A9                   ;; the first half's checksum, <CHECKSUM_ROM_1>'s
ROM_2_SUM = $E5BF                   ;; the second half's, <CHECKSUM_ROM_2>'s
.elseif VERSION = VERSION_1200XL
ROM_DAY = $23                       ;; the date's day, in BCD
ROM_MONTH = $12                     ;; its month
ROM_PART = $01                      ;; the part number's last two digits
ROM_1_SUM = $9462                   ;; the first half's checksum, <CHECKSUM_ROM_1>'s
ROM_2_SUM = $7740                   ;; the second half's, <CHECKSUM_ROM_2>'s
.elseif VERSION = VERSION_800XE
ROM_DAY = $01                       ;; the date's day, in BCD
ROM_MONTH = $03                     ;; its month
ROM_PART = $01                      ;; the part number's last two digits
ROM_1_SUM = $8976                   ;; the first half's checksum, <CHECKSUM_ROM_1>'s
ROM_2_SUM = $7075                   ;; the second half's, <CHECKSUM_ROM_2>'s
.else
ROM_DAY = $10                       ;; the date's day, in BCD
ROM_MONTH = $05                     ;; its month
ROM_PART = $01                      ;; the part number's last two digits
ROM_1_SUM = $9211                   ;; the first half's checksum, <CHECKSUM_ROM_1>'s
ROM_2_SUM = $6C8C                   ;; the second half's, <CHECKSUM_ROM_2>'s
.endif
.if OS_1200XL
ROM_YEAR = $82                      ;; the date's year, in BCD
.elseif VERSION = VERSION_800XE
ROM_YEAR = $85                      ;; the date's year, in BCD
.else
ROM_YEAR = $83                      ;; the date's year, in BCD
.endif

XL = 1                              ;; selects the XL's database and floating point package

.include "OsEquates.asm"
.include "OsXl/ScreenCodes.asm"

.org $C000

.include "Os/Glyphs.asm"
.include "OsXl/Interrupts.asm"
.if OS_1200XL_FIRST
.include "OsXl/Disk.asm"
.include "OsXl/Reset.asm"
.include "OsXl/HandlerLoader.asm"
.include "OsXl/PeripheralHandlers.asm"
.include "OsXl/HandlerPoll.asm"
.include "OsXl/HandlerAtOpen.asm"
.include "OsXl/Checksum.asm"
.else
.include "OsXl/Reset.asm"
.include "OsXl/Disk.asm"
.include "OsXl/HandlerLoader.asm"
.if OS_1200XL
.include "OsXl/Logo.asm"
.else
.include "OsXl/ParallelDevices.asm"
.include "OsXl/HandlerAtOpen.asm"
.endif
.include "OsXl/SelfTestText.asm"
.include "OsXl/HandlerChecksum.asm"
.endif

    .res $CC00 - *, $00             ; unused

.include "OsXl/InternationalCharacterSet.asm"
.include "OsXl/SelfTest.asm"
.include "FloatingPoint/Conversion.asm"
.include "FloatingPoint/Arithmetic.asm"
.include "FloatingPoint/Functions.asm"
.include "Os/CharacterSet.asm"
.include "OsXl/Vectors.asm"
.include "OsXl/Cio.asm"
.if OS_1200XL_FIRST
.include "OsXl/Sio.asm"
.include "OsXl/SioTimes.asm"
.include "OsXl/Printer.asm"
.include "OsXl/Cassette.asm"
.else
.include "OsXl/PeripheralHandlers.asm"
.include "OsXl/Sio.asm"
.include "OsXl/SioTimes.asm"
.include "OsXl/Tables.asm"
.include "OsXl/HandlerNames.asm"
.include "OsXl/HandlerPoll.asm"
.include "OsXl/HandlerPut.asm"
.endif
.include "OsXl/Editor.asm"
.include "OsXl/Keyboard.asm"
.include "OsXl/ControlCodes.asm"
.include "OsXl/Screen.asm"
.include "OsXl/Draw.asm"
.if OS_1200XL_FIRST
.include "OsXl/Tables.asm"
.endif
.include "OsXl/KeyboardTables.asm"
.include "OsXl/KeyboardInterrupt.asm"
.if OS_1200XL_FIRST
.include "OsXl/Logo.asm"
.include "OsXl/HandlerPut.asm"
.include "OsXl/SelfTestText.asm"
.else
.include "OsXl/Cassette.asm"
.include "OsXl/Printer.asm"
.include "OsXl/Checksum.asm"
.endif

    .res $FFEE - *, $00             ; unused

.include "OsXl/RomEnd.asm"
