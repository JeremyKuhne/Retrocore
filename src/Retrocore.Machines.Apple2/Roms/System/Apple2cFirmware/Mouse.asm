; retrocore: style=strict
;; The IIc's mouse firmware, $C400-$C5FF: port 4's ROM page with the entries that programs call, the mouse's mode, its
;; position and its bounds, and the interrupts that follow its movement; then the numbers `BASIC` reads of it.

;; $Cn0C of port 4: an X-Y pointing device.
PASCAL_POINTING_DEVICE = $20

;; $CnFB of port 4: the firmware is a mouse's.
MOUSE_SIGNATURE = $D6

;; The mouse's firmware and its bytes in ports 4 and 5's screen holes.
;;
;; The mouse has no microcontroller: each step it moves interrupts, and <Mouse::HandleInterrupt> counts it. Its bytes
;; for Y are $80 above those for X, so X = $00 or <Mouse::Y_AXIS> picks the axis.
.scope Mouse

;; X for the mouse's vertical position and bounds.
Y_AXIS = $80

;; The low byte of the lower bound that <Mouse::SetBounds> is given.
;; Also: MINL (IICREF84)
NewMinimum = $0478

;; The low byte of the upper bound that <Mouse::SetBounds> is given.
;; Also: MAXL (IICREF84)
NewMaximum = $04F8

;; The high byte of <Mouse::NewMinimum>.
;; Also: MINH (IICREF84)
NewMinimumHigh = $0578

;; The high byte of <Mouse::NewMaximum>.
;; Also: MAXH (IICREF84)
NewMaximumHigh = $05F8

;; The low byte of the position's lower bound. The vertical one's is at $04FD.
;; Also: MINXL (IICREF84)
Minimum = $047D

;; The high byte of <Mouse::Minimum>. The vertical one's is at $05FD.
;; Also: MINXH (IICREF84)
MinimumHigh = $057D

;; The low byte of the position's upper bound. The vertical one's is at $06FD.
;; Also: MAXXL (IICREF84)
Maximum = $067D

;; The high byte of <Mouse::Maximum>. The vertical one's is at $07FD.
;; Also: MAXXH (IICREF84)
MaximumHigh = $077D

;; The low byte of the horizontal position.
;; Also: MOUXL (IICREF84)
PositionX = $047C

;; The low byte of the vertical position.
;; Also: MOUYL (IICREF84)
PositionY = $04FC

;; The high byte of <Mouse::PositionX>.
;; Also: MOUXH (IICREF84)
PositionXHigh = $057C

;; The high byte of <Mouse::PositionY>.
;; Also: MOUYH (IICREF84)
PositionYHigh = $05FC

;; What happened since the last look: <Mouse::MOVED>, and <Mouse::MODE_MOVE_INTERRUPT> for the next vertical blanking.
;; Also: MOUARM (IICREF84)
Pending = $067C

;; The mouse's status for the program: the button in bits 7 and 6, the movement in bit 5, and what interrupted in bits 3
;; to 1, which are <Mouse::Mode>'s.
;; Also: MOUSTAT (IICREF84)
MouseStatus = $077C

;; The mouse's mode, 0 to $0F: <Mouse::MODE_ON> and the bits for what interrupts the program.
;; Also: MOUMODE (IICREF84)
Mode = $07FC

; <Mouse::Mode>'s bits. Bits 1 to 3 have the same meaning in <Mouse::MouseStatus>.

;; The mouse is on.
MODE_ON = %00000001

;; The program gets an interrupt at the vertical blanking after the mouse has moved.
;; Also: MOVMODE (IICREF84)
MODE_MOVE_INTERRUPT = %00000010

;; The program gets an interrupt at each vertical blanking while the button is down.
;; Also: BUTMODE (IICREF84)
MODE_BUTTON_INTERRUPT = %00000100

;; The program gets an interrupt at each vertical blanking.
MODE_BLANK_INTERRUPT = %00001000

;; The modes that need an interrupt at every vertical blanking.
;; Also: VBLMODE (IICREF84)
MODE_EVERY_BLANK = MODE_BUTTON_INTERRUPT | MODE_BLANK_INTERRUPT

