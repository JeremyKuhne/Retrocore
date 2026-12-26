; retrocore: style=strict
;; The mouse's position and button as a line for `BASIC`.

;; Puts the line "+xxxxx,+yyyyy,+bb" and a Return into <InputBuffer>: the position, and the button as 1 when it is down
;; as before, 2 newly down, 3 newly up and 4 up as before, which is negative when a key is waiting.
;;
;; It puts the character back that the cursor covered, and points the input hook at <Mouse::InputEntry>.
;; In: A = the character under the cursor, Y = <CursorColumn>, and Y pushed
;; Out: A = a Return, X = its place in <InputBuffer>, Y = as it was pushed
;; Also: BASICIN (IICREF84)
.proc ReadMouseLine
    sta (TextBase),y
    lda #<Mouse::InputEntry
    sta InputHook

    ; The key, in the carry, and the interrupts, which wait while the position is read.
    lda Keyboard
    asl a
    php
    sei
    jsr Mouse::ReadMouse
    ldy #SECOND_SIGN - 2
    ldx Mouse::PositionXHigh
    lda Mouse::PositionX
    jsr WriteSignedNumber
    ldy #THIRD_SIGN - 2
    ldx Mouse::PositionYHigh
    lda Mouse::PositionY
    jsr WriteSignedNumber

    ; Bits 7 and 6 become bits 1 and 0, and those a number from 1, for 3, to 4, for 0. X is still 0.
    lda Mouse::MouseStatus
    rol a
    rol a
    rol a
    and #BUTTON_STATES - 1
    eor #BUTTON_STATES - 1
    inc a
    plp
    ldy #LINE_END - 1
    jsr WriteNumber
    ply
    ldx #LINE_END
    lda #KEY_RETURN
    .if ROM_VERSION = $FF
    ; Falls into PutInInputBuffer.
    .else
    sta InputBuffer,x
    jmp ReturnToOtherBank
    .endif

    ;; The states of the button, now and before.
    BUTTON_STATES = 4

    ;; The Return's place in <InputBuffer>, in place of the last number's comma.
    LINE_END = 17
.endproc
