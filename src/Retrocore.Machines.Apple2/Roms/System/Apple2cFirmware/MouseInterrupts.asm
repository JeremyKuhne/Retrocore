; retrocore: style=strict
;; The mouse's interrupts, $C4C9-$C5FF of the first ROM: the vertical blanking and the steps of its movement; then the
;; names, and the numbers `BASIC` reads of the position.

.scope Mouse continued

;; The interrupt handler for a program that has its own at the interrupt vector: <Mouse::HandleInterrupt>, with the
;; mouse's direction read first.
;; Out: carry = clear when the mouse's interrupt was the firmware's alone, set when the program has to handle it, or the
;;   interrupt was not the mouse's
;; Also: XMINT (IICREF84)
.proc HandleOwnInterrupt
    ldx MouseX1
    ldy MouseY1
    ; Falls into HandleInterrupt.
.endproc

;; Handles the mouse's interrupts: vertical blanking, then a step of its movement (<Mouse::HandleMovement>).
;;
;; At vertical blanking the interrupts stay on for <Mouse::MODE_EVERY_BLANK> only. The program gets it when the mode
;; asks for it and there is what it asks for: any blanking, the button down, or a movement since the last one.
;; In: X = <MouseX1>, Y = <MouseY1>, read as soon as the interrupt came
;; Out: carry = clear when the mouse's interrupt was the firmware's alone, set when the program has to handle it, or the
;;   interrupt was not the mouse's
;; Also: MOUSEINT (IICREF84)
.proc HandleInterrupt
    lda #MODE_INTERRUPTS
    trb MouseStatus
    sec
    lda VerticalBlankInterrupt
    bpl HandleMovement

    ; This also ends the interrupt.
    sta InterruptSwitchesOn
    lda #MODE_EVERY_BLANK
    bit Mode
    bne KeepBlanking
    sta VerticalBlankOff

    ;; Also: CVNOVBL (IICREF84)
    KeepBlanking:
    ora #MODE_MOVE_INTERRUPT
    bra HandleBlanking
.endproc

;; The carry of <Mouse::ServeMouse>.
;; In: carry = clear, and A pushed
;; Out: carry = set when <Mouse::MouseStatus> has nothing that interrupted, A = what was pushed
;; Keeps: X, Y
;; Also: MISTAT (IICREF84)
.proc TestInterrupts
    lda #MODE_INTERRUPTS
    and MouseStatus
    bne Ours
    sec

    ;; Also: NOSTAT2 (IICREF84)
    Ours:
    pla
    rts
.endproc

;; The byte at $CnFB that tells a mouse's firmware.
;;
;; At $C4FB.
Signature:
.assert * = $C4FB, "Mouse::Signature must stay at $C4FB."
    .byte MOUSE_SIGNATURE

;; SERVEMOUSE: tells the program's interrupt handler whether the mouse interrupted; what did is in <Mouse::MouseStatus>.
;; Out: carry = clear for the mouse, set for another interrupt
;; Keeps: A, X, Y
;; Also: XMTSTINT (IICREF84)
.proc ServeMouse
    pha
    clc
    bra TestInterrupts
.endproc

.endscope

;; `IN#5`'s and `PR#5`'s entry: types the names of three people who wrote the firmware, followed by a Return, into
;; <InputBuffer>, and gives the hooks back to the keyboard and the screen.
;;
;; At $C500, in the page of a port the IIc doesn't have. The first byte is no part of a port's signature, and does
;; nothing on the 65C02 the ROM was written for. <SetScreen> leaves A = $FD, with which the characters of
;; <Names::NameCodes> start to decode. The Return has bit 7 set and ends the loop.
.scope Names

;; The loop over <NameCodes>.
.proc FirstEntry
    .assert * = $C500, "Names::FirstEntry must stay at $C500."
    .byte $FF
    jsr ResetHooks
    ldx #<-1

    ;; Also: QLOOP (IICREF84)
    Next:
    jsr NextCharacter
    bpl Next
    rts
.endproc

.endscope

.scope Mouse continued

;; Goes on at vertical blanking: finds which of the mode's interrupts have a reason.
;; In: A = <Mouse::MODE_INTERRUPTS>
;; Also: XMSKIP (IICREF84)
.proc HandleBlanking
    sta InterruptSwitchesOff

    ; Pending never has the bits of MODE_EVERY_BLANK.
    bit Pending
    bne TestButton
    lda #MODE_EVERY_BLANK

    ;; Also: CVMOVED (IICREF84)
    TestButton:
    bit MouseButton
    bpl Record
    eor #MODE_BUTTON_INTERRUPT

    ;; Keeps the reasons in the status, and the carry, which is set until here, only with one.
    ;; Also: CVBUT (IICREF84)
    Record:
    and Mode
    tsb MouseStatus
    trb Pending
    adc #CARRY_IF_ANY
    ; Falls into HandleMovement.
.endproc