;; The bits of <Mouse::Mode> and <Mouse::MouseStatus> for what interrupts the program.
MODE_INTERRUPTS = MODE_MOVE_INTERRUPT | MODE_EVERY_BLANK

;; The first value that is no mode.
MODE_COUNT = $10

; <Mouse::MouseStatus>'s other bits, the first of which <Mouse::Pending> has too.

;; The mouse has moved since the program last read it.
;; Also: MOVARM (IICREF84)
MOVED = %00100000

;; The button was down at the read before.
BUTTON_WAS_DOWN = %01000000

;; The button is down.
BUTTON_DOWN = %10000000

;; Added with the carry to bits that a mask has left, it leaves the carry set if any of them is 1.
CARRY_IF_ANY = $FE

;; `PR#4`'s and `IN#4`'s entry.
;;
;; At $C400.
;; In: A = the character to print, or the one under the cursor
;; Also: MBASIC (IICREF84)
.proc FirstEntry
    .assert * = $C400, "Mouse::FirstEntry must stay at $C400."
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
;; At $C405.
;; In: A = the character under the cursor, Y = <CursorColumn>
;; Also: INENT (IICREF84)
.proc InputEntry
    .assert * = $C405, "Mouse::InputEntry must stay at $C405."
    sec
    ; Falls into OutputEntry past its clc, which this bcc takes as its operand.
    .byte OPCODE_BCC
.endproc

;; `BASIC`'s output entry.
;;
;; At $C407.
;; In: A = the character to print
;; Also: OUTENT (IICREF84)
.proc OutputEntry
    .assert * = $C407, "Mouse::OutputEntry must stay at $C407."
    clc
    jmp MouseBasic
.endproc

;; Pascal's table: the signature, the kind of device, and the entries for init, read, write and status; then 0, as
;; there are no optional ones.
;;
;; At $C40B.
PascalTable:
.assert * = $C40B, "Mouse::PascalTable must stay at $C40B."
    .byte PASCAL_SIGNATURE, PASCAL_POINTING_DEVICE
    .byte <PascalNone, <PascalNone, <PascalNone, <PascalNone
    .byte 0

;; The offsets in the page of the calls that programs make: SETMOUSE, SERVEMOUSE, READMOUSE, CLEARMOUSE, POSMOUSE,
;; CLAMPMOUSE, HOMEMOUSE and INITMOUSE, then one without use and the interrupt handler for a program's own.
;;
;; At $C412. POSMOUSE does nothing here: a program can store the position itself.
Calls:
.assert * = $C412, "Mouse::Calls must stay at $C412."
    .byte <SetMouse, <ServeMouse, <ReadMouse, <ClearMouse, <NoError, <SetBounds, <HomeMouse, <ResetMouse
    .byte <PascalNone, <HandleOwnInterrupt

.endscope

;; Clears the mouse's state and turns its interrupts off: the bounds become 0 and 1023, and the position 0.
;; Out: carry = clear
;; Also: INITMOUSE (IICREF84)
.proc ResetMouse
    stz Mouse::MouseStatus
    ldx #Mouse::Y_AXIS
    ldy #1

    ;; The bounds of Y, then of X.
    ;; Also: XRLOOP (IICREF84)
    Next:
    stz Mouse::Minimum,x
    stz Mouse::MinimumHigh,x
    lda #<LAST_POSITION
    sta Mouse::Maximum,x
    lda #>LAST_POSITION
    sta Mouse::MaximumHigh,x
    ldx #0
    dey
    bpl Next
    jsr Mouse::HomeMouse
    lda #0
    ; Falls into Mouse::SetMouse.

    ;; The upper bounds after a reset.
    LAST_POSITION = 1023
.endproc

.scope Mouse continued

