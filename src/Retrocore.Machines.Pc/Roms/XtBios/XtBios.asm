; retrocore: style=strict

;; THE IBM PC XT'S BIOS OF 1986 ($F0000-$FFFFF)
;;
;; The 64K of ROM of the last models of the IBM PC XT, the 5160 with a keyboard of 101 keys, in two chips of 32K: the
;; tests at startup, the services that programs call by interrupts, and room for Cassette BASIC. This file assembles all
;; of it but BASIC from the modules below, in the order of their addresses. The XT's BIOS of 1982 has a source of its
;; own, `PcBios.asm`, as it is the PC's with some changes. This one is new: most of its services are the PC AT's of
;; November 15, 1985, in the 8088's instructions, and its startup is the one of 1982, with more in it.
;;
;; <VERSION> says which of IBM's two it is:
;;
;; - 1: January 10, 1986 (parts 62X0854 and 62X0851).
;; - 2: May 9, 1986 (parts 68X4370 and 62X0890), the default, which corrects faults of the first: <SetMode>'s with a
;;   monochrome mode on a color adapter, <ReadDriveKind>'s number of drives, the wrong bit in <XT_FEATURES>, a Pause key
;;   that paused again while the machine was paused, and some bad memory that <TestMemory> took for good.
;;
;; What these have that the XT's of 1982 doesn't: keyboards with 101 and 102 keys, 720K diskettes, an adapter with more
;; data rates, a count of the days, the functions of interrupt $15 that operating systems use to run several programs,
;; and <SystemDescription>.
;;
;; The BIOS runs with CS = <BIOS_SEGMENT>, where an offset is an address less <ROM_BASE>. Its variables are in
;; <BIOS_DATA>, at $00400.
;;
;; The PC's BIOS was 8K, and programs had come to call it at its addresses, so the last 8K has each service, or a jump
;; to it, where the PC has it. From the services' end to $F5FFF the bytes are $CC, the instruction that calls a
;; debugger. $F6000 to $FDFFF are Cassette BASIC C1.10's, which has a source of its own, `CassetteBasic.asm`.
;;
;; The sum of all 64K is 0 with Cassette BASIC in its place, and the startup halts when it isn't, in <TestRom>. Whoever
;; runs the ROM without BASIC has to correct its last byte, <RomChecksum>.
;;
;; `jmps *+2` jumps to the next instruction, to give a slow chip time between two accesses.
;;
;; The modules, with where they start in version 2, and in 1 where that is another place:
;;
;; - `Hardware.asm` and `BiosData.asm`: the ports, their bits, the vectors and the variables.
;; - `Diskette.asm` ($F0050): the diskettes.
;; - `Keyboard.asm` ($F0C61, $F0C57), `Printer.asm` ($F12DE, $F12BE) and `Serial.asm` ($F1364, $F1344).
;; - `Display.asm` ($F1446, $F1426), `Graphics.asm` ($F1885, $F1865) and `Terminal.asm` ($F1B44, $F1B24): interrupt $10.
;; - `Services.asm` ($F1C6F, $F1C4F): interrupt $15 and the joysticks.
;; - `Startup.asm` ($FE000): the tests.
;; - `Boot.asm` ($FE6F2), `Clock.asm` ($FE995), `Tables.asm` ($FEF57) and `System.asm` ($FF841): what the PC has at its
;;   addresses, with the services that were left there.
;; - `Vectors.asm` ($FFA6E): the PC's own `Font.asm`, the vectors, the printing of the screen and <PowerOn>.

;; The version: 1 or 2.
.ifndef VERSION
VERSION = 2
.endif

.cpu I8086
.org $F0000

.include "Hardware.asm"

;; The chips' part numbers, which in the later version come with the numbers that they replace, and the copyright.
PartNumbers:
.if VERSION >= 2
    .byte "68X4370COPR. IBM CORP. 1981,1986                 62X0819=68X4370 59X7268=62X0890"
.else
    .byte "62X0854 COPR. IBM CORP. 1981,1986"
    .res $F0050-*, ' '
.endif

.include "Diskette.asm"
.include "Keyboard.asm"
.include "Printer.asm"
.include "Serial.asm"
.include "Display.asm"
.include "Graphics.asm"
.include "Terminal.asm"
.include "Services.asm"

.org $FE000
.include "../Bios/FontMacros.asm"
.include "Startup.asm"
.include "Boot.asm"
.include "Clock.asm"
.include "Tables.asm"
.include "System.asm"
.include "Vectors.asm"

; Last, as a name that is defined after its use as a displacement takes a word there, which is the form that the ROMs
; have.
.include "BiosData.asm"

; retrocore: sdk-image=$F0000, $10000
