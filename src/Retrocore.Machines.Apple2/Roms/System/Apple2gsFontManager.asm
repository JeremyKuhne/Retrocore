; retrocore: style=strict
;; The Apple IIgs's Font Manager, ROM 03 ($9E1E-$CB52 of bank $FC)
;;
;; Tool set 27, which knows the fonts of the system disk by family, style and size, loads the one that fits best, and
;; makes other sizes from it, assembles byte-identically from these files, in address order:
;;
;; - Apple2gsFontManager/FontTables.asm, $9E1E-$A090: <FontFunctions> and <WorkAreaTemplate>.
;; - Apple2gsFontManager/FontStart.asm, $A091-$AB00: <FMStartUp> with the lists of the fonts, and <FMShutDown>.
;; - Apple2gsFontManager/FontCalls.asm, $AB01-$B540: <InstallFont>, <FindFontStats>, <AddFontVar> and the other calls
;;   for fonts and families.
;; - Apple2gsFontManager/FontMenus.asm, $B541-$B66B: <FixFontMenu>, <ItemID2FamNum> and <FamNum2ItemID>.
;; - Apple2gsFontManager/FontDialog.asm, $B66C-$BEAC: <ChooseFont> and its dialog.
;; - Apple2gsFontManager/FontStorage.asm, $BEAD-$C249: The files, the blocks, the lists and the ends of the calls.
;; - Apple2gsFontManager/FontScaling.asm, $C24A-$CB52: <ScaleFont>, which makes a font of another size.
;;
;; The *Toolbox Reference* has the calls, in volume 1's chapter 8 and volume 3's chapter 32. ROM 01 doesn't have this
;; tool set: a program on it loads the set from its system disk.
;;
;; The tool set has a direct page, which the program gives it. It keeps handles there and next to them, <POINTERS>
;; bytes on, the pointers to the blocks while they are locked. Scaling a font takes the third of QuickDraw II's direct
;; pages.
;;
;; The source assembles in bank $00, and <FIRMWARE_BANK> is in the addresses that need the bank.
;;
;; Maintained by hand. Apple2gsToolSetSourceTests checks that it assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 3
.endif
; Only the build the digest test checks.
.assert ROM_VERSION = 3, "ROM_VERSION is 3."
.cpu W65C816

; The calls run in native mode with 16-bit registers.
.a16
.i16

.include "Apple2gsFontManager/Equates.asm"

.org $9E1E

.include "Apple2gsFontManager/FontTables.asm"
.include "Apple2gsFontManager/FontStart.asm"
.include "Apple2gsFontManager/FontCalls.asm"
.include "Apple2gsFontManager/FontMenus.asm"
.include "Apple2gsFontManager/FontDialog.asm"
.include "Apple2gsFontManager/FontStorage.asm"
.include "Apple2gsFontManager/FontScaling.asm"
