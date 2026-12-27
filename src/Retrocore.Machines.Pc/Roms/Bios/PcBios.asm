; retrocore: style=strict

;; THE IBM PC'S BIOS ($FE000-$FFFFF)
;;
;; The 8K ROM with the basic input and output system of the IBM Personal Computer 5150: the tests at startup, and the
;; services that programs call by interrupts. It is the last 8K of the 8088's megabyte, and <PowerOn>, 16 bytes before
;; the end, is where the 8088 starts. This file assembles all of it from the modules below, in the order of their
;; addresses.
;;
;; <VERSION> says which of IBM's three it is:
;;
;; - 1: April 24, 1981 (part 5700051), in the first machines.
;; - 2: October 19, 1981 (part 5700671), which puts a few faults right, as the character of a diamond.
;; - 3: October 27, 1982 (part 1501476), the default, which looks for ROMs on the adapters, as a fixed disk's or the
;;   Enhanced Graphics Adapter's, and takes the memory on the expansion bus up to 640K.
;;
;; The code's addresses are those of the 8088, 20 bits. The BIOS runs with CS = <BIOS_SEGMENT>, where an offset is an
;; address less <ROM_BASE>. Its variables are in <BIOS_DATA>, at $00400.
;;
;; The 1982 version fills gaps with $FF, so that the services stay at the addresses that programs had come to call.
;;
;; The modules:
;;
;; - `BiosData.asm` and `Hardware.asm`: the variables, the vectors, the ports and their bits.
;; - `Startup.asm` ($FE000), or `Startup1981.asm` for versions 1 and 2: the tests, and what the services need set up.
;; - `StartupHelpers.asm` ($FE5CF, or $FE630): the beeps, the messages, and starting from a diskette.
;; - `Serial.asm` ($FE729), `Keyboard.asm` ($FE82E), `Diskette.asm` ($FEC59) and `Printer.asm` ($FEFD2).
;; - `Display.asm` ($FF045), `Graphics.asm` ($FF495, or $FF49E) and `Terminal.asm` ($FF718, or $FF722): interrupt $10.
;; - `Cassette.asm` ($FF841), `Font.asm` ($FFA6E), with `FontMacros.asm`, and `System.asm` ($FFE6E), with the clock, the
;;   printing of the screen and the vectors.
;;
;; Cassette BASIC, at $F6000, is another ROM.

;; The version: 1, 2 or 3.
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
.if VERSION >= 3
.include "Startup.asm"
.else
.include "Startup1981.asm"
.endif
.include "StartupHelpers.asm"
.include "Serial.asm"
.include "Keyboard.asm"
.include "Diskette.asm"
.include "Printer.asm"
.include "Display.asm"
.include "Graphics.asm"
.include "Terminal.asm"
.include "Cassette.asm"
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
