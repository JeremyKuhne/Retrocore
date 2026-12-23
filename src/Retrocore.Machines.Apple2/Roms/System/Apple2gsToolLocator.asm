; retrocore: style=strict
;; The rest of the Apple IIgs's Tool Locator, ROM 03 ($BFB5-$D8EF of bank $FD)
;;
;; Tool set 1's calls for messages between programs, for the start of a list of tools, for the text screen and for the
;; dialog that asks for a disk, and the Miscellaneous Tools' calls for the resources in the ROM, assemble
;; byte-identically from these files, in address order. The start of the Tool Locator is in Apple2gsToolbox.asm, whose
;; function tables have these calls.
;;
;; - Apple2gsToolLocator/Messages.asm, $BFB5-$C2D6: <MessageByName> and <MessageCenter>.
;; - Apple2gsToolLocator/ToolStart.asm, $C2D7-$C8D5: <StartUpTools> and <ShutDownTools>.
;; - Apple2gsToolLocator/TextScreen.asm, $C8D6-$CC4D: <SaveTextState> and <RestoreTextState>.
;; - Apple2gsToolLocator/MountVolume.asm, $CC4E-$D300: <TLMountVolume> and <TLTextMountVolume>.
;; - Apple2gsToolLocator/Resources.asm, $D301-$D8EF: <RomResources>, <GetROMResource> and <ReleaseROMResource>.
;;
;; The *Toolbox Reference* has the calls, in volume 2's chapter 24 and volume 3's chapters 39 and 51. ROM 01's Tool
;; Locator has none of these calls.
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

.include "Apple2gsToolLocator/Equates.asm"

.org $BFB5

.include "Apple2gsToolLocator/Messages.asm"
.include "Apple2gsToolLocator/ToolStart.asm"
.include "Apple2gsToolLocator/TextScreen.asm"
.include "Apple2gsToolLocator/MountVolume.asm"
.include "Apple2gsToolLocator/Resources.asm"
