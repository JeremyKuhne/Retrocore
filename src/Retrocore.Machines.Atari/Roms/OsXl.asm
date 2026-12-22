;; ATARI 600XL AND 800XL OPERATING SYSTEM ($C000-$FFFF)
;;
;; The operating system of the Atari XL and XE computers: a 16K ROM at $C000-$FFFF, but for the page of the hardware's
;; registers, with the floating point package in it. It does most of what the 400's and 800's does (Os.asm), of whose
;; rev. B most of its routines are a copy, and adds the RESET key's start-up, the self-test, HELP and the function keys,
;; fine scrolling, an international character set, devices on the parallel bus and handlers that load from their
;; peripherals. It has no blackboard mode, right cartridge or controller ports 3 and 4. The ROM is in parts, each in its
;; own file in OsXl unless another folder is named, in the order they sit in the ROM, at the 800XL's addresses:
;;
;; - Interrupts.asm ($C000-$C28F): the first half's identity, the IRQ and NMI handlers, the vertical blank and SETVBV.
;; - Reset.asm ($C290-$C6A2): the start-up, warm and cold, and the boots.
;; - Disk.asm ($C6A3-$C744): the resident disk handler, DSKINV.
;; - HandlerLoader.asm ($C745-$C8FB): the relocating loader of the peripherals' handlers.
;; - ParallelDevices.asm ($C8FC-$CA56): SIO and CIO for devices on the parallel bus.
;; - SelfTestText.asm ($CA57-$CBFF): the self-test's text, and a loaded handler's checksum.
;; - InternationalCharacterSet.asm ($CC00-$CFFF): the 128 characters with accented letters.
;; - SelfTest.asm ($D000-$D7FF): the self-test, which runs at $5000.
;; - FloatingPoint/Conversion.asm, Arithmetic.asm and Functions.asm ($D800-$DFFF): the floating point package, as in the
;;   400 and 800 (FloatingPoint.asm), except that LOG and LOG10 of 0 are errors.
;; - Os/CharacterSet.asm ($E000-$E3FF): the 400's and 800's 128 characters.
;; - Vectors.asm ($E400-$E4C0): the handlers' vector tables and the documented jump vectors.
;; - Cio.asm ($E4C1-$E738): CIO.
;; - PeripheralHandlers.asm ($E739-$E95B): the polls for peripherals' handlers, and the chain of those loaded.
;; - Sio.asm ($E95C-$EE10): SIO, the serial bus and the cassette's records.
;; - Tables.asm ($EE11-$EEBB): SIO's and the display modes' tables.
;; - HandlerNames.asm ($EEBC-$EF6D): HATABS's additions, and an open's poll.
;; - Editor.asm ($EF6E-$F2F7): the display handler's open and the screen editor's get and put.
;; - Keyboard.asm ($F2F8-$F3DF): the keyboard handler, K:.
;; - ControlCodes.asm ($F3E0-$F564): the screen editor's control characters.
;; - Screen.asm ($F565-$F9AE): the display handler's and screen editor's shared routines.
;; - Draw.asm ($F9AF-$FB03): DRAWTO and FILL.
;; - KeyboardTables.asm ($FB04-$FC18): the control codes and the keyboard's definitions.
;; - KeyboardInterrupt.asm ($FC19-$FCD7): the keyboard interrupt, and fine scrolling's.
;; - Cassette.asm ($FCD8-$FE98): the cassette handler, C:.
;; - Printer.asm ($FE99-$FF72): the printer handler, P:.
;; - Checksum.asm ($FF73-$FFFF): the ROM's checksums, the second half's identity and the 6502's vectors.
;;
;; VERSION selects the build, and is the revision the ROM gives itself: VERSION_800XL (the default) for revision 2
;; (co61598b), which the 800XL, 65XE and 130XE have, and VERSION_600XL for revision 1 (co62024), the 600XL's. Revision 2
;; changed revision 1 in these ways:
;;
;; - A cartridge that goes in or comes out with the power on stops the machine, which revision 1 starts again after a
;;   short wait. That code is 14 bytes shorter, so all from there to SelfTestText.asm's last text is 14 bytes lower.
;; - A warm start sets NGFLAG too, which revision 1 leaves as it was.
;; - The printer handler's PUT BYTE takes the printer's number from the IOCB that X selects.
;; - The self-test's keyboard test presses the keys of "Copyright 1983 Atari" itself when it runs with the other tests,
;;   where revision 1 presses those of "Michael Colburn".
;;
;; Names follow Atari's documentation where it gives them: the XL Addendum and the OS User's Manual name the vectors and
;; the database, which OsEquates.asm defines with the registers. Other labels are named after what the code does, and
;; are Os.asm's where the code is. In the parts' comments, rev. A and rev. B are the 400's and 800's OS's.
;;
;; Maintained by hand. AtariXlOsSourceTests check that each build assembles byte-identically to its chip.

