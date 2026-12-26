; retrocore: style=strict
;; The second bank's $C100-$C34D: the interrupts of the mouse, the serial ports and the keyboard, their buffers, and
;; sending and receiving at the serial ports. The first ROM has most of it in the one bank it has.

;; Handles an interrupt of the mouse, or else of the serial ports and the keyboard, for the first bank's
;; `HandleDeviceInterrupt`.
;;
;; The mouse's are vertical blanking, then a step of its movement (<Mouse::HandleMovement>). At vertical blanking the
;; interrupts stay on for <Mouse::MODE_EVERY_BLANK> only. The program gets it when the mode asks for it and there is
;; what it asks for: any blanking, the button down, or a movement since the last one. If a port has an interrupt then
;; too, the carry tells only of that one.
;; In: X = <MouseX1>, Y = <MouseY1>, read as soon as the interrupt came
;; Out: carry = clear when it is done, set when the program has to handle it
;; Also: MOUSEINT (IICREF84)
.proc HandleInterrupt
    .assert * = SecondBank::HandleInterrupt, "HandleInterrupt must stay at $C100."
    lda #Mouse::MODE_INTERRUPTS
    trb Mouse::MouseStatus
    sec
    lda VerticalBlankInterrupt
    bpl Mouse::HandleMovement

    ; This also ends the interrupt.
    sta InterruptSwitchesOn
    lda #Mouse::MODE_EVERY_BLANK
    bit Mouse::Mode
    bne KeepBlanking
    sta VerticalBlankOff

    ;; Finds which of the mode's interrupts have a reason. <Mouse::Pending> never has the bits of
    ;; <Mouse::MODE_EVERY_BLANK>.
    ;; Also: CVNOVBL (IICREF84)
    KeepBlanking:
    ora #Mouse::MODE_MOVE_INTERRUPT
    sta InterruptSwitchesOff
    bit Mouse::Pending
    bne TestButton
    lda #Mouse::MODE_EVERY_BLANK

    ;; Also: CVMOVED (IICREF84)
    TestButton:
    bit MouseButton
    bpl Record
    eor #Mouse::MODE_BUTTON_INTERRUPT

    ;; Keeps the reasons in the status, and the carry, which is set until here, only with one.
    ;; Also: CVBUT (IICREF84)
    Record:
    and Mouse::Mode
    tsb Mouse::MouseStatus
    trb Mouse::Pending
    adc #Mouse::CARRY_IF_ANY
    ; Falls into Mouse::HandleMovement.
.endproc

.scope Mouse continued

;; Moves the position a step each way that the mouse went. It stops at a bound; a position already past one goes on.
;; Then it goes on with the serial ports when the mouse's interrupts leave something to do.
;;
;; X1 or Y1 says which way: set is right, and for Y up. With <Mouse::MODE_MOVE_INTERRUPT> it turns on vertical
;; blanking's interrupt, at which the program gets its own. With <Mouse::MODE_PROGRAM_HANDLES> it moves nothing, and
;; leaves the interrupt on for the program.
;; In: X = <MouseX1>, Y = <MouseY1>, carry = as <HandleInterrupt> returns it when the mouse has not moved
;; Out: carry = clear when it is done, set when the program has to handle it
;; Also: CHKMOU (IICREF84)
.proc HandleMovement
    lda Mode
    bmi Done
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
    bcs Serial::HandleInterrupt
    jmp ReturnToOtherBank
.endproc

.endscope

.scope Serial continued

;; Returns with the carry set: the interrupt is not the port's own, or the program has to handle it.
;; Out: carry = set
;; Keeps: A, X, Y
;; Entry:
;;   Return = only returns, with the carry as it is
;; Also: NOTACIA (IICREF84)
.proc NotServed
    sec

    ;; Only returns, with the carry as it is.
    Return:
    rts
.endproc

;; Handles an interrupt of either serial port, and returns to the first bank.
;; Out: carry = clear when it is done, set when the program has to handle it, or it was another interrupt
.proc HandleInterrupt
    jsr HandlePorts
    jmp ReturnToOtherBank
.endproc

;; Handles an interrupt of either serial port, port 2 first. Port 2's chip also has the keyboard's.
;; Out: carry = clear when it is done, set when the program has to handle it, or it was another interrupt
;; Also: ACIAINT (IICREF84)
.proc HandlePorts
    ldx #PORT2
    jsr HandlePort
    bcc NotServed::Return
    dex
    ; Falls into HandlePort.
