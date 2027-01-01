; retrocore: style=strict

;; THE IBM PC AT'S BIOS ($F0000-$FFFFF)
;;
;; The 64K of ROM of the IBM Personal Computer AT 5170, in two chips, the even addresses' and the odd addresses': the
;; tests at startup, the services that programs call by interrupts, and room for Cassette BASIC. The 80286 starts 16
;; bytes before the end of its 16 MB, where the board answers with the same ROM, and so at <PowerOn>. This file
;; assembles all of it but BASIC from the modules below, in the order of their addresses.
;;
;; <VERSION> says which of IBM's three it is:
;;
;; - 1: January 10, 1984 (parts 6181028 and 6181029), in the first machines, at 6 MHz.
;; - 2: June 10, 1985 (parts 6480090 and 6480091), at 6 MHz too, which knows more fixed disks and 720K diskettes.
;; - 3: November 15, 1985 (parts 62X0820 and 62X0821), the default, at 8 MHz, which knows 1.44 MB diskettes and the
;;   keyboard with 101 keys.
;;
;; With <ANY_SPEED> 1, version 3 is for a machine at any speed, such as a clone with a faster 80286: the test of
;; the speed passes, and the waits that count loops count more. IBM made no such ROM.
;; What comes after <SetTimeOfDay> is eight bytes further in it than the addresses below.
;;
;; The code's addresses are those of the 80286's first megabyte, 20 bits. The BIOS runs with CS = <BIOS_SEGMENT>, where
;; an offset is an address less <ROM_BASE>. Its variables are in <BIOS_DATA>, at $00400.
;;
;; The PC's BIOS was 8K, and programs had come to call it at its addresses, so `Compatibility.asm` has each of them
;; where the PC has it, with a jump to where the service is now. From the code's end to $F5FFF the bytes are $CC, the
;; instruction that calls a debugger. $F6000 to $FDFFF are Cassette BASIC C1.10's, which has a source
;; of its own, `CassetteBasic.asm`.
;;
;; The sum of all 64K is 0 with Cassette BASIC in its place, and the startup halts when it isn't, in <TestRom>. Whoever
;; runs the ROM without BASIC has to correct its last byte, <RomChecksum>.
;;
;; Two things look odd until one knows what they are for:
;;
;; - `jmps *+2` jumps to the next instruction, to give a slow chip time between two accesses, as the jump throws away
;;   what the 80286 has read ahead.
;; - A port of the clock, <CmosAddress>, also holds off the interrupt that can't be masked, so nearly each access to a
;;   setting has <NMI_OFF> added to its address.
;;
;; The modules, with where they start in version 3, and in 2 and 1 where that is another place:
;;
;; - `Hardware.asm` and `BiosData.asm`: the ports, their bits, the vectors and the variables.
;; - `Startup.asm` ($F0000), or `Startup1984.asm` for version 1: the first tests, to the display's.
;; - `StartupSystem.asm` ($F0C94, $F0C96), or `StartupSystem1984.asm` ($F0C3F): the other tests, and what the services
;;   need set up.
;; - `ProtectedModeTests.asm` ($F1675, $F1671, $F1C2D), `StartupHelpers.asm` ($F1945, $F1941, $F16AD), `Exceptions.asm`
;;   ($F1C3E, $F1C38, $F187F), `ProtectedModeSetup.asm` ($F1D30, $F1D2A, $F1F1A) with `TestDescriptors.asm`, and
;;   `MemoryTests.asm` ($F1EBB, $F1EB5, $F199C), which also starts the system: what the tests share.
;; - `Diskette.asm` ($F20E9, $F20E3), or `Diskette1984.asm` ($F20A5), and `FixedDisk.asm` ($F2C69, $F2A82, $F28DA): the
;;   disks.
;; - `Keyboard.asm` ($F3366), or for versions 1 and 2 `KeyboardEarly.asm` ($F3172, $F2FC8), `Printer.asm` ($F3A45,
;;   $F3716, $F346F) and `Serial.asm` ($F3AD4, $F37A0, $F34F5).
;; - `Display.asm` ($F3BC0, $F3888, $F35DD), `Graphics.asm` ($F400C, $F3CBD, $F3A3B) and `Terminal.asm` ($F42CA, $F3F72,
;;   $F3D38): interrupt $10.
;; - `System.asm` ($F43F6, $F409E, $F3E62), `ExtendedServices.asm` ($F448D, $F4135, $F3FE2) with interrupt $15, and
;;   `Clock.asm` ($F4915, $F45BD, $F445C) with the printing of the screen.
;; - `Compatibility.asm` ($FE000): the PC's addresses, the vectors, the tables and <PowerOn>, with the PC's own
;;   `Font.asm`, as the AT has the same characters.

;; The version: 1, 2 or 3.
.ifndef VERSION
VERSION = 3
.endif

;; 1 for a BIOS that takes any speed, in place of IBM's, which halts on a machine faster or slower than its own.
.ifndef ANY_SPEED
ANY_SPEED = 0
.endif

.cpu I80286
.org $F0000

.include "Hardware.asm"
.if VERSION = 1
.include "Startup1984.asm"
.include "StartupSystem1984.asm"
.include "StartupHelpers.asm"
.include "Exceptions.asm"
.include "MemoryTests.asm"
.include "ProtectedModeTests.asm"
.include "ProtectedModeSetup.asm"
.include "Diskette1984.asm"
.else
.include "Startup.asm"
.include "StartupSystem.asm"
.include "ProtectedModeTests.asm"
.include "StartupHelpers.asm"
.include "Exceptions.asm"
.include "ProtectedModeSetup.asm"
.include "MemoryTests.asm"
.include "Diskette.asm"
.endif
.include "FixedDisk.asm"
.if VERSION = 3
.include "Keyboard.asm"
.else
.include "KeyboardEarly.asm"
.endif
.include "Printer.asm"
.include "Serial.asm"
.include "Display.asm"
.include "Graphics.asm"
.include "Terminal.asm"
.include "System.asm"
.include "ExtendedServices.asm"
.include "Clock.asm"

.org $FE000
.include "../Bios/FontMacros.asm"
.include "Compatibility.asm"

; Last, as a name that is defined after its use as a displacement takes a word there, which is the form that the ROMs
; have.
.include "BiosData.asm"

; retrocore: sdk-image=$F0000, $10000
