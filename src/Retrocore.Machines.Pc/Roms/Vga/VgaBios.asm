; retrocore: style=strict

;; THE IBM PERSONAL SYSTEM/2 DISPLAY ADAPTER'S BIOS ($C0000-$C5FFF)
;;
;; The 24K ROM on the PS/2 Display Adapter, IBM's VGA for the PC, XT and AT and for the PS/2 models without one, part
;; 8222554, dated October 27, 1986. The PC's BIOS of October 1982 and later finds it at startup and calls it. It takes
;; interrupt $10 over with <DisplayServices>, which drives the VGA, and in the text modes a second display adapter too,
;; a CGA or an MDA. It hands the rest of what that needs to the PC's own services, such as setting its mode.
;;
;; IBM didn't publish a listing of it. The names and the comments are this source's own, but the variables that the EGA
;; has too also have the names from the EGA's listing, and much of the code is the EGA's: `EgaBios.asm` has it.
;;
;; The code's addresses are those of the 8088, 20 bits. The BIOS runs with CS = <VGA_SEGMENT>, where an offset is an
;; address less <VGA_BASE>. It uses the PC's BIOS's variables from $00400, and a few of its own after them, with DS = 0.
;;
;; The modules:
;;
;; - `VgaData.asm` and `VgaHardware.asm`: the variables, the vectors, the ports and the registers.
;; - `VgaStartup.asm` ($C0000): what the PC's BIOS calls, the tests, and the displays' first modes.
;; - `VgaServices.asm` ($C05C6): the tables that a program can change, a printing of the screen for more than 25 rows,
;;   interrupt $10, and what the services share.
;; - `VgaOptions.asm` ($C0814) and `VgaStates.asm` ($C0A2D): the services that tell what there is, set options, and
;;   save what the VGA does.
;; - `VgaRegisters.asm` ($C0E36): what finds a mode's values, and what reads and writes all registers.
;; - `VgaModeTables.asm` ($C1290): the modes' values for the registers.
;; - `VgaMode.asm` ($C1A82), `VgaCursor.asm` ($C1E98), `VgaScroll.asm` ($C1FD3), `VgaCharacters.asm` ($C24FD),
;;   `VgaPalette.asm` ($C2A35), `VgaDots.asm` ($C3245), `VgaTerminal.asm` ($C33FE) and `VgaCharacterSets.asm`
;;   ($C3559): the other services.
;; - `VgaFonts.asm` ($C3781): the characters' shapes, with the set of 16 lines in `TextCharacters.asm`. The set of 8
;;   lines is the PC's BIOS's `Font.asm` and the CGA's `ThickCharacters.asm`, and that of 14 the EGA's
;;   `TallCharacters.asm` and `WideCharacters.asm`.

.cpu I8086
.org $C0000

.include "VgaData.asm"
.include "VgaHardware.asm"
.include "VgaStartup.asm"
.include "VgaServices.asm"
.include "VgaOptions.asm"
.include "VgaStates.asm"
.include "VgaRegisters.asm"
.include "VgaModeTables.asm"
.include "VgaMode.asm"
.include "VgaCursor.asm"
.include "VgaScroll.asm"
.include "VgaCharacters.asm"
.include "VgaPalette.asm"
.include "VgaDots.asm"
.include "VgaTerminal.asm"
.include "VgaCharacterSets.asm"
.include "VgaFonts.asm"

; retrocore: sdk-image=$C0000, $6000
