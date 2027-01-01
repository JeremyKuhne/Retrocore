; retrocore: style=strict

;; THE BIOS OF THE IBM PC AND PC XT ($FE000-$FFFFF)
;;
;; The basic input and output system of the IBM Personal Computer 5150, an 8K ROM, and of the PC XT, the 5160, which has
;; it in the end of a larger one: the tests at startup, and the services that programs call by interrupts. It is the
;; last 8K of the 8088's megabyte, and <PowerOn>, 16 bytes before the end, is where the 8088 starts. This file assembles
;; all of it from the modules below, in the order of their addresses.
;;
;; <VERSION> says which of IBM's five it is:
;;
;; - 1: April 24, 1981 (part 5700051), in the first machines.
;; - 2: October 19, 1981 (part 5700671), which puts a few faults right, as the character of a diamond.
;; - 3: October 27, 1982 (part 1501476), the default, which looks for ROMs on the adapters, as a fixed disk's or the
;;   Enhanced Graphics Adapter's, and takes the memory on the expansion bus up to 640K.
;; - 4: August 16, 1982, in the first PC XTs (the end of part 5000026).
;; - 5: November 8, 1982, the PC XT's usual one (the end of part 1501512). It differs from 4 by the number in the ROM
;;   that tells programs an XT, and by the vector for the factory's light.
;;
;; The PC XT's have a startup of their own, no cassette, and nearly all of the rest from version 3.
;;
;; The code's addresses are those of the 8088, 20 bits. The BIOS runs with CS = <BIOS_SEGMENT>, where an offset is an
;; address less <ROM_BASE>. Its variables are in <BIOS_DATA>, at $00400.
;;
;; The versions of 1982 fill gaps with $FF, so that the services stay at the addresses that programs had come to call.
;;
;; The modules:
;;
;; - `BiosData.asm` and `Hardware.asm`: the variables, the vectors, the ports and their bits.
;; - `Startup.asm` ($FE000), `Startup1981.asm` for versions 1 and 2, or `StartupXt.asm` for 4 and 5: the tests, and what
;;   the services need set up.
;; - `StartupHelpers.asm` ($FE5CF, or $FE630): the beeps and the messages, which the XT has in `HelpersXt.asm` ($FF859).
;; - `Boot.asm` (near $FE6F2): starting from a diskette.
;; - `Serial.asm` ($FE729), `Keyboard.asm` ($FE82E), `Diskette.asm` ($FEC59) and `Printer.asm` ($FEFD2).
;; - `Display.asm` ($FF045), `Graphics.asm` ($FF495, or $FF49E) and `Terminal.asm` ($FF718, or $FF722): interrupt $10.
;; - `Cassette.asm` ($FF841), `Font.asm` ($FFA6E), with `FontMacros.asm`, and `System.asm` ($FFE6E), with the clock, the
;;   printing of the screen and the vectors.
;;
;; Cassette BASIC, at $F6000, is another source.

;; The version, 1 to 5.
.ifndef VERSION
VERSION = 3
.endif

.if VERSION = 1
;; Asks `Font.asm` for the first machines' characters.
FIRST_FONT = 1
.endif

.cpu I8086
.org $FE000

.include "BiosData.asm"
.include "Hardware.asm"
.if VERSION >= 4
.include "StartupXt.asm"
.elseif VERSION = 3
.include "Startup.asm"
.else
.include "Startup1981.asm"
.endif
.if VERSION <= 3
.include "StartupHelpers.asm"
.endif
.include "Boot.asm"
.include "Serial.asm"
.include "Keyboard.asm"
.include "Diskette.asm"
.include "Printer.asm"
.include "Display.asm"
.include "Graphics.asm"
.include "Terminal.asm"
.include "Cassette.asm"
.if VERSION >= 4
.include "HelpersXt.asm"
.endif
.include "FontMacros.asm"
.include "Font.asm"
.include "System.asm"

; The 1981 versions give these names' offsets a word where a register is added, though a byte would do. The assembler
; does the same for a name that it meets after its use.
.if VERSION <= 2

;; The first port of each of up to four serial adapters, a word each, or 0.
;; Also: RS232_BASE (PCTR83)
SerialPorts = $0000

;; The first port of each of up to four printers, a word each, or 0.
;; Also: PRINTER_BASE (PCTR83)
PrinterPorts = $0008

;; The cursor's place in each of eight pages, a word each: the column, then the row.
;; Also: CURSOR_POSN (PCTR83)
CursorPositions = $0050
.endif

; retrocore: sdk-image=$FE000, $2000
