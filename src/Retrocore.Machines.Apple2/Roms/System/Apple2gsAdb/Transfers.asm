; retrocore: style=strict
;; The bytes to and from the microcontroller, and the functions' start and end ($839B-$84F8).

;; Sends the command of a function's arguments, after the answer that still waits.
;; In: Command = the command, A = 8 bits, X, Y = 16 bits wide
;; Out: carry = set when the microcontroller did not take it
;; Entry:
;;   Send = sends the command in A
.proc StartCommand
    .i16
    jsr TakeWaitingResponse
    bcs Return
.if ROM_VERSION = 3

    ;; Sends the command without looking for an answer.
    SendCommand:
.endif
    lda Command

    ;; Sends a command, and keeps a status byte that is there.
    ;; In: A = the command
    Send:
    jsr SendByte
    bcs Return

    ; <ADB_DATA_FULL>, one bit to the right.
    and #ADB_DATA_FULL >> 1
    beq Return
    lda AdbData
    tsb a:AdbEvents

    ;; The carry is set when the command did not go out.
    Return:
    rts
.endproc
.i8

;; Reads the answer to the command that <StartReceive> or <ServiceRequestHandler> sent, when there is one. <EndCommand>
;; calls its completion routine later.
;; In: A = 8 bits, X, Y = 16 bits wide
;; Out: carry = set when it does not come, ResponseCount = the answer, with its bytes after it
.proc TakeWaitingResponse
    .i16
    lda a:AdbState
    bpl Good
    jsr ReadResponse
    bcs Return
    lda #ADB_ANSWERED
    tsb a:AdbState

    ;; No answer waits any more.
    Good:
    clc

    ;; The carry is set when the answer did not come.
    Return:
    rts
.endproc
.i8

;; Sends the bytes of <SendMicroCommand>.
;;
;; The 1 MB logic board's microcontroller counts the keyboard's repeat speeds the other way. ROM 03 has it get 9 less
;; the caller's speed, and changes that in the caller's own bytes.
;; In: ArgumentPointer = the bytes, ArgumentCount = their count, A = 8 bits, X, Y = 16 bits wide
;; Out: carry = set when the microcontroller did not take one
.proc SendArguments
.if ROM_VERSION = 3
    sep #%00110000
    lda Command
    cmp #ADB_COMMAND_CONFIGURE
    bne Send
    lda a:MicroVersion
    cmp #MICRO_VERSION_1_MB
    bcc Send

    ; The third byte has the delay in bits 4-7 and the speed in bits 0-3.
    ldy #2
    lda [ArgumentPointer],y
    pha
    and #%00001111
    tax
    pla
    and #%11110000
    pha
    lda l:FIRMWARE_BANK + RepeatSpeeds,x
    ora 1,s
    sta [ArgumentPointer],y
    pla

    ;; Sends the bytes.
    Send:
    rep #%00010000
.endif
    .i16
    ldy #0

    ;; The next byte.
    NextByte:
    cpy ArgumentCount
    bcs Good
    lda [ArgumentPointer],y
    jsr SendByte
    bcs Return
    iny
    bra NextByte

    ;; All are out.
    Good:
    clc

    ;; The carry is set when one was not taken.
    Return:
    rts
.endproc
.i8

.if ROM_VERSION = 3
;; The microcontroller's repeat speeds, for the callers' from 0 to 9.
RepeatSpeeds:
    .byte 9, 8, 7, 6, 5, 4, 3, 2, 1, 0
.endif

;; Sends a byte to the microcontroller, and waits until it takes it.
;; In: A = the byte, X, Y = 16 bits wide
;; Out: carry = set when it still has another, or does not take this one
;; Out: A = <KeyboardMouseStatus>, one bit to the right, when the byte before was taken, and the byte otherwise
;; Keeps: Y
.proc SendByte
    .i16
    ; The byte before must be taken.
    tax
    lda KeyboardMouseStatus
    ror a
    txa
    bcs Return
    sta AdbData
    ldx #ADB_LOOKS

    ;; Waits until the byte is taken.
    Wait:
    dex
    beq ReadByte::TimedOut
    lda KeyboardMouseStatus
    ror a
    bcs Wait

    ;; The carry is set for a byte that did not go out.
    Return:
    rts
.endproc
.i8

;; Ends a function's command: does what the status bytes that came in the meantime ask for, and calls the completion
;; routine of the command whose answer <TakeWaitingResponse> read.
;;
;; Of the status bytes only the abort and the flush count here. The abort alone goes to <MicroVector>. The flush empties
;; the keyboard's latch only when both came.
;; Out: A = 8 bits, X, Y = 16 bits wide
.proc EndCommand
    .i16
    sep #%00110000
    .i8

    ; What is left is none, the abort, the flush, or both.
    lda #ADB_ABORT | ADB_FLUSH
    and a:AdbEvents
    sta a:AdbEvents
    beq CheckCompletion
    cmp #ADB_ABORT
    bne CheckFlush
    phb
    lda #0
    pha
    plb
    jsl MicroVector
    plb

    ;; Bit 6 goes to the carry, and bit 4 to bit 6.
    CheckFlush:
    lda a:AdbEvents
    asl a
    asl a
    beq CheckCompletion
    bcc Flush
    sta KeyboardStrobe

    ;; Calls the flush's vector.
    Flush:
    lda #0
    sta a:AdbEvents
    phb
    pha
    plb
    jsl FlushVector
    plb

    ;; Whether a command's answer was read.
    CheckCompletion:
    lda #ADB_ANSWERED
    trb a:AdbState
    beq Done
    lda #ADB_WAITS
    trb a:AdbState
    beq Done

    ; The pointer to the answer goes to the completion routine.
    pea 0
    phd
    sep #%00110000
    jsl CompletionJump
    rep #%00110000
    .a16
    .i16
    pla
    pla

    ;; The end.
    Done:
    sep #%00100000
    .a8
    rep #%00010000
    rts
