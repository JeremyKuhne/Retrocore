; retrocore: style=strict
;; The Apple IIgs's Dialog Manager, ROM 03 ($6656-$9381 of bank $FC)
;;
;; Tool set 21, with which a program shows windows with buttons, text and other items, and asks the user, assembles
;; byte-identically from these files, in address order:
;;
;; - Apple2gsDialogManager/DialogStart.asm, $6656-$6838: <DialogFunctions>, <DialogStartUp> and the other calls for
;;   the tool set itself.
;; - Apple2gsDialogManager/Dialogs.asm, $6839-$6BB3: <NewModalDialog>, <NewModelessDialog> and the other calls that
;;   make and close dialogs.
;; - Apple2gsDialogManager/DialogAlerts.asm, $6BB4-$722C: <Alert>, with its icons.
;; - Apple2gsDialogManager/DialogItems.asm, $722D-$7A30: <NewDItem>, <GetControlDItem> and the other calls for items.
;; - Apple2gsDialogManager/DialogText.asm, $7A31-$7D14: <GetIText>, <SetIText>, <SelectIText> and <ParamText>.
;; - Apple2gsDialogManager/DialogLoop.asm, $7D15-$83C7: <ModalDialog> and the default filter.
;; - Apple2gsDialogManager/DialogEvents.asm, $83C8-$8951: <IsDialogEvent>, <DialogSelect>, <DlgCut> and the calls that
;;   draw dialogs.
;; - Apple2gsDialogManager/DialogEnds.asm, $8952-$8A38: The ends of the calls.
;; - Apple2gsDialogManager/DialogControls.asm, $8A39-$9381: <TextDefinition>, <EditLineDefinition> and the other
;;   definition procedures of the items.
;;
;; The *Toolbox Reference* has the calls, in volume 1's chapter 6. ROM 01 doesn't have this tool set: a program on it
;; loads the set from its system disk.
;;
;; A dialog is a window whose record has three words more, and its items are controls: the reference value has the
;; item's number and its type. The tool set shares its direct page with the Control Manager, and has the bytes from
;; <PageInUse> on. Most calls make room for their variables on the stack, and have the direct page be there: the
;; constants in a procedure are places in it. The return addresses and the parameters come after the variables.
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

.include "Apple2gsDialogManager/Equates.asm"

.org $6656

.include "Apple2gsDialogManager/DialogStart.asm"
.include "Apple2gsDialogManager/Dialogs.asm"
.include "Apple2gsDialogManager/DialogAlerts.asm"
.include "Apple2gsDialogManager/DialogItems.asm"
.include "Apple2gsDialogManager/DialogText.asm"
.include "Apple2gsDialogManager/DialogLoop.asm"
.include "Apple2gsDialogManager/DialogEvents.asm"
.include "Apple2gsDialogManager/DialogEnds.asm"
.include "Apple2gsDialogManager/DialogControls.asm"
