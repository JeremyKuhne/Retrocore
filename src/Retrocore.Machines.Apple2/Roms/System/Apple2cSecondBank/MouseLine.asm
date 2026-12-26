; retrocore: style=strict
;; The mouse for `BASIC` in the later IIc ROMs, from $D400: the line that INPUT reads.

.include "../Apple2cFirmware/ReadMouseLine.asm"
.assert ReadMouseLine = SecondBank::ReadMouseLine, "ReadMouseLine must stay at $D400."
.if ROM_VERSION = 0

.scope Mouse continued

;; Brings <Mouse::MouseStatus> up to date with the button and the movement, for <ReadMouseLine>: the first bank's
;; READMOUSE, but for <Mouse::MODE_PROGRAM_HANDLES>.
;; Out: carry = clear
;; Keeps: X, Y
;; Also: XMREAD (IICREF84)
.proc ReadMouse
    lda #MOVED
    and Pending
    trb Pending
    bit MouseButton
    bmi ButtonBefore
    ora #BUTTON_DOWN

    ;; Also: XRBUT (IICREF84)
    ButtonBefore:
    bit MouseStatus
    bpl Store
    ora #BUTTON_WAS_DOWN

    ;; Also: XRBUT2 (IICREF84)
    Store:
    sta MouseStatus
    clc
    rts
.endproc

.endscope
.endif

.include "../Apple2cFirmware/WriteNumber.asm"
