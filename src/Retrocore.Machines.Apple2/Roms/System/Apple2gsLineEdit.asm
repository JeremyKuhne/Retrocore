; retrocore: style=strict
;; The Apple IIgs's LineEdit, ROM 03 ($4765-$6655 of bank $FC)
;;
;; Tool set 20, with which the user edits a line of text, assembles byte-identically from these files, in address
;; order:
;;
;; - Apple2gsLineEdit/Calls.asm, $4765-$51C9: <LineEditFunctions>, <LEStartUp>, <LEClick>, <LEKey>, <LETextBox> and
;;   the other calls.
;; - Apple2gsLineEdit/Editing.asm, $51CA-$547D: <DeleteSelection>, <InsertText>, <FindCharacter> and <FindWord>.
;; - Apple2gsLineEdit/Drawing.asm, $547E-$5759: <ShowCaret>, <DrawEditText>, <JustifyText> and <MeasureRange>.
;; - Apple2gsLineEdit/Records.asm, $575A-$58D9: <BeginEdit>, <FinishEdit> and the ends of the calls.
;; - Apple2gsLineEdit/TextBox.asm, $58DA-$6123: <LETextBox2>.
;; - Apple2gsLineEdit/EditControl.asm, $6124-$6655: <EditDefinition>, the definition procedure of LineEdit controls.
;;
;; The *Toolbox Reference* has the calls, in volume 1's chapter 10 and volume 3's chapter 34. ROM 01 doesn't have this
;; tool set: a program on it loads the set from its system disk.
;;
;; The tool set has a direct page, which the program gives it. The calls that take an edit record lock its block and
;; the text's, and draw in the record's port.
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

.include "Apple2gsLineEdit/Equates.asm"

.org $4765

.include "Apple2gsLineEdit/Calls.asm"
.include "Apple2gsLineEdit/Editing.asm"
.include "Apple2gsLineEdit/Drawing.asm"
.include "Apple2gsLineEdit/Records.asm"
.include "Apple2gsLineEdit/TextBox.asm"
.include "Apple2gsLineEdit/EditControl.asm"