.endproc
.i8

;; Waits for a byte from the microcontroller.
;; In: A = 8 bits, X, Y = 16 bits wide
;; Out: A = the byte, carry = clear, or carry = set when none comes
;; Keeps: Y
;; Entry:
;;   TimedOut = returns with the carry set
.proc ReadByte
    .i16
    clc
    ldx #ADB_LOOKS

    ;; Looks for a byte.
    Wait:
    dex
    beq TimedOut
    lda KeyboardMouseStatus
    and #ADB_DATA_FULL
    beq Wait
    lda AdbData
    rts

    ;; None came.
    TimedOut:
    sec
    rts
.endproc
.i8

;; Reads the answer to a command. The status bytes that come before it go to <AdbEvents>.
;; In: D = the place for the answer, A = 8 bits, X, Y = 16 bits wide
;; Out: ResponseCount = the count of bytes less one, or 0 for none, with the bytes after it, in the order that the
;;   device sent them: the microcontroller gives the last first
;; Out: carry = set when it does not come. <ReadResponse::Take> keeps it when there are no bytes.
;; Entry:
;;   Take = reads the bytes after the status byte in A
.proc ReadResponse
    .i16
    jsr ReadByte
    bcs Failed
    bmi Response

    ; A status byte.
    tsb a:AdbEvents
    bra ReadResponse

    ;; The status byte with bit 7 is the answer's.
    Response:
    and #<(~ADB_RESPONSE)
    tsb a:AdbEvents

    ;; Reads the bytes that the status byte promises.
    ;; In: A = the status byte
    Take:
    and #%00000111

    ; The high byte of A is 0 for Y.
    sta ResponseCount
    xba
    lda #0
    xba
    tay
    beq Return

    ; There is one more than the count says.
    iny

    ;; The next byte.
    NextByte:
    jsr ReadByte
    bcs Failed
    tyx
    sta ResponseCount,x
    dey
    bne NextByte

    ;; The carry is clear, but as it was at <Take> when there are no bytes.
    Return:
    rts

    ;; The command does not wait any more. The carry is set.
    Failed:
    lda #ADB_WAITS
    trb a:AdbState
    rts
.endproc
.i8

;; The handler of the response's interrupt: reads the answer, and calls the completion routine.
;; In: A = the status byte
;; Out: carry = clear
.proc ResponseHandler
    tay
    phd
    php
    phb
    rep #%00110000
    .a16
    .i16
    jsr OpenFrame
    .a8
    tcs

    ; The command does not wait any more.
    lda #ADB_WAITS
    trb a:AdbState
    tya
    jsr ReadResponse::Take
    bcc CallCompletion

    ; There is no answer, or it has no bytes.
    lda #0
    sta ResponseCount

    ;; Calls the completion routine with the address of the answer.
    CallCompletion:
    pea 0
    phd
    sep #%00110000
    .i8
    jsl CompletionJump
    rep #%00110000
    .a16
    .i16
    pla
    pla
    jmp ReturnFromHandler
.endproc
.a8
.i8

;; Makes a function's page zero on the stack, with interrupts off and the data bank $E1. The function's first
;; instruction after it takes the stack pointer.
;; The stack has the return address here, then the data bank, P and D that the function pushed.
;; In: A = 16 bits wide
;; Out: D = the page, A = the new stack pointer, with A 8 bits wide
.proc OpenFrame
    .a16
    .i16
    sei
    tsc
    sec
    sbc #FRAME_SIZE
    tcd
    dec a
.if ROM_VERSION = 0
    pea $E1E1
    sep #%00100000
    .a8
    plb
    plb
.else
    jsr SetFirmwareDataBank
    sep #%00100000
.endif
    .a8
    rts
.endproc
.i8

;; Returns from a function without an error.
;; In: X = the count of bytes of its arguments, D = its page
;; Out: A = 0, carry = clear
;; Entry:
;;   ReturnError = returns with the error $0900 + Y
.proc ReturnGood
    rep #%00110000
    .a16
    .i16
    ldy #0
    bra MoveReturn

    ;; Returns with an error.
    ;; In: Y = the error's low byte
    ReturnError:
    .a8
    rep #%00110000
    .a16
    tya
    ora #ADB_ERRORS
    tay

    ;; Moves the return addresses, 6 bytes, over the arguments.
    MoveReturn:
    lda ReturnAddresses + 4
    sta ReturnAddresses + 4,x
    lda ReturnAddresses + 2
    sta ReturnAddresses + 2,x
    lda ReturnAddresses
    sta ReturnAddresses,x

    ; Goes past the page, and to the return address's new place.
    stx ArgumentSize
    tsc
    clc
    adc #FRAME_SIZE + 3
    tcs
    adc ArgumentSize
    adc #4
    tax
    plb
    plp
    pld
    tya
    cmp #1
    txs
    rtl
.endproc
.a8
.i8

;; Returns from a handler.
;; The stack has what <OpenFrame>'s caller left.
;; In: A = 16 bits wide
;; Out: carry = clear
.proc ReturnFromHandler
    .a16
    .i16
    tsc
    clc
    adc #FRAME_SIZE + 3
    tcs
    plb
    plp
    pld
    clc
    rtl
.endproc
.a8
.i8
.if ROM_VERSION = 3

;; Makes bank $E1 the data bank.
;; Out: DBR = $E1
;; Keeps: A, X, Y
.proc SetFirmwareDataBank
    pea $E1E1
    plb
    plb
    rts
.endproc
.endif
