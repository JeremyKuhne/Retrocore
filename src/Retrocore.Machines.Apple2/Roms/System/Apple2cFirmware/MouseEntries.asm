; retrocore: style=strict
;; The mouse's ROM page: the entries that programs call, at the addresses they know. The mouse is in port 4, or from the
;; third ROM ($03) on in port 7, where most of the calls are ways into the second ROM bank.

;; The mouse's ROM page.
.if ROM_VERSION >= 3 && ROM_VERSION <= 5
MOUSE_PAGE = $C700
.else
MOUSE_PAGE = $C400
.endif

;; $Cn0C of the mouse's port: an X-Y pointing device.
PASCAL_POINTING_DEVICE = $20

.scope Mouse continued

;; The entry of `PR#` and `IN#`.
;;
;; At $Cn00, in its port n's page.
;; In: A = the character to print, or the one under the cursor
;; Also: MBASIC (IICREF84)
.proc FirstEntry
    .assert * = MOUSE_PAGE + $00, "Mouse::FirstEntry must stay at $Cn00."
    bra OutputEntry
.endproc

;; Pascal's four entries, which only answer that there is no such request, as the mouse is no device of Pascal's.
;; Out: X = <PASCAL_BAD_REQUEST>
;; Keeps: A, Y
;; Also: PNULL (IICREF84)
.proc PascalNone
    ldx #PASCAL_BAD_REQUEST
    rts
.endproc

;; `BASIC`'s input entry. Its sec, and <Mouse::OutputEntry>'s clc, tell programs of Pascal's protocol.
;;
;; At $Cn05, in its port n's page.
;; In: A = the character under the cursor, Y = <CursorColumn>
;; Also: INENT (IICREF84)
.proc InputEntry
    .assert * = MOUSE_PAGE + $05, "Mouse::InputEntry must stay at $Cn05."
    sec
    ; Falls into OutputEntry past its clc, which this bcc takes as its operand.
    .byte OPCODE_BCC
.endproc

;; `BASIC`'s output entry.
;;
;; At $Cn07, in its port n's page.
;; In: A = the character to print
;; Also: OUTENT (IICREF84)
.proc OutputEntry
    .assert * = MOUSE_PAGE + $07, "Mouse::OutputEntry must stay at $Cn07."
    clc
    jmp MouseBasic
.endproc

;; Pascal's table: the signature, the kind of device, and the entries for init, read, write and status; then 0, as
;; there are no optional ones.
;;
;; At $Cn0B, in its port n's page.
PascalTable:
.assert * = MOUSE_PAGE + $0B, "Mouse::PascalTable must stay at $Cn0B."
    .byte PASCAL_SIGNATURE, PASCAL_POINTING_DEVICE
    .byte <PascalNone, <PascalNone, <PascalNone, <PascalNone
    .byte 0

;; The offsets in the page of the calls that programs make: SETMOUSE, SERVEMOUSE, READMOUSE, CLEARMOUSE, POSMOUSE,
;; CLAMPMOUSE, HOMEMOUSE and INITMOUSE. The first ROM has two more: one without use and the interrupt handler for a
;; program's own.
;;
;; At $Cn12, in its port n's page. POSMOUSE does nothing here: a program can store the position itself.
Calls:
.assert * = MOUSE_PAGE + $12, "Mouse::Calls must stay at $Cn12."
    .byte <SetMouse, <ServeMouse, <ReadMouse, <ClearMouse, <NoError, <SetBounds, <HomeMouse, <ResetMouse
    .if ROM_VERSION = $FF
    .byte <PascalNone, <HandleOwnInterrupt
    .endif

.endscope