.endproc

;; Handles an interrupt of one port.
;;
;; A port whose transmitter interrupts is the program's, and its status is not read.
;; In: X = the port
;; Out: carry = clear when it is done, set when the program has to handle it, or the port did not interrupt
;; Keeps: X
;; Also: ACIATST (IICREF84)
.proc HandlePort
    ldy ChipIndex,x
    lda #COMMAND_TRANSMIT_INTERRUPT
    eor ChipCommand,y
    and #COMMAND_TRANSMITTER
    beq NotServed
    lda ChipStatus,y
    sta InterruptStatus,x
    bpl NotServed
    ; Falls into ServicePort.
.endproc

;; Does what a port's status asks for: a key into its buffer, or a character into the serial buffer.
;;
;; The external interrupt, at the chip's DSR input, is a line of the external drive's connector on port 1, and the
;; keyboard's on port 2. By <Serial::ExternalInterruptMode> it goes to the program or is dropped, and a key can be
;; buffered. While keys are buffered, Control-X with Closed Apple down empties their buffer; the third ROM ($03) then
;; sets only one of its two positions, and writes the other where it used to be.
;;
;; A character that came is only taken when the chip's receiver interrupts and the port has the buffer. Without the
;; receiver's interrupt the character waits in the chip; without the buffer it is the program's.
;; In: A = the chip's status, X = the port, Y = the port's byte in <Serial::ChipIndex>
;; Out: carry = clear when it is done, set when the program has to handle it
;; Keeps: X
;; Also: AITST2 (IICREF84)
.proc ServicePort
    cpx #PORT2
    bcs CheckExternal

    ; Port 1's DSR has the other sense.
    eor #STATUS_DSR

    ;; Also: AIPORT2 (IICREF84)
    CheckExternal:
    bit ExternalInterruptMode,x
    bvs CheckCharacter
    bpl DropExternal
    bcc DropExternal
    bit #STATUS_DSR
    beq CheckCharacter

    ; A key, for the buffer.
    lda Keyboard
    ldy #KEY_BUFFER
    jsr PutInBuffer
    cmp #KEY_CONTROL_X
    bne EndKey
    lda Button1
    bpl EndKey
    stx KeyWritePosition
    stx FlushedReadPosition

    ;; Also: AINOFLSH (IICREF84)
    EndKey:
    lda KeyboardStrobe

    ;; The chip of port 2 again, and its status, which ends the interrupt.
    ;;
    ;; The instruction's two bytes, ldy's opcode $A0 and the $B0 it loads, are <Serial::ChipIndex>'s too.
    Port2Chip:
    ldy #CHIP_BASE + $10
    lda ChipStatus,y

    ;; Also: AIEATIT (IICREF84)
    DropExternal:
    and #<~STATUS_DSR

    ;; The carry takes the external interrupt that is left for the program, and bit 5 whether a character came.
    ;; Also: AIPASS (IICREF84)
    CheckCharacter:
    asl a
    asl a
    and #STATUS_RECEIVED << 2
    beq PutInBuffer::Done
    lda ChipCommand,y
    eor #COMMAND_DTR
    and #COMMAND_DTR | COMMAND_NO_RECEIVE_INTERRUPT
    bne PutInBuffer::Done
    txa
    eor SerialBufferOwner
    bne NotServed
    php
    jsr TakeFromChip
    bcc PutInBuffer::PullCarry
    ldy #SERIAL_BUFFER

    ; Skips PutInBuffer's php, as SERIAL_BUFFER is 0: the carry is pushed already.
    .byte OPCODE_BNE
.endproc

;; Puts a character into a buffer. When the buffer is full, the character is lost.
;; In: A = the character, Y = <Serial::SERIAL_BUFFER> or <Serial::KEY_BUFFER>
;; Keeps: A, X, Y, carry
;; Entry:
;;   PullCarry = pulls the carry, and returns
;;   Done = the return, which <Serial::ServicePort> shares
;; Also: PUTBUF (IICREF84)
.proc PutInBuffer
    php
    phx
    pha
    lda WritePosition,y
    tax
    inc a
    bit #BUFFER_POSITION_BITS
    bne CheckFull
    tya

    ;; Also: PBOK (IICREF84)
    CheckFull:
    cmp ReadPosition,y
    beq Store
    sta WritePosition,y

    ;; Also: PBFULL (IICREF84)
    Store:
    pla
    bit AuxWriteState
    sta AuxWriteOn
    sta Buffer,x
    bmi PullX
    sta AuxWriteOff

    ;; Writes go where they went before.
    PullX:
    plx

    ;; Pulls the carry, and returns.
    PullCarry:
    plp

    ;; Also: ACIADONE (IICREF84)
    Done:
    rts
