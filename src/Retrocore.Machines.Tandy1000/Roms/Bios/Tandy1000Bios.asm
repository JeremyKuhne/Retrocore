; retrocore: style=strict

;; THE TANDY 1000'S BIOS ($FC000-$FFFFF)
;;
;; The last 16K of a Tandy 1000's ROM: the tests at startup, and the services that programs call by interrupts, which
;; Phoenix wrote for Tandy to do what an IBM PC's do. <PowerOn>, 16 bytes before the end of the 8088's megabyte, is
;; where the 8088 starts. This file assembles all of it from the modules below, in the order of their addresses.
;;
;; <VERSION> says which one it is:
;;
;; - 1: 01.01.00 of March 5, 1985, the first Tandy 1000's.
;; - 2: 01.02.00 of July 14, 1986, the default, the 1000 SX's. It knows adapters on the bus, a display with 256K of
;;   its own, a PC's keyboard, drives of 80 tracks, and a hard disk.
;;
;; The code's addresses are those of the 8088, 20 bits. The BIOS runs with CS = <BIOS_SEGMENT>, where an offset is an
;; address less <ROM_BASE>. Its variables are in <BIOS_DATA>, at $00400.
;;
;; The interrupts' services begin where a PC's do, as programs call some of them there. The gaps that this leaves have
;; $FF, or in version 1 zeros and words of $ADDE. The code's names are an IBM PC's where it does the same.
;;
;; The modules:
;;
;; - `BiosData.asm` and `Hardware.asm`: the variables, the vectors, the ports and their bits.
;; - `Startup1000.asm` or `StartupSx.asm` ($FC000): the text and the tests at the start, with `HighFont.asm`.
;; - `Diskette.asm` ($FCC64, or $FCBE2): interrupt $13.
;; - `Graphics.asm` ($FD410, or $FD390): characters in the graphics modes.
;; - `Services.asm` ($FD91E, or $FD89E): short services, the clock, and what the other modules share.
;; - `PcKeyboard.asm` ($FDBB4), in version 2: a PC's keyboard.
;; - `StartMachine.asm` ($FE000): what finds the machine's parts and starts it.
;; - `VideoArray.asm` ($FE508): the colors, which version 1 has in `Display.asm`.
;; - `Boot.asm` ($FE6F2), `Serial.asm` ($FE729), `Keyboard.asm` ($FE82E) and `Printer.asm` ($FEFC7).
;; - `Display.asm` ($FF065): interrupt $10.
;; - `Font.asm` ($FFA6E), with `FontMacros.asm`, and `System.asm` ($FFE6E), with the vectors and the printing of the
;;   screen.

;; The version: 1 or 2.
.ifndef VERSION
VERSION = 2
.endif

.cpu I8086
.org $FC000

.include "BiosData.asm"
.include "Hardware.asm"
.include "FontMacros.asm"
.if VERSION = 1
.include "Startup1000.asm"
.else
.include "StartupSx.asm"
.endif
.include "Diskette.asm"
.include "Graphics.asm"
.include "Services.asm"
.include "PcKeyboard.asm"
.include "StartMachine.asm"
.include "VideoArray.asm"
.include "Boot.asm"
.include "Serial.asm"
.include "Keyboard.asm"
.include "Printer.asm"
.include "Display.asm"
.include "Font.asm"
.include "System.asm"

; More of <BIOS_DATA>'s variables. The BIOS gives these names' offsets a word where a register is added, though a byte
; would do. The assembler does the same for a name that it meets after its use.

;; The first port of each of up to four serial adapters, a word each, or 0.
SerialPorts = $0000

;; The first port of each of up to four printers, a word each, or 0.
PrinterPorts = $0008

;; The cursor's place in each of eight pages, a word each: the column, then the row.
CursorPositions = $0050

;; How long to wait for each of four printers, a byte each.
PrinterTimeouts = $0078

;; How long to wait for each of four serial adapters, a byte each.
SerialTimeouts = $007C

; retrocore: sdk-image=$FC000, $4000