;; Moves the position a step each way that the mouse went. It stops at a bound; a position already past one goes on.
;;
;; X1 or Y1 says which way: set is right, and for Y up. With <Mouse::MODE_MOVE_INTERRUPT> it turns on vertical
;; blanking's interrupt, at which the program gets its own.
;; In: X = <MouseX1>, Y = <MouseY1>, carry = as <Mouse::HandleInterrupt> returns it when the mouse has not moved
;; Out: carry = clear when the mouse's interrupt was the firmware's alone, set when the program has to handle it, or the
;;   interrupt was not the mouse's
;; Also: CHKMOU (IICREF84)
.proc HandleMovement
    lda MouseXInterrupt
    ora MouseYInterrupt
    bpl Done
    txa
    ldx #0
    bit MouseXInterrupt
    bmi Move

    ;; Goes on with Y, whose direction is the other way round.
    ;; Also: CMLOOP (IICREF84)
    NextAxis:
    tya
    eor #NORMAL_BIT
    ldx #Y_AXIS
    bit MouseYInterrupt
    bpl Finish

    ;; Moves along one axis: bit 7 of A set adds 1.
    ;; Also: CMXMOV (IICREF84)
    Move:
    asl a
    lda PositionX,x
    bcs Increase

    ; At the lower bound it stays.
    cmp Minimum,x
    bne Decrease
    lda PositionXHigh,x
    cmp MinimumHigh,x
    beq AxisDone

    ;; Also: CMLOK (IICREF84)
    Decrease:
    lda PositionX,x
    bne DecreaseLow
    dec PositionXHigh,x

    ;; Also: CMNTO (IICREF84)
    DecreaseLow:
    dec PositionX,x
    bra AxisDone

    ;; At the upper bound it stays.
    ;; Also: CMRGHT (IICREF84)
    Increase:
    cmp Maximum,x
    bne IncreaseLow
    lda PositionXHigh,x
    cmp MaximumHigh,x
    beq AxisDone

    ;; Also: CMROK (IICREF84)
    IncreaseLow:
    inc PositionX,x
    bne AxisDone
    inc PositionXHigh,x

    ;; Also: CMNOINT (IICREF84)
    AxisDone:
    cpx #0
    beq NextAxis

    ;; Ends the interrupts, and marks the movement.
    ;; Also: CMNOY (IICREF84)
    Finish:
    sta ClearMouseInterrupts
    lda #MODE_MOVE_INTERRUPT
    and Mode
    beq MarkMoved
    sta InterruptSwitchesOn
    sta VerticalBlankOn
    sta InterruptSwitchesOff

    ;; Also: CMNOVBL (IICREF84)
    MarkMoved:
    ora #MOVED
    tsb Pending

    ; The carry is set here, and stays so when vertical blanking found an interrupt for the program.
    lda #MODE_INTERRUPTS
    and MouseStatus
    adc #CARRY_IF_ANY

    ;; Also: XMDONE (IICREF84)
    Done:
    rts
.endproc

.endscope

; The mouse's position as BASIC's INPUT reads it.

;; The bytes of <InputBuffer> that <WriteNumber> divides in, past the line it writes.
;; Also: BINL (IICREF84)
Dividend = InputBuffer + 20

;; The high byte of <Dividend>.
;; Also: BINH (IICREF84)
DividendHigh = InputBuffer + 21

;; How many bits <WriteNumber>'s division shifts: 16, and one before the first remainder.
DIVISION_STEPS = 17

;; The base of the digits.
DECIMAL = 10

;; Where the numbers of the line "+xxxxx,+yyyyy,+bb" have their signs: at 0, 7 and 14.
SECOND_SIGN = 7

;; The third number's sign, as <SECOND_SIGN> is the second's.
THIRD_SIGN = 14

;; Writes a signed 16-bit number into <InputBuffer> in decimal, with its sign and a comma after it.
;; In: A = the number's low byte, X = its high byte, Y = the last digit's place
;; Out: A = the sign, X = 0, Y = the sign's place
;; Also: HEXTODEC (IICREF84)
.proc WriteSignedNumber
    cpx #$80
    bcc WriteNumber

    ; Its positive: the complement, plus 1 from the carry.
    eor #$FF
    adc #0
    pha
    txa
    eor #$FF
    adc #0
    tax
    pla
    sec
    ; Falls into WriteNumber.
.endproc

;; Writes a 16-bit number into <InputBuffer> in decimal, with the sign the carry gives and a comma after it.
;;
;; The digits fill the places down to the next sign's: at 0, <SECOND_SIGN> or <THIRD_SIGN>.
;; In: A = the number's low byte, X = its high byte, Y = the last digit's place, carry = set for "-"
;; Out: A = the sign, X = 0, Y = the sign's place
;; Also: HEXDEC2 (IICREF84)
.proc WriteNumber
    sta Dividend
    stx DividendHigh
    lda #'+'
    bcc PushSign
    lda #'-'

    ;; Also: HDPOS2 (IICREF84)
    PushSign:
    pha
    lda #','
    sta InputBuffer + 1,y

    ;; Divides by 10: the remainder is the next digit, from the last.
    ;; Also: HDLOOP (IICREF84)
    NextDigit:
    ldx #DIVISION_STEPS
    lda #0
    clc

    ;; Also: DV10LOOP (IICREF84)
    Divide:
    rol a
    cmp #DECIMAL
    bcc ShiftQuotient
    sbc #DECIMAL

    ;; Also: DV10LT (IICREF84)
    ShiftQuotient:
    rol Dividend
    rol DividendHigh
    dex
    bne Divide
    ora #'0'
    sta InputBuffer,y
    dey
    beq StoreSign
    cpy #SECOND_SIGN
    beq StoreSign
    cpy #THIRD_SIGN
    bne NextDigit

    ;; Also: HDDONE (IICREF84)
    StoreSign:
    pla
    sta InputBuffer,y
    rts
.endproc

.scope Names continued

;; The text of <Names::FirstEntry>, each byte exclusive-ored with the one before it: a quotation mark, Ernie B,Rich W,
;; James H and Return.
;; Also: QTBL (IICREF84)
NameCodes:
    .byte $DF, $67, $37, $1C, $07, $0C, $45, $62
    .byte $6E, $7E, $3B, $0A, $0B, $48, $77, $7B
    .byte $66, $2B, $0C, $08, $16, $53, $68, $C5

.endscope