.endproc

;; Y for each port's chip, indexed by the port: $A0 for port 1's and $B0 for port 2's.
;;
;; They are two bytes of <Serial::ServicePort>'s code.
;; Also: DEVNO (IICREF84)
ChipIndex = ServicePort::Port2Chip - PORT1

;; Sends a character, for the first bank's call.
;; In: A = the character, X = the port
;; Keeps: A, X
.proc SendToChip
    .assert * = SecondBank::SendToChip, "Serial::SendToChip must stay at $C24F."
    jsr SendDirect
    jmp ReturnToOtherBank
.endproc

;; Waits until the serial chip can take a character and the other end is ready, and sends it. After a Return it sends
;; the line feed, when the port has <Serial::FLAG_LINE_FEED>, and starts the line's count again.
;;
;; With <Serial::FLAG_XON_XOFF> it also waits while the other end has sent XOFF and not yet XON. It looks for them
;; among the characters that come, and holds one that is neither for <Serial::ReceiveCharacter>; the port that has the
;; buffer leaves that to the interrupts.
;; In: A = the character, X = the port
;; Keeps: A, X
;; Also: SEROUT3 (IICREF84)
.proc SendDirect
    pha

    ; Counts all but the control characters: the rts there is $60, the bits of which every other character has one.
    bit Return
    beq Wait
    inc LineColumn,x

    ;; Also: SORDY (IICREF84)
    Wait:
    jsr CheckStatus
    and #STATUS_CAN_SEND | STATUS_NOT_READY
    cmp #STATUS_CAN_SEND
    bne Wait
    lda Flags,x
    bit #FLAG_XON_XOFF
    beq Send
    cpx SerialBufferOwner
    beq CheckStopped
    jsr ReceiveFromChip
    bcc CheckStopped
    ldy HoldIndex,x
    sta HeldCharacter,y
    lda Flags,x
    ora #FLAG_CHARACTER_HELD
    sta Flags,x

    ;; Starts again while the other end is not ready for more.
    CheckStopped:
    lda Flags,x
    and #FLAG_STOPPED
    bne Wait

    ;; The chip takes the character.
    Send:
    ldy ChipIndex,x
    pla
    pha
    sta ChipData,y

    ; A Return, with or without bit 7, which the shift leaves in the carry for the line feed.
    bit Flags,x
    eor #Ascii::CR
    asl a
    bne Done
    bvc StartLine
    lda #Ascii::LF << 1
    ror a
    jsr SendDirect

    ;; Also: CLRCOL (IICREF84)
    StartLine:
    stz CursorColumn
    stz LineColumn,x

    ;; Also: SODONE (IICREF84)
    Done:
    pla

    ;; Returns. Its opcode is the mask at the start.
    Return:
    rts
.endproc

;; Reads the status of a port's chip, for the first bank's call.
;; In: X = the port
;; Out: A = the status
;; Keeps: X
.proc ReadStatus
    .assert * = SecondBank::ReadStatus, "Serial::ReadStatus must stay at $C2AC."
    jsr CheckStatus
    jmp ReturnToOtherBank
.endproc

;; Reads the status of a port's chip.
;;
;; Reading it ends the chip's interrupt, so with one waiting it does the interrupt handler's work first
;; (<Serial::ServicePort>), with interrupts off.
;; In: X = the port
;; Out: A = the status, Y = the port's byte in <Serial::ChipIndex>
;; Keeps: X, carry
.proc CheckStatus
    php
    sei

    ;; Reads the status, until it has no interrupt.
    Again:
    ldy ChipIndex,x
    lda ChipStatus,y
    bpl Done
    jsr ServicePort
    bra Again

    ;; Returns with the interrupts as they were.
    Done:
    plp
    rts
.endproc

;; Takes a character that came from the port, for the first bank's call.
;; In: X = the port
;; Out: carry = set for a character, A = the character
;; Keeps: X
.proc Receive
    .assert * = SecondBank::Receive, "Serial::Receive must stay at $C2C3."
    jsr ReceiveCharacter
    jmp ReturnToOtherBank
