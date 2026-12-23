; retrocore: style=strict
;; The Apple IIgs's List Manager, ROM 03 ($E701-$FAEA of bank $FC)
;;
;; Tool set 28, which shows a list of things that the user can choose from, assembles byte-identically from these
;; files, in address order:
;;
;; - Apple2gsListManager/Calls.asm, $E701-$EB86: <ListFunctions>, <NewList>, <CreateList> and <SortList>.
;; - Apple2gsListManager/ControlCalls.asm, $EB87-$F0E8: <NewList2>, <DrawMember2>, <SortList2>.
;; - Apple2gsListManager/Definition.asm, $F0E9-$F383: <ListDefinition>, its messages, and how the members are drawn.
;; - Apple2gsListManager/Selection.asm, $F384-$F5A7: <TrackList>, how a click selects members.
;; - Apple2gsListManager/Scrolling.asm, $F5A8-$F8BE: <InitializeList>, <SetListValue> and <ScrollAction>.
;; - Apple2gsListManager/Members.asm, $F8BF-$FAEA: <DrawList>, <NotifyParts>, <FindSelected> and <LoadMemberText>.
;;
;; The *Toolbox Reference* has the calls, in volume 1's chapter 11 and volume 3's chapter 35. ROM 01 doesn't have this
;; tool set: a program on it loads the set from its system disk.
;;
;; A list is a control, with a scroll bar that is a control of its own. The calls send messages to the list's
;; definition procedure, <ListDefinition>, which the Control Manager calls too.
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

.include "Apple2gsListManager/Equates.asm"

.org $E701

.include "Apple2gsListManager/Calls.asm"
.include "Apple2gsListManager/ControlCalls.asm"
.include "Apple2gsListManager/Definition.asm"
.include "Apple2gsListManager/Selection.asm"
.include "Apple2gsListManager/Scrolling.asm"
.include "Apple2gsListManager/Members.asm"
