; retrocore: style=strict
;; The Apple IIgs's Control Manager, ROM 03 ($9020-$BFB4 of bank $FD)
;;
;; Tool set 16, which shows buttons, check boxes, scroll bars and other controls in a window, and follows the mouse in
;; them, assembles byte-identically from these files, in address order:
;;
;; - Apple2gsControlManager/ControlStart.asm, $9020-$91E1: <ControlFunctions>, <CtlStartUp> and the other calls for
;;   the tool set itself.
;; - Apple2gsControlManager/Controls.asm, $91E2-$981C: <NewControl>, <DisposeControl>, <SetCtlValue>, <DrawControls>
;;   and the other calls for controls.
;; - Apple2gsControlManager/ControlTracking.asm, $981D-$9C2A: <TrackControl>, <FindControl>, <MoveControl> and
;;   <DragControl>.
;; - Apple2gsControlManager/ControlMessages.asm, $9C2B-$9EAE: <SendMessage>, which goes to the definition procedures,
;;   and <CMLoadResource>.
;; - Apple2gsControlManager/ControlEnds.asm, $9EAF-$A43C: <BeginCall>, <FinishCall> and the routines that most calls
;;   use.
;; - Apple2gsControlManager/ControlTables.asm, $A43D-$A804: The colors, the patterns and the two fonts of icons.
;; - Apple2gsControlManager/Buttons.asm, $A805-$ADFC: <ButtonDefinition>, <CheckBoxDefinition> and <RadioDefinition>.
;; - Apple2gsControlManager/ScrollBars.asm, $ADFD-$B62A: <SizeBoxDefinition> and <ScrollBarDefinition>.
;; - Apple2gsControlManager/ExtendedControls.asm, $B62B-$BC02: <NewControl2>, <SendEventToCtl>, <NotifyCtls> and the
;;   other calls for extended controls.
;; - Apple2gsControlManager/TextControls.asm, $BC03-$BFB4: <StaticTextDefinition> and <PictureControlDefinition>.
;;
;; The *Toolbox Reference* has the calls, in volume 1's chapter 4 and volume 3's chapter 28. ROM 01 doesn't have this
;; tool set: a program on it loads the set from its system disk.
;;
;; A control's definition procedure draws it, tells which part the mouse is in, and answers the other messages of
;; <SendMessage>. A call makes room for its variables on the stack, with <BeginCall>, and has the direct page be
;; there. What the tool set keeps between calls is in a block of its own.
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

.include "Apple2gsControlManager/Equates.asm"

.org $9020

.include "Apple2gsControlManager/ControlStart.asm"
.include "Apple2gsControlManager/Controls.asm"
.include "Apple2gsControlManager/ControlTracking.asm"
.include "Apple2gsControlManager/ControlMessages.asm"
.include "Apple2gsControlManager/ControlEnds.asm"
.include "Apple2gsControlManager/ControlTables.asm"
.include "Apple2gsControlManager/Buttons.asm"
.include "Apple2gsControlManager/ScrollBars.asm"
.include "Apple2gsControlManager/ExtendedControls.asm"
.include "Apple2gsControlManager/TextControls.asm"