.endproc

;; Takes a character that came from the port: out of the buffer when the port has it, or the one that
;; <Serial::SendDirect> holds, or else from the chip.
;; In: X = the port
;; Out: carry = set for a character, A = the character
;; Keeps: X
;; Also: XRDSER (IICREF84)
.proc ReceiveCharacter
    cpx SerialBufferOwner
    bne CheckHeld
    ldy #SERIAL_BUFFER
    jsr NextFromBuffer
    bcs ReceiveFromChip::Done

    ;; The character that is held.
    CheckHeld:
    lda Flags,x
    bit #FLAG_CHARACTER_HELD
    beq ReceiveFromChip
    and #<~FLAG_CHARACTER_HELD
    sta Flags,x
    ldy HoldIndex,x
    lda HeldCharacter,y
    sec
    rts
.endproc

;; Takes a character from the port's chip, if one came that <Serial::TakeFromChip> does not keep.
;; In: X = the port
;; Out: carry = set for a character, A = the character
;; Keeps: X
;; Entry:
;;   Done = the return, which <Serial::ReceiveCharacter> shares
;; Also: XNOSBUF (IICREF84)
.proc ReceiveFromChip
    jsr CheckStatus
    and #STATUS_RECEIVED
    clc
    beq Done
    jsr TakeFromChip

    ;; Also: ACDONE (IICREF84), XRDSNO (IICREF84)
    Done:
    rts
.endproc

;; Y for each port's byte at <Serial::HeldCharacter>.
HoldIndexes:
    .byte $00, $80

;; <Serial::HoldIndexes>, indexed by the port.
HoldIndex = HoldIndexes - PORT1

;; Takes the next character out of a buffer, for the first bank's call.
;; In: Y = <Serial::SERIAL_BUFFER> or <Serial::KEY_BUFFER>
;; Out: carry = set for a character, A = the character
;; Keeps: X
.proc TakeFromBuffer
    .assert * = SecondBank::TakeFromBuffer, "Serial::TakeFromBuffer must stay at $C2F7."
    jsr NextFromBuffer
    jmp ReturnToOtherBank
.endproc

;; Takes the next character out of a buffer.
;; In: Y = <Serial::SERIAL_BUFFER> or <Serial::KEY_BUFFER>
;; Out: carry = set for a character, A = the character
;; Keeps: X
;; Also: GETBUF (IICREF84)
.proc NextFromBuffer
    lda ReadPosition,y
    cmp WritePosition,y
    clc
    beq Done
    pha
    inc a
    bit #BUFFER_POSITION_BITS
    bne StorePosition
    tya

    ;; Also: GBNOOVR (IICREF84)
    StorePosition:
    sta ReadPosition,y
    ply

    ; The buffer is in auxiliary memory. The carry keeps whether the caller reads that already.
    lda AuxReadState
    asl a
    sta AuxReadOn
    lda Buffer,y
    bcs Done
    sta AuxReadOff
    sec

    ;; Also: GBEMPTY (IICREF84)
    Done:
    rts
.endproc

;; Takes a character from the port's chip, unless it is one the firmware keeps for itself: a line feed without
;; <Serial::FLAG_KEEP_LINE_FEEDS>, and XON and XOFF with <Serial::FLAG_XON_XOFF>, which clear and set
;; <Serial::FLAG_STOPPED>. They count with bit 7 set or clear.
;; In: X = the port, Y = the port's byte in <Serial::ChipIndex>
;; Out: carry = set for a character, clear for one that is dropped, A = the character
;; Keeps: X
.proc TakeFromChip
    lda ChipData,y
    pha
    ora #$80
    tay
    lda Flags,x
    bit #FLAG_KEEP_LINE_FEEDS
    bne CheckXon
    cpy #KEY_LINE_FEED
    beq Drop

    ;; XON: the other end is ready again.
    CheckXon:
    bit #FLAG_XON_XOFF
    beq Pass
    cpy #KEY_XON
    bne CheckXoff
    and #<~FLAG_STOPPED
    bra Drop

    ;; XOFF: the other end is not ready.
    CheckXoff:
    cpy #KEY_XOFF
    bne Pass
    ora #FLAG_STOPPED

    ;; The firmware's own.
    Drop:
    clc

    ; Skips the next instruction.
    .byte OPCODE_BCS

    ;; The program's.
    Pass:
    sec
    sta Flags,x
    pla
    rts
.endproc

.endscope
