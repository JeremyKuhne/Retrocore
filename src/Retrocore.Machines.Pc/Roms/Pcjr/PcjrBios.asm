; retrocore: style=strict

;; THE IBM PCJR'S BIOS ($F0000-$F5FFF AND $FE000-$FFFFF)
;;
;; The ROM of the IBM PCjr (1983), but for its Cassette BASIC: the tests at startup, the services that programs call by
;; interrupts, tests of the whole machine, and the Keyboard Adventure. The machine has it in the last 64K of the 8088's
;; megabyte, and <PowerOn>, 16 bytes before the end, is where the 8088 starts. This file assembles all of it from the
;; modules below, in the order of their addresses.
;;
;; The code's addresses are those of the 8088, 20 bits. The BIOS runs with CS = <BIOS_SEGMENT>, where an offset is an
;; address less <ROM_BASE>. Its variables are in <BIOS_DATA>, at $00400.
;;
;; The modules:
;;
;; - `PcjrHardware.asm`, `PcjrData.asm`, `AdventureData.asm` and `TestData.asm`: the ports and their bits, the vectors
;;   and the variables.
;; - `Startup.asm` ($F0000): the tests at startup, and starting from a diskette, a cartridge or BASIC.
;; - `Display.asm`, `Keyboard.asm`, `SerialPrinter.asm`, `Terminal.asm` and `TestServices.asm`: services that the
;;   PC's BIOS doesn't have, or has in another form, and what the tests share.
;; - `Adventure.asm` ($F2000), `AdventureKeys.asm` and `Music.asm`: the Keyboard Adventure.
;; - `TestMenu.asm` ($F4000), `DisketteTest.asm`, `DisplayTest.asm`, `SoundTest.asm`, `ModemTest.asm`,
;;   `SerialTests.asm`, `PrinterTest.asm` and `KeyboardTest.asm`: the tests that a menu starts.
;; - `SecondHalf.asm` ($FE000), with the shapes of `HighFont.asm`, `DisplayRegisters.asm`, `Serial.asm`,
;;   `Diskette.asm`, `Printer.asm`, `Text.asm`, `Graphics.asm` and `System.asm`: the services at the addresses that they
;;   have in the PC, and the cassette's.
;;
;; The characters 0 to 127 are the PC's, in `../Bios/Font.asm`. Cassette BASIC, from $F6000 to $FDFFF, is another ROM's
;; source, and there are zeros here in its place.

;; The characters are those of version 3 of the PC's BIOS, which `../Bios/Font.asm` asks for.
VERSION = 3

.cpu I8086
.org $F0000

.include "PcjrHardware.asm"
.include "PcjrData.asm"
.include "AdventureData.asm"
.include "TestData.asm"
.include "Startup.asm"
.include "Display.asm"
.include "Keyboard.asm"
.include "SerialPrinter.asm"
.include "Terminal.asm"
.include "TestServices.asm"
.include "../Bios/FontMacros.asm"
.include "Adventure.asm"
.include "AdventureKeys.asm"
.include "Music.asm"
.include "TestMenu.asm"
.include "DisketteTest.asm"
.include "DisplayTest.asm"
.include "SoundTest.asm"
.include "ModemTest.asm"
.include "SerialTests.asm"
.include "PrinterTest.asm"
.include "KeyboardTest.asm"

    .res $FE000-*

.include "SecondHalf.asm"
.include "DisplayRegisters.asm"
.include "Serial.asm"
.include "Diskette.asm"
.include "Printer.asm"
.include "Text.asm"
.include "Graphics.asm"
.include "System.asm"

; IBM's assembler gives these names' offsets a word where a register is added, though a byte would do. This assembler
; does the same for a name that it meets after its use.

;; The first port of each serial port, a word each, or 0.
;; Also: RS232_BASE (PCJR83)
SerialPorts = $0000

;; The first port of each printer, a word each, or 0. A serial printer has $02F8.
;; Also: PRINTER_BASE (PCJR83)
PrinterPorts = $0008

;; Up to seven bytes of status from the diskette controller.
;; Also: NEC_STATUS (PCJR83)
ControllerStatus = $0042

;; The cursor's place in each of eight pages, a word each: the column, then the row.
;; Also: CURSOR_POSN (PCJR83)
CursorPositions = $0050

;; How long to wait for each of four printers, a byte each.
;; Also: PRINT_TIM_OUT (PCJR83)
PrinterTimeouts = $0078

;; How long to wait for each of four serial ports, a byte each.
;; Also: RS232_TIM_OUT (PCJR83)
SerialTimeouts = $007C