.cpu Mos6502

VERSION_600XL = 1                   ;; revision 1, the 600XL's
VERSION_800XL = 2                   ;; revision 2, the 800XL's, 65XE's and 130XE's

.ifndef VERSION
VERSION = VERSION_800XL
.endif
.assert (VERSION = VERSION_600XL) | (VERSION = VERSION_800XL), "VERSION is 600XL or 800XL."

; The identities' bytes (<ROM_1_IDENTITY>), and the checksums, which a changed source makes wrong: the start-up then
; goes to the self-test, and its memory test shows the bad ROM.

.if VERSION = VERSION_600XL
ROM_DAY = $11                       ;; the date's day, in BCD
ROM_MONTH = $03                     ;; its month
ROM_PART = $00                      ;; the part number's last two digits
ROM_1_SUM = $9BBF                   ;; the first half's checksum, <CHECKSUM_ROM_1>'s
ROM_2_SUM = $6B18                   ;; the second half's, <CHECKSUM_ROM_2>'s
.else
ROM_DAY = $10                       ;; the date's day, in BCD
ROM_MONTH = $05                     ;; its month
ROM_PART = $01                      ;; the part number's last two digits
ROM_1_SUM = $9211                   ;; the first half's checksum, <CHECKSUM_ROM_1>'s
ROM_2_SUM = $6C8C                   ;; the second half's, <CHECKSUM_ROM_2>'s
.endif
ROM_YEAR = $83                      ;; the date's year, in BCD

XL = 1                              ;; selects the XL's database and floating point package

.include "OsEquates.asm"

.org $C000

.include "Os/Glyphs.asm"
.include "OsXl/Interrupts.asm"
.include "OsXl/Reset.asm"
.include "OsXl/Disk.asm"
.include "OsXl/HandlerLoader.asm"
.include "OsXl/ParallelDevices.asm"
.include "OsXl/SelfTestText.asm"
.include "OsXl/InternationalCharacterSet.asm"
.include "OsXl/SelfTest.asm"
.include "FloatingPoint/Conversion.asm"
.include "FloatingPoint/Arithmetic.asm"
.include "FloatingPoint/Functions.asm"
.include "Os/CharacterSet.asm"
.include "OsXl/Vectors.asm"
.include "OsXl/Cio.asm"
.include "OsXl/PeripheralHandlers.asm"
.include "OsXl/Sio.asm"
.include "OsXl/Tables.asm"
.include "OsXl/HandlerNames.asm"
.include "OsXl/Editor.asm"
.include "OsXl/Keyboard.asm"
.include "OsXl/ControlCodes.asm"
.include "OsXl/Screen.asm"
.include "OsXl/Draw.asm"
.include "OsXl/KeyboardTables.asm"
.include "OsXl/KeyboardInterrupt.asm"
.include "OsXl/Cassette.asm"
.include "OsXl/Printer.asm"
.include "OsXl/Checksum.asm"