;; SETMOUSE: sets the mouse's mode, and the interrupts it needs.
;;
;; With the mouse on or <Mouse::MODE_MOVE_INTERRUPT>, its movement interrupts; the firmware takes these interrupts for
;; itself. Vertical blanking interrupts for <Mouse::MODE_EVERY_BLANK>; for <Mouse::MODE_MOVE_INTERRUPT> it does so only
;; once the mouse has moved. It first copies the interrupt vector to the language card (<CopyInterruptVector>).
;; In: A = the mode, 0-15
;; Out: carry = clear, or set for another mode, which changes nothing
;; Also: XSETMOU (IICREF84)
.proc SetMouse
    tax
    jsr CopyInterruptVector
    txa

    ; Bit 0: bit 0 or 1 of the mode, so the mouse's movement interrupts. Bit 2: bit 2 or 3, so vertical blanking does.
    sta LanguageCardState
    lsr a
    ora LanguageCardState
    cmp #MODE_COUNT
    bcs NoError::Return
    and #MODE_ON | MODE_BUTTON_INTERRUPT
    beq MakeSwitches
    cli

    ;; Each bit added to the lower one of its pair moves it to the upper: off becomes on.
    ;; Also: XSOFF (IICREF84)
    MakeSwitches:
    adc #SWITCHES_OFF
    ; Falls into SetInterruptSwitches.
.endproc

;; What <Mouse::SetInterruptSwitches> sets for a mouse that is off: no interrupts, and X0 and Y0 as they rise.
SWITCHES_OFF = %01010101

;; Sets the mode, and those of <InterruptSwitches> whose bits are 1, bit 7 for the last.
;; In: A = the switches, X = the mode
;; Out: carry = clear
;; Keeps: Y
;; Also: SETIOU (IICREF84)
.proc SetInterruptSwitches
    php
    sei
    stx Mode
    sta InterruptSwitchesOn
    ldx #8

    ;; Also: SILOOP (IICREF84)
    Next:
    dex
    asl a
    bcc Skip
    sta InterruptSwitches,x

    ;; Also: SINOCH (IICREF84)
    Skip:
    bne Next
    sta InterruptSwitchesOff
    plp
    ; Falls into NoError.
.endproc

;; POSMOUSE, which has nothing to do, and the end of <Mouse::SetInterruptSwitches>.
;; Out: carry = clear
;; Keeps: A, X, Y
;; Entry:
;;   Return = only returns, with the carry as it is
;; Also: NOERROR (IICREF84)
.proc NoError
    clc

    ;; Only returns, with the carry as it is.
    ;; Also: SMINVALID (IICREF84)
    Return:
    rts
.endproc

;; HOMEMOUSE: puts the mouse at its lower bounds.
;; Out: carry = clear
;; Keeps: Y
;; Also: XMHOME (IICREF84)
.proc HomeMouse
    ldx #Y_AXIS
    bra Copy

    ;; Also: XMHLOOP (IICREF84)
    NextAxis:
    ldx #0

    ;; Copies an axis's lower bound to its position.
    ;; Also: XMH2 (IICREF84)
    Copy:
    lda Minimum,x
    sta PositionX,x
    lda MinimumHigh,x
    sta PositionXHigh,x
    dex
    bpl NextAxis
    bra ClearMouse::ClearPending
.endproc

;; CLEARMOUSE: makes the position 0.
;; Out: carry = clear
;; Keeps: A, X, Y
;; Entry:
;;   ClearPending = forgets that the mouse moved
;; Also: XMCLEAR (IICREF84)
.proc ClearMouse
    stz PositionX
    stz PositionXHigh
    stz PositionY
    stz PositionYHigh

    ;; Forgets that the mouse moved.
    ;; Out: carry = clear
    ;; Keeps: A, X, Y
    ;; Also: XMCDONE (IICREF84)
    ClearPending:
    stz Pending
    clc
    rts
.endproc

;; READMOUSE: brings <Mouse::MouseStatus> up to date with the button and the movement. The position is there at all
;; times.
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

;; CLAMPMOUSE: sets the bounds of one axis, from <Mouse::NewMinimum> and <Mouse::NewMaximum> and their high bytes. The
;; position stays, even outside them.
;; In: A = 0 for X, 1 for Y
;; Out: carry = clear, X = 0 or <Mouse::Y_AXIS>
;; Keeps: Y
;; Also: XMCLAMP (IICREF84)
.proc SetBounds
    ror a
    ror a
    and #Y_AXIS
    tax
    lda NewMinimum
    sta Minimum,x
    lda NewMinimumHigh
    sta MinimumHigh,x
    lda NewMaximum
    sta Maximum,x
    lda NewMaximumHigh
    sta MaximumHigh,x
    clc
    rts
.endproc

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
