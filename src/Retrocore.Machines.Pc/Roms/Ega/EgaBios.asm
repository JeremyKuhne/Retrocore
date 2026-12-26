; retrocore: style=strict

;; THE IBM ENHANCED GRAPHICS ADAPTER'S BIOS ($C0000-$C3FFF)
;;
;; The 16K ROM on the Enhanced Graphics Adapter for the IBM PC, XT and AT, part 6277356, dated September 13, 1984. The
;; PC's BIOS of October 1982 and later finds it at startup and calls it. It takes interrupt $10 over with
;; <DisplayServices>, which drives the EGA, and in the text modes a second display adapter too, a CGA or an MDA. It
;; hands the rest of what that needs to the PC's own services, such as setting its mode.
;;
;; On the adapter the chip's address lines are inverted, so a dump of the chip has the bytes in reverse order. Here
;; they are in the order in which the processor sees them.
;;
;; The code's addresses are those of the 8088, 20 bits. The BIOS runs with CS = <EGA_SEGMENT>, where an offset is an
;; address less <EGA_BASE>. It uses the PC's BIOS's variables from $00400, and a few of its own after them, with DS = 0.
;;
;; The modules:
;;
;; - `EgaData.asm` and `EgaHardware.asm`: the variables, the vectors, the ports and the registers.
;; - `EgaStartup.asm` ($C0000): what the PC's BIOS calls, the switches, and the displays' first modes.
;; - `EgaTests.asm` ($C0205): the tests of the adapters.
;; - `EgaModeTables.asm` ($C06EF): the list of the services, and the modes' values for the registers.
;; - `EgaServices.asm` ($C0CD7): interrupt $10, and what the services share.
;; - `EgaMode.asm` ($C0EB3), `EgaCursor.asm` ($C10EF), `EgaScroll.asm` ($C12D1), `EgaCharacters.asm` ($C1651),
;;   `EgaDots.asm` ($C1A75), `EgaTerminal.asm` ($C1D01), `EgaPalette.asm` ($C1D9F), `EgaCharacterSets.asm` ($C1EAE)
;;   and `EgaStrings.asm` ($C20BF): the services.
;; - `EgaPrintScreen.asm` ($C21A7): a printing of the screen for more than 25 rows.
;; - `EgaFonts.asm` ($C222F): the characters' shapes, with the set of 14 lines in `TallCharacters.asm`. The set of 8
;;   lines is the PC's BIOS's `Font.asm` and the CGA's `ThickCharacters.asm`.

;; Which of the PC's BIOS's versions of <Font> the EGA has: that of October 1982.
VERSION = 3

.cpu I8086
.org $C0000

.include "EgaData.asm"
.include "EgaHardware.asm"
.include "EgaStartup.asm"
.include "EgaTests.asm"
.include "EgaModeTables.asm"
.include "EgaServices.asm"
.include "EgaMode.asm"
.include "EgaCursor.asm"
.include "EgaScroll.asm"
.include "EgaCharacters.asm"
.include "EgaDots.asm"
.include "EgaTerminal.asm"
.include "EgaPalette.asm"
.include "EgaCharacterSets.asm"
.include "EgaStrings.asm"
.include "EgaPrintScreen.asm"
.include "EgaFonts.asm"
